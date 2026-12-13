import std;
import cloud_namespace from "..";
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
fn obj(name: const u8[:], uid: const u8[:], phase: const u8[:]) -> u8[>..] { return str("{\"metadata\":{\"name\":\"", name, "\",\"uid\":\"", uid, "\"},\"status\":{\"phase\":\"", phase, "\"}}"); }
fn main() { var k = 0;
    let names = ["kube-system", "a1", "BAD", "x-", "default"]; let ids = ["u", "v", ""]; let phases = ["Active", "Terminating", "Bad"];
    for a in 5 { for b in 3 { for c in 3 { for d in 3 {
        let text = str("{\"apiVersion\":\"v1\",\"kind\":\"NamespaceList\",\"metadata\":{\"resourceVersion\":\"12\",\"continue\":\"", if d == 1 { "next" } else { "" }, "\"},\"items\":[", obj("default", "u", "Active"), ",", obj(names[a], ids[b], phases[c]), if d == 2 { ",{}" } else { "" }, "]}");
        var out: cloud_namespace::Entry[>..] = []; out.push(cloud_namespace::Entry { uid: "old", .. }); var rv = str("orig");
        let ok = cloud_namespace::snapshot(text, out, rv) == 0; let want = a < 2 && b == 1 && c < 2 && d == 0;
        law(k, want, ok, if ok { rv == "12" && out.len == 2 && out[1].name[..] == names[a] && out[1].active == (c == 0) } else { rv == "orig" && out.len == 1 && out[0].uid[..] == "old" }); k += 1;
    } } } }
    // 135..166 (32): SELinux label parse/format (16) + MCS reserve/collision/release (16)
    let ctxs = [
        "system_u:object_r:container_t:s0:c1,c2",
        "system_u:object_r:container_t:s0:c0,c1023",
        "system_u:object_r:spc_t:s0",
        "unconfined_u:system_r:container_t:s0:c10,c20",
        "system_u:object_r:container_t:s0:c5,c5",
        "system_u:object_r:container_t:s0:c20,c10",
        "system_u:object_r:container_t:s0:c1,c1024",
        "system_u:object_r:container_t:s1:c1,c2",
        "bad-u:object_r:container_t:s0:c1,c2",
        "system_u:object_r:container_t",
        "system_u:object_r:container_t:s0:c1",
        "system_u:object_r:container_t:s0:x1,c2",
        "system_u:object_r:container_t:s0:c1,c-2",
        ":object_r:container_t:s0",
        "system_u::container_t:s0",
        "",
    ];
    for i in 16 {
        var l = cloud_namespace::SelinuxLabel { c1: 99, .. };
        let ok = cloud_namespace::selinux_parse(ctxs[i], l);
        let want = i < 4;
        var post = !ok && l.c1 == 99;
        if ok {
            var s = str("");
            post = cloud_namespace::selinux_format(l, s) && s[..] == ctxs[i];
        }
        law(k, want, ok, post); k += 1;
    }
    for dup in 2 {
        for rel in 2 {
            for eq in 2 {
                for oob in 2 {
                    var pool = cloud_namespace::McsPool { .. };
                    assert(cloud_namespace::mcs_reserve(pool, 10, 20));
                    if rel == 1 { assert(cloud_namespace::mcs_release(pool, 20, 10)); }
                    let a: i32 = if oob == 1 { 1024 } else if dup == 1 { 20 } else { 30 };
                    let b: i32 = if eq == 1 { a } else if dup == 1 { 10 } else { 40 };
                    let ok = cloud_namespace::mcs_reserve(pool, a, b);
                    let want = oob == 0 && eq == 0 && (dup == 0 || rel == 1);
                    let post = pool.count == (1 - rel) + (if ok { 1 } else { 0 });
                    law(k, want, ok, post); k += 1;
                }
            }
        }
    }
    // 167..198 (32): RootlessKit /etc/subuid parser (overlap, min_count, overflow, missing user)
    for ov in 2 {
        for small in 2 {
            for zero in 2 {
                for miss in 2 {
                    for bad_max in 2 {
                        let st1 = if zero == 1 { 0 } else { 100000 };
                        let cnt1 = if small == 1 { 1000 } else { 65536 };
                        let st2 = if bad_max == 1 { 4294960000 } else if ov == 1 { 120000 } else { 200000 };
                        let raw = str("alice:", st1, ":", cnt1, "\nbob:", st2, ":65536\n");
                        let target = if miss == 1 { "carol" } else { "alice" };
                        var r = cloud_namespace::SubIdRange { start: 7, .. };
                        let ok = cloud_namespace::subid_parse(raw[..], target, 65536, r);
                        let want = ov == 0 && small == 0 && zero == 0 && miss == 0 && bad_max == 0;
                        let post = if ok { r.start == 100000 && r.count == 65536 } else { r.start == 7 };
                        law(k, want, ok, post); k += 1;
                    }
                }
            }
        }
    }
}
