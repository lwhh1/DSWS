# -*- coding: utf-8 -*-
"""装备表 / 套装表 / 掉落表结构化分析（只读）。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))


def load(tid):
    with open(os.path.join(D, "table_%d.json" % tid), encoding="utf-8") as f:
        return json.load(f)


t2 = load(2)
t13 = load(13)
t21 = load(21)
rows2 = t2["rows"]
print("table2 rows =", len(rows2))

# 列分布
def col(i):
    return [r["values"][i] if i < len(r["values"]) else None for r in rows2]

print("\n== col2（品质）分布 ==")
for k, n in sorted(collections.Counter(col(2)).items(), key=lambda x: str(x[0])):
    print("  quality %r x%d" % (k, n))

print("\n== col1 取值（前 30） ==")
print(sorted(set(col(1))))

print("\n== col3 取值 ==")
print(sorted(set(col(3))))

print("\n== col5 取值（前 40） ==")
print(sorted(set(col(5))))

print("\n== col8 取值 ==", sorted(set(col(8))))
print("== col9 取值 ==", sorted(set(col(9))))
print("== col10 取值 ==", sorted(set(col(10))))
print("== col11 取值 ==", sorted(set(col(11))))
print("== col31 取值 ==", sorted(set(col(31))))
print("== col32 取值 ==", sorted(set(col(32))))
print("== col34 取值 ==", sorted(set(col(34))))
print("== col35 取值 ==", sorted(set(col(35))))
print("== col36 取值 ==", sorted(set(col(36))))
print("== col37 取值 ==", sorted(set(col(37))))
print("== col38 取值 ==", sorted(set(col(38))))

# 套装绑定：values[30] = [13, set_id]
def suit_id(r):
    v = r["values"][30]
    if isinstance(v, list) and len(v) == 2 and int(v[0]) == 13:
        return int(v[1])
    return None

by_suit = collections.defaultdict(list)
no_suit = 0
for r in rows2:
    s = suit_id(r)
    if s is None or s < 0:
        no_suit += 1
    else:
        by_suit[s].append(r)

print("\n== 套装统计 ==")
print("无套装绑定行数:", no_suit)
print("套装数（set_id>=0）:", len(by_suit))
print("各套装件数分布:", dict(collections.Counter(len(v) for v in by_suit.values())))

# 表13 套装名与件数
print("\n== 表13 suitAttribute 全量 ==")
suit_name = {}
for r in t13["rows"]:
    v = r["values"]
    pieces = [v[4], v[5], v[6], v[7]]
    suit_name[int(r["id"])] = v[0]
    print("set_id=%2d name=%-12s 件引用=%s" % (int(r["id"]), v[0], pieces))

# 每个套装的装备明细
print("\n== 套装装备明细（按 set_id） ==")
for sid in sorted(by_suit):
    rs = by_suit[sid]
    print("\n-- set_id=%d %s  件数=%d --" % (sid, suit_name.get(sid, "?"), len(rs)))
    for r in rs:
        v = r["values"]
        print("  eq_id=%-5d name=%-10s q=%s lvl(col1)=%s req(col5)=%s col8=%s col9=%s col10=%s col11=%s col31=%s col34=%s col35=%s col36=%s col37=%s col38=%s" % (
            int(r["id"]), v[0], v[2], v[1], v[5], v[8], v[9], v[10], v[11], v[31], v[34], v[35], v[36], v[37], v[38]))

# 武器判定：col11==0 攻/武器？看名字后缀
print("\n== 名字后缀统计（col0 最后一个字） ==")
suffix = collections.Counter()
for r in rows2:
    n = str(r["values"][0])
    suffix[n[-1]] += 1
for k, n in suffix.most_common(30):
    print("  %r x%d" % (k, n))

# 非套装装备中疑似武器（杖/剑/枪/棍/棒/刀/鞭/弓/戟/斧/锤/针/扇/锤/珠/弓/环/锤）
weapon_chars = set("杖剑枪棍棒刀鞭弓戟斧锤针扇珠环锤戈爪矛钺")
non_suit = [r for r in rows2 if suit_id(r) is None or suit_id(r) < 0]
weapons = [r for r in non_suit if str(r["values"][0])[-1] in weapon_chars]
print("\n非套装行数:", len(non_suit), " 其中名字以武器字结尾:", len(weapons))
for r in weapons[:20]:
    v = r["values"]
    print("  eq_id=%-5d name=%-10s q=%s col11=%s" % (int(r["id"]), v[0], v[2], v[11]))

# 表17 enemy_drop 结构
t17 = load(17)
print("\n== 表17 enemy_drop rows ==", len(t17["rows"]))
for r in t17["rows"][:15]:
    print("  ", r["id"], r["values"])
# values[0]  enemy 索引? values[1] 装备/物品索引? 统计引用表2 的行
ref2 = collections.Counter()
other = collections.Counter()
for r in t17["rows"]:
    a, b = r["values"][0], r["values"][1]
    if isinstance(b, (int, float)) and 0 <= int(b) < len(rows2):
        ref2[int(a)] += 1
    else:
        other[int(b)] += 1
print("引用装备表2 的掉落条目数:", sum(ref2.values()))
print("非装备引用取值:", dict(other))
