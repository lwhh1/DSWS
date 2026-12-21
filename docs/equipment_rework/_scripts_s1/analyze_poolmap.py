# -*- coding: utf-8 -*-
"""反向映射：哪些敌人/副本/斗神/金币关/塔 引用了表17 掉落池。只读。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))

def load(tid):
    with open(os.path.join(D, "table_%d.json" % tid), encoding="utf-8") as f:
        return json.load(f)

all_t = {i: load(i) for i in range(58)}

def links_of(r):
    return [l for l in (r.get("links") or []) if isinstance(l, list)]

# 关注池号
WANT = {367, 370, 546, 547, 555, 557, 559}

# 源表扫描：(tid, 列索引, 标签)  values 引用 & links 引用
# 先打印各源表 rows 的 values 结构样例
for tid in [4, 19, 33, 34, 45, 46, 27, 28, 30, 36, 35, 54, 55, 44, 23, 31]:
    t = all_t[tid]
    print("\n===== 表 %d %s rows=%d =====" % (tid, t.get("name"), len(t["rows"])))
    for r in t["rows"][:4]:
        print("  id=%s values=%s links=%s" % (r["id"], json.dumps(r["values"], ensure_ascii=False)[:220], links_of(r)[:6]))

# enemy 表 4：找 values 中 == WANT 的列；以及 links 指向 17
print("\n===== 表4 enemy 中 links->17 的行 =====")
for r in all_t[4]["rows"]:
    for l in links_of(r):
        if int(l[0]) == 17:
            print("  enemy_id=%s name=%s drop_pool=%s" % (r["id"], r["values"][0], l[1]))

print("\n===== 表19 fuben 中 links->17 的行 =====")
for r in all_t[19]["rows"]:
    for l in links_of(r):
        if int(l[0]) == 17:
            print("  fuben_id=%s name=%s drop_pool=%s" % (r["id"], r["values"][1], l[1]))

print("\n===== 表33 BOSSmodelfubeng links->17 =====")
for r in all_t[33]["rows"]:
    for l in links_of(r):
        if int(l[0]) == 17:
            print("  row=%s values=%s pool=%s" % (r["id"], json.dumps(r["values"], ensure_ascii=False), l[1]))

print("\n===== 表45 MoneyModel links->17 =====")
for r in all_t[45]["rows"]:
    for l in links_of(r):
        if int(l[0]) == 17:
            print("  row=%s values=%s pool=%s" % (r["id"], json.dumps(r["values"], ensure_ascii=False), l[1]))

print("\n===== 表46 TowerData 全量 =====")
for r in all_t[46]["rows"]:
    print("  row=%s values=%s links=%s" % (r["id"], json.dumps(r["values"], ensure_ascii=False), links_of(r)))

# 表17 关注池的 links 全量（装备 + 碎片）
print("\n===== 表17 关注池内容 =====")
t17 = all_t[17]
for r in t17["rows"]:
    if int(r["id"]) in WANT:
        eq = [int(l[1]) for l in links_of(r) if int(l[0]) == 2]
        frag = [int(l[1]) for l in links_of(r) if int(l[0]) == 14]
        other = [l for l in links_of(r) if int(l[0]) not in (2, 14)]
        print("  pool=%s values=%s 装备数=%d 碎片=%s 其它=%s" % (r["id"], r["values"], len(eq), frag, other[:6]))
        # 装备对应的套装
        suits = collections.defaultdict(list)
        for e in eq:
            er = all_t[2]["rows"][e]
            v = er["values"][30]
            sid = int(v[1]) if isinstance(v, list) and int(v[0]) == 13 else -1
            suits[sid].append(e)
        for sid, ids in sorted(suits.items()):
            print("      suit=%s eq=%s" % (sid, ids))

# 表33 全部行（斗神）：values 含义对照
print("\n===== 表33 全量（斗神连战配置） =====")
for r in all_t[33]["rows"]:
    print("  row=%s values=%s links=%s" % (r["id"], json.dumps(r["values"], ensure_ascii=False), links_of(r)))
