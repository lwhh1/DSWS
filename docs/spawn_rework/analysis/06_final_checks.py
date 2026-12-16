# -*- coding: utf-8 -*-
"""06 收尾核查：slot 目标、n_actors 对账、hp/name 与敌人表一致性、样例导出、stage_id 缺口。"""
import json, sys, io, collections, os

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(HERE, "out_godot", "dump.json"), encoding="utf-8"))
RT = json.load(open(r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json", encoding="utf-8"))
def i(x): return int(x) if x is not None else None
t4 = {r["index"]: r for r in D["table4_enemies"]}
scenes = RT["scenes"]

print("=" * 80); print("1. slot 目标 kind / 越界"); print("=" * 80)
kinds = collections.Counter(); oob = []; nullt = 0
for s in scenes:
    for c in s["cfs"]:
        for sl in c["slots"]:
            if sl["status"] == "ok":
                kinds[sl["target_kind"]] += 1
                if sl["target_actor"] is None: nullt += 1
                elif sl["target_actor"] > s["n_actors"]: oob.append((s["scene_id"], c["actor_index"], sl["target_actor"], s["n_actors"]))
print("ok slot target_kind 分布:", dict(kinds), " null:", nullt, " 越界:", oob)

print(); print("=" * 80); print("2. n_actors vs compiled scene bin 实际 actor 数"); print("=" * 80)
bad = []
for s in scenes:
    raw = D["scenes"][str(s["scene_id"])]
    if len(raw["actors"]) != s["n_actors"]:
        bad.append((s["scene_id"], s["n_actors"], len(raw["actors"])))
print("不一致:", bad)

print(); print("=" * 80); print("3. enemy hp/name 与 tables.bin 敌人表(row4) 一致性"); print("=" * 80)
hp_same = hp_diff = name_same = name_diff = 0
diff_samples = []
for s in scenes:
    for e in s["enemies"]:
        row = t4.get(e["enemy_id"])
        if row is None:
            continue
        if i(row["hp_col12"]) == e["hp"]: hp_same += 1
        else:
            hp_diff += 1
            if len(diff_samples) < 12:
                diff_samples.append((s["scene_id"], e["actor_index"], e["name"], e["hp"], row["hp_col12"], e["enemy_id"]))
        if row["name"] == e["name"]: name_same += 1
        else: name_diff += 1
print(f"hp 一致 {hp_same} / 不一致 {hp_diff}; name 一致 {name_same} / 不一致 {name_diff}")
print("hp 不一致样例 (sid,a,name,json_hp,table_hp,eid):")
for x in diff_samples: print("  ", x)

print(); print("=" * 80); print("4. stage_id 取值缺口"); print("=" * 80)
sids = sorted({s["stage_id"] for s in scenes if s["role"] == "stage_room"})
print("stage_id 集合:", sids)
print("0..76 缺失:", [x for x in range(0, 77) if x not in sids])

print(); print("=" * 80); print("5. 特殊场景记录 s318 / s340-342"); print("=" * 80)
for sid in (318, 340, 341, 342):
    s = next(x for x in scenes if x["scene_id"] == sid)
    print(f"s{sid} role={s['role']} st={s['stage_id']} {s['stage_name']} room={s['room_index']} "
          f"nAct={s['n_actors']} nEn={s['n_enemies']} nCf={s['n_cfs']} "
          f"modes={dict(collections.Counter(e['mode'] for e in s['enemies']))}")

print(); print("=" * 80); print("6. 锚点坐标是否落在 box 内"); print("=" * 80)
out = 0
for s in scenes:
    for e in s["enemies"]:
        x1, y1, x2, y2 = e["box"]
        if not (x1 <= e["x"] <= x2 and y1 <= e["y"] <= y2): out += 1
print("敌人 (x,y) 不在自身 box 内条数:", out, "/2290")

print(); print("=" * 80); print("7. 空数组统计（场景级）"); print("=" * 80)
for key in ["enemies", "cfs", "group_edges", "mode3_edges", "excluded_edges", "non_cf_candidates", "dual_objects"]:
    empt = [s["scene_id"] for s in scenes if not s[key]]
    print(f"{key}: 空场景 {len(empt)} 个", empt[:15] if len(empt) <= 15 else f"前15={empt[:15]}")

print(); print("=" * 80); print("8. 导出精简样例 JSON"); print("=" * 80)
def slim_scene(sid, max_en=3, max_cf=2, max_edges=4):
    s = next(x for x in scenes if x["scene_id"] == sid)
    out = {k: s[k] for k in ["scene_id","role","stage_id","stage_name","room_index","tower_floor","n_actors","n_enemies","n_cfs"]}
    out["enemies"] = s["enemies"][:max_en]
    out["cfs"] = s["cfs"][:max_cf]
    out["group_edges"] = s["group_edges"][:max_edges]
    out["mode3_edges"] = s["mode3_edges"][:max_edges]
    out["excluded_edges"] = s["excluded_edges"][:max_edges]
    out["non_cf_candidates"] = s["non_cf_candidates"]
    out["dual_objects"] = s["dual_objects"]
    return out
for sid, fn in [(4, "sample_s4.json"), (306, "sample_s306_hidden.json"), (296, "sample_s296_dual.json")]:
    obj = slim_scene(sid)
    p = os.path.join(HERE, "out_godot", fn)
    json.dump(obj, open(p, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("written", p, os.path.getsize(p), "bytes")

# 9. 敌人字段 key 顺序与计数（最终版）
print(); print("=" * 80); print("9. 敌人字段 key 出现次数（全 2290）"); print("=" * 80)
kc = collections.Counter()
for s in scenes:
    for e in s["enemies"]:
        for k in e: kc[k] += 1
for k, n in kc.items(): print(f"  {k}: {n}")
print("CF 字段:")
kc2 = collections.Counter()
for s in scenes:
    for c in s["cfs"]:
        for k in c: kc2[k] += 1
for k, n in kc2.items(): print(f"  {k}: {n}")
print("scene 字段:")
kc3 = collections.Counter()
for s in scenes:
    for k in s: kc3[k] += 1
for k, n in kc3.items(): print(f"  {k}: {n}")
