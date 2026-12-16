# -*- coding: utf-8 -*-
"""02 字段级统计：enemies/cfs/edges 全 key 出现次数、类型、取值域分布。"""
import json, sys, io, collections, statistics

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
PATH = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json"
data = json.load(open(PATH, encoding="utf-8"))
scenes = data["scenes"]

def union_stats(items, label):
    print("=" * 78)
    print(f"{label}: n={len(items)}")
    print("=" * 78)
    keys = collections.Counter()
    types = collections.defaultdict(collections.Counter)
    vals = collections.defaultdict(collections.Counter)
    for it in items:
        for k, v in it.items():
            keys[k] += 1
            t = type(v).__name__ if v is not None else "null"
            types[k][t] += 1
            if isinstance(v, (int, float, bool, str)) or v is None:
                vals[k][repr(v) if not isinstance(v, str) else v[:60]] += 1
            elif isinstance(v, list):
                vals[k][f"<list len={len(v)}>"] += 1
            elif isinstance(v, dict):
                vals[k][f"<dict keys={list(v.keys())}>"] += 1
    for k in sorted(keys):
        print(f"\n## {k}  present={keys[k]}/{len(items)}  types={dict(types[k])}")
        c = vals[k]
        if len(c) <= 25:
            for val, n in c.most_common(25):
                print(f"    {val!r:>40} x{n}")
        else:
            for val, n in c.most_common(15):
                print(f"    {val!r:>40} x{n}")
            print(f"    ... 另有 {len(c)-15} 种取值")

enemies, cfs, ge, me, ex, ncf, dual = [], [], [], [], [], [], []
for sc in scenes:
    enemies += sc["enemies"]
    cfs += sc["cfs"]
    ge += sc["group_edges"]
    me += sc["mode3_edges"]
    ex += sc["excluded_edges"]
    ncf += sc["non_cf_candidates"]
    dual += sc["dual_objects"]

union_stats(enemies, "ENEMIES 全量")
union_stats(cfs, "CFS 全量")
union_stats(ge, "GROUP_EDGES")
union_stats(me, "MODE3_EDGES")
union_stats(ex, "EXCLUDED_EDGES")
union_stats(ncf, "NON_CF_CANDIDATES")
union_stats(dual, "DUAL_OBJECTS")

# 数值字段 min/max/零/负
print("=" * 78)
print("ENEMY 数值字段边界")
print("=" * 78)
for k in ["actor_index","actor_id","kind","enemy_id","hp","mode","threshold","target_slot",
          "target_actor","target_kind","parent_slot_v16","parent_actor","x","y","flag_word_v2"]:
    xs = [e[k] for e in enemies if k in e and isinstance(e[k], (int,float))]
    if not xs: continue
    zeros = sum(1 for x in xs if x == 0)
    negs = sum(1 for x in xs if x < 0)
    print(f"{k:20s} n={len(xs):4d} min={min(xs):>8} max={max(xs):>8} zero={zeros:4d} neg={negs:4d}")

print()
print("=" * 78)
print("CF 数值字段边界")
print("=" * 78)
for k in ["actor_index","kind","data_type","rec15","x","y","flag_word_v2","slot_ok_count","linked_count"]:
    xs = [c[k] for c in cfs if k in c and isinstance(c[k], (int,float))]
    if not xs: continue
    zeros = sum(1 for x in xs if x == 0)
    negs = sum(1 for x in xs if x < 0)
    print(f"{k:20s} n={len(xs):4d} min={min(xs):>8} max={max(xs):>8} zero={zeros:4d} neg={negs:4d}")

# box 边界
print()
print("box 字段检查（enemy / cf）")
for label, items in [("enemy", enemies), ("cf", cfs)]:
    bad = 0
    mins = [10**9]*4; maxs = [-10**9]*4
    for it in items:
        b = it.get("box")
        if not (isinstance(b, list) and len(b) == 4):
            bad += 1; continue
        if not (b[0] <= b[2] and b[1] <= b[3]):
            bad += 1
        for i in range(4):
            mins[i] = min(mins[i], b[i]); maxs[i] = max(maxs[i], b[i])
    print(f"{label}: box 非4元组或x1>x2/y1>y2 异常={bad}; 各分量 min={mins} max={maxs}")

# slots 结构
print()
print("=" * 78)
print("CF slots 元素结构")
print("=" * 78)
slot_keys = collections.Counter()
slot_status = collections.Counter()
slot_raw = collections.Counter()
for c in cfs:
    for s in c["slots"]:
        slot_keys[tuple(sorted(s.keys()))] += 1
        slot_status[s.get("status")] += 1
        slot_raw[s.get("raw")] += 1
print("slot key 组合:", dict(slot_keys))
print("status 分布:", dict(slot_status))
print("raw 取值 top20:", slot_raw.most_common(20))
print("raw<=0 数:", sum(n for r,n in slot_raw.items() if isinstance(r,int) and r<=0))
print("raw 为 null 数:", slot_raw.get(None,0))

# owner_gate
og = collections.Counter()
for c in cfs:
    g = c["owner_gate"]
    og[(g.get("default_gate"), g.get("hero_attr19_must_equal") == c["actor_index"])] += 1
print("owner_gate (default_gate, attr==actor_index):", dict(og))
