# -*- coding: utf-8 -*-
"""轮2 B 复核：独立复算报告数字 + 补齐遗漏校验（只读）。
只读取 _scripts_s1/table_*.json、原始快照 zip、tables.bin 哈希；只写 verify_out.txt。
"""
import json, os, sys, io, csv, collections, statistics, zipfile, hashlib

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(os.path.dirname(D), "_scripts_s1")
ROOT = os.path.abspath(os.path.join(D, "..", "..", ".."))
ZIP_ORIG = os.path.join(ROOT, "云主机成果_出怪第11-14轮与审计_20261221.zip")
BIN = os.path.join(ROOT, "DSWS-完整开发包", "DSWS-完整开发包", "03_游戏资源",
                   "assets", "assets", "compiled", "tables.bin")
out = []


def w(s=""):
    out.append(s)
    print(s)


def load(tid):
    with open(os.path.join(BASE, "table_%d.json" % tid), encoding="utf-8") as f:
        return json.load(f)


def num(x):
    try:
        return int(x)
    except Exception:
        return None


all_t = {i: load(i) for i in range(58)}
en = all_t[4]["rows"]
en_by = {int(r["id"]): r for r in en}
pools = {int(r["id"]): r for r in all_t[17]["rows"]}
t1 = {int(r["id"]): r for r in all_t[1]["rows"]}
t2 = {int(r["id"]): r for r in all_t[2]["rows"]}
t14 = {int(r["id"]): r for r in all_t[14]["rows"]}


def link_of(v, ci):
    return v[ci] if isinstance(v, list) and len(v) > ci else None


def t17_candidates(pid):
    """返回 (valid, dead)：valid=[(tbl,item,weight)]；dead=[(tbl,item,reason)]。"""
    if pid not in pools:
        return None, [("<越界>", pid, "池号不存在")]
    valid, dead = [], []
    for l in (pools[pid].get("links") or []):
        if not (isinstance(l, list) and len(l) >= 2):
            dead.append(("<格式>", l, "links项格式异常")); continue
        tbl, item = num(l[0]), num(l[1])
        if tbl not in (1, 2, 14):
            dead.append((tbl, item, "表号不在[1,2,14]")); continue
        row = {1: t1, 2: t2, 14: t14}[tbl].get(item)
        if row is None:
            dead.append((tbl, item, "物品行缺失")); continue
        wt = num(row["values"][8 if tbl == 14 else 3])
        if wt is None or wt <= 0:
            dead.append((tbl, item, "权重<=0/空")); continue
        valid.append((tbl, item, wt))
    return valid, dead


def enemy_drop_state(r):
    v = r["values"]
    d = v[19]
    if isinstance(d, list) and len(d) >= 2 and num(d[0]) == 17:
        pid = num(d[1])
        valid, dead = t17_candidates(pid)
        return ("pool_ok" if valid else "pool_bad"), pid, valid, dead
    if isinstance(d, list) and len(d) >= 2 and num(d[0]) == -1 and num(d[1]) == -1:
        return "no_link", None, [], []
    return "odd_link", d, [], []


# ===================== V1 基础完整性 =====================
w("===== V1 基础完整性 =====")
sha = hashlib.sha256(open(BIN, "rb").read()).hexdigest()
w("tables.bin sha256 = %s" % sha)
w("  与报告声明一致(05faa640...2636eee)：%s" % (sha == "05faa640185e7f54054f8bde9c7a37023c9099d0dd199393432bbb3e26236eee"))
ids4 = sorted(en_by)
w("表4 rows=%d 唯一id=%d 连续0..407=%s" % (len(en), len(ids4), ids4 == list(range(408))))
iddup = [k for k, c in collections.Counter(int(r["id"]) for r in en).items() if c > 1]
w("表4 重复id：%s" % iddup)
wlens = collections.Counter(len(r["values"]) for r in en)
w("表4 values 长度分布：%s" % dict(wlens))
w("表17 rows=%d ids连续0..581=%s" % (len(pools), sorted(pools) == list(range(582))))
w("表19 rows=%d；表33 rows=%d；表45 rows=%d；表34 rows=%d；表46 rows=%d；表18 rows=%d"
  % (len(all_t[19]["rows"]), len(all_t[33]["rows"]), len(all_t[45]["rows"]),
     len(all_t[34]["rows"]), len(all_t[46]["rows"]), len(all_t[18]["rows"])))
