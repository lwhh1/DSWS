# -*- coding: utf-8 -*-
"""武器全集统计 + 数值递增拟合（只读）。"""
import json, os, sys, io, collections, statistics as st

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
S1 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "_scripts_s1")
D = os.path.dirname(os.path.abspath(__file__))

def load(t): return json.load(open(os.path.join(S1, "table_%d.json" % t), encoding="utf-8"))

t2 = load(2)
rows2 = t2["rows"]
weapons = [r for r in rows2 if int(r["values"][11]) == 0]

print("=== 1. 武器全集 ===")
print("武器行数:", len(weapons))

# 品质分布
qdist = collections.Counter(int(r["values"][2]) for r in weapons)
print("品质分布:", dict(sorted(qdist.items())))

# 等级 values[5] 分布
ldist = collections.Counter(int(r["values"][5]) for r in weapons)
print("等级 values[5] 分布:", dict(sorted(ldist.items())))

# 职业分布
rdist = collections.Counter(int(r["values"][8]) for r in weapons)
print("职业 values[8] 分布:", dict(sorted(rdist.items())))

# 套装链接检查
suit = [r for r in weapons if isinstance(r["values"][30], list) and int(r["values"][30][1]) >= 0]
print("挂套装链接的武器:", len(suit))

# col33..38 取值分布
for c in [33, 34, 35, 36, 37, 38]:
    vals = collections.Counter(str(r["values"][c]) for r in weapons)
    print("col%d 取值:" % c, dict(sorted(vals.items(), key=lambda x: x[0])))

# 表5 链接词条类型统计
t5 = load(5)
rare_types = collections.Counter()
link_counts = collections.Counter()
for r in weapons:
    links = [int(l[1]) for l in (r.get("links") or []) if isinstance(l, list) and int(l[0]) == 5]
    link_counts[len(links)] += 1
    for e in links:
        rare_types[int(t5["rows"][e]["values"][4])] += 1
print("每行表5链接条数分布:", dict(link_counts))
print("词条类型(values[1])分布:", dict(sorted(rare_types.items())))

# 武器名称样本（按品质/等级）
print("\n=== 武器名称样本 ===")
for q in range(5):
    sample = [r["values"][0] for r in weapons if int(r["values"][2]) == q][:8]
    print(" q%d:" % q, sample)

# 属性列分组统计：key 名与列号
KEYS = ["max_hp", "defense_percent", "max_resource", "attack", "defense",
        "attack_percent", "hit", "dodge", "critical"]
print("\n=== 2. 品质×等级 属性上下限（均值；attack/defense 为主） ===")
groups = collections.defaultdict(list)
for r in weapons:
    groups[(int(r["values"][2]), int(r["values"][5]))].append(r)

def pair_mean(vals, lo, hi):
    a = [int(v["values"][lo]) for v in vals]
    b = [int(v["values"][hi]) for v in vals]
    return round(st.mean(a), 1), round(st.mean(b), 1), len(a)

for q in range(5):
    levels = sorted(k[1] for k in groups if k[0] == q)
    if not levels: continue
    print("\n-- 品质 q%d --" % q)
    for lv in levels:
        vals = groups[(q, lv)]
        atk = pair_mean(vals, 18, 19)
        dfn = pair_mean(vals, 20, 21)
        hit = pair_mean(vals, 24, 25)
        dod = pair_mean(vals, 26, 27)
        cri = pair_mean(vals, 28, 29)
        print("  lv=%2d n=%2d 攻击[%s,%s] 防御[%s,%s] 命中[%s,%s] 闪避[%s,%s] 暴击[%s,%s]" % (
            lv, atk[2], atk[0], atk[1], dfn[0], dfn[1], hit[0], hit[1], dod[0], dod[1], cri[0], cri[1]))

# 同等级跨品质倍率（取攻击均值上限）
print("\n=== 3. 同等级跨品质倍率（攻击上限均值 / q0 同等级；对比 q4） ===")
levels_all = sorted({k[1] for k in groups})
for lv in levels_all:
    row = []
    base = None
    for q in range(5):
        vals = groups.get((q, lv))
        if vals:
            upper = st.mean([int(v["values"][19]) for v in vals])
            if base is None: base = upper
            row.append("q%d=%.0f(%.2f)" % (q, upper, upper/base))
        else:
            row.append("q%d=-" % q)
    print(" lv%2d %s" % (lv, "  ".join(row)))

# 攻击数值随等级变化（按品质）
print("\n=== 4. 攻击上限均值随等级（各品质） ===")
for q in range(5):
    seq = []
    for lv in levels_all:
        vals = groups.get((q, lv))
        if vals:
            seq.append((lv, round(st.mean([int(v["values"][19]) for v in vals]), 1)))
    print(" q%d:" % q, seq)

# 拟合：攻击上限 ~ a*level + b，按品质；并算残差
print("\n=== 5. 线性拟合 攻击上限 = a*level + b（按品质，普通最小二乘） ===")
def lin_fit(xs, ys):
    n = len(xs)
    sx = sum(xs); sy = sum(ys)
    sxx = sum(x*x for x in xs); sxy = sum(x*y for x, y in zip(xs, ys))
    a = (n*sxy - sx*sy)/(n*sxx - sx*sx)
    b = (sy - a*sx)/n
    resid = [y - (a*x+b) for x, y in zip(xs, ys)]
    rms = (sum(r*r for r in resid)/n)**0.5
    return round(a, 3), round(b, 2), round(rms, 2)

for q in range(5):
    pts = []
    for lv in levels_all:
        vals = groups.get((q, lv))
        if vals:
            pts.append((lv, st.mean([int(v["values"][19]) for v in vals])))
    if len(pts) >= 2:
        a, b, rms = lin_fit([p[0] for p in pts], [p[1] for p in pts])
        print(" q%d: attack_upper ≈ %.3f*level + %.2f  RMS残差=%s" % (q, a, b, rms))

# 每职业武器品质×等级计数（看职业差异）
print("\n=== 6. 职业×品质 武器数 ===")
for role in range(4):
    c = collections.Counter(int(r["values"][2]) for r in weapons if int(r["values"][8]) == role)
    print(" role%d:" % role, dict(sorted(c.items())))

# 等级段×品质 计数矩阵
print("\n=== 7. 等级段(col5) × 品质 武器数矩阵 ===")
qm = collections.Counter((int(r["values"][5]), int(r["values"][2])) for r in weapons)
print(" " * 6 + " ".join("q%d" % q for q in range(5)))
for lv in levels_all:
    print(" lv%2d " % lv + " ".join("%3d" % qm[(lv, q)] for q in range(5)))

# 输出武器 id 清单供掉落链核对
with open(os.path.join(D, "weapon_ids.txt"), "w", encoding="utf-8") as f:
    for r in weapons:
        v = r["values"]
        f.write("%d\tq%d\tlv%d\trole%d\t%s\n" % (int(r["id"]), v[2], v[5], v[8], v[0]))
