"""Replace the animations of a GLB with those of another GLB, keeping everything else
(mesh, skin, nodes, materials) byte-for-byte. Nodes are matched by name.

    python splice_anims.py <target.glb> <source_with_anims.glb> [out.glb]

Used for dracula.glb: the clips come from a Blender export (dracula_anim.py), the mesh and
node layout stay those of the committed file, so DraculaVisual.tscn's overrides still apply.
Refuses to write if an animated node's rest transform differs between the two files.
"""
import json
import struct
import sys

COMP = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read_glb(path):
    data = open(path, "rb").read()
    magic, _, _ = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67, path + " is not a GLB"
    off, js, bin_ = 12, None, b""
    while off < len(data):
        n, kind = struct.unpack_from("<II", data, off)
        chunk = data[off + 8: off + 8 + n]
        if kind == 0x4E4F534A:
            js = json.loads(chunk)
        elif kind == 0x004E4942:
            bin_ = chunk
        off += 8 + n
    return js, bytearray(bin_)


def write_glb(path, js, bin_):
    j = json.dumps(js, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    bin_ += b"\0" * (-len(bin_) % 4)
    js["buffers"][0]["byteLength"] = len(bin_)
    j = json.dumps(js, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(bin_))
    out += struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_)
    open(path, "wb").write(out)


def accessor_bytes(js, bin_, i):
    a = js["accessors"][i]
    bv = js["bufferViews"][a["bufferView"]]
    size = COMP[a["componentType"]] * NCOMP[a["type"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", size)
    return b"".join(bin_[start + k * stride: start + k * stride + size] for k in range(a["count"]))


def rest(node):
    return [round(v, 4) for v in node.get("translation", [0, 0, 0]) + node.get("rotation", [0, 0, 0, 1]) + node.get("scale", [1, 1, 1])]


def holds_rest(js, bin_, acc, node, path):
    default = {"translation": [0, 0, 0], "rotation": [0, 0, 0, 1], "scale": [1, 1, 1]}.get(path)
    if default is None:
        return False
    a = js["accessors"][acc]
    n = NCOMP[a["type"]]
    if a["componentType"] != 5126:
        return False
    vals = struct.unpack("<%df" % (a["count"] * n), accessor_bytes(js, bin_, acc))
    r = node.get(path, default)
    return all(abs(vals[k * n + c] - r[c]) < 1e-5 for k in range(a["count"]) for c in range(n))


def splice(target, source, out):
    tj, tb = read_glb(target)
    sj, sb = read_glb(source)
    by_name = {n.get("name"): i for i, n in enumerate(tj["nodes"])}
    anims, copied = [], {}
    for anim in sj.get("animations", []):
        new = {"name": anim["name"], "channels": [], "samplers": []}
        for smp in anim["samplers"]:
            ns = {"interpolation": smp.get("interpolation", "LINEAR")}
            for key in ("input", "output"):
                src = smp[key]
                if src not in copied:
                    raw = accessor_bytes(sj, sb, src)
                    tb += b"\0" * (-len(tb) % 4)
                    tj["bufferViews"].append({"buffer": 0, "byteOffset": len(tb), "byteLength": len(raw)})
                    tb += raw
                    acc = {k: v for k, v in sj["accessors"][src].items() if k not in ("bufferView", "byteOffset")}
                    acc["bufferView"] = len(tj["bufferViews"]) - 1
                    tj["accessors"].append(acc)
                    copied[src] = len(tj["accessors"]) - 1
                ns[key] = copied[src]
            new["samplers"].append(ns)
        for ch in anim["channels"]:
            src_node = sj["nodes"][ch["target"]["node"]]
            name = src_node.get("name")
            if holds_rest(sj, sb, anim["samplers"][ch["sampler"]]["output"], src_node, ch["target"]["path"]):
                continue   # never leaves the rest value (Blender samples T/R/S on every bone)
            if name not in by_name:
                sys.exit("node %r is not in %s" % (name, target))
            ti = by_name[name]
            if rest(src_node) != rest(tj["nodes"][ti]):
                sys.exit("rest transform of %r differs: %s vs %s" % (name, rest(src_node), rest(tj["nodes"][ti])))
            new["channels"].append({"sampler": ch["sampler"], "target": {"node": ti, "path": ch["target"]["path"]}})
        anims.append(new)
    # Old animation accessors stay unreferenced in the buffer; drop them so the file doesn't grow.
    tj["animations"] = anims
    write_glb(out, *compact(tj, tb))
    print("wrote", out, [(a["name"], len(a["channels"])) for a in anims])


def compact(js, bin_):
    """Keep only accessors / bufferViews still referenced; rebuild the BIN chunk."""
    used_acc = set()

    def walk(o):
        if isinstance(o, dict):
            for k, v in o.items():
                if k in ("input", "output", "indices", "inverseBindMatrices") and isinstance(v, int):
                    used_acc.add(v)
                elif k == "attributes" and isinstance(v, dict):
                    used_acc.update(v.values())
                else:
                    walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)

    walk({k: v for k, v in js.items() if k not in ("accessors", "bufferViews")})
    used_bv = {js["accessors"][i]["bufferView"] for i in used_acc} | {
        im["bufferView"] for im in js.get("images", []) if "bufferView" in im}
    bv_map, acc_map, new_bin, new_bvs = {}, {}, bytearray(), []
    for i, bv in enumerate(js["bufferViews"]):
        if i in used_bv:
            new_bin += b"\0" * (-len(new_bin) % 4)
            s = bv.get("byteOffset", 0)
            nb = dict(bv, byteOffset=len(new_bin))
            new_bin += bin_[s: s + bv["byteLength"]]
            bv_map[i] = len(new_bvs)
            new_bvs.append(nb)
    new_accs = []
    for i, a in enumerate(js["accessors"]):
        if i in used_acc:
            acc_map[i] = len(new_accs)
            new_accs.append(dict(a, bufferView=bv_map[a["bufferView"]]))

    def remap(o):
        if isinstance(o, dict):
            for k, v in o.items():
                if k in ("input", "output", "indices", "inverseBindMatrices") and isinstance(v, int):
                    o[k] = acc_map[v]
                elif k == "attributes" and isinstance(v, dict):
                    for a in v:
                        v[a] = acc_map[v[a]]
                elif k == "bufferView" and isinstance(v, int):
                    o[k] = bv_map[v]
                else:
                    remap(v)
        elif isinstance(o, list):
            for v in o:
                remap(v)

    js["accessors"], js["bufferViews"] = new_accs, new_bvs
    remap({k: v for k, v in js.items() if k not in ("accessors", "bufferViews")})
    return js, new_bin


if __name__ == "__main__":
    t, s = sys.argv[1], sys.argv[2]
    splice(t, s, sys.argv[3] if len(sys.argv) > 3 else t)
