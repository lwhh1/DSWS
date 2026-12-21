# -*- coding: utf-8 -*-
"""轮2 B 只读审计：怪物经验/掉落覆盖全量统计。
只读 _scripts_s1/table_*.json，不修改任何源码/数据。输出 audit_B_out.txt 与 audit_B.json。
"""
import json, os, sys, io, collections, statistics

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))
BASE = "/home/user/XYDS_work/equip_20261221/equip_docs/_scripts_s1"


def load(tid):
    with open(os.path.join(BASE, "table_%d.json" % tid), encoding="utf-8") as f:
        return json.load(f)


all_t = {i: load(i) for i in range(58)}
out = []


def w(s=""):
    out.append(s)


def num(x):
    try:
        return int(x)
    except Exception:
        return None


# ---------- 基础索引 ----------
enemies = [r for r in all_t[4]["rows"]]
by_eid = {int(r["id"]): r for r in enemies}

pools = {int(r["id"]): r for r in all_t[17]["rows"]}
t2 = {int(r["id"]): r for r in all_t[2]["rows"]}
t1 = {int(r["id"]): r for r in all_t[1]["rows"]}
t14 = {int(r["id"]): r for r in all_t[14]["rows"]}


def weight_of(table, item):
    """select_good 权重：表1/2 用 values[3]，表14 用 values[8]。ground_loot_rules.gd:61"""
    row = {1: t1, 2: t2, 14: t14}.get(table)
    if row is None or item not in row:
        return None
    v = row[item]["values"]
    return num(v[8] if table == 14 else v[3])


def pool_candidates(pid):
    """返回池内有效候选 [(table,item,weight)]；无效候选单列。"""
    if pid not in pools:
        return None, ["<池号越界>"]
    row = pools[pid]
    valid, dead = [], []
    for link in (row.get("links") or []):
        if not isinstance(link, list) or len(link) < 2:
            continue
        table, item = int(link[0]), int(link[1])
        if table not in (1, 2, 14):
            dead.append((table, item, "表号不在[1,2,14]"))
            continue
        wt = weight_of(table, item)
        if wt is None:
            dead.append((table, item, "物品行缺失"))
        elif wt <= 0:
            dead.append((table, item, "权重<=0"))
        else:
            valid.append((table, item, wt))
    return valid, dead


# ---------- B. 零经验 / 近零经验 ----------
zero_exp, near_exp, regular = [], [], []
for r in enemies:
    v = r["values"]
    eid = int(r["id"])
    lvl = num(v[2])
    exp = num(v[22])
    rec = dict(id=eid, name=v[0], level=lvl, exp=exp,
               boss=isinstance(v[3], list) and len(v[3]) >= 1 and num(v[3][0]) is not None and num(v[3][0]) >= 0,
               drop_chance=num(v[18]), pool=(v[19] if isinstance(v[19], list) else None),
               coin_chance=num(v[20]), coin_base=num(v[21]))
    if exp is None or exp <= 0:
        zero_exp.append(rec)
    elif exp == 1:
        near_exp.append(rec)
    else:
        regular.append(rec)

w("== B1. 表4 总行数 = %d ==" % len(enemies))
w("零经验(exp<=0)：%d 行；近零经验(exp==1)：%d 行；其余：%d 行" % (len(zero_exp), len(near_exp), len(regular)))
w("")
w("== B2. 零经验(exp<=0)明细 ==")
for rec in sorted(zero_exp, key=lambda x: x["id"]):
    w("  eid=%-4d lvl=%-3s boss=%-5s exp=%-4s drop_chance=%-4s pool=%s coin_chance=%s coin_base=%s | %s"
      % (rec["id"], rec["level"], rec["boss"], rec["exp"], rec["drop_chance"],
         rec["pool"], rec["coin_chance"], rec["coin_base"], rec["name"]))