w("表1 rows=%d；表2 rows=%d；表14 rows=%d" % (len(t1), len(t2), len(t14)))

# ===================== V2 经验分类 =====================
w("\n===== V2 经验分类（独立复算） =====")
zero, near, rest = [], [], []
for r in en:
    v = r["values"]; eid = int(r["id"])
    e = num(v[22]); L = num(v[2])
    boss = isinstance(v[3], list) and len(v[3]) >= 1 and num(v[3][0]) is not None and num(v[3][0]) >= 0
    rec = (eid, v[0], L, e, boss)
    if e is None or e <= 0: zero.append(rec)
    elif e == 1: near.append(rec)
    else: rest.append(rec)
w("exp<=0：%d（%s）" % (len(zero), sorted(x[0] for x in zero)))
w("exp==1：%d（其中 boss 标记=%d，非boss=%d）" % (len(near), sum(1 for x in near if x[4]), sum(1 for x in near if not x[4])))
w("  exp==1 boss id：%s" % sorted(x[0] for x in near if x[4]))
w("  exp==1 非boss 等级分布：%s" % dict(sorted(collections.Counter(x[2] for x in near if not x[4]).items())))
w("exp>1：%d；合计=%d" % (len(rest), len(zero) + len(near) + len(rest)))
nonnum = [int(r["id"]) for r in en if num(r["values"][22]) is None]
w("经验列非数值行：%s" % nonnum)
# 异常值（30L+170 残差>5 且 exp>1）
abn = []
for eid, nm, L, e, boss in rest:
    pred = 30 * L + 170
    if abs(e - pred) > 5:
        abn.append((eid, nm, L, e, pred, e - pred, boss))
w("exp>1 且 |exp-(30L+170)|>5 的行数=%d" % len(abn))
for x in abn:
    w("  eid=%-4d L=%-3s exp=%-5s 基线=%-5s 残差=%-6s boss=%-5s | %s" % (x[0], x[2], x[3], x[4], x[5], x[6], x[1]))
# 报告 3.3 提到的 62-66/118-121/372/267
w("报告3.3点名行明细：")
for eid in [342, 343, 405, 406, 372, 62, 63, 64, 65, 66, 118, 119, 120, 121, 267]:
    r = en_by[eid]; v = r["values"]
    w("  eid=%-4d L=%-3s exp=%-5s boss=%-5s | %s" % (eid, num(v[2]), num(v[22]),
      isinstance(v[3], list) and num(v[3][0]) is not None and num(v[3][0]) >= 0, v[0]))

# ===================== V3 覆盖矩阵 =====================
w("\n===== V3 掉落/金币/经验 覆盖矩阵 =====")
ch18 = collections.Counter(num(r["values"][18]) for r in en)
w("enemy[18] 掉率取值分布：%s；==0 行：%s" % (dict(sorted(ch18.items(), key=lambda x: (x[0] is None, x[0]))),
  [int(r["id"]) for r in en if num(r["values"][18]) == 0]))
ch20 = collections.Counter(num(r["values"][20]) for r in en)
ch21 = collections.Counter(num(r["values"][21]) for r in en)
w("enemy[20] 金币概率取值分布：%s" % dict(sorted(ch20.items(), key=lambda x: (x[0] is None, x[0]))))
w("enemy[21] 金币基数取值分布：%s" % dict(sorted(ch21.items(), key=lambda x: (x[0] is None, x[0]))))
coin_zero = [int(r["id"]) for r in en if num(r["values"][20]) in (0, None) or num(r["values"][21]) in (0, None)]
w("金币零掉落（[20]==0 或 [21]==0 或缺失）：%d %s" % (len(coin_zero), coin_zero))

states = {}
bad_pool_rows, nolink_rows, odd_rows, ok_pool_rows = [], [], [], []
for r in en:
    eid = int(r["id"]); v = r["values"]
    st, pid, valid, dead = enemy_drop_state(r)
    states[eid] = st
    if st == "pool_bad": bad_pool_rows.append((eid, v[0], num(v[2]), pid, dead))
    elif st == "no_link": nolink_rows.append((eid, v[0], num(v[2]), v[19]))
    elif st == "odd_link": odd_rows.append((eid, v[0], v[19]))
    else: ok_pool_rows.append(eid)
