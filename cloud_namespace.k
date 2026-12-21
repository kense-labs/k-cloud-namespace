namespace cloud_namespace;
import std;
import net;
import .internal.ns_http;
import .internal.ns_val;
inline fn label(s: const u8[:]) -> bool {
    if s.len == 0 || s.len > 63 || s[0] == 45 || s[s.len - 1] == 45 { return false; }
    for c in s { if !(c >= 97 && c <= 122) && !(c >= 48 && c <= 57) && c != 45 { return false; } } return true;
}
fn decode(p: ns_val::Pool&, text: const u8[:]) -> i64 {
    if text.len == 0 || text.len > 1048576 || contains(text, 0) { return -1; }
    var level = 0; var quoted = false; var escape = false;
    for c in text {
        if quoted { if escape { escape = false; } else if c == 92 { escape = true; } else if c == 34 { quoted = false; } else if c < 32 { return -1; } }
        else if c == 34 { quoted = true; } else if c == 123 || c == 91 { level += 1; if level > 64 { return -1; } }
        else if c == 125 || c == 93 { level -= 1; if level < 0 { return -1; } }
    }
    if level != 0 || quoted { return -1; }
    let root, err = ns_val::parse_json(p, text); return root;
}
struct Entry { name: u8[..63] = "", uid: u8[..128] = "", active: bool = false, }
inline fn namespace_diagnostic(rc: i64) -> const u8[:] {
    if rc == 0 { return "ok"; } if rc > 0 { return "service refused"; } if rc == -3 { return "timeout"; } if rc == -4 { return "invalid namespace snapshot"; } if rc == -5 { return "terminating"; } return "transport failure";
}
fn entry(p: const ns_val::Pool&, id: i64, out: Entry&) -> bool {
    let meta = ns_val::obj_get(p, id, "metadata"); let name = ns_val::obj_get_str(p, meta, "name"); let uid = ns_val::obj_get_str(p, meta, "uid");
    let phase = ns_val::obj_get_str(p, ns_val::obj_get(p, id, "status"), "phase");
    if !label(name) || uid.len == 0 || uid.len > 128 || contains(uid, 0) || ns_val::obj_has(p, meta, "namespace") || (phase != "Active" && phase != "Terminating") { return false; }
    let del = ns_val::obj_get(p, meta, "deletionTimestamp");
    out = Entry { name, uid, phase == "Active" && (del < 0 || p.vals[del].kind == ns_val::KIND_NULL) }; return true;
}
fn snapshot(text: const u8[:], out: Entry[>..]&, version: u8[>..]&) -> i64 {
    var p = ns_val::Pool { .. }; let root = decode(p, text); let meta = ns_val::obj_get(p, root, "metadata"); let rv = ns_val::obj_get_str(p, meta, "resourceVersion");
    let token = ns_val::obj_get(p, meta, "continue"); let items = ns_val::obj_get(p, root, "items");
    if ns_val::obj_get_str(p, root, "apiVersion") != "v1" || ns_val::obj_get_str(p, root, "kind") != "NamespaceList" || rv.len == 0 || contains(rv, 0) || (token >= 0 && (p.vals[token].kind != ns_val::KIND_STR || ns_val::as_str(p, token).len > 0)) || items < 0 || p.vals[items].kind != ns_val::KIND_ARR { return -4; }
    let n = ns_val::arr_len(p, items); if n > 1024 { return -4; }
    var tmp: Entry[>..] = [];
    for i in n { var item = Entry { .. }; if !entry(p, ns_val::arr_get(p, items, i), item) { return -4; }
        for old in tmp { if old.name[..] == item.name[..] || old.uid[..] == item.uid[..] { return -4; } } tmp.push(item); }
    out.clear(); for e in tmp { out.push(e); } version.clear(); version.append(rv); return 0;
}
fn list_namespaces(fd: i64, host: const u8[:], ms: i32, out: Entry[>..]&, version: u8[>..]&) -> i64 {
    if fd <= 0 { return -1; } if host.len == 0 { net::close(fd); return -1; }
    var reply = str(""); let rc = ns_http::send(fd, false, "", host, "/api/v1/namespaces", 1048576, ms, reply);
    if rc != 200 { return rc; } return snapshot(reply, out, version);
}
fn ensure(fd: i64, host: const u8[:], ms: i32, name: const u8[:], current: const Entry[:], out: Entry&, changed: bool&) -> i64 {
    if fd <= 0 { return -1; } var sent = false; defer { if !sent { net::close(fd); } }
    if !label(name) || host.len == 0 || ms <= 0 { return -4; }
    for e in current { if e.name[..] == name { if !e.active { return -5; } if e.uid.len == 0 { return -4; } out = e; changed = false; return 0; } }
    let body = str("{\"apiVersion\":\"v1\",\"kind\":\"Namespace\",\"metadata\":{\"name\":\"", name, "\"}}");
    var reply = str(""); sent = true; let rc = ns_http::send(fd, true, body, host, "/api/v1/namespaces", 1048576, ms, reply);
    if rc != 201 { return rc; } var p = ns_val::Pool { .. }; let root = decode(p, reply); var e = Entry { .. };
    if ns_val::obj_get_str(p, root, "kind") != "Namespace" || ns_val::obj_get_str(p, root, "apiVersion") != "v1" || !entry(p, root, e) || e.name[..] != name || !e.active { return -4; }
    out = e; changed = true; return 0;
}

