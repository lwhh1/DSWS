# -*- coding: utf-8 -*-
"""武器属性列占用、跨职业差异、拟合残差、q7 矩阵测算。"""
import json, os, sys, io, collections, statistics as st

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
S1 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "_scripts_s1")

def load(t): return json.load(open(os.path.join(S1, "table_%d.json" % t), encoding="utf-8"))

t2 = load(2)
ws = [r for r in t2["rows"] if int(r["values"][11]) == 0]

KEYS = ["max_hp", "defense_percent", "max_resource", "attack", "defense",
        "attack_percent", "hit", "dodge", "critical"]
# 列占用：非零下限/上限计数
print("=== 各属性列非零武器数（按品质） ===")
for ki, key in enumerate(KEYS):
    lo = 12 + ki*2; hi = lo + 1
    byq = collections.defaultdict(int)
    for r in ws:
        v = r["values"]
        if int(v[lo]) != 0 or int(v[hi]) != 0:
            byq[int(v[2])] += 1
    print(" %-16s %s" % (key, dict(sorted(byq.items()))))

# 武器攻击上下限 spread（上限-下限）
print("\n=== 攻击上下限离散度（按品质，均值） ===")
for q in range(5):
    sub = [r for r in ws if int(r["values"][2]) == q]
    spreads = [int(r["values"][19]) - int(r["values"][18]) for r in sub]
    lows = [int(r["values"][18]) for r in sub]
    highs = [int(r["values"][19]) for r in sub]
    print(" q%d n=%d 下限均值=%.1f 上限均值=%.1f 极差均值=%.1f 下/上=%.3f" % (
        q, len(sub), st.mean(lows), st.mean(highs), st.mean(spreads),
        st.mean(lows)/st.mean(highs)))

# 同品质同等级 4 职业攻击上限极差（职业差异）
print("\n=== 同品质×等级 职业间攻击上限极差（均值） ===")
groups = collections.defaultdict(list)
for r in ws:
    groups[(int(r["values"][2]), int(r["values"][5]))].append(r)
for q in range(5):
    diffs = []
    for lv in sorted({k[1] for k in groups if k[0] == q}):
        vals = [int(r["values"][19]) for r in groups[(q, lv)]]
        if len(vals) >= 2:
            diffs.append(max(vals) - min(vals))
    if diffs:
        print(" q%d 职业间极差均值=%.1f（最大=%d）" % (q, st.mean(diffs), max(diffs)))

# 按 5 级一档×品质 攻击上限均值表（供矩阵）
print("\n=== 攻击上限均值矩阵（行=col5 等级，列=品质） ===")
levels = sorted({int(r["values"][5]) for r in ws})
print(" lv  " + " ".join("q%d" % q for q in range(5)))
for lv in levels:
    row = []
    for q in range(5):
        sub = [int(r["values"][19]) for r in ws if int(r["values"][2]) == q and int(r["values"][5]) == lv]
        row.append("%.0f" % st.mean(sub) if sub else "-")
    print(" lv%2d " % lv + " ".join("%4s" % x for x in row))

# 线性拟合（剔除 lv1 异常样本 q1/q3）：攻击上限 vs level，按品质
def lin(xs, ys):
    n = len(xs); sx = sum(xs); sy = sum(ys); sxx = sum(x*x for x in xs); sxy = sum(x*y for x,y in zip(xs,ys))
    a = (n*sxy - sx*sy)/(n*sxx - sx*sx); b = (sy-a*sx)/n
    resid = [y-(a*x+b) for x,y in zip(xs,ys)]
    return round(a,3), round(b,2), round((sum(r*r for r in resid)/n)**0.5,2)

print("\n=== 拟合（剔除 lv1 异常） ===")
for q in range(5):
    pts = [(int(r["values"][5]), int(r["values"][19])) for r in ws if int(r["values"][2])==q and int(r["values"][5])>1]
    a,b,rms = lin([p[0] for p in pts],[p[1] for p in pts])
    print(" q%d 上限 ≈ %.3f*lv + %.2f  RMS=%.2f n=%d" % (q,a,b,rms,len(pts)))

# 攻击上限相对 q0 同等级倍率（≥5 级）
print("\n=== 相对 q0 同等级倍率（攻击上限均值） ===")
for lv in levels:
    if lv == 1: continue
    base = None
    row=[]
    for q in range(5):
        sub=[int(r["values"][19]) for r in ws if int(r["values"][2])==q and int(r["values"][5])==lv]
        if sub:
            m=st.mean(sub)
            if base is None: base=m
            row.append("%.2f"%(m/base))
        else: row.append("-")
    print(" lv%2d %s"%(lv," ".join(row)))

# 红武 q7 建议测算：方案A 以 q4 同等级 ×1.15（粉装 boost 口径）；方案B 以 q4 等差加品质档
print("\n=== q7 攻击上限建议测算（方案A: q4×1.15；方案B: q4 + (q4-q3)） ===")
for lv in [10,20,30,40,50,60]:
    q3=[int(r["values"][19]) for r in ws if int(r["values"][2])==3 and int(r["values"][5])==lv]
    q4=[int(r["values"][19]) for r in ws if int(r["values"][2])==4 and int(r["values"][5])==lv]
    if q3 and q4:
        m3,m4=st.mean(q3),st.mean(q4)
        print(" lv%2d q3=%.0f q4=%.0f  A(q4×1.15)=%.0f  B(q4+(q4-q3))=%.0f" % (lv,m3,m4,m4*1.15,m4+(m4-m3)))

# 命中/暴击随等级（q4）
print("\n=== q4 命中/暴击 上限均值随等级 ===")
for lv in levels:
    sub=[r for r in ws if int(r["values"][2])==4 and int(r["values"][5])==lv]
    if sub:
        print(" lv%2d 命中=%.0f 暴击=%.0f" % (lv, st.mean([int(r["values"][25]) for r in sub]), st.mean([int(r["values"][29]) for r in sub])))