w("enemy[19] 状态：有效池=%d，空池/全死=%d，无链接[-1,-1]=%d，其它异常=%d"
  % (len(ok_pool_rows), len(bad_pool_rows), len(nolink_rows), len(odd_rows)))
w("空池/全死明细：%d" % len(bad_pool_rows))
for eid, nm, L, pid, dead in bad_pool_rows:
    w("  eid=%-4d L=%-3s pool=%-4s 池内links=%d dead=%s | %s" % (eid, L, pid, len(pools[pid].get("links") or []) if pid in pools else -1, dead[:3], nm))
w("无链接明细：%d -> %s" % (len(nolink_rows), [x[0] for x in nolink_rows]))
w("其它异常：%s" % odd_rows)

# [18]==0 但有有效池；[18]>0 但空池/无链接
c0_valid = [int(r["id"]) for r in en if num(r["values"][18]) == 0 and states[int(r["id"])] == "pool_ok"]
cpos_bad = [int(r["id"]) for r in en if (num(r["values"][18]) or 0) > 0 and states[int(r["id"])] in ("pool_bad", "no_link")]
w("[18]==0 但池有效的敌人：%d %s" % (len(c0_valid), c0_valid))
w("[18]>0 但空池/无链接的敌人：%d %s" % (len(cpos_bad), cpos_bad))
eff = [int(r["id"]) for r in en if (num(r["values"][18]) or 0) > 0 and states[int(r["id"])] == "pool_ok"]
w("有效装备/材料掉落敌人（[18]>0 且池有效）：%d / %d" % (len(eff), len(en)))
none_drop = sorted(bad_pool_rows and [x[0] for x in bad_pool_rows] or []) + sorted(x[0] for x in nolink_rows)
none_drop = sorted(set([x[0] for x in bad_pool_rows] + [x[0] for x in nolink_rows]))
w("无装备/材料掉落敌人合计（空池+无链接，去重）：%d" % len(none_drop))
byn = {}
for eid, nm, L, e, boss in zero: byn[eid] = e
w("其中 经验<=0：%d；经验==1：%d；经验>1：%d"
  % (sum(1 for i in none_drop if i in byn), sum(1 for i in none_drop if num(en_by[i]["values"][22]) == 1),
     sum(1 for i in none_drop if (num(en_by[i]["values"][22]) or 0) > 1)))
tri = [int(r["id"]) for r in en if states[int(r["id"])] in ("pool_bad", "no_link")
       and num(r["values"][22]) in (0, None)
       and (num(r["values"][20]) in (0, None) or num(r["values"][21]) in (0, None))]
w("三重交集（无池 且 经验<=0 且 金币零）：%d %s" % (len(tri), tri))

# ===================== V4 表17 全池体检 =====================
w("\n===== V4 表17 全池 links 体检 =====")
lt = collections.Counter(); llen = collections.Counter(); dead_links = []; bad_tbl = collections.Counter()
valid_pools = 0; dead_pools = []; empty_pools = []; dup_pools = []
for pid, p in sorted(pools.items()):
    ls = p.get("links") or []
    if not ls:
        empty_pools.append(pid); continue
    valid, dead = t17_candidates(pid)
    if valid: valid_pools += 1
    else: dead_pools.append((pid, dead))
    seen = set()
    for l in ls:
        tbl, item = num(l[0]), num(l[1])
        lt[tbl] += 1; llen[len(l)] += 1
        if (tbl, item) in seen: pass
        seen.add((tbl, item))
        if tbl not in (1, 2, 14): bad_tbl[tbl] += 1
    if len(seen) != len(ls): dup_pools.append(pid)
    dead_links.extend((pid, tbl, item, why) for tbl, item, why in dead)
w("links 总数=%d；表号分布=%s；link 长度分布=%s" % (sum(lt.values()), dict(sorted(lt.items())), dict(llen)))
w("池links内无效项（表号非1/2/14、物品行缺失、权重<=0）总数=%d；异常表号=%s" % (len(dead_links), dict(bad_tbl)))
for x in dead_links[:20]:
    w("  pool=%-4d link=(%s,%s) %s" % x)
