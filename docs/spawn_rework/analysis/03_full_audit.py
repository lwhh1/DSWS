# -*- coding: utf-8 -*-
"""03 全量审计：分类/交叉表/18隐藏/引用完整性/异常值/关键词场景/与 counts 块对账。
只读 spawn_runtime.json；输出 stdout + out_03_*.csv/json 到 scripts 目录。"""
import json, sys, io, collections, csv, os

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
HERE = os.path.dirname(os.path.abspath(__file__))
PATH = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json"
d = json.load(open(PATH, encoding="utf-8"))
scenes = d["scenes"]
OUT = []
def p(*a):
    s = " ".join(str(x) for x in a)
    print(s)
    OUT.append(s)

# ---------- 0. 基本 ----------
p("=" * 80); p("0. 基本计数"); p("=" * 80)
p("scenes 总数:", len(scenes))
roles = collections.Counter(s["role"] for s in scenes)
p("role 分布:", dict(roles))
p("scene_id 唯一:", len({s["scene_id"] for s in scenes}) == len(scenes),
  " min/max:", min(s["scene_id"] for s in scenes), max(s["scene_id"] for s in scenes))
ids = sorted(s["scene_id"] for s in scenes)
p("scene_id 列表:", ids)
p("scene_id 缺失(0..max 内):", [i for i in range(ids[0], ids[-1]+1) if i not in set(ids)])

# ---------- 1. 与 counts 块对账 ----------
p(); p("=" * 80); p("1. 与顶层 counts 块对账"); p("=" * 80)
def agg(role):
    ss = [s for s in scenes if s["role"] == role]
    en = [e for s in ss for e in s["enemies"]]
    cf = [c for s in ss for c in s["cfs"]]
    return ss, en, cf
for role, key in [("stage_room", "stage_room"), ("tower_floor", "tower")]:
    ss, en, cf = agg(role)
    modes = collections.Counter(e["mode"] for e in en)
    rec = collections.Counter(c["rec15"] for c in cf)
    dl = collections.Counter(e["dead_link_class"] for e in en if e["dead_link"])
    ov = collections.Counter(e["runtime_override"] for e in en)
    ge = sum(len(s["group_edges"]) for s in ss)
    me = sum(len(s["mode3_edges"]) for s in ss)
    ex = sum(len(s["excluded_edges"]) for s in ss)
    ncf = sum(len(s["non_cf_candidates"]) for s in ss)
    dual = sum(len(s["dual_objects"]) for s in ss)
    actors = sum(s["n_actors"] for s in ss)
    slot_ok = sum(c["slot_ok_count"] for c in cf)
    cfs_slot = sum(1 for c in cf if c["slot_ok_count"] > 0)
    p(f"[{role}] scenes={len(ss)} n_actors合计={actors} enemies={len(en)} "
      f"modes={dict(sorted(modes.items()))} cfs={len(cf)} rec15={dict(rec)} "
      f"cfs_with_slot={cfs_slot} slot_ok={slot_ok}")
    p(f"   dead_link_class={dict(dl)} override={dict(ov)} group={ge} mode3={me} excluded={ex} ncf={ncf} dual={dual}")
    # 与 counts 块比对
    cb = d["counts"][key]
    checks = [
        ("scenes", len(ss), cb["scenes"]), ("actors", actors, cb["actors"]),
        ("enemies", len(en), cb["enemies"]), ("real_cfs", len(cf), cb["real_cfs"]),
        ("group_edges", ge, cb["group_edges"]), ("mode3_edges", me, cb["mode3_edges"]),
        ("excluded_edges", ex, cb["excluded_edges"]), ("non_cf", ncf, cb["non_cf_candidates"]),
        ("dual", dual, cb["dual_objects"]), ("slot_ok", slot_ok, cb["slot_ok"]),
        ("cfs_with_slot", cfs_slot, cb["cfs_with_slot"]),
    ]
    for name, actual, claimed in checks:
        p(f"   {'OK ' if actual==claimed else 'MISMATCH'} {name}: 实算={actual} counts块={claimed}")
    for m, mk in [(1,"m1"),(2,"m2"),(3,"m3"),(5,"m5")]:
        p(f"   {'OK ' if modes[m]==cb['modes'][mk] else 'MISMATCH'} mode {mk}: {modes[m]} vs {cb['modes'][mk]}")
    for r in (0,1):
        p(f"   {'OK ' if rec[r]==cb['rec15'][str(r)] else 'MISMATCH'} rec15={r}: {rec[r]} vs {cb['rec15'][str(r)]}")
    for cls in ["orphan_rec16_neg1","dual_gated","door_parent_orphan"]:
        claimed = cb["dead_link_class"].get(cls, 0)
        p(f"   {'OK ' if dl[cls]==claimed else 'MISMATCH'} dl {cls}: {dl[cls]} vs {claimed}")

