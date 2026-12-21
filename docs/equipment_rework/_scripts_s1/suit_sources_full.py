# -*- coding: utf-8 -*-
"""全 58 表扫描：套装装备出现在哪些表/行。只读。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))

def load(tid):
    with open(os.path.join(D, "table_%d.json" % tid), encoding="utf-8") as f:
        return json.load(f)

t2 = load(2)
def suit(r):
    v = r["values"][30]
    return int(v[1]) if isinstance(v, list) and int(v[0]) == 13 else None

suit_eq = {int(r["id"]): suit(r) for r in t2["rows"] if suit(r) is not None and suit(r) >= 0}

src = collections.defaultdict(list)
for tid in range(58):
    t = load(tid)
    for r in t["rows"]:
        refs = []
        for l in (r.get("links") or []):
            if isinstance(l, list) and int(l[0]) == 2: refs.append(int(l[1]))
        for v in r["values"]:
            if isinstance(v, list) and int(v[0]) == 2: refs.append(int(v[1]))
        for e in refs:
            if e in suit_eq:
                src[tid].append((int(r["id"]), suit_eq[e], e))

for tid in sorted(src):
    rows = src[tid]
    suits = sorted({x[1] for x in rows})
    print("表%d 引用套装: 套装=%s 行数=%d" % (tid, suits, len(rows)))

# 每个套装的全部来源表
bys = collections.defaultdict(set)
for tid, rows in src.items():
    for _, sid, _ in rows:
        bys[sid].add(tid)
print("\n== 套装 -> 来源表 ==")
for sid in sorted(bys):
    print("  suit=%2d <- 表%s" % (sid, sorted(bys[sid])))

# 表20/52/26/24/44/35/54/55 引用装备清单（非套装也列）
for tid in [20, 52, 26, 24, 44, 35, 54, 55]:
    t = load(tid)
    eq = []
    for r in t["rows"]:
        for l in (r.get("links") or []):
            if isinstance(l, list) and int(l[0]) == 2: eq.append((int(r["id"]), int(l[1])))
    print("\n表%d 引用装备 %d 条: %s" % (tid, len(eq), eq[:30]))
