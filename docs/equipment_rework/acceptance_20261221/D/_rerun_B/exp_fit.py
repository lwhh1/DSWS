# -*- coding: utf-8 -*-
"""经验公式聚焦拟合：分组统计 + 候选公式残差。只读。"""
import json, os, sys, io, collections, statistics

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))
BASE = "/home/user/XYDS_work/equip_20261221/equip_docs/_scripts_s1"
d = json.load(open(os.path.join(BASE, "table_4.json"), encoding="utf-8"))
rows = d["rows"]


def num(x):
    try:
        return int(x)
    except Exception:
        return None


by_level = collections.defaultdict(list)
recs = []
for r in rows:
    v = r["values"]
    L, e = num(v[2]), num(v[22])
    if L is not None and e is not None:
        by_level[L].append(e)
        recs.append((int(r["id"]), v[0], L, e, bool(isinstance(v[3], list) and v[3][0] is not None and num(v[3][0]) >= 0)))

print("== 按等级分组（n / min / median / max / 唯一值） ==")
for L in sorted(by_level):
    ex = by_level[L]
    uniq = sorted(set(ex))
    print("L=%-3d n=%-3d min=%-5s med=%-5s max=%-5s uniq=%s" % (L, len(ex), min(ex), statistics.median(ex), max(ex), uniq[:8]))

# 候选公式
pos = [(L, e) for _, _, L, e, _ in recs if e > 0]
xs = [p[0] for p in pos]; ys = [p[1] for p in pos]
mean_y = statistics.mean(ys)
ss_tot = sum((y - mean_y) ** 2 for y in ys)


def r2(fn):
    ss = sum((y - fn(x)) ** 2 for x, y in pos)
    return 1 - ss / ss_tot, ss


cands = {
    "5L": lambda x: 5 * x,
    "10+5L": lambda x: 10 + 5 * x,
    "30L+170": lambda x: 30 * x + 170,
    "30L+200": lambda x: 30 * x + 200,
}
print("\n== 候选公式 R² / 残差平方和（exp>0, n=%d） ==" % len(pos))
for k, f in cands.items():
    r, ss = r2(f)
    print("  %-10s R²=%.6f  SSE=%.1f" % (k, r, ss))

# 最小二乘
n = len(xs); mx, my = sum(xs) / n, sum(ys) / n
b = sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / sum((x - mx) ** 2 for x in xs)
a = my - b * mx
print("  最小二乘 exp=%.3f+%.3fL" % (a, b))
r, ss = r2(lambda x: a + b * x)
print("  直线 R²=%.6f SSE=%.1f" % (r, ss))

print("\n== 关键点：实测 median vs 公式 ==")
for L in [1, 5, 10, 20, 30, 40, 50, 53, 55, 57, 60]:
    ex = by_level.get(L, [])
    med = statistics.median(ex) if ex else None
    print("  L=%-3d n=%-3d med=%-5s 5L=%-4s 10+5L=%-4s 30L+170=%-5s" % (
        L, len(ex), med, 5 * L, 10 + 5 * L, 30 * L + 170))

# 检验 30L+170 残差分布（排除 exp=1 的塔怪/exp=0）
print("\n== 30L+170 残差 >5 的非塔怪样本 ==")
bad = []
for eid, name, L, e, boss in recs:
    if e <= 1:
        continue
    pred = 30 * L + 170
    if abs(e - pred) > 5:
        bad.append((eid, name, L, e, pred, e - pred, boss))
print("  数量:", len(bad))
for x in bad[:40]:
    print("   ", x)

# Boss 行 exp 抽样（v[3] 链接存在）
print("\n== Boss（v[3][0]>=0）经验抽样 ==")
for eid, name, L, e, boss in recs:
    if boss:
        print("  eid=%-4d L=%-3d exp=%-5s | %s" % (eid, L, e, name))
