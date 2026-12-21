# -*- coding: utf-8 -*-
import json, os, sys, io
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
D = os.path.dirname(os.path.abspath(__file__))
def load(t): return json.load(open(os.path.join(D, "table_%d.json" % t), encoding="utf-8"))

ref = {}
def walk(node, t, rid, name):
    if isinstance(node, list):
        if len(node) >= 2 and isinstance(node[0], (int, float)) and int(node[0]) == 17:
            ref.setdefault(int(node[1]), []).append((t, rid, name))
        for x in node: walk(x, t, rid, name)

for t in [4, 19, 33, 45, 46]:
    for r in load(t)["rows"]:
        walk(r["values"], t, int(r["id"]), str(r["values"][0])[:14])

for p in list(range(360, 372)) + list(range(545, 560)):
    print(p, ref.get(p, "【无引用】"))
