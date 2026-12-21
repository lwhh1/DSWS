# -*- coding: utf-8 -*-
"""轮2-C 脚本2：复刻 boss_rush_rules.gd:137-162 + ground_loot_rules.gd:51-78，
在运行时扩展表（静态1523 + 粉装184/q6）上按 tier 聚合每套可掉件数；
并跑提案方案（重排 col5 + 红装 q7 扩展）输出验证矩阵。只读 table_*.json。"""
import json, os, collections, io, sys, csv
sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

S1 = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\docs\equipment_rework\_scripts_s1"
OUT = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\docs\equipment_rework\_round2_scripts_C"

def load(tid):
    p = os.path.join(S1, f"table_{tid}.json")
    if not os.path.exists(p): return {"rows": []}
    return json.load(open(p, encoding="utf-8"))

t2 = load(2); t13 = load(13)
suit_name = {int(r["id"]): r["values"][0] for r in t13["rows"]}

# ---------- 静态装备行 ----------
static = []
for row in t2["rows"]:
    v = row["values"]
    if isinstance(v[30], list) and int(v[30][1]) >= 0:
        static.append({
            "id": int(row["id"]), "set": int(v[30][1]), "q": int(v[2]),
            "role": int(v[8]), "slot": int(v[11]), "level": int(v[5]),
            "weight": int(v[3]), "src": int(row["id"]),
        })

