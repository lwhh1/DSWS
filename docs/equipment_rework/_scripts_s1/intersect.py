# -*- coding: utf-8 -*-
"""套装装备在各来源表的交叉核对。只读。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))

def load(tid):
    with open(os.path.join(D, "table_%d.json" % tid), encoding="utf-8") as f:
        return json.load(f)

t2 = load(2); rows2 = t2["rows"]
def suit(r):
    v = r["values"][30]
    return int(v[1]) if isinstance(v, list) and int(v[0]) == 13 else None
suit_eq = {int(r["id"]): suit(r) for r in rows2 if suit(r) is not None and suit(r) >= 0}

def collect(tid):
    out = {}
    t = load(tid)
    for r in t["rows"]:
        ids = []
        for l in (r.get("links") or []):
            if isinstance(l, list) and int(l[0]) == 2: ids.append(int(l[1]))
        for v in r["values"]:
            if isinstance(v, list) and int(v[0]) == 2: ids.append(int(v[1]))
        out[int(r["id"])] = ids
    return out

for tid, label in [(17, "enemy_drop"), (27, "lottery"), (28, "specialLottery"),
                   (30, "Reward"), (36, "firstPresent"), (1, "goods"), (23, "equipmentSet"), (31, "equipmentShow")]:
    coll = collect(tid)
    hit = collections.defaultdict(list)
    for rid, ids in coll.items():
        for e in ids:
            if e in suit_eq: hit[suit_eq[e]].append((rid, e))
    print("\n== 表%d %s 中出现的套装 ==" % (tid, label))
    for sid in sorted(hit):
        print("  suit=%2d 件=%s" % (sid, hit[sid]))

# 表27 各 row 的 links 表号分布
print("\n== 表27 lottery 每行 links 表号 ==")
for r in load(27)["rows"]:
    tabs = [int(l[0]) for l in (r.get("links") or [])]
    print("  row=%s links表号=%s" % (int(r["id"]), dict(collections.Counter(tabs))))

# 表1 goods 中 links 指向装备的行
print("\n== 表1 goods 指向装备的行 ==")
for r in load(1)["rows"]:
    eq = [int(l[1]) for l in (r.get("links") or []) if isinstance(l, list) and int(l[0]) == 2]
    if eq: print("  good_id=%s name=%s eq=%s" % (int(r["id"]), r["values"][0], eq))

# 表17 池中装备：套装 vs 非套装 数量；列出所有含套装的池号及套装
print("\n== 表17 含套装装备的池 ==")
for r in load(17)["rows"]:
    ids = [int(l[1]) for l in (r.get("links") or []) if isinstance(l, list) and int(l[0]) == 2]
    hit = sorted({suit_eq[e] for e in ids if e in suit_eq})
    if hit: print("  pool=%-4d 套装=%s" % (int(r["id"]), hit))
