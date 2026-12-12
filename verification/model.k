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
    } } } } }
