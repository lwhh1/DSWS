# -*- coding: utf-8 -*-
"""F 补全映射：为每个零经验/空池/无池敌人找同等级段同类型参照。只读。"""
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
pools = {int(r["id"]): r for r in T[17]["rows"]}


def pool_ok(pid):
    if pid not in pools:
        return False
    return any(isinstance(l, list) and int(l[0]) in (1, 2, 14) and int(l[1]) >= 0 for l in pools[pid].get("links", []))


REFS = []  # 可作参照：普通怪、exp>1、有效池
for r in en:
    v = r["values"]
    lvl, exp = num(v[2]), num(v[22])
    drop = v[19]
    is_boss = isinstance(v[3], list) and num(v[3][0]) is not None and num(v[3][0]) >= 0
    if exp and exp > 1 and isinstance(drop, list) and num(drop[0]) == 17 and pool_ok(num(drop[1])):
        REFS.append(dict(id=int(r["id"]), name=v[0], level=lvl, exp=exp, boss=is_boss,
                        pool=num(drop[1]), chance=num(v[20]), base=num(v[21])))


def nearest(level, boss=False, lo=0, hi=999):
    cands = [x for x in REFS if x["boss"] == boss and lo <= x["level"] <= hi]
    cands.sort(key=lambda x: abs(x["level"] - level))
    return cands[0] if cands else None


# 问题清单（来自审计）
bad_pool = [0, 1, 215, 216, 217, 218, 228, 229, 230, 231, 273, 274, 275, 276, 277,
            296, 297, 298, 391, 392, 393, 394, 395, 396, 397, 398, 399, 400, 401, 402, 403, 404]
no_link = [173, 265, 344, 345, 346, 347, 348, 349, 350, 351, 352, 353, 405, 406]
zero_exp = [273, 274, 275, 276, 277, 344, 345, 346, 347, 348, 349, 350, 351, 352, 353,
            391, 392, 393, 394, 395]
near_exp = [int(r["id"]) for r in en if num(r["values"][22]) == 1]

by_id = {int(r["id"]): r for r in en}

print("== 参照池（按等级段普通怪） ==")
for lo, hi in [(1, 5), (6, 12), (13, 17), (18, 23), (24, 27), (28, 33), (34, 39), (40, 44), (45, 50), (51, 57), (58, 60)]:
    n = nearest((lo + hi) // 2, False, lo, hi)
    if n:
        print("  L%-2d~%-2d 参照 eid=%-4d pool=%-4d chance=%s base=%s | %s" % (lo, hi, n["id"], n["pool"], n["chance"], n["base"], n["name"]))

print("\n== 问题敌人补全参照 ==")
for eid in sorted(set(bad_pool + no_link)):
    r = by_id[eid]; v = r["values"]
    lvl = num(v[2]); exp = num(v[22])
    is_boss = isinstance(v[3], list) and num(v[3][0]) is not None and num(v[3][0]) >= 0
    ref = nearest(lvl, is_boss)
    band = "贪财鬼/金币关" if 344 <= eid <= 353 else ("场景道具/血球" if eid in (273, 274, 275, 276, 277, 391, 392, 393, 394, 395) else "其他")
    print("  eid=%-4d L=%-3s exp=%-4s 类型=%s 参照 eid=%-4d pool=%-4d chance=%s base=%s | %s" % (
        eid, lvl, exp, band, ref["id"] if ref else "-", ref["pool"] if ref else "-",
        ref["chance"] if ref else "-", ref["base"] if ref else "-", v[0]))

print("\n== 塔怪(exp==1) 数量与等级段 ==")
bands = collections.Counter()
for eid in near_exp:
    lvl = num(by_id[eid]["values"][2])
    bands[(lvl // 10) * 10] += 1
print("  ", dict(sorted(bands.items())))
print("  塔怪总数:", len(near_exp))

# 塔怪参照池（同等级塔怪自己的有效池）
print("\n== 塔怪同等级有效池参照 ==")
tower_ok = [x for x in REFS if "镇妖塔" in x["name"]]
for lo, hi in [(30, 33), (35, 35), (40, 40), (43, 43), (45, 45), (47, 47), (49, 49), (53, 53), (57, 60)]:
    c = [x for x in tower_ok if lo <= x["level"] <= hi]
    if c:
        c.sort(key=lambda x: abs(x["level"] - (lo + hi) / 2))
        n = c[0]
        print("  L%-2d~%-2d 参照 eid=%-4d pool=%-4d chance=%s base=%s | %s" % (lo, hi, n["id"], n["pool"], n["chance"], n["base"], n["name"]))