w("")
w("== B3. 近零经验(exp==1)明细 ==")
for rec in sorted(near_exp, key=lambda x: x["id"]):
    w("  eid=%-4d lvl=%-3s boss=%-5s exp=%-4s drop_chance=%-4s pool=%s coin_chance=%s coin_base=%s | %s"
      % (rec["id"], rec["level"], rec["boss"], rec["exp"], rec["drop_chance"],
         rec["pool"], rec["coin_chance"], rec["coin_base"], rec["name"]))

# ---------- C. 敌人侧空池 / 零掉落 ----------
enemy_pool_bad, enemy_pool_ok, enemy_no_link = [], [], []
for r in enemies:
    v = r["values"]
    eid = int(r["id"])
    drop = v[19]
    if not (isinstance(drop, list) and len(drop) >= 2 and num(drop[0]) == 17):
        enemy_no_link.append((eid, v[0], drop))
        continue
    pid = num(drop[1])
    valid, dead = pool_candidates(pid)
    if valid is None:
        enemy_pool_bad.append((eid, v[0], v[2], pid, "越界"))
    elif not valid:
        enemy_pool_bad.append((eid, v[0], v[2], pid, "空池/全死权重"))
    else:
        enemy_pool_ok.append((eid, v[0], v[2], pid, len(valid)))

w("")
w("== C1. 敌人侧掉落池 ==")
w("有效池敌人：%d；池引用异常/空池：%d；无表17链接：%d" % (len(enemy_pool_ok), len(enemy_pool_bad), len(enemy_no_link)))
for eid, name, lvl, pid, reason in enemy_pool_bad:
    w("  eid=%-4d lvl=%-3s pool=%s %s | %s" % (eid, lvl, pid, reason, name))
for eid, name, drop in enemy_no_link:
    w("  eid=%-4d 无17链接 drop=%s | %s" % (eid, drop, name))

# ---------- 关卡侧池扫描 ----------
def stage_pool_report(tid, cols, label):
    t = all_t[tid]
    bad, ok = [], []
    for r in t["rows"]:
        v = r["values"]
        rid = int(r["id"])
        for ci in cols:
            link = v[ci] if len(v) > ci else None
            if not isinstance(link, list) or len(link) < 2:
                bad.append((rid, label, ci, None, "链接缺失"))
                continue
            tbl, pid = num(link[0]), num(link[1])
            if tbl == -1 and pid == -1:
                bad.append((rid, label, ci, pid, "空链接[-1,-1]"))
                continue
            if tbl != 17:
                bad.append((rid, label, ci, pid, "表号=%s" % tbl))
                continue
            if pid is None or pid not in pools:
                bad.append((rid, label, ci, pid, "池号越界"))
                continue
            valid, dead = pool_candidates(pid)
            if not valid:
                bad.append((rid, label, ci, pid, "空池/全死权重"))
            else:
                ok.append((rid, label, ci, pid, len(valid)))
    w("")
    w("== %s 关卡侧池引用：有效 %d，异常 %d ==" % (label, len(ok), len(bad)))
    for rid, lab, ci, pid, reason in bad:
        nm = next((x["values"][0] for x in t["rows"] if int(x["id"]) == rid), "")
        w("  %s row=%-3d col%d pool=%s %s | %s" % (lab, rid, ci, pid, reason, nm))
    return bad, ok


stage_pool_report(19, [5, 6], "fuben(表19)")
stage_pool_report(33, [7, 8], "BOSSmodelfubeng(表33)")
stage_pool_report(45, [7, 8], "MoneyModel(表45)")

# 表46 TowerData v[4] 是 goods 链接（非池）；表34 是地图
w("")
w("== 表46 TowerData 奖励 goods 链接（v[4]） ==")
for r in all_t[46]["rows"]:
    v = r["values"]
    w("  row=%-3s scene=%-5s goods=%s" % (int(r["id"]), v[1], v[4]))
w("== 表34 BOSSfubengMap 地图行（无池） ==")
for r in all_t[34]["rows"]:
    w("  row=%-3s scene=%s weight=%s frames=%s" % (int(r["id"]), r["values"][0], r["values"][1], r["values"][2]))

