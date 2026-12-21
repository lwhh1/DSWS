# -*- coding: utf-8 -*-
"""扫描所有表 values 中的内嵌 [17, pool] 引用（池号在 values 数组里而非 links）。只读。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))

def load(tid):
    with open(os.path.join(D, "table_%d.json" % tid), encoding="utf-8") as f:
        return json.load(f)

all_t = {i: load(i) for i in range(58)}

def walk_links(node, out, path=""):
    if isinstance(node, list):
        if len(node) >= 2 and isinstance(node[0], (int, float)) and int(node[0]) == 17:
            out.append(int(node[1]))
        for j, x in enumerate(node):
            walk_links(x, out, "%s.%d" % (path, j))

WANT = {367, 370, 546, 547, 555, 557, 559, 420, 421, 430, 431}

pool_to_src = collections.defaultdict(list)
for tid, t in all_t.items():
    for r in t["rows"]:
        pools = []
        walk_links(r["values"], pools)
        walk_links(r.get("links") or [], pools)
        for p in pools:
            pool_to_src[p].append((tid, int(r["id"]), r["values"][0] if r["values"] else ""))

print("== 关注池号被谁引用 ==")
for p in sorted(WANT):
    print("pool %s <- %s" % (p, pool_to_src.get(p, "【无引用】")))

# 表4 enemy 中引用各池的敌人名字（用于识别 367/370/546/547 是谁）
print("\n== 表4 enemy 全部 敌人名 -> 池（col19） ==")
for r in all_t[4]["rows"]:
    v = r["values"]
    drop = v[19] if len(v) > 19 else None
    if isinstance(drop, list) and int(drop[0]) == 17:
        print("  enemy_id=%-4d name=%-14s lvl=%s pool=%s" % (int(r["id"]), v[0], v[2], int(drop[1])))

# 表19 fuben 全部副本 -> 池 col5/6
print("\n== 表19 fuben 副本 -> 池 ==")
for r in all_t[19]["rows"]:
    v = r["values"]
    pools = [x[1] for x in (v[5], v[6]) if isinstance(x, list) and int(x[0]) == 17]
    print("  fuben_id=%-3d name=%-14s pools=%s" % (int(r["id"]), v[1], pools))

# 表33 已列；表45 MoneyModel col7/8
print("\n== 表45 MoneyModel -> 池 ==")
for r in all_t[45]["rows"]:
    v = r["values"]
    pools = [x[1] for x in (v[7], v[8]) if isinstance(x, list) and int(x[0]) == 17]
    print("  row=%s lvl=%s pools=%s" % (int(r["id"]), v[0], pools))

# 反向：367/370/546/547 池内容中出现的非套装装备，其品质/职业（用于判断池子等级段）
print("\n== 池367/370/546/547 内非套装装备抽样 ==")
t2 = all_t[2]
for pid in (367, 370, 546, 547):
    row = next(r for r in all_t[17]["rows"] if int(r["id"]) == pid)
    eq = [int(l[1]) for l in (row.get("links") or []) if isinstance(l, list) and int(l[0]) == 2]
    uniq = sorted(set(eq))
    sample = [t2["rows"][i] for i in uniq[:8]]
    print("  pool %s 装备数=%d 非套装抽样: %s" % (pid, len(eq), [ (int(s["id"]), s["values"][0], s["values"][2], s["values"][1]) for s in sample]))