// ---- opencontainers/selinux context & MCS allocator + rootlesskit/v3 subuid/subgid ----

struct SelinuxLabel {
    user: u8[..32] = "system_u",
    role: u8[..32] = "object_r",
    kind: u8[..64] = "container_t",
    sens: u8[..16] = "s0",
    c1:   i32      = -1,
    c2:   i32      = -1,
}

fn selinux_ident(s: const u8[:], limit: i64) -> bool {
    if s.len == 0 || s.len > limit { return false; }
    for c in s {
        let ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '_';
        if !ok { return false; }
    }
    return true;
}

fn parse_mcs_cat(s: const u8[:]) -> i32 {
    if s.len < 2 || s.len > 5 || s[0] != 'c' { return -1; }
    var v: i64 = 0;
    for i in 1..s.len {
        let c = s[i];
        if c < '0' || c > '9' { return -1; }
        v = v * 10 + (c - '0');
    }
    if v < 0 || v > 1023 { return -1; }
    return v as i32;
}

fn selinux_parse(s: const u8[:], out: SelinuxLabel&) -> bool {
    if s.len == 0 || s.len > 160 || contains(s, 0) { return false; }
    let u, r1, ok1 = split_once(s, ':'); if !ok1 { return false; }
    let r, r2, ok2 = split_once(r1, ':'); if !ok2 { return false; }
    let t, rest, ok3 = split_once(r2, ':'); if !ok3 { return false; }
    if !selinux_ident(u, 32) || !selinux_ident(r, 32) || !selinux_ident(t, 64) { return false; }
    let sens, cats, has_cats = split_once(rest, ':');
    if sens != "s0" { return false; }
    var c1: i32 = -1;
    var c2: i32 = -1;
    if has_cats {
        let a, b, has_pair = split_once(cats, ',');
        if !has_pair { return false; }
        c1 = parse_mcs_cat(a);
        c2 = parse_mcs_cat(b);
        if c1 < 0 || c2 < 0 || c1 >= c2 { return false; }
    }
    out = SelinuxLabel { user: u, role: r, kind: t, sens: sens, c1: c1, c2: c2 };
    return true;
}

