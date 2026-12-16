# -*- coding: utf-8 -*-
"""04 用 Godot 解码出的原始 bin 数据复核：
- 226 场景 scene.flags 分布
- 每场景 definition[4]==4 的原始 actor 数 vs spawn_runtime n_enemies
- 18 只隐藏敌人在 DSWS 现网算法下是否计入 remaining（counts_for_clear / spawn_slots）
- 26 个 mode1/2 带 target_slot 的记录
"""
import json, sys, io, collections, os

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
HERE = os.path.dirname(os.path.abspath(__file__))
DUMP = json.load(open(os.path.join(HERE, "out_godot", "dump.json"), encoding="utf-8"))
RT = json.load(open(r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json", encoding="utf-8"))

def i(x):
    return int(x) if x is not None else None

scenes_rt = {s["scene_id"]: s for s in RT["scenes"]}
print("=" * 80); print("A. 226 场景 scene.flags（来自 compiled/scenes/<id>.bin 顶层 flags）"); print("=" * 80)
flags226 = collections.Counter()
flag_bad = []
for sid, s in scenes_rt.items():
    f = DUMP["scene_flags_all"].get(str(sid))
    flags226[f] += 1
    if f != 4.0:
        flag_bad.append((sid, s["stage_name"], f))
print("226 场景 flags 分布:", dict(flags226))
print("非 4 的场景:", flag_bad)
print("全部 347 个 bin flags 分布:", dict(collections.Counter(DUMP["scene_flags_all"].values())))
non4_all = [(sid, f) for sid, f in DUMP["scene_flags_all"].items() if f != 4.0]
print("全库非4场景:", sorted(non4_all, key=lambda x: int(x[0])))

print(); print("=" * 80); print("B. 原始 actor 中 definition[4]==4 计数 vs n_enemies"); print("=" * 80)
cfg = DUMP["config_object_types"]
def cat4(type_id):
    if type_id is None or type_id >= len(cfg): return None
    return i(cfg[type_id][4])
mismatch = []
total_raw_dt4 = 0
for sid, s in scenes_rt.items():
    raw = DUMP["scenes"][str(sid)]
    n4 = 0
    for a in raw["actors"]:
        if cat4(i(a["v0"])) == 4:
            n4 += 1
    total_raw_dt4 += n4
    if n4 != s["n_enemies"]:
        mismatch.append((sid, s["stage_name"], n4, s["n_enemies"]))
print("226 场景原始 dt4 actor 合计:", total_raw_dt4, " spawn_runtime enemies 合计:", sum(s["n_enemies"] for s in scenes_rt.values()))
print("不一致场景数:", len(mismatch), mismatch[:20])

print(); print("=" * 80); print("C. 18 只隐藏敌人 × DSWS 现网 remaining 算法"); print("=" * 80)
# DSWS 算法（combat_arena.gd:363-394, 501-541; stage_rules.gd:117-134）
# 1) 初始循环：definition[4]==4 且 v[14]>=0；若 actor 在 spawn_slots(queued) 则跳过（改由 _spawn_total 预计数）
# 2) 否则 _add_enemy；counts_for_clear = boss_actor(v22==2 or enemy_row[3][0]>=0) or machine.name startswith "e"
# 3) queued 敌人：remaining += _spawn_slots.size()*amount（stage 有 spawn_options 且为普通怪）
t4 = {r["index"]: r for r in DUMP["table4_enemies"]}
# ai 机器名待补；先输出不依赖 ai 的部分
hidden_rows = []
for sid, s in scenes_rt.items():
    raw_actors = {i(a["id"]): a for a in DUMP["scenes"][str(sid)]["actors"]}
    for e in s["enemies"]:
        if e["runtime_override"] in ("hidden_orphan", "dead_hidden"):
            a = raw_actors.get(e["actor_index"])
            row = t4.get(i(a["v14"])) if a else None
            boss_v22 = (i(a["v22"]) == 2) if a else None
            boss_row = (row["boss_flag3_0"] is not None and i(row["boss_flag3_0"]) >= 0) if row else None
            hidden_rows.append({
                "sid": sid, "name": s["stage_name"], "aid": e["actor_index"], "enemy_name": e["name"],
                "eid": e["enemy_id"], "v14": i(a["v14"]) if a else None, "v22": i(a["v22"]) if a else None,
                "v2": i(a["v2"]) if a else None, "v18": i(a["v18"]) if a else None,
                "v20": i(a["v20"]) if a else None, "v21": i(a["v21"]) if a else None,
                "v16": i(a["v16"]) if a else None, "boss_v22": boss_v22, "boss_row3": boss_row,
                "row_name": row["name"] if row else None, "ai25": row["ai25"] if row else None,
                "override": e["runtime_override"], "dlclass": e["dead_link_class"],
            })
for r in hidden_rows:
    print(r)

print(); print("=" * 80); print("D. mode1/mode2 但 target_slot>=0 的 26 条"); print("=" * 80)
for s in RT["scenes"]:
    for e in s["enemies"]:
        if e["mode"] in (1, 2) and e["target_slot"] >= 0:
            print(f"s{s['scene_id']} a{e['actor_index']} mode={e['mode']} {e['name']} target_slot={e['target_slot']} target_actor={e['target_actor']} target_kind={e['target_kind']} th={e['threshold']}")

print(); print("=" * 80); print("E. mode3 target_kind 分布"); print("=" * 80)
c = collections.Counter()
for s in RT["scenes"]:
    for e in s["enemies"]:
        if e["mode"] == 3:
            c[e["target_kind"]] += 1
print(dict(c))
# target 不是敌人的 mode3
enemy_idx = {(s["scene_id"], e["actor_index"]) for s in RT["scenes"] for e in s["enemies"]}
for s in RT["scenes"]:
    emap = {e["actor_index"]: e for e in s["enemies"]}
    for e in s["enemies"]:
        if e["mode"] == 3 and e["target_actor"] is not None and e["target_actor"] not in emap:
            print("target 非敌人:", s["scene_id"], e["actor_index"], e["name"], "target=", e["target_actor"], "kind=", e["target_kind"])

print(); print("=" * 80); print("F. flag_word_v2=15 与 =0 记录"); print("=" * 80)
for s in RT["scenes"]:
    for e in s["enemies"]:
        if e["flag_word_v2"] in (0, 15):
            print(f"s{s['scene_id']} {s['stage_name']} a{e['actor_index']} {e['name']} flag={e['flag_word_v2']} mode={e['mode']} ov={e['runtime_override']}")
