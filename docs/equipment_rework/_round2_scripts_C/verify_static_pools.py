# -*- coding: utf-8 -*-
"""核对：静态池（表17/27/28/36/26/42）引用的表2 行号范围，证明运行时 q7 行无静态链接。"""
import json, os, collections, io, sys
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')
S1 = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\docs\equipment_rework\_scripts_s1"
def load(t):
    p = os.path.join(S1, f"table_{t}.json")
    return json.load(open(p, encoding="utf-8")) if os.path.exists(p) else {"rows": []}

t2 = load(2)
static_ids = {int(r["id"]) for r in t2["rows"]}
print("表2 静态行数:", len(static_ids), "id 区间:", min(static_ids), "-", max(static_ids))

for tid, name in [(17, "enemy_drop"), (27, "lotteryA"), (28, "lotteryB"), (36, "firstPresent"), (26, "rechargeShop"), (42, "GodWeapon")]:
    d = load(tid)
    refs = []
    q = collections.Counter()
    for row in d["rows"]:
        for l in row.get("links", []):
            if isinstance(l, list) and len(l) >= 2 and int(l[0]) == 2:
                refs.append(int(l[1]))
                q[int(t2["rows"][int(l[1])]["values"][2])] += 1
    over = [x for x in refs if x not in static_ids]
    print(f"表{tid} {name}: 表2 链接 {len(refs)} 条, 品质分布 {dict(q)}, 越界引用 {len(over)}")

# 表17 中引用的套装件 id 范围
d17 = load(17)
suit_refs = []
for row in d17["rows"]:
    for l in row.get("links", []):
        if isinstance(l, list) and len(l) >= 2 and int(l[0]) == 2:
            v = t2["rows"][int(l[1])]["values"]
            if isinstance(v[30], list) and int(v[30][1]) >= 0:
                suit_refs.append(int(l[1]))
print("表17 引用套装件数:", len(suit_refs), "id 区间:", (min(suit_refs), max(suit_refs)) if suit_refs else "-")

# 各表是否存在品质 7 的静态行（应为 0）
q7 = [r for r in t2["rows"] if int(r["values"][2]) == 7]
print("表2 静态 q7 行数:", len(q7))