# all
all_en = [e for s in scenes for e in s["enemies"]]
all_cf = [c for s in scenes for c in s["cfs"]]
p("ALL 实算: scenes=%d actors=%d enemies=%d cfs=%d ; counts.all=%s" % (
    len(scenes), sum(s["n_actors"] for s in scenes), len(all_en), len(all_cf), d["counts"]["all"]))

# ---------- 2. 场景级字段一致性 ----------
p(); p("=" * 80); p("2. 场景字段自洽（n_enemies/n_cfs 与数组长度；n_actors 与 actor_index 上限）"); p("=" * 80)
bad = []
for s in scenes:
    if s["n_enemies"] != len(s["enemies"]): bad.append((s["scene_id"], "n_enemies", s["n_enemies"], len(s["enemies"])))
    if s["n_cfs"] != len(s["cfs"]): bad.append((s["scene_id"], "n_cfs", s["n_cfs"], len(s["cfs"])))
    maxidx = max([e["actor_index"] for e in s["enemies"]] + [c["actor_index"] for c in s["cfs"]] + [0])
    if maxidx > s["n_actors"]: bad.append((s["scene_id"], "actor_index>n_actors", maxidx, s["n_actors"]))
p("不一致条数:", len(bad), bad[:20])

# ---------- 3. stage/tower 分类 ----------
p(); p("=" * 80); p("3. stage_room / tower_floor 分类"); p("=" * 80)
st = [s for s in scenes if s["role"] == "stage_room"]
tw = [s for s in scenes if s["role"] == "tower_floor"]
p("stage_room: stage_id 非空数 =", sum(1 for s in st if s["stage_id"] is not None),
  " room_index 分布:", dict(sorted(collections.Counter(s["room_index"] for s in st).items())))
p("stage_id 取值数:", len({s["stage_id"] for s in st}), " min/max:", min(s["stage_id"] for s in st), max(s["stage_id"] for s in st))
# (stage_id, room_index) 重复
pair = collections.Counter((s["stage_id"], s["room_index"]) for s in st)
dups = {k: v for k, v in pair.items() if v > 1}
p("(stage_id,room_index) 重复:", dups)
# stage_name 与 stage_id 一致性
name_by_stage = collections.defaultdict(set)
for s in st: name_by_stage[s["stage_id"]].add(s["stage_name"])
multi = {k: v for k, v in name_by_stage.items() if len(v) > 1}
p("同一 stage_id 对应多个 stage_name:", multi)
p("tower: floor 1..27 唯一:", sorted(s["tower_floor"] for s in tw) == list(range(1, 28)))
p("tower stage_id 全 null:", all(s["stage_id"] is None for s in tw), " room_index 全 0:", all(s["room_index"] == 0 for s in tw))
p("tower floor->scene:", {s["tower_floor"]: s["scene_id"] for s in sorted(tw, key=lambda x: x["tower_floor"])})
# 塔层场景是否也在 stage_room（不可能，role 互斥）
p("role 互斥检查: stage_id null 但 role=stage_room:", [s["scene_id"] for s in st if s["stage_id"] is None])

