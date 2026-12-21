# -*- coding: utf-8 -*-
"""只读审计：表2 各品质装备挂表5词条现状统计 + 表5 可达性分类。
输出 analyze_equipment_out.txt，不修改任何原始文件。
"""
import json, io, os, collections, sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

BASE = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\docs\equipment_rework\_scripts_s1"
OUT = os.path.dirname(os.path.abspath(__file__))


def load(t):
    with open(os.path.join(BASE, "table_%d.json" % t), encoding="utf-8") as f:
        return json.load(f)["rows"]


t2, t5, t13, t21 = load(2), load(5), load(13), load(21)
t5_by_id = {int(r["id"]): r for r in t5}
lines = []
def w(s=""):
    lines.append(str(s))

DAMAGE = set(range(10, 21))
SPECIAL = [16, 22, 23, 25, 26, 27]
CONTROL = {21: "中毒", 22: "眩晕", 23: "冰冻", 24: "灼烧", 25: "虚弱(防)", 26: "胆怯(攻)", 27: "减速", 28: "混乱", 39: "定身"}
RESIST = {29, 30, 31, 32, 33, 34, 35, 36, 40}

# ---- 表2 links 指向的 t5 id 集合 ----
equip_linked = collections.defaultdict(set)   # quality -> set t5 id
for r in t2:
    q = int(r["values"][2])
    for l in r["links"]:
        if int(l[0]) == 5:
            equip_linked[q].add(int(l[1]))

# ---- 表21 links 指向的 t5 id 集合 ----
suit_linked = set()
for g in t21:
    for l in g["links"]:
        if int(l[0]) == 5:
            suit_linked.add(int(l[1]))

w("== 表2 各品质概况 ==")
w("品质 | 行数 | 套装行(values[30] link0=13) | 非套装行 | 表5链接总数 | 人均链接数 | 链接去重表5 id 数")
by_q = collections.defaultdict(list)
for r in t2:
    by_q[int(r["values"][2])].append(r)
for q in sorted(by_q):
    rows = by_q[q]
    suit_rows = [r for r in rows if int(r["values"][30][0]) == 13]
    nonsuit = [r for r in rows if int(r["values"][30][0]) != 13]
    nlinks = sum(len([l for l in r["links"] if int(l[0]) == 5]) for r in rows)
    w("%d | %d | %d | %d | %d | %.2f | %d" % (q, len(rows), len(suit_rows), len(nonsuit), nlinks, nlinks / len(rows), len(equip_linked[q])))

# ---- 各品质链接表5 的 type 分布 ----
w("\n== 各品质链接表5 type 分布（去重 id 计） ==")
for q in sorted(equip_linked):
    types = collections.Counter()
    for tid in equip_linked[q]:
        if tid in t5_by_id:
            types[int(t5_by_id[tid]["values"][4])] += 1
    w("q%d: %s" % (q, dict(sorted(types.items()))))

# ---- 非套装 q0..q4 槽位/职业分布（红装基线候选） ----
w("\n== 非套装 q0..q4 按槽位 values[11] / 职业 values[8] 分布 ==")
SLOT = {0: "武器", 1: "胸", 2: "肩", 3: "腰", 4: "靴"}
for q in sorted(by_q):
    if q >= 5: continue
    nonsuit = [r for r in by_q[q] if int(r["values"][30][0]) != 13]
    slots = collections.Counter(SLOT.get(int(r["values"][11]), "?") for r in nonsuit)
    roles = collections.Counter(int(r["values"][8]) for r in nonsuit)
    w("q%d 非套装 %d 件: 槽位=%s 职业=%s" % (q, len(nonsuit), dict(slots), dict(roles)))

# ---- 非套装总体（q0..q4）槽位/职业 ----
allns = [r for r in t2 if int(r["values"][30][0]) != 13]
w("\n非套装合计 q0..q4 共 %d 件: 槽位=%s 职业=%s" % (
    len(allns),
    dict(collections.Counter(SLOT.get(int(r["values"][11]), "?") for r in allns)),
    dict(collections.Counter(int(r["values"][8]) for r in allns))))

# ---- q5 绿装：特殊效果样本 ----
w("\n== q5 绿装链接中的控制/特殊效果样本（装备id, 表5id, type, 概率v3, 数值v5, 持续v6, 强度v7, 名称, 描述） ==")
for r in by_q[5]:
    for l in r["links"]:
        if int(l[0]) != 5: continue
        tid = int(l[1]); row = t5_by_id.get(tid)
        if not row: continue
        t = int(row["values"][4])
        if t in CONTROL or t == 16:
            v = row["values"]
            w("eq=%3d t5=%3d type=%2d(%s) chance=%s val=%s dur=%s str=%s | %s | %s" % (
                int(r["id"]), tid, t, CONTROL.get(t, "吸血"), v[3], v[5], v[6], v[7], v[0], v[1]))

# ---- q5 套装/非套装 ----
w("\n== q5 绿装套装 vs 非套装 ==")
q5 = by_q[5]
w("q5 套装行 %d, 非套装行 %d" % (len([r for r in q5 if int(r['values'][30][0]) == 13]),
                              len([r for r in q5 if int(r['values'][30][0]) != 13])))

# ---- 表5 可达性：被表2链接 / 被表21链接 / 孤儿 ----
w("\n== 表5 行可达性分类 ==")
eq_all = set().union(*equip_linked.values()) if equip_linked else set()
only_suit = sorted(suit_linked - eq_all)
only_equip = sorted(eq_all - suit_linked)
both = sorted(eq_all & suit_linked)
orphan = [int(r["id"]) for r in t5 if int(r["id"]) not in suit_linked and int(r["id"]) not in eq_all]
w("被表2(单件词条)链接: %d; 被表21(套装效果)链接: %d; 两者交集: %d; 仅套装: %d; 仅单件: %d; 孤儿(均无引用): %d" % (
    len(eq_all), len(suit_linked), len(both), len(only_suit), len(only_equip), len(orphan)))
w("孤儿 id: %s" % orphan)

# ---- 单件候选池（id<210）被哪些品质链接 ----
w("\n== id<210 词条池：各 type 被表2链接情况（type: 池内行数, 被表2引用的 id） ==")
pool = [r for r in t5 if int(r["id"]) < 210]
by_type = collections.defaultdict(list)
for r in pool:
    by_type[int(r["values"][4])].append(int(r["id"]))
for t in sorted(by_type):
    ids = by_type[t]
    referenced = [i for i in ids if i in eq_all]
    w("type=%2d 池内=%2d 被引用=%2d 引用id=%s" % (t, len(ids), len(referenced), referenced))

# ---- 套装效果行 211..509 type 分布 ----
w("\n== 套装效果行 id>=210 type 分布 ==")
suit_rows = [r for r in t5 if int(r["id"]) >= 210]
c = collections.Counter(int(r["values"][4]) for r in suit_rows)
w(dict(sorted(c.items())))
w("套装效果行中控制/特殊类型明细:")
for r in suit_rows:
    v = r["values"]; t = int(v[4])
    if t in CONTROL or t in SPECIAL or t in DAMAGE:
        w("  id=%3d type=%2d chance=%s val=%s dur=%s str=%s | %s" % (int(r["id"]), t, v[3], v[5], v[6], v[7], v[0]))

with open(os.path.join(OUT, "analyze_equipment_out.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(lines))
print("\n".join(lines[:50]))
print("... 全文写入 analyze_equipment_out.txt")
