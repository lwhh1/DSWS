# -*- coding: utf-8 -*-
"""05 用 decoded bins 精确计算：
(1) 18 只隐藏敌人在 DSWS 现网 remaining 算法下的计数（counts_for_clear / spawn_slots）
(2) 全量 2290 敌人 counts_for_clear 分布
(3) 招财/斗神(神战)/斗神连战/教学 场景集与 226 的交集
(4) 226 场景 -> stages.bin 关卡归属
"""
import json, sys, io, collections, os

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(HERE, "out_godot", "dump.json"), encoding="utf-8"))
RT = json.load(open(r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json", encoding="utf-8"))

def i(x):
    return int(x) if x is not None else None

cfg = D["config_object_types"]
machines = {int(k): v for k, v in D["ai_machine_files"].items()}
t4 = {r["index"]: r for r in D["table4_enemies"]}
scenes_rt = {s["scene_id"]: s for s in RT["scenes"]}

def machine_name_for(v0, eid):
    definition = cfg[i(v0)]
    row = t4.get(eid)
    ai_id = i(row["ai25"]) if row and i(row["ai25"]) is not None and i(row["ai25"]) >= 0 else i(definition[1]) - 1
    m = machines.get(ai_id)
    return ai_id, (m.get("name") if m else None)

def counts_for_clear(v0, v14, v22):
    definition = cfg[i(v0)]
    row = t4.get(i(v14))
    boss_v22 = (i(v22) == 2)
    boss_row = bool(row and row["boss_flag3_0"] is not None and i(row["boss_flag3_0"]) >= 0)
    ai_id, mname = machine_name_for(v0, i(v14))
    is_boss = boss_v22 or boss_row
    regular = (i(v22) in (0, 1)) and bool(mname and mname.startswith("e"))
    cfc = is_boss or bool(mname and mname.startswith("e"))
    return {"ai_id": ai_id, "machine": mname, "boss_v22": boss_v22, "boss_row": boss_row,
            "is_boss": is_boss, "regular_for_spawn": regular, "counts_for_clear": cfc}

print("=" * 90); print("(1) 18 只隐藏敌人 × DSWS 算法"); print("=" * 90)
n_cfc = 0
for sid, s in scenes_rt.items():
    raw_actors = {i(a["id"]): a for a in D["scenes"][str(sid)]["actors"]}
    for e in s["enemies"]:
        if e["runtime_override"] in ("hidden_orphan", "dead_hidden"):
            a = raw_actors[e["actor_index"]]
            r = counts_for_clear(a["v0"], a["v14"], a["v22"])
            if r["counts_for_clear"]: n_cfc += 1
            print(f"s{sid:>3} a{e['actor_index']:>2} {e['name'][:22]:<22} v0={i(a['v0']):>3} v14={i(a['v14']):>3} "
                  f"v22={i(a['v22']):>2} ai={r['ai_id']:>2} mach={str(r['machine']):<22} "
                  f"boss={r['is_boss']!s:<5} regular={r['regular_for_spawn']!s:<5} CFC={r['counts_for_clear']}")
print(">>> 18 只中 counts_for_clear=True 的数量:", n_cfc)

print(); print("=" * 90); print("(2) 全量 2290 敌人 counts_for_clear / regular 分布"); print("=" * 90)
cnt = collections.Counter()
mach_dist = collections.Counter()
for sid, s in scenes_rt.items():
    raw_actors = {i(a["id"]): a for a in D["scenes"][str(sid)]["actors"]}
    for e in s["enemies"]:
        a = raw_actors[e["actor_index"]]
        r = counts_for_clear(a["v0"], a["v14"], a["v22"])
        cnt["cfc"] += int(r["counts_for_clear"])
        cnt["regular"] += int(r["regular_for_spawn"])
        cnt["boss"] += int(r["is_boss"])
        mach_dist[r["machine"]] += 1
print(dict(cnt))
print("机器名 top20:", mach_dist.most_common(20))
# 18 只之外的 CFC 数
print("非隐藏敌人 CFC:", cnt["cfc"] - n_cfc)

print(); print("=" * 90); print("(3) 特殊玩法场景集 ∩ 226"); print("=" * 90)
ids226 = set(scenes_rt)
# 招财 table45 values[5]
money = [i(r["values"][5]) for r in D["special_tables"]["45"]]
print("招财 MoneyStageRules 入口 scenes (table45 v5):", money, " ∩226:", sorted(set(money) & ids226))
# 斗神(神战) table34 values[0]
god = [i(r["values"][0]) for r in D["special_tables"]["34"]]
print("斗神 GodFightRules 地图入口 scenes (table34 v0):", god)
print("  ∩226:", sorted(set(god) & ids226))
print("  全部 24 张地图:", [(i(r["id"]), i(r["values"][0])) for r in D["special_tables"]["34"]])
# 斗神连战 BossRushRules SCENE=239
print("斗神连战 BossRushRules.SCENE=239 ∩226:", 239 in ids226)
boss_src = [32, 38, 44, 55, 122, 137, 95, 110, 264, 273, 74, 309, 318]
print("  连战 BOSSES 源场景 13 个 ∩226:", sorted(set(boss_src) & ids226), " 不在226:", sorted(set(boss_src) - ids226))
# 教学
train = [220, 243, 328, 332]
print("教学 TRAINING_GUIDES:", train, " ∩226:", sorted(set(train) & ids226))
print("教学出口 TRAINING_EXIT_ROOMS [222,223,330,334] ∩226:", sorted({222,223,330,334} & ids226))
# 序章
prologue = [245,246,327,331,221,244,329,333,222,223,330,334]
print("序章 PROLOGUE_SCENES ∩226:", sorted(set(prologue) & ids226))
# 枢纽
print("枢纽 s3/s6/s144 ∩226:", sorted({3,6,144} & ids226))

print(); print("=" * 90); print("(4) 226 场景 -> stages.bin 关卡归属"); print("=" * 90)
stages = D["stages"]
scene2stage = {}
for reg in stages["regions"]:
    for st in reg["stages"]:
        for room in st.get("rooms", []):
            scene2stage[i(room)] = {"stage_id": i(st["id"]), "name": st["name"], "quest_id": i(st.get("quest_id")), "region": reg["name"]}
covered = set(scene2stage) & ids226
print("226 中被 stages.bin rooms 覆盖:", len(covered), " 未覆盖:", sorted(ids226 - covered))
# 塔层
tower = stages.get("tower", {})
print("tower.floors 数:", len(tower.get("floors", [])))
tf = tower.get("floors", [])
if tf:
    print("floor 样例:", json.dumps(tf[0], ensure_ascii=False)[:300])
    tscenes = {i(f.get("scene")) for f in tf}
    print("tower floors scenes:", sorted(tscenes))
# 18 隐藏场景归属
print("18 隐藏所在场景的关卡归属:")
hidden_sids = sorted({s["scene_id"] for s in RT["scenes"] for e in s["enemies"] if e["runtime_override"] in ("hidden_orphan","dead_hidden")})
for sid in hidden_sids:
    print("  s%-3d %s" % (sid, scene2stage.get(sid, "<塔层/不在 stages rooms>")))
# 226 中 stage_id 与 stages 目录一致性
mism = []
for s in RT["scenes"]:
    if s["role"] == "stage_room":
        m = scene2stage.get(s["scene_id"])
        if not m or m["stage_id"] != s["stage_id"]:
            mism.append((s["scene_id"], s["stage_id"], s["stage_name"], m))
print("spawn_runtime stage_id 与 stages.bin 不一致:", mism)