w("非空且有效候选>0 的池=%d；非空但0有效候选（全死池）=%d %s" % (valid_pools, len(dead_pools), [x[0] for x in dead_pools]))
w("空池(links==[])数量=%d：%s" % (len(empty_pools), empty_pools))
w("池内重复item链接的池数=%d" % len(dup_pools))
w("抽样权重列确认：T1[3]=%(a)s(初级强化石) T1[11]=%(b)s(幸运符) T14[0].v8=%(c)s" % {
    "a": t1[3]["values"][3], "b": t1[7]["values"][3] if 7 in t1 else None, "c": t14[0]["values"][8]})
# 用铁剑示例：T2 weight
w("装备权重列 T2[65].values[3]=%s values[2](品质)=%s values[8](角色)=%s | %s"
  % (t2[65]["values"][3], t2[65]["values"][2], t2[65]["values"][8], t2[65]["values"][0]))

# 池引用来源
enemy_refs = collections.defaultdict(list)
for r in en:
    st, pid, _, _ = enemy_drop_state(r)
    if pid is not None: enemy_refs[pid].append(int(r["id"]))
stage_refs = collections.defaultdict(list)
def add_stage(tid, cols, label):
    for r in all_t[tid]["rows"]:
        v = r["values"]
        for ci in cols:
            l = link_of(v, ci)
            if isinstance(l, list) and len(l) >= 2 and num(l[0]) == 17:
                stage_refs[num(l[1])].append("%s:%d.c%d" % (label, int(r["id"]), ci))
add_stage(19, [5, 6], "T19")
add_stage(33, [7, 8], "T33")
add_stage(45, [7, 8], "T45")

# 全局扫描其它表是否也引用表17（除 4/19/33/45）
w("检查其它表引用表17（扫描 0..57 表 rows.links）：")
other17 = []
for tid in range(58):
    if tid == 17: continue
    for r in all_t[tid]["rows"]:
        for l in (r.get("links") or []):
            if isinstance(l, list) and len(l) >= 2 and num(l[0]) == 17:
                other17.append((tid, int(r["id"]), num(l[1])))
cw = collections.Counter(t for t, _, _ in other17)
w("  row.links 中首元素=17 的引用：按表计数 %s" % dict(cw))
for tid in sorted(cw):
    if tid not in (4, 19, 33, 45):
        w("    非预期表引用: table=%d 例=%s" % (tid, [x for x in other17 if x[0] == tid][:5]))

# 空池引用归属
empty_enemy = [p for p in empty_pools if p in enemy_refs]
empty_stage = [p for p in empty_pools if p in stage_refs]
empty_orphan = [p for p in empty_pools if p not in enemy_refs and p not in stage_refs]
w("31（%d）个空池归属：被enemy[19]引用=%d %s" % (len(empty_pools), len(empty_enemy), empty_enemy))
w("  ——逐空池引用：")
for p in empty_pools:
    w("    pool=%-4d enemy=%s stage=%s" % (p, enemy_refs.get(p, []), stage_refs.get(p, [])))
w("空池中；被关卡侧引用=%d %s" % (len(empty_stage), empty_stage))
w("空池中；敌人与关卡都未引用（真孤儿空池）=%d %s" % (len(empty_orphan), empty_orphan))
all_ref = set(enemy_refs) | set(stage_refs)
orphan_all = [p for p in sorted(pools) if p not in all_ref]
w("表17 全部582池中未被 enemy[19]/T19/T33/T45 引用的池=%d（前30 %s）" % (len(orphan_all), orphan_all[:30]))

# 表1/14 池内构成
pool_goods = sorted({num(l[1]) for p in pools.values() for l in (p.get("links") or []) if num(l[0]) == 1})
w("池内表1 goods=%d 行：%s" % (len(pool_goods), [(i, t1[i]["values"][0]) for i in pool_goods if i in t1]))
pool_t14 = sorted({num(l[1]) for p in pools.values() for l in (p.get("links") or []) if num(l[0]) == 14})
w("池内表14=%d 行，权重集合=%s" % (len(pool_t14), sorted({num(t14[i]["values"][8]) for i in pool_t14 if i in t14})))
w("表14 行数=%d 权重非200行=%s" % (len(t14), [i for i in t14 if num(t14[i]["values"][8]) != 200]))
w("池内表2 引用的缺失行=%d；权重<=0=%d"
  % (sum(1 for p in pools.values() for l in (p.get("links") or []) if num(l[0]) == 2 and num(l[1]) not in t2),
     sum(1 for p in pools.values() for l in (p.get("links") or []) if num(l[0]) == 2 and num(l[1]) in t2 and (num(t2[num(l[1])]["values"][3]) or 0) <= 0)))

