# -*- coding: utf-8 -*-
"""01 结构探查：dump spawn_runtime.json 顶层 / 场景 / 嵌套结构。只读，不修改数据。"""
import json, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

PATH = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\刷怪机制改造包_20261216\刷怪机制改造包\data\spawn_runtime.json"

with open(PATH, "r", encoding="utf-8") as f:
    data = json.load(f)

def typ(v):
    if v is None: return "null"
    if isinstance(v, bool): return "bool"
    if isinstance(v, int): return "int"
    if isinstance(v, float): return "float"
    if isinstance(v, str): return "str"
    if isinstance(v, list): return f"list[{len(v)}]"
    if isinstance(v, dict): return f"dict[{len(v)}]"
    return type(v).__name__

print("=" * 70)
print("TOP-LEVEL KEYS")
print("=" * 70)
for k, v in data.items():
    extra = ""
    if isinstance(v, str):
        extra = " = " + (v[:120].replace("\n", "\\n"))
    elif isinstance(v, (int, float, bool)):
        extra = f" = {v}"
    elif isinstance(v, list):
        extra = f" len={len(v)}"
    elif isinstance(v, dict):
        extra = f" keys={list(v.keys())[:20]}"
    print(f"- {k}: {typ(v)}{extra}")

print()
print("=" * 70)
print("scenes 容器类型")
print("=" * 70)
scenes = data["scenes"]
print("scenes type:", type(scenes).__name__, "len:", len(scenes))
if isinstance(scenes, dict):
    ks = list(scenes.keys())
    print("first 10 keys:", ks[:10])
    print("last 5 keys:", ks[-5:])
    first = scenes[ks[0]]
elif isinstance(scenes, list):
    first = scenes[0]

print()
print("=" * 70)
print("SCENE OBJECT KEYS (union across all scenes)")
print("=" * 70)
scene_key_types = collections.defaultdict(collections.Counter)
scene_key_present = collections.Counter()
for sc in (scenes.values() if isinstance(scenes, dict) else scenes):
    for k, v in sc.items():
        scene_key_types[k][typ(v)] += 1
        scene_key_present[k] += 1
n_sc = len(scenes)
for k in sorted(scene_key_present):
    print(f"- {k}: present {scene_key_present[k]}/{n_sc}; types={dict(scene_key_types[k])}")

print()
print("=" * 70)
print("FIRST SCENE (full, truncated values)")
print("=" * 70)
def shrink(o, depth=0, maxdepth=4):
    if depth >= maxdepth:
        return f"<{typ(o)}>"
    if isinstance(o, dict):
        return {k: shrink(v, depth+1, maxdepth) for k, v in list(o.items())[:30]}
    if isinstance(o, list):
        if not o: return []
        return [shrink(o[0], depth+1, maxdepth), f"... x{len(o)}"]
    if isinstance(o, str) and len(o) > 100:
        return o[:100] + "..."
    return o

print(json.dumps(shrink(first), ensure_ascii=False, indent=1)[:6000])
