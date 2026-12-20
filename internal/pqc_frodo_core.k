namespace pqc_frodo_core;

import std;

fn mod_q(x: i64, q: i64) -> i64 {
    var r = x % q;
    if r < 0 { r += q; }
    return r;
}

// 4x4 matrix multiply mod q: C = A * B
fn mat_mul4(a: i64[16], b: i64[16], q: i64) -> i64[16] {
    var c: i64[16] = [0; 16];
    for r in 0..4 {
        for col in 0..4 {
            var sum: i64 = 0;
            for k in 0..4 {
                sum += a[r * 4 + k] * b[k * 4 + col];
            }
            c[r * 4 + col] = mod_q(sum, q);
        }
    }
    return c;
}

fn mat_add4(a: i64[16], b: i64[16], q: i64) -> i64[16] {
    var c: i64[16] = [0; 16];
    for i in 0..16 { c[i] = mod_q(a[i] + b[i], q); }
    return c;
}

fn mat_sub4(a: i64[16], b: i64[16], q: i64) -> i64[16] {
    var c: i64[16] = [0; 16];
    for i in 0..16 { c[i] = mod_q(a[i] - b[i], q); }
    return c;
}

fn mat_eq4(a: i64[16], b: i64[16]) -> bool {
    var diff: i64 = 0;
    for i in 0..16 { diff |= a[i] ^ b[i]; }
    return diff == 0;
}

fn sample_uniform4(seed: i64, dom: i64, q: i64) -> i64[16] {
    var m:  i64[16] = [0; 16];
    var st: u64     = ((seed as u64) * 6364136223846793005) ^ ((dom as u64) * 0x9e3779b97f4a7c15);
    for i in 0..16 {
        st = st * 6364136223846793005 + 1;
        m[i] = ((st >> 24) % (q as u64)) as i64;
    }
    return m;
}

fn sample_gauss4(seed: i64, dom: i64, bound: i64, q: i64) -> i64[16] {
    var m:  i64[16] = [0; 16];
    var st: u64     = ((seed as u64) * 2862933555777941757) ^ ((dom as u64) * 0x517cc1b727220a95);
    let span = 2 * bound + 1;
    for i in 0..16 {
        st = st * 6364136223846793005 + 1442695040888963407;
        let v = ((st >> 33) % (span as u64)) as i64 - bound;
        m[i] = mod_q(v, q);
    }
    return m;
}

// Frodo.Encode: maps 16 cells of B-bit chunks into Z_q via k * (q / 2^B)
fn frodo_encode(mu_seed: i64, b_bits: i64, q: i64) -> i64[16] {
    let step = q / (1 << b_bits);
    let mask = (1 << b_bits) - 1;
    var m: i64[16] = [0; 16];
    for i in 0..16 {
        let sym = ((mu_seed >> (i % 8)) + i) & mask;
        m[i] = mod_q(sym * step, q);
    }
    return m;
}

// Frodo.Decode: rounds each cell to nearest multiple of q / 2^B
fn frodo_decode_sym(mat: i64[16], b_bits: i64, q: i64) -> i64[16] {
    let two_b = 1 << b_bits;
    let half_q = q / 2;
    let mask = two_b - 1;
    var syms: i64[16] = [0; 16];
    for i in 0..16 {
        let c = mod_q(mat[i], q);
        syms[i] = ((c * two_b + half_q) / q) & mask;
    }
    return syms;
}

fn hash_mat_ss(tag: u64, syms: i64[16], bp: i64[16], c: i64[16]) -> u64 {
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