# ===================== V5 关卡侧表19/33/45/34/46/18 =====================
w("\n===== V5 关卡侧（表19/33/45/34/46/18） =====")
t19 = all_t[19]["rows"]
valid_boss = []; nolink_boss = []; other_boss = []
for r in t19:
    v = r["values"]; rid = int(r["id"]); l = v[3]
    if isinstance(l, list) and len(l) >= 2 and num(l[0]) == 4:
        valid_boss.append((rid, num(l[1])))
    elif isinstance(l, list) and len(l) >= 2 and num(l[0]) == -1 and num(l[1]) == -1:
        nolink_boss.append(rid)
    else:
        other_boss.append((rid, l))
w("表19 共%d行：v[3] 有效enemy链接=%d；[-1,-1]=%d；其它=%s"
  % (len(t19), len(valid_boss), len(nolink_boss), other_boss))
w("  有效首领敌人id：%s" % [e for _, e in valid_boss])
missing_e = [(rid, e) for rid, e in valid_boss if e not in en_by]
w("  首领enemy链接指向不存在的表4行：%s" % missing_e)
badb = []
for rid, e in valid_boss:
    r = en_by[e]; v = r["values"]; st, pid, _, _ = enemy_drop_state(r)
    exp = num(v[22])
    if not (exp is not None and exp > 1 and st == "pool_ok"):
        badb.append((rid, e, v[0], exp, st, pid))
w("  其中 exp<=1 或 池无效 的首领：%d %s" % (len(badb), badb))
exp_le1 = [(rid, e, en_by[e]["values"][0], num(en_by[e]["values"][22])) for rid, e in valid_boss if (num(en_by[e]["values"][22]) or 0) <= 1]
w("  首领中 exp<=1：%s" % exp_le1)
w("  → 报告 4.3/1 节写“35 个首领敌人链接”：实际=%d（差异 %+d）" % (len(valid_boss), len(valid_boss) - 35))

def stage_check(tid, cols, label):
    ok, bad = 0, []
    for r in all_t[tid]["rows"]:
        v = r["values"]
        for ci in cols:
            l = link_of(v, ci)
            if not (isinstance(l, list) and len(l) >= 2 and num(l[0]) == 17):
                bad.append((int(r["id"]), ci, l, "非表17链接")); continue
            pid = num(l[1]); valid, _ = t17_candidates(pid)
            if not valid: bad.append((int(r["id"]), ci, pid, "空池/越界")); continue
            ok += 1
    w("表%d %s cols=%s：有效=%d 异常=%d %s" % (tid, label, cols, ok, len(bad), bad[:10]))
for tid, cols, lab in [(19, [5, 6], "fuben"), (33, [7, 8], "BOSSmodelfubeng"), (45, [7, 8], "MoneyModel")]:
    stage_check(tid, cols, lab)

# 表19 池内容构成（关卡侧池，看是装备/材料池还是其它）
stage_pids = sorted(set(stage_refs))
comp = []
for pid in stage_pids:
    valid, _ = t17_candidates(pid)
    tb = collections.Counter(t for t, _, _ in valid)
    comp.append((pid, len(pools[pid].get("links") or []), dict(tb)))
w("关卡侧引用的池号=%d 个；其中含表2装备候选的池=%d；仅表1（道具/材料）的池=%d %s"
  % (len(stage_pids), sum(1 for _, _, c in comp if c.get(2, 0) > 0),
     sum(1 for _, _, c in comp if c.get(2, 0) == 0), [(p, n, c) for p, n, c in comp if c.get(2, 0) == 0][:12]))

