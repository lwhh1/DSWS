# -*- coding: utf-8 -*-
"""复核其余表是否含武器链接（表20/30/52/25/54/55/35/44）。"""
import json, os, sys, io

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
S1 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "_scripts_s1")

def load(t):
    p = os.path.join(S1, "table_%d.json" % t)
    if not os.path.exists(p): return None
    return json.load(open(p, encoding="utf-8"))

t2 = load(2)
wids = {int(r["id"]) for r in t2["rows"] if int(r["values"][11]) == 0}

for t in (20, 30, 52, 25, 54, 55, 35, 44):
    tt = load(t)
    if tt is None:
        print("表%d 缺表" % t); continue
    w = 0; t2l = 0; detail = []
    for r in tt["rows"]:
        ws = [(int(l[1]), t2["rows"][int(l[1])]["values"]) for l in (r.get("links") or [])
              if int(l[0]) == 2 and int(l[1]) in wids]
        if ws:
            detail.append((int(r["id"]), [(i, "q%d" % v[2], "lv%d" % v[5], "r%d" % v[8], v[0]) for i, v in ws]))
        for l in (r.get("links") or []):
            if int(l[0]) == 2:
                t2l += 1
                if int(l[1]) in wids: w += 1
    print("表%d 行=%d 表2链接=%d 武器=%d" % (t, len(tt["rows"]), t2l, w))
    for rid, ws in detail:
        print("  行%d: %s" % (rid, ws))