# ---------- 4. 敌人字段交叉表 ----------
p(); p("=" * 80); p("4. 敌人交叉表"); p("=" * 80)
p("mode x parent_class:")
ct = collections.Counter((e["mode"], e["parent_class"]) for e in all_en)
for m in (1,2,3,5):
    p("  mode", m, {pc: ct[(m,pc)] for pc in ["real_cf","dual","other",None]})
p("mode x target_actor 非空:")
for m in (1,2,3,5):
    es = [e for e in all_en if e["mode"] == m]
    p("  mode", m, "n=", len(es), "target非空=", sum(1 for e in es if e["target_actor"] is not None),
      "target_slot>=0=", sum(1 for e in es if e["target_slot"] >= 0),
      "threshold==0=", sum(1 for e in es if e["threshold"] == 0))
p("parent_slot_v16==-1 按 mode/override:")
for m in (1,2,3,5):
    es = [e for e in all_en if e["mode"] == m and e["parent_slot_v16"] == -1]
    p("  mode", m, "slot=-1:", len(es), dict(collections.Counter(e["runtime_override"] for e in es)))
p("flag_word_v2 x mode:")
ct2 = collections.Counter((e["flag_word_v2"], e["mode"]) for e in all_en)
for f in sorted({e["flag_word_v2"] for e in all_en}):
    p("  flag", f, {m: ct2[(f,m)] for m in (1,2,3,5)})
p("flag_word_v2 x override:")
ct3 = collections.Counter((e["flag_word_v2"], e["runtime_override"]) for e in all_en)
for f in sorted({e["flag_word_v2"] for e in all_en}):
    p("  flag", f, {o: ct3[(f,o)] for o in ["none","hidden_orphan","dual_gated","dead_hidden"]})
no_bit3 = [(s["scene_id"], e["actor_index"], e["name"], e["flag_word_v2"], e["runtime_override"], e["mode"])
           for s in scenes for e in s["enemies"] if not (e["flag_word_v2"] & 8)]
p("bit3(0x8) 置位:", sum(1 for e in all_en if e["flag_word_v2"] & 8), " 未置位:", no_bit3)

# ---------- 5. 18 只隐藏全清单 ----------
p(); p("=" * 80); p("5. 18 只默认永久隐藏（hidden_orphan 16 + dead_hidden 2）全清单"); p("=" * 80)
hidden = [e for s in scenes for e in s["enemies"] if e["runtime_override"] in ("hidden_orphan", "dead_hidden")]
p("总数:", len(hidden), " 分类:", dict(collections.Counter(e["runtime_override"] for e in hidden)))
for s in scenes:
    for e in s["enemies"]:
        if e["runtime_override"] in ("hidden_orphan", "dead_hidden"):
            p(f"  s{s['scene_id']:>3} [{s['role'][:5]}] {s['stage_name']} a{e['actor_index']:>2} "
              f"kind={e['kind']:>3} eid={e['enemy_id']:>3} {e['name']} hp={e['hp']} mode={e['mode']} "
              f"th={e['threshold']} tgtSlot={e['target_slot']} tgt={e['target_actor']} "
              f"pSlot={e['parent_slot_v16']} pAct={e['parent_actor']} pKind={e['parent_kind']} "
              f"pClass={e['parent_class']} flag={e['flag_word_v2']} dlClass={e['dead_link_class']} "
              f"ov={e['runtime_override']} xy=({e['x']},{e['y']})")
# 16 orphan 分布场景
p("hidden_orphan 场景分布:", dict(collections.Counter(
    (s["scene_id"], s["stage_name"]) for s in scenes for e in s["enemies"] if e["runtime_override"]=="hidden_orphan")))
p("dead_hidden 场景分布:", dict(collections.Counter(
    (s["scene_id"], s["stage_name"]) for s in scenes for e in s["enemies"] if e["runtime_override"]=="dead_hidden")))
