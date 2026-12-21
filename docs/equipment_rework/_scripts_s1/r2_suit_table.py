# -*- coding: utf-8 -*-
"""r2：44 套逐套对照表数据生成（只读）。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))

def load(t): return json.load(open(os.path.join(D, "table_%d.json" % t), encoding="utf-8"))

t2 = load(2); t13 = load(13); t21 = load(21)
rows2 = t2["rows"]

def suit(r):
    v = r["values"][30]
    return int(v[1]) if isinstance(v, list) and int(v[0]) == 13 else None

by = collections.defaultdict(list)
for r in rows2:
    s = suit(r)
    if s is not None and s >= 0:
        by[s].append(r)

print("set_id | 名称 | 职业件数(role0/1/2/3) | 品质 | 等级范围(col5) | 效果档2/3/4 → 表21行号")
for s in sorted(by):
    rs = by[s]
    t13row = next(r for r in t13["rows"] if int(r["id"]) == s)
    name = t13row["values"][0]
    roles = collections.Counter(int(r["values"][8]) for r in rs)
    role_str = "/".join(str(roles.get(i, 0)) for i in range(4))
    quals = dict(sorted(collections.Counter(int(r["values"][2]) for r in rs).items()))
    lvls = sorted(set(int(r["values"][5]) for r in rs))
    eff = [t13row["values"][1], t13row["values"][2], t13row["values"][3]]
    eff_ids = [int(x[1]) if isinstance(x, list) and int(x[0]) == 21 else -1 for x in eff]
    # 表21 效果组词条数
    eff_links = []
    for e in eff_ids:
        if e >= 0:
            er = next(x for x in t21["rows"] if int(x["id"]) == e)
            eff_links.append(len(er.get("links") or []))
        else:
            eff_links.append(0)
    print("%2d | %s | %s | %s | %s | 档2=%s 档3=%s 档4=%s (词条数%s)" % (
        s, name, role_str, quals, lvls, eff_ids[0], eff_ids[1], eff_ids[2], eff_links))

# 汇总：每职业套装数（按主职业）
print("\n== 套装件职业分布汇总 ==")
role_sets = collections.defaultdict(set)
for s, rs in by.items():
    for r in rs:
        role_sets[int(r["values"][8])].add(s)
for i in range(4):
    print("  role%d 涉及套装 %d 套: %s" % (i, len(role_sets[i]), sorted(role_sets[i])))

# 套20/21/32/43 明细
print("\n== 8 件套装明细 ==")
for s in (20, 21, 32, 43):
    print("-- suit", s)
    for r in sorted(by[s], key=lambda x: (int(x["values"][8]), int(x["values"][11]))):
        v = r["values"]
        print("   eq=%-5d name=%-10s role=%d q=%d slot=%d col1=%s col5=%s" % (
            int(r["id"]), v[0], v[8], v[2], v[11], v[1], v[5]))