# 表34
w("表34 BOSSfubengMap：")
for r in all_t[34]["rows"]:
    v = r["values"]
    sc = num(v[0])
    if sc is None or sc < 0 or sc not in {int(x["id"]) for x in all_t[18]["rows"]}:
        w("  row=%d scene=%s weight=%s frames=%s  <-- scene异常/不在表18" % (int(r["id"]), v[0], v[1], v[2]))
w("  表34 行数=%d；scene<0 行=%s" % (len(all_t[34]["rows"]), [int(r["id"]) for r in all_t[34]["rows"] if num(r["values"][0]) is not None and num(r["values"][0]) < 0]))

# 表46
w("表46 TowerData：")
for r in all_t[46]["rows"]:
    v = r["values"]; l = v[4]
    gid = num(l[1]) if isinstance(l, list) and len(l) >= 2 else None
    gname = t1[gid]["values"][0] if gid in t1 else "<不存在>"
    w("  row=%-2d scene=%-5s goods=%s -> 表1[%s]=%s" % (int(r["id"]), v[1], l, gid, gname))

# 表18 场景->fuben
w("表18 scene->fuben 反查覆盖：")
fub_count = collections.defaultdict(list)
for r in all_t[18]["rows"]:
    v = r["values"]; sid = int(r["id"])
    cols = list(range(3, 13)) + list(range(14, 19)) + [21, 22]
    refs = []
    for ci in cols:
        l = link_of(v, ci)
        if isinstance(l, list) and len(l) >= 2 and num(l[0]) == 19:
            refs.append(num(l[1]))
    for f in refs:
        fub_count[f].append(sid)
    w("  scene=%-2d %-6s fuben(%d)=%s" % (sid, v[0], len(refs), refs))
all_fub = {int(r["id"]) for r in t19}
w("表19 fuben id 数=%d；被至少一个场景引用=%d；未被任何场景引用=%s"
  % (len(all_fub), len(set(fub_count) & all_fub), sorted(all_fub - set(fub_count))))
w("被多个场景重复引用=%s；指向不存在fuben=%s"
  % ({k: v for k, v in fub_count.items() if len(v) > 1}, sorted(set(fub_count) - all_fub)))

# ===================== V6 经验拟合复算 =====================
w("\n===== V6 经验拟合复算 =====")
recs = [(int(r["id"]), r["values"][0], num(r["values"][2]), num(r["values"][22])) for r in en]
pos = [(L, e) for _, _, L, e in recs if e is not None and e > 0 and L is not None]
w("exp>0 样本 n=%d" % len(pos))
my = statistics.mean([e for _, e in pos]); sst = sum((e - my) ** 2 for _, e in pos)
for k, f in [("5L", lambda x: 5 * x), ("10+5L", lambda x: 10 + 5 * x), ("30L+170", lambda x: 30 * x + 170), ("30L+200", lambda x: 30 * x + 200)]:
    sse = sum((e - f(L)) ** 2 for L, e in pos)
    w("  全样本 %-8s R²=%.6f SSE=%.0f" % (k, 1 - sse / sst, sse))
n = len(pos); mx = sum(L for L, _ in pos) / n; myy = sum(e for _, e in pos) / n
b = sum((L - mx) * (e - myy) for L, e in pos) / sum((L - mx) ** 2 for L, _ in pos)
a = myy - b * mx
sse = sum((e - (a + b * L)) ** 2 for L, e in pos)
w("  最小二乘 exp=%.3f+%.3fL R²=%.6f" % (a, b, 1 - sse / sst))

EXCL = {342, 343, 405, 406, 62, 63, 64, 65, 66, 118, 119, 120, 121}
clean = [(L, e) for eid, _, L, e in recs if e is not None and e > 1 and L is not None and eid not in EXCL]
my = statistics.mean([e for _, e in clean]); sstc = sum((e - my) ** 2 for _, e in clean)
w("干净样本定义：exp>1 且剔除 4 只异常值{342,343,405,406} + L51 全组 9 只{62-66,118-121}；n=%d" % len(clean))
for k, f in [("5L", lambda x: 5 * x), ("10+5L", lambda x: 10 + 5 * x), ("30L+170", lambda x: 30 * x + 170)]:
    sse = sum((e - f(L)) ** 2 for L, e in clean)
    w("  干净 %-8s R²=%.4f SSE=%.0f" % (k, 1 - sse / sstc, sse))
