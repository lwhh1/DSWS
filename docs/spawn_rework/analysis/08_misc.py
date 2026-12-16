# -*- coding: utf-8 -*-
"""08 顶层 meta/history_flags/not_included 结构、全文关键词、visible_rule 分布、边字段。"""
import json, sys, io, collections, re
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
PATH = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json"
raw = open(PATH, encoding="utf-8").read()
d = json.loads(raw)

print("=== 头部标量块 ===")
for k in ["schema_version", "generated_at", "source_round", "title", "description"]:
    print(f"{k}: {d[k]!r}")
print(); print("=== sources ===")
print(json.dumps(d["sources"], ensure_ascii=False, indent=1))
print(); print("=== read_rules (%d 条) ===" % len(d["read_rules"]))
for i, r in enumerate(d["read_rules"]):
    print(f"[{i}] {r}")
print(); print("=== defaults ===")
print(json.dumps(d["defaults"], ensure_ascii=False, indent=1))

print(); print("=== history_flags ===")
hf = d["history_flags"]
print("type:", type(hf).__name__, "keys:", list(hf.keys()))
print(json.dumps(hf, ensure_ascii=False, indent=1)[:3000])

print(); print("=== not_included ===")
ni = d["not_included"]
print("type:", type(ni).__name__, "len:", len(ni))
print(json.dumps(ni, ensure_ascii=False, indent=1)[:2500])

print(); print("=== 全文关键词命中（原始文本） ===")
for kw in ["招财", "教学", "连战", "仙魔", "避敌", "双鬼", "spawn_options", "倍率", "wave", "波次", "remaining", "flags"]:
    print(f"{kw!r}: {raw.count(kw)}")

print(); print("=== visible_rule 分布 ===")
vr = collections.Counter(e["visible_rule"] for s in d["scenes"] for e in s["enemies"])
for k, n in vr.most_common():
    print(f"  {n:5d}  {k}")

print(); print("=== 边对象字段 ===")
for key in ["group_edges", "mode3_edges", "excluded_edges", "non_cf_candidates", "dual_objects"]:
    kc = collections.Counter()
    total = 0
    sample = None
    for s in d["scenes"]:
        for it in s[key]:
            total += 1
            for k in it: kc[k] += 1
            if sample is None: sample = it
    print(f"{key}: 总 {total} 字段 {dict(kc)}")
    print("   样例:", json.dumps(sample, ensure_ascii=False)[:400])

print(); print("=== CF geometry 样例 ===")
for s in d["scenes"]:
    if s["cfs"]:
        print(json.dumps(s["cfs"][0], ensure_ascii=False, indent=1)[:1800])
        break

print(); print("=== owner_gate 分布 ===")
og = collections.Counter(json.dumps(c["owner_gate"], ensure_ascii=False) for s in d["scenes"] for c in s["cfs"])
for k, n in og.most_common(5): print(f"  {n}  {k}")

print(); print("=== 场景级 stage_name 与 role 交叉（塔层名） ===")
tw = collections.Counter(s["stage_name"] for s in d["scenes"] if s["role"] == "tower_floor")
print(dict(tw))
