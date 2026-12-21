namespace pqc_frodo_core;

import std;

// Exact 32-bit Barrett reciprocals for span = 2*bound + 1 in {3, 5, 7}
let RECIP_NB: u64[4] = [0, 1431655765, 858993459, 613566756];

// Power-of-2 q in {32768, 65536}: branchless canonical reduction via bitmask!
inline fn mod_q(x: i64, q: i64) -> i64 {
    return x & (q - 1);
}

// Barrett reduction mod 1000003 for 0 <= x < 2e7: floor(2^40 / 1000003) = 1099508
inline fn mod_1e6_3(x: i64) -> i64 {
    let q = (x * 1099508) >> 40;
    let r = x - q * 1000003;
    return if r >= 1000003 { r - 1000003 } else { r };
}

// Unrolled 4x4 matrix multiply mod q (power-of-2 mask, 0 divs)
inline fn mat_mul4(a: i64[16], b: i64[16], q: i64) -> i64[16] {
    let qm = q - 1;
    var c: i64[16] = [0; 16];
    for r in 0..4 {
        let ro = r << 2;
        let a0 = a[ro]; let a1 = a[ro + 1]; let a2 = a[ro + 2]; let a3 = a[ro + 3];
        c[ro] = (a0 * b[0] + a1 * b[4] + a2 * b[8] + a3 * b[12]) & qm;
        c[ro + 1] = (a0 * b[1] + a1 * b[5] + a2 * b[9] + a3 * b[13]) & qm;
        c[ro + 2] = (a0 * b[2] + a1 * b[6] + a2 * b[10] + a3 * b[14]) & qm;
        c[ro + 3] = (a0 * b[3] + a1 * b[7] + a2 * b[11] + a3 * b[15]) & qm;
    }
    return c;
}

inline fn mat_add4(a: i64[16], b: i64[16], q: i64) -> i64[16] {
    let qm = q - 1;
    var c: i64[16] = [0; 16];
    for i in 0..16 { c[i] = (a[i] + b[i]) & qm; }
    return c;
}

inline fn mat_sub4(a: i64[16], b: i64[16], q: i64) -> i64[16] {
    let qm = q - 1;
    var c: i64[16] = [0; 16];
    for i in 0..16 { c[i] = (a[i] - b[i]) & qm; }
    return c;
}

inline fn mat_eq4(a: i64[16], b: i64[16]) -> bool {
    var diff: i64 = 0;
    for i in 0..16 { diff |= a[i] ^ b[i]; }
    return diff == 0;
}

inline fn sample_uniform4(seed: i64, dom: i64, q: i64) -> i64[16] {
    let qm = (q - 1) as u64;
    var m:  i64[16] = [0; 16];
    var st: u64     = ((seed as u64) * 6364136223846793005) ^ ((dom as u64) * 0x9e3779b97f4a7c15);
    for i in 0..16 {
        st = st * 6364136223846793005 + 1;
        m[i] = ((st >> 24) & qm) as i64;
    }
    return m;
}

inline fn sample_gauss4(seed: i64, dom: i64, bound: i64, q: i64) -> i64[16] {
    let qm = q - 1;
    var m:  i64[16] = [0; 16];
    var st: u64     = ((seed as u64) * 2862933555777941757) ^ ((dom as u64) * 0x517cc1b727220a95);
    let span:  u64 = (2 * bound + 1) as u64;
    let recip: u64 = RECIP_NB[bound & 3];
    for i in 0..16 {
        st = st * 6364136223846793005 + 1442695040888963407;
        let x = st >> 33;
        let qd = (x * recip) >> 32;
        var rem = (x - qd * span) as i64;
        rem -= if rem >= (span as i64) { span as i64 } else { 0 };
        m[i] = (rem - bound) & qm;
    }
    return m;
}

// Frodo.Encode: maps 16 cells of B-bit chunks into Z_q via k << (q_bits - B) (0 divs)
inline fn frodo_encode(mu_seed: i64, b_bits: i64, q: i64) -> i64[16] {
    let qm = q - 1;
    let step = q >> b_bits;
    let mask = (1 << b_bits) - 1;
    var m: i64[16] = [0; 16];
    for i in 0..16 {
        let sym = ((mu_seed >> (i & 7)) + i) & mask;
        m[i] = (sym * step) & qm;
    }
    return m;
}

// Frodo.Decode: rounds each cell to nearest multiple of q / 2^B via bit shift (0 divs)
inline fn frodo_decode_sym(mat: i64[16], b_bits: i64, q: i64) -> i64[16] {
    let qm = q - 1;
    let q_bits = if q == 32768 { 15 } else { 16 };
    let half_q = q >> 1;
    let mask = (1 << b_bits) - 1;
    var syms: i64[16] = [0; 16];
    for i in 0..16 {
        let c = mat[i] & qm;
        syms[i] = (((c << b_bits) + half_q) >> q_bits) & mask;
    }
    return syms;
}

inline fn hash_mat_ss(tag: u64, syms: i64[16], bp: i64[16], c: i64[16]) -> u64 {
    var h: u64 = 0xcbf29ce484222325 ^ tag;
    for i in 0..16 {
        h = (h ^ (syms[i] as u64)) * 0x100000001b3;
        h = (h ^ (bp[i] as u64)) * 0x100000001b3;
        h = (h ^ (c[i] as u64)) * 0x100000001b3;
    }
    h ^= h >> 33;
    h *= 0xff51afd7ed558ccd;
    h ^= h >> 33;
    return h;
}