by = collections.defaultdict(list)
for L, e in clean: by[L].append(e)
devs = {L: (statistics.median(v), 30 * L + 170, statistics.median(v) - (30 * L + 170)) for L, v in sorted(by.items())}
w("  干净样本逐等级 median 与 30L+170 偏差：max|dev|=%s" % max(abs(d[2]) for d in devs.values()))
for L, (med, pred, dv) in devs.items():
    w("    L=%-3d n=%-3d median=%-6s 30L+170=%-5s dev=%s" % (L, len(by[L]), med, pred, dv))
# 干净样本中仍保留的残差>0样本（看是否解释“零偏差中位数”）
resid = [(eid, L, e, 30 * L + 170 - e) for eid, _, L, e in recs if e is not None and e > 1 and eid not in EXCL and e != 30 * L + 170]
w("  干净样本中 !=30L+170 的行数=%d（全为中位数抵消/加成样本）" % len(resid))
cnt = collections.Counter()
for eid, L, e, r in resid:
    cnt[(e - (30 * L + 170))] += 1
w("  干净样本残差分布(e-(30L+170))：%s" % dict(sorted(cnt.items())))

# ===================== V7 源码引用核对（原始快照 zip） =====================
w("\n===== V7 源码引用核对（原始快照 zip，未受主代理改动影响） =====")
if os.path.exists(ZIP_ORIG):
    zf = zipfile.ZipFile(ZIP_ORIG)
    names = zf.namelist()
    def zread(suffix):
        cand = [n for n in names if n.endswith(suffix)]
        return zf.read(cand[0]).decode("utf-8", "replace").splitlines() if cand else None
    checks = [
        ("03_源码_正常分支_37c7e06/domain/ground_loot_rules.gd", [(26, 39), (44, 46), (51, 66)]),
        ("03_源码_正常分支_37c7e06/presentation/combat_arena.gd", [(519, 523), (545, 556), (976, 980), (1448, 1466), (1500, 1519)]),
        ("03_源码_正常分支_37c7e06/domain/stage_rules.gd", [(113, 120), (156, 161)]),
        ("03_源码_正常分支_37c7e06/domain/boss_rush_rules.gd", [(144, 151), (165, 173)]),
        ("03_源码_正常分支_37c7e06/domain/money_stage_rules.gd", [(35, 48)]),
        ("03_源码_正常分支_37c7e06/services/save_validator.gd", [(450, 454)]),
        ("02_源码_低难度分支_eb2a3b3/domain/ground_loot_rules.gd", [(26, 36)]),
        ("02_源码_低难度分支_eb2a3b3/domain/reward_boost_rules.gd", [(8, 12), (26, 32)]),
    ]
    for suf, ranges in checks:
        lines = zread(suf)
        w("--- %s (共%d行) ---" % (suf, len(lines) if lines else -1))
        if not lines:
            w("  <zip内未找到>"); continue
        for lo, hi in ranges:
            for i in range(lo, min(hi, len(lines)) + 1):
                w("  %4d: %s" % (i, lines[i - 1]))
else:
    w("原始快照 zip 不存在：%s" % ZIP_ORIG)

# 当前工作快照被改动的文件（只报告，不修改）
w("\n当前 云主机成果_20261221 快照内 15:00 之后被改动的 domain 文件（说明报告行号以原始 zip 为准）：")
for branch in ("02_源码_低难度分支_eb2a3b3", "03_源码_正常分支_37c7e06"):
    dd = os.path.join(ROOT, "云主机成果_20261221", branch, "domain")
    for fn in sorted(os.listdir(dd)):
        p = os.path.join(dd, fn)
        if os.path.isfile(p) and os.path.getmtime(p) > 1766290800:  # 2025-12-21? use fixed threshold below
            pass
    import datetime
    for fn in sorted(os.listdir(dd)):
        p = os.path.join(dd, fn)
        if os.path.isfile(p):
            mt = datetime.datetime.fromtimestamp(os.path.getmtime(p))
            if mt >= datetime.datetime(2026, 12, 21, 15, 0):
                w("  %s/domain/%s  mtime=%s" % (branch, fn, mt.strftime("%Y-%m-%d %H:%M:%S")))

with open(os.path.join(D, "verify_out.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(out))
    f.write("\n")