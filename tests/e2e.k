import std;
import cloud_namespace from "..";
import cloud_namespace.internal.ns_val;
import net;
fn main() {
    let l = net::listen_tcp("127.0.0.1", 0); assert(l > 0); defer net::close(l);
    var entries: cloud_namespace::Entry[>..] = []; var rv = str("old"); var e = cloud_namespace::Entry { uid: "keep", .. };
    let obj = "{\"apiVersion\":\"v1\",\"kind\":\"Namespace\",\"metadata\":{\"name\":\"kube-system\",\"uid\":\"ns1\"},\"status\":{\"phase\":\"Active\"}}";
    for i in 7 {
        let fd = net::connect_tcp("127.0.0.1", net::local_port(l), 1000); let peer = net::accept(l, 1000); assert(fd > 0 && peer > 0 && net::set_timeout(peer, 1000, 1000)); defer net::close(peer);
        let get = i == 0 || i == 4 || i == 6; let body = if get { str("{\"apiVersion\":\"v1\",\"kind\":\"NamespaceList\",\"metadata\":{\"resourceVersion\":\"9\"},\"items\":[", if i == 0 { "" } else { obj }, "]}") } else { str(obj) };
        let code = if get { 200 } else if i == 1 { 403 } else { 201 };
        if i != 3 && i != 5 && i != 6 { assert(net::write_all(peer, str("HTTP/1.1 ", code, " Reply\r\nContent-Length: ", body.len, "\r\n\r\n", body))); }
        var changed = false;
        if get { let rc = cloud_namespace::list_namespaces(fd, "localhost", if i == 6 { 30 as i32 } else { 1000 as i32 }, entries, rv); assert(rc == (if i == 6 { -3 } else { 0 }) && rv == "9" && entries.len == (if i == 0 { 0 } else { 1 })); }
        else { if i == 5 { entries[0].active = false; } let rc = cloud_namespace::ensure(fd, "localhost", 1000, "kube-system", entries, e, changed);
            assert(changed == (i == 2)); if i == 1 { assert(rc == 403 && e.uid[..] == "keep"); } else { assert(rc == (if i == 5 { -5 } else { 0 }) && e.uid[..] == "ns1"); } if i == 2 { entries.push(e); } }
        var req = str(""); loop { let n = net::read(peer, req, 2048); assert(n >= 0); if n == 0 { break; } }
        if i == 3 || i == 5 { assert(req.len == 0); } else { assert(starts_with(req, if get { "GET /api/v1/namespaces HTTP/1.1" } else { "POST /api/v1/namespaces HTTP/1.1" })); }
    }
    assert(cloud_namespace::namespace_diagnostic(-3) == "timeout");
    var lbl = cloud_namespace::SelinuxLabel { .. };
    assert(cloud_namespace::selinux_parse("system_u:object_r:container_t:s0:c12,c345", lbl));
    assert(lbl.c1 == 12 && lbl.c2 == 345);
    var fmt = str("");
    assert(cloud_namespace::selinux_format(lbl, fmt) && fmt[..] == "system_u:object_r:container_t:s0:c12,c345");
    assert(!cloud_namespace::selinux_parse("system_u:object_r:container_t:s0:c50,c50", lbl));
    var pool = cloud_namespace::McsPool { .. };
    assert(cloud_namespace::mcs_reserve(pool, 100, 12));
    assert(!cloud_namespace::mcs_reserve(pool, 12, 100));
    assert(cloud_namespace::mcs_release(pool, 12, 100) && cloud_namespace::mcs_reserve(pool, 12, 100));
    var sub = cloud_namespace::SubIdRange { .. };
    assert(cloud_namespace::subid_parse("alice:100000:65536\nbob:165536:65536\n", "alice", 65536, sub));
    assert(sub.start == 100000 && sub.count == 65536);
    assert(!cloud_namespace::subid_parse("alice:100000:65536\nbob:150000:65536\n", "alice", 65536, sub));
    exercise_val_branches();
    var sl = cloud_namespace::SelinuxLabel { user: "u", role: "r", kind: "t", sens: "s0", c1: -1, c2: -1 };
    var sout = str(""); assert(cloud_namespace::selinux_format(sl, sout) && sout[..] == "u:r:t:s0");
    var pool = cloud_namespace::McsPool { .. };
    assert(!cloud_namespace::mcs_release(pool, 1, 2));
    print("E2E OK");
}
fn exercise_val_branches() {
    var vp = ns_val::Pool { .. };
    let rich = "{\"a\":null,\"b\":true,\"c\":false,\"d\":-7,\"e\":1.5,\"f\":1.0,\"g\":[],\"h\":[1,2],\"i\":{},\"s\":\"\\\"\\\\\\/\\b\\f\\n\\r\\t\\u0041\\u00e9\\u4e2d\\uD83D\\uDE00\"}";
    let rid, rerr = ns_val::parse_json(vp, rich);
    assert(rid >= 0 && rerr.len == 0);
    let bads = ["", "\"", "\"\\", "\"\\x\"", "\"\\u12\"", "\"\\uGGGG\"", "\"\x01\"", "{1}", "{\"a\"1}", "{\"a\":1", "{\"a\":1 2}", "{\"a\":@}", "[1", "[1 2]", "[@]", "-", "@", "1 2"];
    for b in bads { let bid, berr = ns_val::parse_json(vp, b); assert(bid < 0 && berr.len > 0); }
    let dup_id, dup_err = ns_val::parse_json(vp, "{\"a\":1,\"a\":2}"); assert(dup_id < 0 && dup_err.len > 0);
    let ksp = ns_val::intern(vp, "a"); ns_val::obj_set_span(vp, rid, ksp, ns_val::new_int(vp, 9));
    let empty_sp = ns_val::intern(vp, ""); assert(empty_sp.len == 0);
    assert(ns_val::as_str(vp, rid).len == 0 && ns_val::as_str(vp, -1).len == 0);
    let harr = ns_val::obj_get(vp, rid, "h");
    assert(ns_val::arr_get(vp, harr, 1) >= 0 && ns_val::arr_get(vp, harr, 99) == -1 && ns_val::arr_get(vp, -1, 0) == -1);
    assert(ns_val::obj_get(vp, -1, "a") == -1);
}
