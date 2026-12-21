# -*- coding: utf-8 -*-
"""掉落链提取：把各表 links 中引用 table2 装备的条目汇总到装备 id。只读。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))


def load(tid):
    with open(os.path.join(D, "table_%d.json" % tid), encoding="utf-8") as f:
        return json.load(f)


tables = {int(t["id"]): t for t in load(2) and [load(i) for i in range(58)] if True} if False else {}
all_t = {}
for i in range(58):
    all_t[i] = load(i)

t2 = all_t[2]
rows2 = t2["rows"]
by_id = {int(r["id"]): r for r in rows2}

# 来源表扫描：记录 eq_id -> [ (来源表, 来源行id, link) ]
sources = collections.defaultdict(list)

SCAN = {
    17: "enemy_drop 池",
    4: "enemy 敌人",
    19: "fuben 副本",
    33: "BOSSmodelfubeng 斗神",
    45: "MoneyModel 金币关",
    27: "lottery 抽奖",
    28: "specialLottery 特殊抽奖",
    30: "Reward 奖励",
    36: "firstPresent 首充/礼包",
    35: "startPresent 开局",
    54: "tongqianlibao 铜钱礼包",
    55: "yuanbaolibao 元宝礼包",
    44: "goodsPresent 商品礼包",
    46: "TowerData 镇妖塔",
    23: "equipmentSet 装备套装",
    31: "equipmentShow 装备展示",
    3: "role 英雄",
}

for tid, label in SCAN.items():
    t = all_t[tid]
    for r in t["rows"]:
        rid = int(r["id"])
        for link in (r.get("links") or []):
            if isinstance(link, list) and len(link) >= 2 and int(link[0]) == 2:
                eq = int(link[1])
                sources[eq].append((label, tid, rid, link))

# 套装装备来源
t13 = all_t[13]
def suit_of(r):
    v = r["values"][30]
    if isinstance(v, list) and len(v) == 2 and int(v[0]) == 13:
        return int(v[1])
    return None

suits = collections.defaultdict(list)
for r in rows2:
    s = suit_of(r)
    if s is not None and s >= 0:
        suits[s].append(r)

print("== 44 套套装装备来源汇总 ==")
for sid in sorted(suits):
    rs = suits[sid]
    print("\n### set_id=%d name=%s 件数=%d" % (sid, rs[0]["values"][0], len(rs)))
    for r in rs:
        eq = int(r["id"])
        srcs = sources.get(eq, [])
        desc = "; ".join("%s(行%s)" % (s[0], s[2]) for s in srcs) if srcs else "【无静态池】"
        print("  eq=%-5d %-12s q=%s | %s" % (eq, r["values"][0], r["values"][2], desc))

# 表17 各池引用的装备清单
print("\n== 表17 enemy_drop 各池引用装备 ==")
t17 = all_t[17]
for r in t17["rows"]:
    eq_links = [int(l[1]) for l in (r.get("links") or []) if isinstance(l, list) and int(l[0]) == 2]
    other = [l for l in (r.get("links") or []) if isinstance(l, list) and int(l[0]) != 2]
    if eq_links:
        print("  pool_row=%-4d 装备=%s 其它links=%s" % (int(r["id"]), eq_links, other[:6]))

# 装备出现在多少个来源表
print("\n== 非套装装备来源统计 ==")
non_suit = [r for r in rows2 if suit_of(r) is None or suit_of(r) < 0]
cnt = collections.Counter()
for r in non_suit:
    srcs = sources.get(int(r["id"]), [])
    cnt[len(srcs)] += 1
print("非套装装备行数:", len(non_suit), "按来源条数分布:", dict(cnt))

# 哪些装备被任何表引用
referenced = set(sources.keys())
print("\n被引用装备总数:", len(referenced), "/ 装备总行数:", len(rows2))
unref = [int(r["id"]) for r in rows2 if int(r["id"]) not in referenced]
print("未被任何表引用的装备数:", len(unref))
