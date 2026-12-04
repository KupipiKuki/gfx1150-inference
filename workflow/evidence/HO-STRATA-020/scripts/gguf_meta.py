#!/usr/bin/env python3
"""HO-STRATA-020 — read GGUF metadata + the tensor types of the hot tensors.

Read-only: opens the pack, parses the header/KV section and the tensor-info
section, prints, exits.  Never seeks past the tensor-info section and never
writes.  This is how the report establishes n_vocab = 102400 and which quantised
type each hot matrix carries (the LM head being Q6_K is the single most
expensive fact in the diagnosis).

Usage: gguf_meta.py PACK [name ...]
"""
import struct
import sys

# GGUF metadata value types (spec v3), NOT ggml tensor types.
SZ = {0: ("<B", 1), 1: ("<b", 1), 2: ("<H", 2), 3: ("<h", 2), 4: ("<I", 4),
      5: ("<i", 4), 6: ("<f", 4), 7: ("<?", 1), 10: ("<Q", 8), 11: ("<q", 8),
      12: ("<d", 8), 13: ("<e", 2), 14: ("<e", 2)}
# llama.cpp / ggml type numbering — this is the numbering the engine itself uses
# (ds_engine.cu:83-90 switches on 0=F32, 1=F16, 30=BF16, 8=Q8_0;
#  ds_f32_matvec.cu:54-59 switches on 2=Q4_0, 6=Q5_0, 8=Q8_0, 12=Q4_K,
#  14=Q6_K, 20=IQ4_NL).  Using the GGUF-spec numbering here would mislabel
#  every tensor, so it is deliberately not used.
GGML_TYPE = {0: "F32", 1: "F16", 2: "Q4_0", 3: "Q4_1", 6: "Q5_0", 7: "Q5_1",
             8: "Q8_0", 9: "Q8_1", 10: "Q2_K", 11: "Q3_K", 12: "Q4_K",
             13: "Q5_K", 14: "Q6_K", 15: "Q8_K", 16: "IQ2_XXS", 17: "IQ2_XS",
             18: "IQ3_XXS", 19: "IQ1_S", 20: "IQ4_NL", 21: "IQ3_S",
             22: "IQ2_S", 23: "IQ4_XS", 24: "I8", 25: "I16", 26: "I32",
             27: "I64", 28: "F64", 29: "IQ1_M", 30: "BF16"}
# (bytes per block, elements per block) exactly as documented in
# include/strata/kernels/native_mmvq.hpp:24-29: "Q3_K=110, Q4_K=144, Q5_K=176,
# Q6_K=210 and IQ4_XS=136 bytes per 256 elements; ... Q4_0/IQ4_NL=18, Q5_0=22,
# Q8_0=34 bytes per 32 elements."
BLOCK = {2: (18, 32), 6: (22, 32), 8: (34, 32), 11: (110, 256), 12: (144, 256),
         13: (176, 256), 14: (210, 256), 20: (128, 256), 23: (136, 256)}