fn selinux_format(l: const SelinuxLabel&, out: u8[>..]&) -> bool {
    if !selinux_ident(l.user[..], 32) || !selinux_ident(l.role[..], 32) || !selinux_ident(l.kind[..], 64) || l.sens[..] != "s0" { return false; }
    if (l.c1 >= 0 || l.c2 >= 0) && (l.c1 < 0 || l.c2 < 0 || l.c1 >= l.c2 || l.c2 > 1023) { return false; }
    out.clear();
    if l.c1 >= 0 {
        format(out, l.user[..], ":", l.role[..], ":", l.kind[..], ":", l.sens[..], ":c", l.c1, ",c", l.c2);
    } else {
        format(out, l.user[..], ":", l.role[..], ":", l.kind[..], ":", l.sens[..]);
    }
    return true;
}

struct McsPool {
    used_c1: i32[64] = [-1; 64],
    used_c2: i32[64] = [-1; 64],
    count:   i64     = 0,
}

fn mcs_reserve(pool: McsPool&, a: i32, b: i32) -> bool {
    if a < 0 || b < 0 || a > 1023 || b > 1023 || a == b || pool.count >= 64 { return false; }
    let lo = if a < b { a } else { b };
    let hi = if a < b { b } else { a };
    for i in pool.count {
        if pool.used_c1[i] == lo && pool.used_c2[i] == hi { return false; }
    }
    pool.used_c1[pool.count] = lo;
    pool.used_c2[pool.count] = hi;
    pool.count += 1;
    return true;
}

fn mcs_release(pool: McsPool&, a: i32, b: i32) -> bool {
    if a < 0 || b < 0 || a > 1023 || b > 1023 || a == b { return false; }
    let lo = if a < b { a } else { b };
    let hi = if a < b { b } else { a };
    for i in pool.count {
        if pool.used_c1[i] == lo && pool.used_c2[i] == hi {
            pool.count -= 1;
            pool.used_c1[i] = pool.used_c1[pool.count];
            pool.used_c2[i] = pool.used_c2[pool.count];
            pool.used_c1[pool.count] = -1;
            pool.used_c2[pool.count] = -1;
            return true;
        }
    }
    return false;
}

struct SubIdRange {
    user:  u8[..64] = "",
    start: i64      = 0,
    count: i64      = 0,
}

fn parse_u32_str(s: const u8[:]) -> i64 {
    if s.len == 0 || s.len > 10 { return -1; }
    var v: i64 = 0;
    for c in s {
        if c < '0' || c > '9' { return -1; }
        v = v * 10 + (c - '0');
    }
    if v > 4294967295 { return -1; }
    return v;
}

fn subid_parse(text: const u8[:], target_user: const u8[:], min_count: i64, out: SubIdRange&) -> bool {
    if text.len == 0 || text.len > 65536 || target_user.len == 0 || target_user.len > 64 || min_count < 1 || contains(text, 0) { return false; }
    var starts: i64[64] = [0; 64];
    var ends:   i64[64] = [0; 64];
    var n:      i64     = 0;
    var found = false;
    var matched = SubIdRange { .. };
    for line in split(text, 10) {
        if line.len == 0 || line[0] == '#' { continue; }
        if n >= 64 { return false; }
        let uname, r1, ok1 = split_once(line, ':'); if !ok1 || uname.len == 0 || uname.len > 64 { return false; }
        let s_str, c_str, ok2 = split_once(r1, ':'); if !ok2 { return false; }
        let st = parse_u32_str(s_str);
        let cnt = parse_u32_str(c_str);
        if st <= 0 || cnt <= 0 || st + cnt > 4294967295 { return false; }
        let en = st + cnt;
        for i in n {
            if st < ends[i] && starts[i] < en { return false; }
        }
        starts[n] = st;
        ends[n] = en;
        n += 1;
        if uname == target_user {
            if found || cnt < min_count { return false; }
            matched = SubIdRange { user: uname, start: st, count: cnt };
            found = true;
        }
    }
    if !found { return false; }
    out = matched;
    return true;
}
