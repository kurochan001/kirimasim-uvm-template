# Copyright (c) 2026 The kirimasim-uvm-template Authors
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
"""Feasibility probe: can Z3 prove a loop-style CRC-32C equal to its XOR-matrix form?"""
import sys, time, z3
POLY = 0x82F63B78

def masks(nbits):
    # crc bit j as a GF(2) mask over variables: crc bits 0..31, data bits 32..32+nbits-1
    crc = [1 << j for j in range(32)]
    for i in range(nbits):
        fb = crc[0] ^ (1 << (32 + i))
        crc = crc[1:] + [0]
        crc = [c ^ (fb if (POLY >> j) & 1 else 0) for j, c in enumerate(crc)]
    return crc

def ref(crc, data, nbits):
    for i in range(nbits):
        fb = z3.Extract(0, 0, crc) ^ z3.Extract(i, i, data)
        crc = z3.LShR(crc, 1) ^ z3.If(fb == 1, z3.BitVecVal(POLY, 32), z3.BitVecVal(0, 32))
    return crc

def matrix(crc, data, nbits):
    bits = []
    for m in masks(nbits):
        terms = [z3.Extract(k, k, crc) for k in range(32) if (m >> k) & 1]
        terms += [z3.Extract(k, k, data) for k in range(nbits) if (m >> (32 + k)) & 1]
        e = terms[0]
        for t in terms[1:]:
            e = e ^ t
        bits.append(e)
    return z3.Concat(*reversed(bits))

def run(nbits, timeout_s, flip=False):
    crc, data = z3.BitVec('crc', 32), z3.BitVec('data', nbits)
    a, b = ref(crc, data, nbits), matrix(crc, data, nbits)
    if flip:  # a planted difference: one output bit inverted
        b = b ^ z3.BitVecVal(1 << 7, 32)
    s = z3.Solver(); s.set('timeout', timeout_s * 1000); s.add(a != b)
    t = time.time(); r = s.check(); dt = time.time() - t
    return str(r), dt

if __name__ == '__main__':
    limit = int(sys.argv[1])
    for n in (8, 16, 24, 32, 48, 64):
        r, dt = run(n, limit)
        print(f"data bits {n:2d}: {r:7s} in {dt:6.2f} s (unsat = equal)", flush=True)
        if r != 'unsat':
            break
    r, dt = run(8, limit, flip=True); print(f"planted fault, 8 bits: {r} in {dt:.2f} s (sat = found)")
