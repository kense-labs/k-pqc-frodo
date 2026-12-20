import std;
import pqc_frodo from "..";

fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}

fn main() {
    let lvls: i64[5] = [512, 640, 976, 1344, 2048];
    var idx: i64 = 0;
    for li in 0..5 {
        let lvl = lvls[li];
        let valid_l = lvl == 640 || lvl == 976 || lvl == 1344;
        for nb in 1..3 {
            for tam in 0..3 {
                let res = pqc_frodo::lwe_encapsulate(lvl, idx + 3, idx * 11 + 5, nb, tam);
                let exp = valid_l && tam == 0;
                let post = if exp {
                    res.rc == 0 && !res.implicit_rejected && res.encap_ss == res.decap_ss && res.reconciled_cells == 16
                } else if !valid_l {
                    res.rc == 1 && res.decap_ss == 0
                } else {
                    res.rc == 2 && res.implicit_rejected && res.decap_ss != res.encap_ss
                };
                law(idx, exp, res.ok, post);
                idx += 1;
            }
        }
    }
}
