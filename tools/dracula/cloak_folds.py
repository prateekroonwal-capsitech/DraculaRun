"""Give the cloak of dracula_cloth.glb broad folds, a wavy hem and texture coordinates.

    python tools/dracula/cloak_folds.py <in.glb> <out.glb>

Moves only the free part of the Cloak and Lining surfaces (skin weights and clips stay as they
are) and writes UV = (angle round his body / PI + 0.5, height in m / 2) of the rest pose, so
dracula_cape.gdshader can paint shade that stays on the cloth. fold() must match the shader's.
Run it on the model without UVs (it refuses to fold a cloak twice).
"""
import math
import struct
import sys

from splice_anims import accessor_bytes, read_glb, write_glb

FOLD_OUT = 0.075     # m, how far a fold stands out at the hem (outwards only: never into his legs)
HEM_LIFT = 0.075     # m, how far the hem rises between two folds


def fold(a):         # 0 = valley, 1 = ridge; about five uneven folds from edge to edge
    return 0.5 + 0.5 * math.cos(9.0 * (a + 0.13 * math.sin(2.3 * a + 0.7)) + 0.6)


def smooth(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def push(a, y):      # outward offset
    return FOLD_OUT * fold(a) * smooth(1.3, 0.15, y)


def main(src, dst):
    js, bin_ = read_glb(src)
    names = [m["name"] for m in js["materials"]]
    done = 0
    for mesh in js["meshes"]:
        for prim in mesh["primitives"]:
            if names[prim["material"]].split(".")[0] not in ("Cloak", "Lining"):
                continue
            att = prim["attributes"]
            assert "TEXCOORD_0" not in att, "this cloak is folded already"
            n = js["accessors"][att["POSITION"]]["count"]
            pos = list(struct.iter_unpack("<3f", accessor_bytes(js, bin_, att["POSITION"])))
            nor = list(struct.iter_unpack("<3f", accessor_bytes(js, bin_, att["NORMAL"])))
            out_p, out_n, uv = [], [], []
            for (x, y, z), (nx, ny, nz) in zip(pos, nor):
                a, r = math.atan2(x, -z), math.hypot(x, z)
                uv.append((a / math.pi + 0.5, y / 2))
                if r > 0.24 and abs(a) < 1.9 and y < 1.3:
                    d = push(a, y)
                    rx, rz = x / r, z / r                 # outwards
                    tx, tz = -rz, rx                      # towards larger angles
                    da = (push(a + 0.01, y) - push(a - 0.01, y)) / 0.02 / r
                    dy = (push(a, y + 0.01) - push(a, y - 0.01)) / 0.02
                    side = 1 if nx * rx + nz * rz >= 0 else -1
                    nx, ny, nz = nx - side * da * tx, ny - side * dy, nz - side * da * tz
                    length = math.sqrt(nx * nx + ny * ny + nz * nz)
                    nx, ny, nz = nx / length, ny / length, nz / length
                    x, z = x + rx * d, z + rz * d
                    y += HEM_LIFT * (1 - fold(a)) * smooth(0.55, 0.12, y)
                out_p.append((x, y, z))
                out_n.append((nx, ny, nz))
            for key, rows, kind in (("POSITION", out_p, "VEC3"), ("NORMAL", out_n, "VEC3"), ("TEXCOORD_0", uv, "VEC2")):
                bin_ += b"\0" * (-len(bin_) % 4)
                data = b"".join(struct.pack("<%df" % len(row), *row) for row in rows)
                js["bufferViews"].append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(data), "target": 34962})
                acc = {"bufferView": len(js["bufferViews"]) - 1, "componentType": 5126, "count": n, "type": kind}
                if key == "POSITION":
                    acc["min"], acc["max"] = ([f(c) for c in zip(*rows)] for f in (min, max))
                bin_ += data
                js["accessors"].append(acc)
                att[key] = len(js["accessors"]) - 1
            done += 1
    assert done == 2, "expected one Cloak and one Lining surface, found %d" % done
    write_glb(dst, js, bin_)


main(*sys.argv[1:3])
