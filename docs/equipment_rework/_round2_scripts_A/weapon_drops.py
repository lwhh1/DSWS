# -*- coding: utf-8 -*-
"""武器掉落链核对：表17 池 / 表42 / 表27 / 表28 引用情况。"""
import json, os, sys, io, collections

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
S1 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "_scripts_s1")

def load(t): return json.load(open(os.path.join(S1, "table_%d.json" % t), encoding="utf-8"))

t2 = load(2)
by_id = {int(r["id"]): r for r in t2["rows"]}
weapon_ids = {int(r["id"]) for r in t2["rows"] if int(r["values"][11]) == 0}

# 表17：每个池内武器引用按品质/等级统计
t17 = load(17)
pool_weapon = {}
for r in t17["rows"]:
    links = r.get("links") or []
    w = [int(l[1]) for l in links if isinstance(l, list) and int(l[0]) == 2 and int(l[1]) in weapon_ids]
    if w:
        pool_weapon[int(r["id"])] = w

print("表17 含武器的池数:", len(pool_weapon))
qdist = collections.Counter()
ldist = collections.Counter()
pool_q = collections.defaultdict(collections.Counter)
for pid, ids in pool_weapon.items():
    for i in ids:
        v = by_id[i]["values"]
        qdist[int(v[2])] += 1
        ldist[int(v[5])] += 1
        pool_q[pid][int(v[2])] += 1
print("池内武器品质分布:", dict(sorted(qdist.items())))
print("池内武器等级分布:", dict(sorted(ldist.items())))
# 每个池的武器品质区间
print("\n各池武器明细（池号: 武器数 / 品质分布 / 等级）:")
for pid in sorted(pool_q):
    ids = pool_weapon[pid]
    lv = sorted({int(by_id[i]["values"][5]) for i in ids})
    print(" 池%-4d n=%2d %s lv=%s" % (pid, len(ids), dict(pool_q[pid]), lv))

# 武器被多少池引用
ref_count = collections.Counter()
for ids in pool_weapon.values():
    for i in ids: ref_count[i] += 1
print("\n未被任何表17池引用的武器数:", len(weapon_ids) - len(ref_count))

# 表42 GodWeapon
t42 = load(42)
print("\n=== 表42 GodWeapon %d 行 ===" % len(t42["rows"]))
for r in t42["rows"]:
    links = [(int(l[0]), int(l[1])) for l in (r.get("links") or [])]
    w = [i for t, i in links if t == 2 and i in weapon_ids]
    print(" 行%-2d 武器id=%s 全部链接=%s" % (int(r["id"]), w, links))

# 表27/28 抽奖
for t in (27, 28):
    tt = load(t)
    wref = []
    for r in tt["rows"]:
        for l in (r.get("links") or []):
            if isinstance(l, list) and int(l[0]) == 2 and int(l[1]) in weapon_ids:
                wref.append(int(l[1]))
    print("\n表%d 行数=%d 含武器链接=%d" % (t, len(tt["rows"]), len(wref)))

# 表17 池中 q0/q1/q2 武器是否存在（普通怪池品质上限）
print("\n=== 表17 引用武器的品质 × 等级矩阵 ===")
mat = collections.Counter()
for pid, ids in pool_weapon.items():
    for i in ids:
        v = by_id[i]["values"]
        mat[(int(v[5]), int(v[2]))] += 1
for lv in sorted({k[0] for k in mat}):
    print(" lv%2d " % lv + " ".join("%3d" % mat[(lv, q)] for q in range(5)))
