# -*- coding: utf-8 -*-
"""07 HP 差异全量 + 非4 flags 场景归属 + 倍率/选项来源核查。"""
import json, sys, io, os, collections
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
HERE = os.path.dirname(os.path.abspath(__file__))
D = json.load(open(os.path.join(HERE, "out_godot", "dump.json"), encoding="utf-8"))
RT = json.load(open(r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json", encoding="utf-8"))
t4 = {r["index"]: r for r in D["table4_enemies"]}

print("=== 30 个 hp 不一致全量 ===")
n = 0
for s in RT["scenes"]:
    for e in s["enemies"]:
        row = t4.get(e["enemy_id"])
        if row and int(row["hp_col12"]) != e["hp"]:
            n += 1
            print(f"s{s['scene_id']} a{e['actor_index']} {e['name']} json={e['hp']} table={int(row['hp_col12'])} "
                  f"eid={e['enemy_id']} stage={s['stage_id']} {s['stage_name']} mode={e['mode']}")
print("合计", n)

print(); print("=== 非4 flags 场景在 stages.bin 的角色 ===")
st = D["stages"]
loc = {}
for reg in st["regions"]:
    for x in reg["stages"]:
        for r in x.get("rooms", []):
            loc[int(r)] = ("room", x["id"], x["name"], reg["name"])
        es = int(x.get("entry_scene", -1))
        if es >= 0:
            loc.setdefault(es, ("entry", x["id"], x["name"], reg["name"]))
for f in st["tower"]["floors"]:
    loc[int(f["scene"])] = ("tower", f["floor"], "镇妖塔", "塔")
for sid in [0, 1, 2, 3, 5, 6, 7, 8, 144, 335, 336]:
    print(sid, "flags=", D["scene_flags_all"][str(sid)], loc.get(sid, "<不在 stages>"))

print(); print("=== 226 内 flags 复核 ===")
print(collections.Counter(D["scene_flags_all"][str(s["scene_id"])] for s in RT["scenes"]))

print(); print("=== 敌人 kind 分布 top20（JSON） ===")
kc = collections.Counter(e["kind"] for s in RT["scenes"] for e in s["enemies"])
print(kc.most_common(20))
print("kind 取值总数:", len(kc))
print(); print("=== enemy_id 分布 top15 ===")
ic = collections.Counter(e["enemy_id"] for s in RT["scenes"] for e in s["enemies"])
print(ic.most_common(15))
print("enemy_id 取值总数:", len(ic), " 最大:", max(ic))
print(); print("=== name 分布 top15 ===")
nc = collections.Counter(e["name"] for s in RT["scenes"] for e in s["enemies"])
print(nc.most_common(15))
