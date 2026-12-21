# -*- coding: utf-8 -*-
"""只读解析 tables.bin（Godot 4 Variant 二进制，YXSD v2 容器）。
用法: python dump_tables.py [out_dir]
输出: tables_index.txt / table_<id>.json / equip_summary.txt
不修改任何原始文件。
"""
import struct, sys, os, json, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

BIN = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\DSWS-完整开发包\DSWS-完整开发包\03_游戏资源\assets\assets\compiled\tables.bin"
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))


def u32(b, o):
    return struct.unpack_from("<I", b, o)[0]


def pad4(n):
    return (n + 3) // 4 * 4


FLAG64 = 1 << 16


def rd(b, o):
    hdr = u32(b, o)
    t = hdr & 0xFF
    f64 = bool(hdr & FLAG64)
    if t == 0:
        return 4, None
    if t == 1:
        return 8, bool(u32(b, o + 4))
    if t == 2:
        return (12, struct.unpack_from("<q", b, o + 4)[0]) if f64 else (8, struct.unpack_from("<i", b, o + 4)[0])
    if t == 3:
        return (12, struct.unpack_from("<d", b, o + 4)[0]) if f64 else (8, struct.unpack_from("<f", b, o + 4)[0])
    if t in (4, 21, 22):
        n = u32(b, o + 4)
        return 8 + pad4(n), b[o + 8:o + 8 + n].decode("utf-8", "replace")
    if t == 29:
        n = u32(b, o + 4)
        return 8 + pad4(n), ("bytes", n)
    if t in (30, 32):
        n = u32(b, o + 4)
        fmt = "<%di" % n if t == 30 else "<%df" % n
        return 8 + 4 * n, list(struct.unpack_from(fmt, b, o + 8))
    if t in (31, 33):
        n = u32(b, o + 4)
        fmt = "<%dq" % n if t == 31 else "<%dd" % n
        return 8 + 8 * n, list(struct.unpack_from(fmt, b, o + 8))
    if t == 34:
        n = u32(b, o + 4)
        o2 = o + 8
        ss = []
        for i in range(n):
            k = u32(b, o2)
            ss.append(b[o2 + 4:o2 + 4 + k].decode("utf-8", "replace"))
            o2 += 4 + pad4(k)
        return o2 - o, ss
    if t in (27, 28):
        n = u32(b, o + 4)
        o2 = o + 8
        items = {} if t == 27 else []
        for i in range(n):
            if t == 27:
                s1, v1 = rd(b, o2); o2 += s1
                s2, v2 = rd(b, o2); o2 += s2
                items[v1] = v2
            else:
                s1, v1 = rd(b, o2); o2 += s1
                items.append(v1)
        return o2 - o, items
    fixed = {5: 12, 6: 12, 7: 20, 8: 20, 9: 16, 10: 16, 11: 28, 12: 20, 13: 20,
             14: 20, 15: 20, 16: 28, 17: 40, 18: 52, 19: 68, 20: 20, 23: 12,
             25: 8, 26: 8, 35: None, 36: None, 37: None}
    if t in fixed:
        if t == 35:
            n = u32(b, o + 4); return 8 + 8 * n, ("pv2", n)
        if t == 36:
            n = u32(b, o + 4); return 8 + 12 * n, ("pv3", n)
        if t == 37:
            n = u32(b, o + 4); return 8 + 16 * n, ("pc", n)
        return fixed[t], ("t%d" % t,)
    raise ValueError("bad variant %d @%d" % (t, o))


def load_bin(p):
    d = open(p, "rb").read()
    magic = u32(d, 0); ver = u32(d, 4)
    size = struct.unpack_from("<Q", d, 8)[0]
    payload = d[16:]
    v, val = rd(payload, 0)
    return magic, ver, size, val


def main():
    magic, ver, size, tables = load_bin(BIN)
    print("magic=0x%08X ver=%d source_bytes=%g tables=%d" % (magic, ver, size, len(tables)))
    os.makedirs(OUT, exist_ok=True)

    idx = []
    for t in tables:
        rows = t.get("rows", [])
        schema = t.get("schema")
        idx.append({"id": t.get("id"), "name": t.get("name"), "rows": len(rows),
                    "schema": schema})
        with open(os.path.join(OUT, "table_%d.json" % t.get("id")), "w", encoding="utf-8") as f:
            json.dump(t, f, ensure_ascii=False, indent=1)

    with open(os.path.join(OUT, "tables_index.txt"), "w", encoding="utf-8") as f:
        for x in idx:
            f.write("id=%-3d name=%-22s rows=%-5d schema=%s\n" %
                    (x["id"], str(x["name"]), x["rows"], json.dumps(x["schema"], ensure_ascii=False)))

    # 表 2 equipment 摘要
    eq = tables[2]
    rows = eq.get("rows", [])
    print("\n== table2 %s rows=%d ==" % (eq.get("name"), len(rows)))
    print("schema:", json.dumps(eq.get("schema"), ensure_ascii=False))
    if rows:
        print("first row:", json.dumps(rows[0], ensure_ascii=False)[:600])

    # 列统计（values 长度分布、每列取值集合）
    vlen = collections.Counter(len(r.get("values") or []) for r in rows)
    print("values 长度分布:", dict(vlen))
    ncol = max((len(r.get("values") or []) for r in rows), default=0)
    colvals = [collections.Counter() for _ in range(ncol)]
    for r in rows:
        for i, v in enumerate(r.get("values") or []):
            colvals[i][repr(v)] += 1
    with open(os.path.join(OUT, "equip_summary.txt"), "w", encoding="utf-8") as f:
        f.write("table2 name=%s rows=%d schema=%s\n\n" % (eq.get("name"), len(rows), json.dumps(eq.get("schema"), ensure_ascii=False)))
        f.write("values 长度分布: %s\n\n" % dict(vlen))
        for i, c in enumerate(colvals):
            f.write("== col %d 取值域（%d 种） ==\n" % (i, len(c)))
            for val, n in c.most_common(60):
                f.write("  %-30s x%d\n" % (val, n))
            f.write("\n")
        f.write("\n== 全量行（id: values） ==\n")
        for r in rows:
            f.write("%s: %s\n" % (r.get("id"), json.dumps(r.get("values"), ensure_ascii=False)))


if __name__ == "__main__":
    main()