# 表18 scene -> fuben 链接（v[3..12] 等）
w("")
w("== 表18 scene 引用 fuben（v[3..12],v[14..18],v[21..22]） ==")
for r in all_t[18]["rows"]:
    v = r["values"]
    refs = []
    for ci in list(range(3, 13)) + list(range(14, 19)) + [21, 22]:
        if len(v) > ci and isinstance(v[ci], list) and len(v[ci]) >= 2 and num(v[ci][0]) == 19:
            refs.append(num(v[ci][1]))
    w("  scene=%-3s %s fuben=%s" % (int(r["id"]), v[0], refs))

# ---------- D. 金币 / 材料链 ----------
coin_zero, coin_ok = [], []
for r in enemies:
    v = r["values"]
    eid = int(r["id"])
    chance, base = num(v[20]), num(v[21])
    if chance == 0 or (base is not None and base == 0):
        coin_zero.append((eid, v[0], v[2], chance, base))
    else:
        coin_ok.append(eid)
w("")
w("== D1. 金币零掉落敌人（coin_chance==0 或 coin_base==0）：%d 行 ==" % len(coin_zero))
for eid, name, lvl, chance, base in coin_zero:
    w("  eid=%-4d lvl=%-3s chance=%s base=%s | %s" % (eid, lvl, chance, base, name))

# 表17 链接构成
w("")
w("== D2. 表17 各池 links 构成（按表号计数） ==")
link_by_table = collections.Counter()
pool_goods = collections.defaultdict(list)
for r in all_t[17]["rows"]:
    pid = int(r["id"])
    for link in (r.get("links") or []):
        if isinstance(link, list) and len(link) >= 2:
            link_by_table[int(link[0])] += 1
            if int(link[0]) == 1:
                pool_goods[pid].append(int(link[1]))
w("  全表17 links 表号分布：%s" % dict(link_by_table))
goods_in_pool = sorted({i for v in pool_goods.values() for i in v})
w("  被掉落池引用的表1 goods 行：%d 个 -> %s" % (len(goods_in_pool), goods_in_pool))
w("  各池 goods 引用明细（pool: goods 行）：")
for pid, items in sorted(pool_goods.items()):
    names = [(i, t1[i]["values"][0] if i in t1 else "?") for i in items]
    w("    pool %-4d: %s" % (pid, names))

# 表1 goods 全清单
w("")
w("== D3. 表1 goods 全部 91 行（id / 名称 / 类型列） ==")
for r in all_t[1]["rows"]:
    v = r["values"]
    w("  g=%-3s %s" % (int(r["id"]), json.dumps(v[:6], ensure_ascii=False)))

# 交集：什么都不掉
w("")
w("== D4. 交集：池空/无池 且 金币零 且 经验<=0 ==")
nothing = []
for r in enemies:
    v = r["values"]
    eid = int(r["id"])
    exp = num(v[22])
    chance, base = num(v[20]), num(v[21])
    drop = v[19]
    pool_ok = False
    if isinstance(drop, list) and len(drop) >= 2 and num(drop[0]) == 17:
        valid, _ = pool_candidates(num(drop[1]))
        pool_ok = bool(valid)
    coin_ok_ = not (chance == 0 or base == 0)
    if not pool_ok and not coin_ok_ and (exp is None or exp <= 0):
        nothing.append((eid, v[0], v[2], exp, chance, base, drop))
w("  行数：%d" % len(nothing))
for eid, name, lvl, exp, chance, base, drop in nothing:
    w("  eid=%-4d lvl=%-3s exp=%s chance=%s base=%s drop=%s | %s" % (eid, lvl, exp, chance, base, drop, name))

# ---------- E. 经验公式 ----------
w("")
w("== E1. 等级-经验散点分组（level: n, min, median, max） ==")
by_level = collections.defaultdict(list)
for r in enemies:
    v = r["values"]
    lvl, exp = num(v[2]), num(v[22])
    if lvl is not None and exp is not None:
        by_level[lvl].append(exp)
