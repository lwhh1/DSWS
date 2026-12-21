# -*- coding: utf-8 -*-
"""统计现有绿装各等级段主属性区间（values[18]/[19] 等），为绿→粉→红倍率建议提供数据。"""
import json, os, collections, io, sys
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')
S1 = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\docs\equipment_rework\_scripts_s1"
t2 = json.load(open(os.path.join(S1, "table_2.json"), encoding="utf-8"))
t5 = json.load(open(os.path.join(S1, "table_5.json"), encoding="utf-8"))

def tier(lv): return min(max((lv+9)//10, 1), 6)*10

# 套装件按 tier 聚合主属性（取 values[18]/[19] 第一对攻防区间的下限）
by = collections.defaultdict(list)
for r in t2["rows"]:
    v = r["values"]
    if isinstance(v[30], list) and int(v[30][1]) >= 0 and int(v[2]) == 5:
        by[tier(int(v[5]))].append((int(v[30][1]), int(v[18]), int(v[19]), int(v[5])))

print("绿装套装件各 tier 主属性下限(values[18]) 均值/区间：")
for t in sorted(by):
    xs = [x[1] for x in by[t]]
    print(f"  T{t}: 件数={len(xs)} 均值={sum(xs)/len(xs):.1f} 区间={min(xs)}..{max(xs)}")

# 表5 词条数值随等级（values[4] 类型 1 气血；values[5] 数值）按 id 粗看
print("\n表5 气血词条(类型1) 数值抽样：")
for r in t5["rows"]:
    v = r["values"]
    if int(v[4]) == 1:
        print(f"  id{int(r['id'])} {v[1]} 数值={int(v[5])}")

# 粉装 boost 公式验证示例：取一件绿装 values[18]
boost = lambda x: (x*115+50)//100 if x > 0 else x
print("\nboost 公式示例（绿→粉）：")
for x in [100, 200, 278, 400, 600]:
    print(f"  绿 {x} → 粉 {boost(x)}")
print("红装建议：粉基础再 ×1.15（取整）；示例 粉200 → 红", round(200*1.15))
