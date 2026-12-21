# -*- coding: utf-8 -*-
"""轮2-C 脚本1：逐职业套装等级段现状梳理（只读 table_*.json）。"""
import json, os, collections, io, sys
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

S1 = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\docs\equipment_rework\_scripts_s1"
OUT = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\docs\equipment_rework\_round2_scripts_C"

def load(tid):
    p = os.path.join(S1, f"table_{tid}.json")
    if not os.path.exists(p): return {"rows": []}
    return json.load(open(p, encoding="utf-8"))

t2 = load(2); t13 = load(13); t17 = load(17); t19 = load(19); t33 = load(33)
t36 = load(36); t26 = load(26); t42 = load(42)

def v(row, i, default=-1):
    a = row.get("values", [])
    return a[i] if i < len(a) else default

# 套装名
suit_name = {}
for row in t13["rows"]:
    suit_name[int(row["id"])] = v(row, 0)

# 表17 池 -> 套装件 id 集合
pool_suits = collections.defaultdict(set)
pool_items = collections.defaultdict(list)
for row in t17["rows"]:
    pid = int(row["id"])
    for l in row.get("links", []):
        if isinstance(l, list) and len(l) >= 2 and int(l[0]) == 2:
            pool_items[pid].append(int(l[1]))
            pool_suits[pid].add(None)  # placeholder

# 反向：item id -> pool id
item_pools = collections.defaultdict(list)
for row in t17["rows"]:
    pid = int(row["id"])
    for l in row.get("links", []):
        if isinstance(l, list) and len(l) >= 2 and int(l[0]) == 2:
            item_pools[int(l[1])].append(pid)

# 礼包来源
gift_suits = collections.defaultdict(list)
for row in t36["rows"]:
    for l in row.get("links", []):
        if isinstance(l, list) and len(l) >= 2 and int(l[0]) == 2:
            gift_suits[int(l[1])].append(f"表36行{int(row['id'])}")
for row in t26["rows"]:
    for l in row.get("links", []):
        if isinstance(l, list) and len(l) >= 2 and int(l[0]) == 2:
            gift_suits[int(l[1])].append(f"表26行{int(row['id'])}")
for row in t42["rows"]:
    for l in row.get("links", []):
        if isinstance(l, list) and len(l) >= 2 and int(l[0]) == 2:
            gift_suits[int(l[1])].append(f"表42行{int(row['id'])}")

# 表2 套装件
items = []
for row in t2["rows"]:
    val = row["values"]
    if isinstance(val[30], list) and int(val[30][1]) >= 0:
        items.append({
            "id": int(row["id"]), "set": int(val[30][1]), "q": int(val[2]),
            "role": int(val[8]), "slot": int(val[11]), "level": int(val[5]),
            "weight": int(val[3]), "name": val[0],
            "pools": item_pools.get(int(row["id"]), []),
            "gifts": gift_suits.get(int(row["id"]), []),
        })

by_set = collections.defaultdict(list)
for it in items: by_set[it["set"]].append(it)

SLOT = {0: "武器", 1: "胸", 2: "肩", 3: "腰", 4: "靴"}
def tier_of(level):
    return min(max((level + 9) // 10, 1), 6) * 10

lines = []
lines.append("# 逐职业套装等级段现状（表2 静态 1523 行）\n")
lines.append(f"套装绑定件总数：{len(items)}；套装数：{len(by_set)}\n")

for role in range(4):
    sets = sorted(s for s in by_set if by_set[s][0]["role"] == role)
    lines.append(f"\n## 职业 role={role}（{len(sets)} 套）\n")
    lines.append("| set_id | 套装名 | 品质 | 件数 | 各件(件id/槽/需求等级/权重) | 等级段 | 战斗池(表17) | 礼包来源 |")
    lines.append("|---|---|---|---|---|---|---|---|")
    for s in sets:
        lst = sorted(by_set[s], key=lambda x: (x["slot"], x["id"]))
        qs = collections.Counter(x["q"] for x in lst)
        detail = "；".join(f"{x['id']}/{SLOT[x['slot']]}/L{x['level']}/w{x['weight']}" for x in lst)
        tiers = sorted({tier_of(x["level"]) for x in lst})
        pools = sorted({p for x in lst for p in x["pools"]})
        gifts = sorted({g for x in lst for g in x["gifts"]})
        qstr = "/".join(f"q{q}:{n}" for q, n in sorted(qs.items()))
        lines.append(f"| {s} | {suit_name.get(s,'?')} | {qstr} | {len(lst)} | {detail} | {tiers} | {pools if pools else '无'} | {gifts if gifts else '无'} |")

# 等级段聚合（按套装最高需求等级归段）
lines.append("\n## 按等级段聚合（套装内最高需求等级归段）\n")
agg = collections.defaultdict(list)
for s, lst in by_set.items():
    hi = max(x["level"] for x in lst)
    agg[tier_of(hi)].append((s, lst[0]["role"], hi, len(lst), collections.Counter(x["q"] for x in lst)))
for tier in sorted(agg):
    rows = agg[tier]
    lines.append(f"\n### 等级段 {tier}（{len(rows)} 套）")
    for s, role, hi, n, qs in sorted(rows, key=lambda x: (x[1], x[2])):
        lines.append(f"- 套 {s}（role{role}）最高 L{hi}，{n} 件，品质 {dict(qs)}")

# 各套需求等级明细（含 8 件套两组 col5）
lines.append("\n## 8 件套（20/21/32/43）逐件 col5 核对\n")
for s in (20, 21, 32, 43):
    for x in sorted(by_set[s], key=lambda x: x["id"]):
        lines.append(f"- 套{s} 件{x['id']} {x['name']} slot={SLOT[x['slot']]} q={x['q']} col5(需求等级)={x['level']} weight={x['weight']} 战斗池={x['pools']} 礼包={x['gifts']}")

# 刷不出来的套装：无表17 池
lines.append("\n## 无表17 战斗池的套装（仅礼包/兑换来源）\n")
for s in sorted(by_set):
    pools = sorted({p for x in by_set[s] for p in x["pools"]})
    if not pools:
        gifts = sorted({g for x in by_set[s] for g in x["gifts"]})
        qs = collections.Counter(x["q"] for x in by_set[s])
        lines.append(f"- 套 {s} {suit_name.get(s,'?')} role={by_set[s][0]['role']} 品质={dict(qs)} 件数={len(by_set[s])} 来源={gifts}")

out = "\n".join(lines)
open(os.path.join(OUT, "suit_inventory.md"), "w", encoding="utf-8").write(out)
print(out)