TIERS = [10, 20, 30, 40, 50, 60]
def tier_of(level):
    return min(max((level + 9) // 10, 1), 6) * 10

def pool_candidates(items, tier, qualities):
    """loot_pool :141-145：品质白名单 + col5 区间 (tier-10, tier]。"""
    out = []
    for it in items:
        if it["q"] in qualities and tier - 10 < it["level"] <= tier:
            out.append(it)
    return out

def agg_by_set(cands, role):
    """select_good：同职业权重 ×3，跨职业权重 1；按套装聚合件数与权重。"""
    res = collections.defaultdict(lambda: {"g": 0, "p": 0, "o": 0, "r": 0, "w": 0, "w_role": 0})
    qmap = {5: "g", 6: "p", 3: "o", 7: "r"}
    for it in cands:
        k = res[it["set"]]
        k[qmap[it["q"]]] += 1
        w = it["weight"] * 3 if it["role"] == role else it["weight"]
        k["w"] += w
        if it["role"] == role: k["w_role"] += w
    return res

# ---------- 场景 A：现状（静态 + 粉装运行时复制，仅 q5→q6） ----------
runtime_a = list(static)
for it in static:
    if it["q"] == 5:  # pink_equipment_rules.gd:14 只复制 values[2]==5
        runtime_a.append({**it, "q": 6, "id": it["id"] + 1523})

print("=" * 70)
print("场景 A：现状候选聚合（品质 3 橙 / 5 绿 / 6 粉；按 tier × role × 套装）")
print("=" * 70)

baseline_rows = []
for role in range(4):
    for tier in TIERS:
        cands = pool_candidates(runtime_a, tier, [3, 4, 5, 6])
        res = agg_by_set(cands, role)
        for s in sorted(res):
            k = res[s]
            baseline_rows.append({
                "role": role, "tier": tier, "set": s, "name": suit_name.get(s, "?"),
                "green": k["g"], "pink": k["p"], "orange": k["o"],
                "w_role": k["w_role"], "w_total": k["w"],
            })

# 只看套装相关（g/p/o 任一 >0）
def show(rows, title):
    print(f"\n--- {title} ---")
    cur = None
    for r in rows:
        key = (r["role"], r["tier"])
        if key != cur:
            cur = key; print(f"\nrole={r['role']} tier={r['tier']}")
        flag = "  << 粉≤2" if r["pink"] <= 2 else ""
        print(f"  套{r['set']:>2} {r['name']:<12} 绿{r['green']} 粉{r['pink']} 橙{r['orange']} 权重(本职业/池)={r['w_role']}/{r['w_total']}{flag}")

show([r for r in baseline_rows if r["green"] or r["pink"] or r["orange"]], "现状：各 tier 套装可掉件数")

# 统计：哪些套装在哪些 tier 粉件 ≤2
print("\n--- 现状：粉色件数 ≤2 的 (role, tier, set) ---")
for r in baseline_rows:
    if r["pink"] <= 2 and (r["green"] or r["pink"]):
        print(f"  role{r['role']} tier{r['tier']} 套{r['set']} {r['name']} 粉={r['pink']} 绿={r['green']} 橙={r['orange']}")

# 每套在其归属 tier 的粉件数（按套装最高等级归段）
print("\n--- 现状：每套在各 tier 的粉装件数矩阵（行=套，列=tier） ---")
sets = sorted({r["set"] for r in baseline_rows})
hdr = "set  name            role " + " ".join(f"T{t:<3}" for t in TIERS)
print(hdr)
for s in sets:
    row = next(r for r in baseline_rows if r["set"] == s)
    cells = []
    for t in TIERS:
        m = [r for r in baseline_rows if r["set"] == s and r["tier"] == t]
        cells.append(str(m[0]["pink"]) if m else "-")
    print(f"{s:<3} {suit_name.get(s,'?'):<14} r{row['role']}  " + " ".join(f"{c:<4}" for c in cells))

# ---------- 场景 B：提案方案 ----------
# 每职业 11 套新分档（10/20/30/40/50/60 = 1/1/1/2/2/4），col5 落到本段窗口内
# 归属：沿用现有套装，按下列映射重排等级段；同套 4 件 col5 取段内中位。
PLAN = {
    # role0
    18: 10, 0: 20, 1: 30, 2: 40, 3: 40, 4: 50, 5: 50, 6: 60, 7: 60, 8: 60, 20: 60,
    # role1
    19: 10, 9: 20, 10: 30, 11: 40, 12: 40, 13: 50, 14: 50, 15: 60, 16: 60, 17: 60, 21: 60,
    # role2
    31: 10, 22: 20, 23: 30, 24: 40, 25: 40, 26: 50, 27: 50, 28: 60, 29: 60, 30: 60, 32: 60,
    # role3
    42: 10, 33: 20, 34: 30, 35: 40, 36: 40, 37: 50, 38: 50, 39: 60, 40: 60, 41: 60, 43: 60,
}
TIER_LEVEL = {10: 6, 20: 16, 30: 26, 40: 36, 50: 46, 60: 56}  # 段内需求等级

# 提案运行时表：静态绿装（col5 按 PLAN 重排；8 件套只保留高阶组 4 件，低阶组退役）
# + 粉 q6 复制 + 红 q7 复制；推荐方案：高阶组 q3 橙统一改绿 q5（备选 B 保留橙并同样复制粉/红）
EIGHT = {20, 21, 32, 43}
runtime_b = []
for it in static:
    if it["set"] in EIGHT and it["level"] < 20:
        continue  # 低阶组（col5=1）退役，不进入新方案运行时生成
    lvl = TIER_LEVEL[PLAN[it["set"]]]
    base = {**it, "level": lvl, "q": 5 if it["set"] in EIGHT else it["q"]}  # q3 高阶组统一改绿
    runtime_b.append(base)
    runtime_b.append({**base, "q": 6})   # 粉
    runtime_b.append({**base, "q": 7})   # 红

print("\n" + "=" * 70)
print("场景 B：提案方案（绿/粉/红三品质，col5 按新分档重排）验证矩阵")
print("=" * 70)

plan_rows = []
for role in range(4):
    for tier in TIERS:
        cands = pool_candidates(runtime_b, tier, [3, 4, 5, 6, 7])
        res = agg_by_set(cands, role)
        for s in sorted(res):
            k = res[s]
            plan_rows.append({
                "role": role, "tier": tier, "set": s, "name": suit_name.get(s, "?"),
                "green": k["g"], "pink": k["p"], "red": k["r"],
                "orange": k["o"], "w_role": k["w_role"], "w_total": k["w"],
            })

print("\n--- 提案：role × tier × 套装 绿/粉/红件数 ---")
for role in range(4):
    for tier in TIERS:
        rows = [r for r in plan_rows if r["role"] == role and r["tier"] == tier]
        if not rows: continue
        print(f"\nrole={role} tier={tier}")
        for r in rows:
            print(f"  套{r['set']:>2} {r['name']:<12} 绿{r['green']} 粉{r['pink']} 红{r['red']} 橙{r['orange']}")

# 验证：每个职业每个等级段的每套绿/粉/红 ≥1 件
print("\n--- 提案合规校验：每套在归属 tier 绿/粉/红均 ≥1 ---")
bad = []
for s, tier in PLAN.items():
    for role in range(4):
        rows = [r for r in plan_rows if r["set"] == s and r["tier"] == tier and r["role"] == role]
        if not rows:
            bad.append((s, role, tier, "无行")); continue
        r = rows[0]
        if not (r["green"] >= 1 and r["pink"] >= 1 and r["red"] >= 1):
            bad.append((s, role, tier, f"绿{r['green']}/粉{r['pink']}/红{r['red']}"))
print("不合规项：", bad if bad else "无（4 职业 × 11 套 × 3 品质全部 ≥1 件）")

# 导出 CSV
with open(os.path.join(OUT, "matrix_baseline.csv"), "w", newline="", encoding="utf-8-sig") as f:
    w = csv.DictWriter(f, fieldnames=["role", "tier", "set", "name", "green", "pink", "orange", "w_role", "w_total"])
    w.writeheader()
    for r in baseline_rows: w.writerow(r)
with open(os.path.join(OUT, "matrix_plan.csv"), "w", newline="", encoding="utf-8-sig") as f:
    w = csv.DictWriter(f, fieldnames=["role", "tier", "set", "name", "green", "pink", "red", "orange", "w_role", "w_total"])
    w.writeheader()
    for r in plan_rows: w.writerow(r)

# 提案分档汇总
print("\n--- 提案：每职业各等级段套装数 ---")
for role in range(4):
    by = collections.defaultdict(list)
    for s, t in PLAN.items():
        role_of = next(x["role"] for x in static if x["set"] == s)
        if role_of == role: by[t].append(s)
    print(f"role{role}: " + "  ".join(f"T{t}={sorted(by[t])}" for t in TIERS))

# 期望掉落次数估算（连战：粉档 10%、红档 5%、绿档 15%；同职业件权重 3，跨职业 1）
print("\n--- 提案：各 tier 凑齐一套粉装/红装的期望掉落次数（估算） ---")
P_PINK, P_RED, P_GREEN = 0.10, 0.05, 0.15
for role in range(4):
    for tier in TIERS:
        cands = pool_candidates(runtime_b, tier, [3, 4, 5, 6, 7])
        same = {q: [x for x in cands if x["role"] == role and x["q"] == q] for q in (5, 6, 7)}
        cross = [x for x in cands if x["role"] != role]
        W = 3 * sum(len(same[q]) for q in same) + len(cross)
        def expect(q, p):
            n = len(same[q])
            if n == 0 or W == 0: return None
            p_piece = p * 3 / W
            return 4 / p_piece
        ep, er = expect(6, P_PINK), expect(7, P_RED)
        eg = expect(5, P_GREEN)
        print(f"role{role} T{tier}: 同职业 绿{len(same[5])}/粉{len(same[6])}/红{len(same[7])} 跨职业{len(cross)} | 凑整套期望 绿{eg and round(eg,1)} 粉{ep and round(ep,1)} 红{er and round(er,1)} 次掉落")