# 5 dual_gated 也列出（对照，不是永久隐藏）
p("dual_gated 5 只（对照：条件显形，非永久隐藏）:")
for s in scenes:
    for e in s["enemies"]:
        if e["runtime_override"] == "dual_gated":
            p(f"  s{s['scene_id']} {s['stage_name']} a{e['actor_index']} {e['name']} mode={e['mode']} th={e['threshold']} "
              f"tgt={e['target_actor']} pAct={e['parent_actor']} pClass={e['parent_class']} flag={e['flag_word_v2']}")

# ---------- 6. 引用完整性 ----------
p(); p("=" * 80); p("6. 引用完整性 / 重复 id / 缺失引用"); p("=" * 80)
issues = []
for s in scenes:
    sid = s["scene_id"]
    en = {e["actor_index"]: e for e in s["enemies"]}
    cf = {c["actor_index"]: c for c in s["cfs"]}
    ncf = {c["actor_index"]: c for c in s["non_cf_candidates"]}
    dual = {c["actor_index"]: c for c in s["dual_objects"]}
    allactors = set(en) | set(cf) | set(ncf)
    # 6.1 敌人 actor_index 重复
    if len(en) != len(s["enemies"]):
        issues.append((sid, "enemy actor_index 重复"))
    # 6.2 敌人与 CF 同号
    overlap = set(en) & set(cf)
    if overlap: issues.append((sid, "enemy/cf actor_index 冲突", overlap))
    # 6.3 group_edges
    for g in s["group_edges"]:
        if g["child"] not in en: issues.append((sid, "group child 不在 enemies", g))
        if g["parent_cf"] not in cf: issues.append((sid, "group parent 不在 cfs", g))
        if g["child"] in en and en[g["child"]]["mode"] != g["mode"]:
            issues.append((sid, "group mode 与 enemy.mode 不符", g["child"], g["mode"], en[g["child"]]["mode"]))
    # 6.4 mode3_edges
    for g in s["mode3_edges"]:
        if g["child"] not in en: issues.append((sid, "m3 child 不在 enemies", g))
        if g["parent_cf"] not in cf: issues.append((sid, "m3 parent 不在 cfs", g))
        if g["target"] not in allactors: issues.append((sid, "m3 target 不在场景 actor 集", g["target"]))
        if g["child"] in en and en[g["child"]]["mode"] != 3:
            issues.append((sid, "m3 edge child 非 mode3", g["child"], en[g["child"]]["mode"]))
    # 6.5 excluded
    for g in s["excluded_edges"]:
        if g["child"] not in en: issues.append((sid, "excluded child 不在 enemies", g))
    # 6.6 CF linked_children 与 enemy.parent_slot_v16 双向一致
    for c in s["cfs"]:
        expect = sorted(e["actor_index"] for e in s["enemies"] if e["parent_slot_v16"] == c["actor_index"])
        got = sorted(c["linked_children"])
        if expect != got:
            issues.append((sid, "linked_children 不一致 cf", c["actor_index"], "expect", expect, "got", got))
        if c["linked_count"] != len(c["linked_children"]):
            issues.append((sid, "linked_count 不符", c["actor_index"]))
    # 6.7 slots
    for c in s["cfs"]:
        for sl in c["slots"]:
            if sl["status"] == "ok":
                if sl["raw"] <= 0: issues.append((sid, "slot ok 但 raw<=0", c["actor_index"], sl))
                if sl["target_actor"] is None: issues.append((sid, "slot ok 但 target null", c["actor_index"], sl))
                elif sl["target_actor"] not in allactors: issues.append((sid, "slot target 不在场景", sl["target_actor"]))
            elif sl["status"] == "empty":
                if sl["raw"] > 0: issues.append((sid, "slot empty 但 raw>0", c["actor_index"], sl))
            else:
                issues.append((sid, "slot 异常 status", sl))
        if c["slot_ok_count"] != sum(1 for x in c["slots"] if x["status"] == "ok"):
            issues.append((sid, "slot_ok_count 不符", c["actor_index"]))
    # 6.8 enemy parent/target 解析一致性
    for e in s["enemies"]:
        if e["parent_slot_v16"] >= 0:
            if e["parent_actor"] != e["parent_slot_v16"]:
                issues.append((sid, "parent_actor != parent_slot", e["actor_index"]))
            if e["parent_class"] == "real_cf" and e["parent_actor"] not in cf:
                issues.append((sid, "parent_class real_cf 但不在 cfs", e["actor_index"]))
            if e["parent_class"] == "dual" and e["parent_actor"] not in dual:
                issues.append((sid, "parent_class dual 但不在 dual_objects", e["actor_index"]))
        else:
            if e["parent_actor"] is not None or e["parent_class"] is not None:
                issues.append((sid, "slot=-1 但 parent 非空", e["actor_index"]))
        if e["target_slot"] >= 0:
            if e["target_actor"] is None:
                issues.append((sid, "target_slot>=0 但 target_actor null", e["actor_index"], e["target_slot"]))
            elif e["target_actor"] != e["target_slot"]:
                issues.append((sid, "target_actor != target_slot", e["actor_index"]))
        else:
            if e["target_actor"] is not None:
                issues.append((sid, "target_slot=-1 但 target 非空", e["actor_index"]))
