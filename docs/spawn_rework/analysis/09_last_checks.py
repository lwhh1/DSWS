# -*- coding: utf-8 -*-
"""09 最后一批：actor_id 一致性、threshold/parent_kind/target_kind 分布、
5 只 CFC 隐藏的关卡、mode5 父链、CF linked_count=0 清单、每场景敌人数分布。"""
import json, sys, io, collections
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
RT = json.load(open(r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json", encoding="utf-8"))
scenes = RT["scenes"]
en = [e for s in scenes for e in s["enemies"]]

print("actor_id==actor_index:", sum(1 for e in en if e["actor_id"] == e["actor_index"]), "/", len(en))
print("actor_id 类型样例:", [e["actor_id"] for e in en[:5]])

print(); print("threshold 分布 top12:", collections.Counter(e["threshold"] for e in en).most_common(12))
print("parent_kind 分布:", collections.Counter(e["parent_kind"] for e in en).most_common(12))
print("target_kind 分布 top12:", collections.Counter(e["target_kind"] for e in en).most_common(12))
print("parent_class 分布:", collections.Counter(e["parent_class"] for e in en))
print("dead_link 分布:", collections.Counter(e["dead_link"] for e in en))
print("dead_link_class 分布:", collections.Counter(e["dead_link_class"] for e in en))
print("runtime_override 分布:", collections.Counter(e["runtime_override"] for e in en))

print(); print("=== 5 只 CFC 隐藏所在关卡 ===")
cfc5 = [(90,5),(136,12),(202,12),(306,8),(306,9)]
for sid, aid in cfc5:
    s = next(x for x in scenes if x["scene_id"] == sid)
    e = next(x for x in s["enemies"] if x["actor_index"] == aid)
    print(f"s{sid} {s['stage_name']} st{s['stage_id']} room{s['room_index']} a{aid} {e['name']} mode{e['mode']} "
          f"parent_slot={e['parent_slot_v16']} target={e['target_actor']} th={e['threshold']}")

print(); print("=== CF linked_count=0 的 CF（212 个，列前 10） ===")
z = [(s["scene_id"], c["actor_index"], c["kind"], c["rec15"], c["slot_ok_count"])
     for s in scenes for c in s["cfs"] if c["linked_count"] == 0]
print("数量:", len(z), "样例:", z[:10])

print(); print("=== 每场景敌人数分布 ===")
dist = collections.Counter(s["n_enemies"] for s in scenes)
print("min/max:", min(dist), max(dist), " 分布:", sorted(dist.items()))
print("每场景 CF 数分布:", sorted(collections.Counter(s["n_cfs"] for s in scenes).items()))

print(); print("=== mode5 80 只场景分布 ===")
m5 = collections.Counter(s["scene_id"] for s in scenes for e in s["enemies"] if e["mode"] == 5)
print("涉及场景数:", len(m5), " 每场景只数:", sorted(m5.items())[:20], "...")

print(); print("=== 18 隐藏按 role ===")
print(collections.Counter(s["role"] for s in scenes for e in s["enemies"] if e["runtime_override"] in ("hidden_orphan","dead_hidden")))

print(); print("=== 塔层 floor->scene->敌人数 ===")
for s in sorted([x for x in scenes if x["role"]=="tower_floor"], key=lambda x: x["tower_floor"]):
    print(f"floor{s['tower_floor']:>2} s{s['scene_id']:>3} nEn={s['n_enemies']:>2} nCf={s['n_cfs']}")
