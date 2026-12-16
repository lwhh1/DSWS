# -*- coding: utf-8 -*-
"""10 报告前最后取数：geometry 取值、坐标边界、target_slot 边界、stage_name 去重、
每场景 n_actors 与 bin 一致性已在 06 验证；这里补报告表格所需数字。"""
import json, sys, io, collections
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
RT = json.load(open(r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json", encoding="utf-8"))
scenes = RT["scenes"]
en = [e for s in scenes for e in s["enemies"]]
cf = [c for s in scenes for c in s["cfs"]]

print("CF geometry 取值:", collections.Counter(c["geometry"] for c in cf))
print("CF flag_word_v2:", collections.Counter(c["flag_word_v2"] for c in cf))
print("CF kind:", collections.Counter(c["kind"] for c in cf), " data_type:", collections.Counter(c["data_type"] for c in cf))
print("CF x 范围:", min(c["x"] for c in cf), max(c["x"] for c in cf), " y:", min(c["y"] for c in cf), max(c["y"] for c in cf))
print("CF box 分量 min:", [min(c["box"][i] for c in cf) for i in range(4)],
      " max:", [max(c["box"][i] for c in cf) for i in range(4)])
print("敌人 box 分量 min:", [min(e["box"][i] for e in en) for i in range(4)],
      " max:", [max(e["box"][i] for e in en) for i in range(4)])
print("target_slot min/max:", min(e["target_slot"] for e in en), max(e["target_slot"] for e in en))
print("parent_slot min/max:", min(e["parent_slot_v16"] for e in en), max(e["parent_slot_v16"] for e in en))
print("actor_index 场景内最大:", max(e["actor_index"] for e in en), " 全局最大:", max(e["actor_index"] for e in en))
print("stage_name 去重数:", len({s["stage_name"] for s in scenes}))
print("stage_room stage_name 去重:", len({s["stage_name"] for s in scenes if s["role"]=="stage_room"}))
print("tower stage_name:", collections.Counter(s["stage_name"] for s in scenes if s["role"]=="tower_floor"))
# room_index
print("room_index 分布:", collections.Counter(s["room_index"] for s in scenes if s["role"]=="stage_room"))
# 每场景 n_actors 范围
print("n_actors min/max:", min(s["n_actors"] for s in scenes), max(s["n_actors"] for s in scenes))
# 敌人 hp 分位
hs = sorted(e["hp"] for e in en)
import statistics
print("hp 中位:", statistics.median(hs), " p90:", hs[int(len(hs)*0.9)], " p99:", hs[int(len(hs)*0.99)])
# 226 场景中 stage_id 为 None 的数量
print("stage_id None:", sum(1 for s in scenes if s["stage_id"] is None))
# 塔层 floor 与 scene 映射顺序
print("tower map:", [(s["tower_floor"], s["scene_id"]) for s in sorted([x for x in scenes if x["role"]=="tower_floor"], key=lambda x:x["tower_floor"])])
# 校验：每个 scene 的 enemies actor_index 集合与 cfs 不相交
inter = 0
for s in scenes:
    a = {e["actor_index"] for e in s["enemies"]}; b = {c["actor_index"] for c in s["cfs"]}
    if a & b: inter += 1
print("enemy/cf actor_index 相交场景数:", inter)
# 校验：target_actor 引用的敌人是否都在同场景（mode3 697）
bad = 0
for s in scenes:
    ids = {e["actor_index"] for e in s["enemies"]}
    for e in s["enemies"]:
        if e["mode"] == 3 and e["target_actor"] not in ids: bad += 1
print("mode3 target 非敌人引用:", bad)
# 26 条 mode1/2 target 中 target_kind=27 的
n27 = [(s["scene_id"], e["actor_index"], e["mode"], e["target_actor"]) for s in scenes for e in s["enemies"]
       if e["mode"] in (1,2) and e["target_kind"] == 27]
print("mode1/2 且 target_kind=27:", n27)