def main():
    path = sys.argv[1]
    want = sys.argv[2:]
    f = open(path, "rb")
    assert f.read(4) == b"GGUF", "not a GGUF"
    ver = struct.unpack("<I", f.read(4))[0]
    n_tensors, n_kv = struct.unpack("<QQ", f.read(16))

    def rstr():
        n = struct.unpack("<Q", f.read(8))[0]
        return f.read(n).decode("utf-8", "replace")

    meta = {}
    for _ in range(n_kv):
        k = rstr()
        t = struct.unpack("<I", f.read(4))[0]
        if t == 8:
            v = rstr()
        elif t == 9:
            at = struct.unpack("<I", f.read(4))[0]
            n = struct.unpack("<Q", f.read(8))[0]
            v = [(rstr() if at == 8 else struct.unpack(SZ[at][0], f.read(SZ[at][1]))[0])
                 for _ in range(n)]
        else:
            v = struct.unpack(SZ[t][0], f.read(SZ[t][1]))[0]
        meta[k] = v

    print(f"GGUF version {ver}; {n_tensors} tensors; {n_kv} KV pairs")
    print("\n--- geometry metadata ---")
    for k in sorted(meta):
        if any(s in k for s in ("vocab", "context_length", "architecture",
                                "block_count", "embedding_length", "head_count",
                                "feed_forward", "expert", "dense_block",
                                "head_length", "rope", "file_type")):
            print(f"  {k} = {meta[k]}")

    print("\n--- tensor info section (name, ggml type, shape) ---")
    # Record order in THIS pack, established empirically from the bytes at the
    # end of the KV section and cross-checked against the profile:
    #   string name; uint32 n_dims; uint64 dims[n_dims]; uint32 type; uint64 offset
    # i.e. type follows the dims here, not before them.  The reading is accepted
    # only if it parses all n_tensors records and yields types this tool knows;
    # the check is printed, so a wrong parse cannot silently produce a number.
    # The independent confirmation: the trace shows the LM-head dequant running
    # dequant_kernel<14> on exactly 102400*2048 = 209,715,200 elements.
    tensors = {}
    order = "name,n_dims,dims[],type,offset"
    for _ in range(n_tensors):
        name = rstr()
        n_dims = struct.unpack("<I", f.read(4))[0]
        if not 1 <= n_dims <= 4:
            raise SystemExit(f"parse desync at tensor {len(tensors)} ({name!r})")
        dims = [struct.unpack("<Q", f.read(8))[0] for _ in range(n_dims)]
        dtype = struct.unpack("<I", f.read(4))[0]
        offs = struct.unpack("<Q", f.read(8))[0]
        if dtype not in GGML_TYPE or any(d == 0 or d > 10_000_000 for d in dims):
            raise SystemExit(f"implausible tensor record {name!r} type={dtype} dims={dims}")
        tensors[name] = {"type": dtype, "dims": dims, "offset": offs}
    print(f"  record order assumed: {order}")
    print(f"  parsed {len(tensors)} tensor infos; header ends at offset {f.tell()}")
    lo = min(t["offset"] for t in tensors.values())
    print(f"  smallest tensor offset: {lo} (tensor-data section starts here)")

    def show(name):
        t = tensors.get(name)
        if not t:
            print(f"  {name}: NOT PRESENT")
            return
        d, ty = t["dims"], t["type"]
        n_in = d[0]
        n_out = d[1] if len(d) > 1 else 1
        ne = 1
        for x in d:
            ne *= x
        b = BLOCK.get(ty)
        payload = (ne // b[1] * b[0]) if b else 0
        print(f"  {name:34s} dims={str(d):22s} type={ty:2d} {GGML_TYPE.get(ty,'?'):7s}"
              f" elems={ne:,} payload~{payload/1e6:.1f} MB  f32_if_dequant={ne*4/1e6:.1f} MB")

    print("\n--- the tensors on the hot path ---")
    for n in (want or ["token_embd.weight", "output.weight",
                       "blk.0.attn_q.weight", "blk.0.attn_k.weight",
                       "blk.0.attn_v.weight", "blk.0.attn_output.weight",
                       "blk.0.ffn_gate.weight", "blk.0.ffn_up.weight",
                       "blk.0.ffn_down.weight",
                       "blk.1.ffn_gate_inp.weight",
                       "blk.1.ffn_gate_shexp.weight", "blk.1.ffn_up_shexp.weight",
                       "blk.1.ffn_down_shexp.weight",
                       "blk.1.ffn_gate_exps.weight", "blk.1.ffn_up_exps.weight",
                       "blk.1.ffn_down_exps.weight",
                       "blk.19.ffn_gate_inp.weight"]):
        show(n)

    print("\n--- tensor-type census (how many tensors of each type) ---")
    from collections import Counter
    c = Counter(t["type"] for t in tensors.values())
    for ty, n in sorted(c.items(), key=lambda kv: -kv[1]):
        tot = sum(1 for t in tensors.values() if t["type"] == ty)
        elems = sum(
            __import__("math").prod(t["dims"]) for t in tensors.values() if t["type"] == ty)
        print(f"  type {ty:2d} {GGML_TYPE.get(ty,'?'):8s}: {n:4d} tensors, {elems:,} elements")

    print("\n--- the 3-D expert tensors ---")
    tot_e = 0
    for n, t in tensors.items():
        if len(t["dims"]) == 3:
            elems = __import__("math").prod(t["dims"])
            tot_e += elems
    print(f"  3-D tensors: {sum(1 for t in tensors.values() if len(t['dims']) == 3)}, "
          f"total elements {tot_e:,} = {tot_e*4/1e9:.2f} GB if all materialised as f32")
    f.close()


if __name__ == "__main__":
    main()
