# -*- coding: utf-8 -*-
"""补充统计：列分布、fuben→enemy 映射、表14 碎片、表19/33/45 池引用复核。只读。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))
BASE = "/home/user/XYDS_work/equip_20261221/equip_docs/_scripts_s1"
T = {i: json.load(open(os.path.join(BASE, "table_%d.json" % i), encoding="utf-8")) for i in range(58)}


def num(x):
    try:
        return int(x)
    except Exception:
        return None


en = T[4]["rows"]
print("== 表4 列分布 ==")
for ci, label in [(2, "等级"), (18, "装备/材料掉率%"), (20, "金币概率%"), (21, "金币基数"), (22, "经验")]:
    cnt = collections.Counter(num(r["values"][ci]) for r in en)
    zeros = [int(r["id"]) for r in en if num(r["values"][ci]) == 0]
    print("  col%-2d %-12s 取值域 n=%d；零值行=%d %s" % (ci, label, len(cnt), len(zeros), zeros[:20]))

print("\n== 表19 fuben v[3] -> 表4 enemy 链接 ==")
missing = []
for r in T[19]["rows"]:
    v = r["values"]
    link = v[3]
    if isinstance(link, list) and len(link) >= 2 and num(link[0]) == 4:
        eid = num(link[1])
        er = next((x for x in en if int(x["id"]) == eid), None)
        if er is None:
            missing.append((int(r["id"]), v[1], eid))
    else:
        missing.append((int(r["id"]), v[1], link))
print("  无/坏 enemy 链接 fuben 行：", missing)
# fuben -> 领头怪名称
for r in T[19]["rows"]:
    v = r["values"]
    link = v[3]
    if isinstance(link, list) and num(link[0]) == 4:
        eid = num(link[1])
        er = next((x for x in en if int(x["id"]) == eid), None)
        print("  fuben=%-3d %-14s enemy=%s %s" % (int(r["id"]), v[1], eid, er["values"][0] if er else "?"))

print("\n== 表14 soul_scrap 16 行 ==")
for r in T[14]["rows"]:
    v = r["values"]
    print("  s=%-3s name=%s weight(v8)=%s" % (int(r["id"]), v[0], num(v[8])))

print("\n== 表19 池 v5/v6 复核（-1 或越界/空池） ==")
pools = {int(r["id"]): r for r in T[17]["rows"]}
for r in T[19]["rows"]:
    v = r["values"]
    for ci, tag in [(5, "小"), (6, "特殊")]:
        link = v[ci]
        if not (isinstance(link, list) and num(link[0]) == 17):
            print("  fuben=%-3d %s 非17链接: %s" % (int(r["id"]), tag, link))
            continue
        pid = num(link[1])
        if pid not in pools:
            print("  fuben=%-3d %s 池越界 %s" % (int(r["id"]), tag, pid))
        elif not pools[pid].get("links"):
            print("  fuben=%-3d %s 池 %s 空" % (int(r["id"]), tag, pid))

print("\n== 表33 池 v7/v8、表45 池 v7/v8 复核 ==")
for tid, cols, lab in [(33, [7, 8], "斗神"), (45, [7, 8], "金币关")]:
    for r in T[tid]["rows"]:
        v = r["values"]
        for ci in cols:
            link = v[ci]
            if not (isinstance(link, list) and num(link[0]) == 17):
                print("  %s row=%-3s 非17: %s" % (lab, int(r["id"]), link))
                continue
            pid = num(link[1])
            if pid not in pools:
                print("  %s row=%-3s 池越界 %s" % (lab, int(r["id"]), pid))
            elif not pools[pid].get("links"):
                print("  %s row=%-3s 池 %s 空" % (lab, int(r["id"]), pid))

# 敌人引用池号 -> 被多少敌人引用（找孤儿池反向）
print("\n== 表17 未被任何 enemy[19] 引用的池（孤儿池，前 40） ==")
used = set()
for r in en:
    d = r["values"][19]
    if isinstance(d, list) and num(d[0]) == 17:
        used.add(num(d[1]))
orphans = [pid for pid in sorted(pools) if pid not in used]
print("  孤儿池数:", len(orphans), orphans[:40])

# 空池总数
empty = [pid for pid, p in pools.items() if not p.get("links")]
print("\n== 表17 空池（links=[]）总数：%d ==" % len(empty))
print("  ", empty)
