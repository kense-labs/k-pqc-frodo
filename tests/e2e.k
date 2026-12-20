import std;
import pqc_frodo from "..";

fn main() {
    // 01. Valid FrodoKEM-640 / 976 / 1344 LWE matrix encapsulation & reconciliation
    let r640 = pqc_frodo::lwe_encapsulate(640, 7, 0x35, 2, 0);
    assert(r640.ok && r640.rc == 0 && !r640.implicit_rejected && r640.encap_ss == r640.decap_ss && r640.reconciled_cells == 16);
    let r976 = pqc_frodo::lwe_encapsulate(976, 13, 0x7A, 2, 0);
    assert(r976.ok && r976.encap_ss == r976.decap_ss && r976.reconciled_cells == 16);
    let r1344 = pqc_frodo::lwe_encapsulate(1344, 29, 0xC1, 2, 0);
    assert(r1344.ok && r1344.encap_ss == r1344.decap_ss && r1344.reconciled_cells == 16);

    // 02. Tampered B' or C triggers FO implicit rejection
    let tb = pqc_frodo::lwe_encapsulate(976, 13, 0x7A, 2, 1);
    assert(!tb.ok && tb.rc == 2 && tb.implicit_rejected && tb.decap_ss != tb.encap_ss);
    assert(pqc_frodo::frodo_diagnostic(tb.rc) == "FrodoKEM ciphertext re-encryption mismatch: implicit rejection");

    // 03. Unsupported parameter set rejected
    let bad = pqc_frodo::lwe_encapsulate(512, 1, 1, 1, 0);
    assert(!bad.ok && bad.rc == 1);
    let tc = pqc_frodo::lwe_encapsulate(976, 13, 0x7A, 2, 2);
    assert(!tc.ok && tc.rc == 2 && tc.implicit_rejected);
    assert(pqc_frodo::frodo_diagnostic(99) == "unknown frodokem error");
    print("E2E OK");
}