p("引用/一致性问题总数:", len(issues))
for x in issues[:60]: p("  ISSUE", x)

# 6.9 跨场景重复 (scene_id, actor_index) 已在场景内；enemy_id 跨场重复是正常的
p("enemy_id 跨场景出现: 不同 enemy_id 数 =", len({e["enemy_id"] for e in all_en}),
  " 其中 enemy_id=0 的敌人:", sum(1 for e in all_en if e["enemy_id"] == 0))
p("kind 取值数:", len({e["kind"] for e in all_en}), " enemy_id 取值数:", len({e["enemy_id"] for e in all_en}))

# ---------- 7. 异常值 ----------
p(); p("=" * 80); p("7. 异常值 / 边界"); p("=" * 80)
p("HP top10:")
for e in sorted(all_en, key=lambda x: -x["hp"])[:10]:
    p(f"  s{next(s['scene_id'] for s in scenes if e in s['enemies'])} a{e['actor_index']} {e['name']} hp={e['hp']} mode={e['mode']} eid={e['enemy_id']}")
p("HP bottom10:")
for e in sorted(all_en, key=lambda x: x["hp"])[:10]:
    p(f"  s{next(s['scene_id'] for s in scenes if e in s['enemies'])} a{e['actor_index']} {e['name']} hp={e['hp']} mode={e['mode']}")
# mode3 threshold 与目标 hp 关系（目标为敌人时）
rel = collections.Counter()
for s in scenes:
    emap = {e["actor_index"]: e for e in s["enemies"]}
    for e in s["enemies"]:
        if e["mode"] == 3 and e["target_actor"] in emap:
            t = emap[e["target_actor"]]
            if e["threshold"] == 0: rel["th=0(目标死亡)"] += 1
            elif e["threshold"] <= t["hp"]: rel["th<=目标hp"] += 1
            else: rel["th>目标hp"] += 1
p("mode3 阈值 vs 目标敌人 HP:", dict(rel))
# 坐标/box 越界
p("敌人 x 范围:", min(e["x"] for e in all_en), max(e["x"] for e in all_en),
  " y:", min(e["y"] for e in all_en), max(e["y"] for e in all_en))
negbox = [(s["scene_id"], e["actor_index"], e["box"]) for s in scenes for e in s["enemies"]
          if min(e["box"][:2]) < 0 or e["box"][2] > 1280 or e["box"][3] > 720]
p("敌人 box 含负坐标或超出 1280x720 的条数:", len(negbox), " 样例:", negbox[:5])
cfbox = [(s["scene_id"], c["actor_index"], c["box"]) for s in scenes for c in s["cfs"]
         if min(c["box"][:2]) < 0 or c["box"][2] > 1280 or c["box"][3] > 720]