for lvl in sorted(by_level):
    exps = by_level[lvl]
    w("  lvl=%-3s n=%-3d min=%-5s median=%-5s max=%-5s" % (lvl, len(exps), min(exps), statistics.median(exps), max(exps)))

# 候选公式拟合
xs, ys = [], []
for r in enemies:
    v = r["values"]
    lvl, exp = num(v[2]), num(v[22])
    if lvl is not None and exp is not None and exp > 0:
        xs.append(lvl); ys.append(exp)


def r2_for(f):
    ss_res = sum((y - f(x)) ** 2 for x, y in zip(xs, ys))
    ss_tot = sum((y - statistics.mean(ys)) ** 2 for y in ys)
    return 1 - ss_res / ss_tot, ss_res


f1 = lambda x: 5 * x
f2 = lambda x: 10 + 5 * x
r2_1, ss1 = r2_for(f1)
r2_2, ss2 = r2_for(f2)
# 最小二乘直线
n = len(xs)
mx, my = sum(xs) / n, sum(ys) / n
b = sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / sum((x - mx) ** 2 for x in xs)
a = my - b * mx
fl = lambda x: a + b * x
r2_l, ssl = r2_for(fl)
w("")
w("== E2. 候选公式拟合（exp>0 样本 n=%d） ==" % n)
w("  ① 5×level：R²=%.6f 残差平方和=%.1f" % (r2_1, ss1))
w("  ② 10+5×level：R²=%.6f 残差平方和=%.1f" % (r2_2, ss2))
w("  ③ 最小二乘直线 exp=%.3f+%.3f×level：R²=%.6f 残差平方和=%.1f" % (a, b, r2_l, ssl))
w("")
w("  关键点实测 vs 候选公式：")
for L in [1, 10, 20, 30, 40, 50, 57, 60]:
    exps = by_level.get(L, [])
    med = statistics.median(exps) if exps else None
    w("    lvl=%-3s n=%-3d 实测median=%-5s ①5L=%-5s ②10+5L=%-5s ③直线=%.1f" % (
        L, len(exps), med, f1(L), f2(L), fl(L)))

# 同等级 exp 倍数关系（是否分段/固定加成）
w("")
w("== E3. 各行 exp 与 level 比值抽样（exp/level） ==")
ratios = []
for r in enemies:
    v = r["values"]
    lvl, exp = num(v[2]), num(v[22])
    if lvl and exp and exp > 0:
        ratios.append((lvl, exp, exp / lvl, int(r["id"]), v[0]))
for lvl, exp, ratio, eid, name in sorted(ratios)[:12]:
    w("  eid=%-4d lvl=%-3s exp=%-5s exp/lvl=%.2f | %s" % (eid, lvl, exp, ratio, name))
w("  ...")
for lvl, exp, ratio, eid, name in sorted(ratios)[-12:]:
    w("  eid=%-4d lvl=%-3s exp=%-5s exp/lvl=%.2f | %s" % (eid, lvl, exp, ratio, name))

# 输出 JSON 摘要
summary = dict(
    total=len(enemies), zero_exp=len(zero_exp), near_exp=len(near_exp),
    enemy_pool_bad=len(enemy_pool_bad), enemy_no_link=len(enemy_no_link),
    coin_zero=len(coin_zero), nothing=len(nothing),
    fit=dict(r2_5L=r2_1, r2_10p5L=r2_2, r2_line=r2_l, a=a, b=b),
)
with open(os.path.join(D, "audit_B.json"), "w", encoding="utf-8") as f:
    json.dump(summary, f, ensure_ascii=False, indent=1)

with open(os.path.join(D, "audit_B_out.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(out))
print("\n".join(out[-40:]))
print("\nSUMMARY:", json.dumps(summary, ensure_ascii=False))
