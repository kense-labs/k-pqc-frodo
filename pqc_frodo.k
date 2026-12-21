namespace pqc_frodo;

import std;
import .internal.pqc_frodo_core;

struct FrodoParams {
    level:    i64  = 0,
    q:        i64  = 0,
    b_bits:   i64  = 0,
    pk_bytes: i64  = 0,
    ct_bytes: i64  = 0,
    valid:    bool = false,
}

struct FrodoResult {
    ok:                bool = false,
    rc:                i64  = 0,
    implicit_rejected: bool = false,
    encap_ss:          u64  = 0,
    decap_ss:          u64  = 0,
    reconciled_cells:  i64  = 0,
}

fn frodo_diagnostic(rc: i64) -> const u8[:] {
    if rc == 0 { return "ok"; }
    if rc == 1 { return "unsupported FrodoKEM parameter set (must be 640, 976, or 1344)"; }
    if rc == 2 { return "FrodoKEM ciphertext re-encryption mismatch: implicit rejection"; }
    return "unknown frodokem error";
}

inline fn params_for(level: i64) -> FrodoParams {
    if level == 640 { return FrodoParams { level: 640, q: 32768, b_bits: 2, pk_bytes: 9616, ct_bytes: 9720, valid: true }; }
    if level == 976 { return FrodoParams { level: 976, q: 65536, b_bits: 3, pk_bytes: 15632, ct_bytes: 15744, valid: true }; }
    if level == 1344 { return FrodoParams { level: 1344, q: 65536, b_bits: 4, pk_bytes: 21520, ct_bytes: 21632, valid: true }; }
    return FrodoParams { .. };
}

inline fn lwe_encapsulate(level: i64, seed: i64, mu_seed: i64, noise_bound: i64, tamper: i64) -> FrodoResult {
    let prm = params_for(level);
    if !prm.valid {
        return FrodoResult { ok: false, rc: 1, .. };
    }
    let nb = if noise_bound < 1 { 1 } else if noise_bound > 3 { 3 } else { noise_bound };

    // KeyGen: B = A * S + E mod q
    let a_mat = pqc_frodo_core::sample_uniform4(seed + 1, level + 3, prm.q);
    let s_mat = pqc_frodo_core::sample_gauss4(seed + 1, level + 5, nb, prm.q);
    let e_mat = pqc_frodo_core::sample_gauss4(seed + 1, level + 7, nb, prm.q);
    let b_pub = pqc_frodo_core::mat_add4(pqc_frodo_core::mat_mul4(a_mat, s_mat, prm.q), e_mat, prm.q);

    // Encaps: B' = S' * A + E', V = S' * B + E'', C = V + Encode(mu)
    let enc_mat = pqc_frodo_core::frodo_encode(mu_seed, prm.b_bits, prm.q);
    let orig_syms = pqc_frodo_core::frodo_decode_sym(enc_mat, prm.b_bits, prm.q);
    var sym_hash: i64 = 0;
    for i in 0..16 { sym_hash = pqc_frodo_core::mod_1e6_3(sym_hash * 17 + orig_syms[i]); }

    let sp = pqc_frodo_core::sample_gauss4(sym_hash, 101, nb, prm.q);
    let ep = pqc_frodo_core::sample_gauss4(sym_hash, 103, nb, prm.q);
    let epp = pqc_frodo_core::sample_gauss4(sym_hash, 107, nb, prm.q);
    let bp_ct = pqc_frodo_core::mat_add4(pqc_frodo_core::mat_mul4(sp, a_mat, prm.q), ep, prm.q);
    let v_mat = pqc_frodo_core::mat_add4(pqc_frodo_core::mat_mul4(sp, b_pub, prm.q), epp, prm.q);
    let c_ct = pqc_frodo_core::mat_add4(v_mat, enc_mat, prm.q);
    let ss_enc = pqc_frodo_core::hash_mat_ss(0x46524f44, orig_syms, bp_ct, c_ct);

    // Optional channel tampering
    var bp_rx = bp_ct;
    var c_rx = c_ct;
    if tamper == 1 {
        bp_rx[0] = pqc_frodo_core::mod_q(bp_rx[0] + 1, prm.q);
    } else if tamper != 0 {
        c_rx[5] = pqc_frodo_core::mod_q(c_rx[5] + 7, prm.q);
    }

    // Decaps: M = C' - B' * S; mu' = Decode(M)
    let m_diff = pqc_frodo_core::mat_sub4(c_rx, pqc_frodo_core::mat_mul4(bp_rx, s_mat, prm.q), prm.q);
    let dec_syms = pqc_frodo_core::frodo_decode_sym(m_diff, prm.b_bits, prm.q);
    var matched_cells: i64 = 0;
    for i in 0..16 {
        matched_cells += if dec_syms[i] == orig_syms[i] { 1 } else { 0 };
    }

    // Re-encrypt using dec_syms
    var re_hash: i64 = 0;
    for i in 0..16 { re_hash = pqc_frodo_core::mod_1e6_3(re_hash * 17 + dec_syms[i]); }
    let sp_re = pqc_frodo_core::sample_gauss4(re_hash, 101, nb, prm.q);
    let ep_re = pqc_frodo_core::sample_gauss4(re_hash, 103, nb, prm.q);
    let epp_re = pqc_frodo_core::sample_gauss4(re_hash, 107, nb, prm.q);
    let bp_re = pqc_frodo_core::mat_add4(pqc_frodo_core::mat_mul4(sp_re, a_mat, prm.q), ep_re, prm.q);
    let step = prm.q >> prm.b_bits;
    var enc_re: i64[16] = [0; 16];
    for i in 0..16 { enc_re[i] = pqc_frodo_core::mod_q(dec_syms[i] * step, prm.q); }
    let c_re = pqc_frodo_core::mat_add4(pqc_frodo_core::mat_add4(pqc_frodo_core::mat_mul4(sp_re, b_pub, prm.q), epp_re, prm.q), enc_re, prm.q);

    let ct_ok = pqc_frodo_core::mat_eq4(bp_re, bp_rx) && pqc_frodo_core::mat_eq4(c_re, c_rx);
    if !ct_ok {
        let ss_rej = pqc_frodo_core::hash_mat_ss(0x52454a46, dec_syms, bp_rx, c_rx);
        return FrodoResult { ok: false, rc: 2, implicit_rejected: true, encap_ss: ss_enc, decap_ss: ss_rej, reconciled_cells: 0 };
    }
    let ss_dec = pqc_frodo_core::hash_mat_ss(0x46524f44, dec_syms, bp_rx, c_rx);
    return FrodoResult { ok: true, rc: 0, implicit_rejected: false, encap_ss: ss_enc, decap_ss: ss_dec, reconciled_cells: matched_cells };
}