p("CF box 含负坐标或超出 1280x720 的条数:", len(cfbox), " 样例:", cfbox[:5])
# 空结构
p("enemies 为空的场景:", [s["scene_id"] for s in scenes if not s["enemies"]])
p("cfs 为空的场景:", [s["scene_id"] for s in scenes if not s["cfs"]])
p("group_edges 为空的场景数:", sum(1 for s in scenes if not s["group_edges"]))
p("mode3_edges 为空的场景数:", sum(1 for s in scenes if not s["mode3_edges"]))
p("excluded_edges 非空场景:", [(s["scene_id"], len(s["excluded_edges"])) for s in scenes if s["excluded_edges"]])
p("non_cf 非空场景:", [(s["scene_id"], [x["actor_index"] for x in s["non_cf_candidates"]]) for s in scenes if s["non_cf_candidates"]])
p("dual 非空场景:", [(s["scene_id"], [x["actor_index"] for x in s["dual_objects"]]) for s in scenes if s["dual_objects"]])

# ---------- 8. 关键词场景 ----------
p(); p("=" * 80); p("8. 特殊玩法关键词（stage_name 扫描）"); p("=" * 80)
kws = ["招财", "斗神", "教学", "连战", "仙魔", "避敌", "双鬼", "聚宝", "挑战", "镇妖塔", "试炼", "副本", "BOSS", "boss"]
for kw in kws:
    hits = []
    for s in scenes:
        if kw in (s["stage_name"] or ""):
            hits.append((s["scene_id"], s["stage_id"], s["stage_name"], s["role"], s["room_index"]))
    p(f"关键词 {kw!r}: {len(hits)} 场景")
    for h in hits[:40]: p("   ", h)
# 全部 stage_name 去重清单（供人工核对）
p("全部 stage_name 去重 (%d 个):" % len({s["stage_name"] for s in scenes}))
for nm, n in sorted(collections.Counter(s["stage_name"] for s in scenes).items(), key=lambda x: -x[1]):
    p(f"   {n:3d}x {nm}")

# ---------- 9. 场景级 CSV ----------
csv_path = os.path.join(HERE, "out_03_scenes.csv")
with open(csv_path, "w", encoding="utf-8-sig", newline="") as f:
    w = csv.writer(f)
    w.writerow(["scene_id","role","stage_id","stage_name","room_index","tower_floor","n_actors","n_enemies","n_cfs",
                "m1","m2","m3","m5","cf_rec15_0","cf_rec15_1","slot_ok","cfs_with_slot",
                "group_edges","mode3_edges","excluded","hidden_orphan","dead_hidden","dual_gated","dead_link_total",
                "non_cf","dual"])
    for s in scenes:
        mc = collections.Counter(e["mode"] for e in s["enemies"])
        rc = collections.Counter(c["rec15"] for c in s["cfs"])
        ov = collections.Counter(e["runtime_override"] for e in s["enemies"])
        w.writerow([s["scene_id"], s["role"], s["stage_id"], s["stage_name"], s["room_index"], s["tower_floor"],
                    s["n_actors"], s["n_enemies"], s["n_cfs"], mc[1], mc[2], mc[3], mc[5],
                    rc[0], rc[1], sum(c["slot_ok_count"] for c in s["cfs"]),
                    sum(1 for c in s["cfs"] if c["slot_ok_count"] > 0),
                    len(s["group_edges"]), len(s["mode3_edges"]), len(s["excluded_edges"]),
                    ov["hidden_orphan"], ov["dead_hidden"], ov["dual_gated"],
                    sum(1 for e in s["enemies"] if e["dead_link"]),
                    len(s["non_cf_candidates"]), len(s["dual_objects"])])
p("CSV 已写:", csv_path)

with open(os.path.join(HERE, "out_03_report.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(OUT))
p("报告已写: out_03_report.txt")
