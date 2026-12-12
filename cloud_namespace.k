namespace cloud_namespace;
import std;
import net;
import .internal.ns_http;
import .internal.ns_val;
fn label(s: const u8[:]) -> bool {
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
fn namespace_diagnostic(rc: i64) -> const u8[:] {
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
