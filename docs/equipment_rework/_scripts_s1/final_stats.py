# -*- coding: utf-8 -*-
"""最终统计：品质分布、套装/武器/职业绑定、粉装数量。只读。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))

def load(tid):
    with open(os.path.join(D, "table_%d.json" % tid), encoding="utf-8") as f:
        return json.load(f)

t2 = load(2); rows2 = t2["rows"]
t13 = load(13); t21 = load(21)
print("table2 rows =", len(rows2))
print("table13 rows =", len(t13["rows"]), " table21 rows =", len(t21["rows"]))

def col(i): return [r["values"][i] for r in rows2]

print("\n== col2 品质分布 ==")
for k, n in sorted(collections.Counter(col(2)).items(), key=lambda x: str(x[0])):
    print("  q=%r x%d" % (k, n))

def suit(r):
    v = r["values"][30]
    return int(v[1]) if isinstance(v, list) and int(v[0]) == 13 else None

suit_rows = [r for r in rows2 if suit(r) is not None and suit(r) >= 0]
print("\n套装绑定行数:", len(suit_rows))
q5_suit = [r for r in suit_rows if int(r["values"][2]) == 5]
print("其中品质=5(绿)套装件数:", len(q5_suit), " 其它品质:", [(int(r["values"][2]), r["id"], r["values"][0]) for r in suit_rows if int(r["values"][2]) != 5])

# 套装件数分布
by = collections.defaultdict(list)
for r in suit_rows: by[suit(r)].append(r)
print("\n套装件数分布:", dict(collections.Counter(len(v) for v in by.values())))

# 武器：col11==0
weapons = [r for r in rows2 if int(r["values"][11]) == 0]
print("\ncol11=0 武器类行数:", len(weapons))
w_suit = [r for r in weapons if suit(r) is not None and suit(r) >= 0]
print("其中绑定套装的武器:", len(w_suit), [(int(r["id"]), r["values"][0]) for r in w_suit])

# 职业绑定 col8 分布（非套装/套装分别）
print("\n== col8 职业字段分布（全部） ==")
for k, n in sorted(collections.Counter(col(8)).items(), key=lambda x: str(x[0])):
    print("  role=%r x%d" % (k, n))

# 套装件 col11 取值
print("\n套装件 col11 取值:", sorted(set(int(r["values"][11]) for r in suit_rows)))

# 套装件 col1(等级) / col5(需求等级) 对照
print("\n== 各套装 col1/col5 等级 ==")
for sid in sorted(by):
    rs = by[sid]
    print("  suit=%2d name=%-10s 件数=%d col1=%s col5=%s q=%s" % (
        sid, rs[0]["values"][0], len(rs),
        sorted(set(int(r["values"][1]) for r in rs)),
        sorted(set(int(r["values"][5]) for r in rs)),
        sorted(set(int(r["values"][2]) for r in rs))))

# 表42 GodWeapon / 表23 equipmentSet / 表31 equipmentShow 引用装备
for tid, label in [(42, "GodWeapon"), (23, "equipmentSet"), (31, "equipmentShow")]:
    t = load(tid)
    eq = []
    for r in t["rows"]:
        for l in (r.get("links") or []):
            if isinstance(l, list) and int(l[0]) == 2: eq.append(int(l[1]))
        for v in r["values"]:
            if isinstance(v, list) and int(v[0]) == 2: eq.append(int(v[1]))
    print("\n表%d %s 引用装备: %s" % (tid, label, sorted(set(eq))))

# 表28 specialLottery 引用装备（抽奖保底）
t28 = load(28)
eq28 = []
for r in t28["rows"]:
    for l in (r.get("links") or []):
        if isinstance(l, list) and int(l[0]) == 2: eq28.append(int(l[1]))
print("\n表28 specialLottery 引用装备数:", len(set(eq28)), "样例:", sorted(set(eq28))[:12])

# 表27 lottery links 是否含装备
t27 = load(27)
eq27 = []
for r in t27["rows"]:
    for l in (r.get("links") or []):
        if isinstance(l, list) and int(l[0]) == 2: eq27.append(int(l[1]))
print("表27 lottery links 含装备数:", len(set(eq27)))

# 表30 Reward 引用装备
t30 = load(30)
eq30 = []
for r in t30["rows"]:
    for l in (r.get("links") or []):
        if isinstance(l, list) and int(l[0]) == 2: eq30.append(int(l[1]))
print("表30 Reward 引用装备:", sorted(set(eq30)))

# 表36 firstPresent 引用装备
t36 = load(36)
eq36 = []
for r in t36["rows"]:
    for l in (r.get("links") or []):
        if isinstance(l, list) and int(l[0]) == 2: eq36.append(int(l[1]))
    for v in r["values"]:
        if isinstance(v, list) and int(v[0]) == 2: eq36.append(int(v[1]))
print("表36 firstPresent 引用装备:", sorted(set(eq36)))

# 未被任何表引用的装备（按引用来源表汇总）
used = set()
for tid in [1, 2, 14, 17, 19, 27, 28, 30, 36, 35, 54, 55, 44, 23, 31, 42, 4, 33, 45, 46]:
    t = load(tid)
    for r in t["rows"]:
        for l in (r.get("links") or []):
            if isinstance(l, list) and int(l[0]) == 2: used.add(int(l[1]))
        for v in r["values"]:
            if isinstance(v, list) and int(v[0]) == 2: used.add(int(v[1]))
unref = [int(r["id"]) for r in rows2 if int(r["id"]) not in used]
print("\n未被任何表引用的装备行数:", len(unref), "样例:", unref[:20])

# 表2 全量行 id 范围
ids = [int(r["id"]) for r in rows2]
print("装备 id 范围: %d .. %d" % (min(ids), max(ids)))
