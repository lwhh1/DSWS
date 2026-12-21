# -*- coding: utf-8 -*-
"""逐职业×品质 攻击线性斜率 + q7 建议矩阵。"""
import json, os, sys, io, collections, statistics as st

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
S1 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "_scripts_s1")
def load(t): return json.load(open(os.path.join(S1, "table_%d.json" % t), encoding="utf-8"))
t2 = load(2)
ws = [r for r in t2["rows"] if int(r["values"][11]) == 0]

def lin(xs, ys):
    n=len(xs); sx=sum(xs); sy=sum(ys); sxx=sum(x*x for x in xs); sxy=sum(x*y for x,y in zip(xs,ys))
    a=(n*sxy-sx*sy)/(n*sxx-sx*sx); b=(sy-a*sx)/n
    return a,b

print("=== 逐职业×品质 攻击上限 = a*lv+b（剔除 lv1 异常） ===")
for role in range(4):
    for q in range(5):
        pts=[(int(r["values"][5]),int(r["values"][19])) for r in ws if int(r["values"][8])==role and int(r["values"][2])==q and int(r["values"][5])>1]
        if len(pts)>=2:
            a,b=lin([p[0] for p in pts],[p[1] for p in pts])
            print(" role%d q%d a=%.2f b=%.1f" % (role,q,a,b))
    print()

# 每职业 q4 在 10/20/30/40/50/60 的命中/暴击，用于 q7 矩阵参考
print("=== q4 逐职业 命中/暴击 上限（lv） ===")
for role in range(4):
    for lv in [10,20,30,40,50,60]:
        sub=[r for r in ws if int(r["values"][8])==role and int(r["values"][2])==4 and int(r["values"][5])==lv]
        if sub:
            print(" role%d lv%d 命中=%.0f 暴击=%.0f" % (role,lv,st.mean([int(r["values"][25]) for r in sub]),st.mean([int(r["values"][29]) for r in sub])))

# 上下限比值（按品质，全样本）
print("\n=== 下限/上限 比值（全武器） ===")
for q in range(5):
    sub=[r for r in ws if int(r["values"][2])==q]
    ratios=[int(r["values"][18])/int(r["values"][19]) for r in sub if int(r["values"][19])>0]
    print(" q%d 下/上均值=%.4f 极差均值=%.1f" % (q, st.mean(ratios), st.mean([int(r["values"][19])-int(r["values"][18]) for r in sub])))

# q7 矩阵：以 q4 同职业同等级 ×1.15；命中/暴击同样 ×1.15 取整
print("\n=== 建议 q7（红武）攻击上限矩阵（q4×1.15 取整） ===")
for role in range(4):
    row=[]
    for lv in [10,20,30,40,50,60]:
        sub=[int(r["values"][19]) for r in ws if int(r["values"][8])==role and int(r["values"][2])==4 and int(r["values"][5])==lv]
        row.append(round(st.mean(sub)*1.15) if sub else "-")
    print(" role%d: %s" % (role, row))
