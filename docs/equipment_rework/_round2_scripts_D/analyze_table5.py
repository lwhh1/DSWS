# -*- coding: utf-8 -*-
"""只读审计：表5 rare_attribute 510 行结构 / 类型分组 / 关键词命中 / 42 条布局校验。
输出 analyze_table5_out.txt，不修改任何原始文件。
"""
import json, io, os, collections, re, sys

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

BASE = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\docs\equipment_rework\_scripts_s1"
OUT = os.path.dirname(os.path.abspath(__file__))


def load(t):
    with open(os.path.join(BASE, "table_%d.json" % t), encoding="utf-8") as f:
        return json.load(f)["rows"]


t5 = load(5)
lines = []
def w(s=""):
    lines.append(str(s))

w("表5 rare_attribute 总行数: %d" % len(t5))
w("values 列数分布: %s" % dict(collections.Counter(len(r["values"]) for r in t5)))

# ---- 1. 按 type (values[4]) 分组 ----
by_type = collections.defaultdict(list)
for r in t5:
    v = r["values"]
    by_type[int(v[4])].append(r)

w("\n== 按 values[4] (type) 分组 ==")
w("type | 行数 | id 区间 | 名称示例 | 描述示例 | values[3](chance) | values[5](value) | values[6] | values[7] | values[8](interval) | values[9](叠加) | values[14](战力)")
for t in sorted(by_type):
    rows = by_type[t]
    ids = [int(x["id"]) for x in rows]
    ex = rows[0]["values"]
    w(" | ".join(str(x) for x in [
        t, len(rows), "%d..%d" % (min(ids), max(ids)),
        ex[0], ex[1], ex[3], ex[5], ex[6], ex[7], ex[8], ex[9], ex[14]]))

# ---- 2. 42 条一组布局校验（affix_tier: id<210 => id/42）----
w("\n== 0..209 词条池按 tier 布局校验（42 条/组） ==")
for tier in range(5):
    grp = [r for r in t5 if tier * 42 <= int(r["id"]) < tier * 42 + 42]
    w("tier %d: id %d..%d 行数=%d" % (tier, tier * 42, tier * 42 + 41, len(grp)))
w("id>=210 行数: %d（套装效果 + 特殊技能）" % len([r for r in t5 if int(r["id"]) >= 210]))

# 检查每组 42 条内 type 位置是否稳定（同 offset 跨 tier 同 type）
w("\n== 每组内 offset 位置 type 对照（tier0..4） ==")
for off in range(42):
    types = []
    for tier in range(5):
        i = tier * 42 + off
        if i < len(t5):
            types.append(int(t5[i]["values"][4]))
    w("offset %2d: ids=%s types=%s" % (off, [t * 42 + off for t in range(5)], types))

# ---- 3. 关键词命中 ----
KEYS = ["毒", "中毒", "麻痹", "眩晕", "晕", "冰冻", "冻结", "减速", "沉默", "流血", "灼烧", "燃烧", "反伤", "吸血", "暴击", "致命", "定身", "混乱", "虚弱", "破防", "抵抗"]
w("\n== 关键词命中（名称 values[0] / 描述 values[1]） ==")
for k in KEYS:
    hits = [r for r in t5 if k in str(r["values"][0]) or k in str(r["values"][1])]
    w("关键词「%s」命中 %d 行:" % (k, len(hits)))
    for r in hits:
        v = r["values"]
        w("  id=%3d type=%2d chance=%s value=%s v6=%s v7=%s interval=%s 叠加=%s 名称=%s 描述=%s" % (
            int(r["id"]), int(v[4]), v[3], v[5], v[6], v[7], v[8], v[9], v[0], v[1]))

# ---- 4. 全量明细（id 排序）便于逐条核对 ----
w("\n== 表5 全量明细（id: type 名称 描述 chance/value/v6/v7 interval 叠加 战力 links） ==")
for r in t5:
    v = r["values"]
    w("id=%3d type=%2d | %s | %s | c=%s val=%s v6=%s v7=%s interval=%s stack=%s power=%s links=%s" % (
        int(r["id"]), int(v[4]), v[0], v[1], v[3], v[5], v[6], v[7], v[8], v[9], v[14], r["links"]))

with open(os.path.join(OUT, "analyze_table5_out.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(lines))
print("\n".join(lines[:60]))
print("... 明细已写入 analyze_table5_out.txt")
