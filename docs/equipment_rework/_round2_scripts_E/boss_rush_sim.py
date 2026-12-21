# -*- coding: utf-8 -*-
"""
轮2 E 路：规则复刻仿真器（现状基线）。

只读输入：_scripts_s1/table_*.json（表2 equipment / 表4 enemy / 表13 suit / 表17 enemy_drop /
表5 rare_attribute / 表21 suit_group 等），不碰源码、不碰 tables.bin、不写 user://。

复刻链路（源码依据，02/03 一致）：
  1. PinkEquipmentRules.extend_tables（domain/pink_equipment_rules.gd:9-52）：
     静态 q5 且套装绑定的表2行 → 复制为 q6 粉装；运行时表2 = 1523 + 184 = 1707，表13 = 88。
  2. BossRushRules.loot_pool（domain/boss_rush_rules.gd:137-150）：
     tier = clampi((level+9)/10, 1, 6)*10；白名单 qualities=[3,4,5,6]；
     保留 v[2] in 白名单 且 v[5] in (tier-10, tier] 的表2行。
  3. BossRushRules.select_good → GroundLootRules.select_good（ground_loot_rules.gd:54-81）：
     非强制同职业不剔除，同职业权重 ×3；later 模式排除品质>=3（连战 later=false，不剔除）。

参数化（供 r2 改后验证重跑）：
  --whitelist 3,4,5,6,7   连战候选品质白名单
  --tier-max 6            tier clamp 上界（等级段档数）
  --levels 10,20,...      英雄等级档
  --outdir 目录           产物目录

产物：
  boss_rush_matrix.csv      职业 × 等级档 × 品质 可掉件数矩阵
  boss_rush_suits_low.csv   连战池内 ≤2 件的套装（按 职业×等级档）
  enemy_coverage.csv        表4 全怪：池/金币/经验覆盖标记与清单
  weapon_baseline.csv       武器（v[11]==0）品质 × 等级段分布
  baseline_summary.md        现状基线摘要
"""

import argparse
import csv
import json
import os
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
S1_DIR = os.path.normpath(os.path.join(HERE, "..", "_scripts_s1"))

# 源码常量（boss_rush_rules.gd:14-16 / ground_loot_rules.gd:33-42）
DROP_CATEGORIES = [5, 6, 14, 4, 3]
DROP_PERCENTAGES = [15, 10, 35, 20, 20]          # 连战/多人
SINGLE_DROP_PERCENTAGES = [15, 8, 36, 20, 21]    # mode0 单人连战


def load_table(name):
    path = os.path.join(S1_DIR, "table_%s.json" % name)
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def iv(row, idx):
    """安全取整：缺列/空/非数字返回 -1。row 可为 dict（含 values）或数组。"""
    vals = row.get("values") if isinstance(row, dict) else row
    if not isinstance(vals, list) or idx >= len(vals):
        return -1
    v = vals[idx]
    try:
        return int(v)
    except (TypeError, ValueError):
        return -1


def clampi(x, lo, hi):
    return max(lo, min(hi, x))


def build_runtime_tables():
    """复刻粉装扩展，返回运行时表2 / 表13 / 表17。"""
    t2 = load_table("2")["rows"]
    t13 = load_table("13")["rows"]
    t17 = load_table("17")["rows"]

    runtime2 = [dict(r) for r in t2]
    # 粉装复制：v[2]==5 且 v[30][1]>=0（套装绑定）
    pink_items = {}   # 静态行号 -> 粉装行号
    suits = {}        # 原套装 id -> 粉套装 id（复刻 t13 复制）
    for orig in [dict(r) for r in t2]:
        if iv(orig, 2) != 5:
            continue
        suit_link = (orig.get("values") or [])[30] if len(orig.get("values") or []) > 30 else [-1, -1]
        if not isinstance(suit_link, list) or iv(suit_link, 1) < 0:
            continue
        pink = json.loads(json.dumps(orig))  # 深拷贝
        pink["id"] = len(runtime2)
        pink["green_source"] = orig["id"]
        pink["values"][0] = "粉·" + str(orig["values"][0])
        pink["values"][2] = 6
        # pink_equipment_rules.gd:20 列 12..29 走 boost；基线只统计选件资格，不改数值
        pink_items[int(orig["id"])] = int(pink["id"])
        runtime2.append(pink)

    runtime13 = [dict(r) for r in t13]
    for orig in [dict(r) for r in t13]:
        pink = json.loads(json.dumps(orig))
        pink["id"] = len(runtime13)
        pink["values"][0] = "粉·" + str(orig["values"][0])
        suits[int(orig["id"])] = int(pink["id"])
        runtime13.append(pink)

    return runtime2, runtime13, t17, pink_items, suits


def tier_of(level, tier_max):
    return clampi((level + 9) // 10, 1, tier_max) * 10


def in_tier_level(v_level, tier):
    return tier - 10 < v_level <= tier


def boss_rush_candidates(runtime2, level, role, whitelist, tier_max):
    """返回该 职业×等级档 连战池内的候选行（复刻 loot_pool + select_good 职业过滤口径）。"""
    tier = tier_of(level, tier_max)
    out = []
    for row in runtime2:
        v = row["values"]
        q = iv(row, 2)
        if q not in whitelist:
            continue
        if not in_tier_level(iv(row, 5), tier):
            continue
        if iv(row, 8) != role:  # 基线统计同职业件数；异职业在实际抽取中权重不加成
            continue
        out.append(row)
    return out


def run_matrix(runtime2, levels, roles, whitelist, tier_max):
    rows = []
    suits_low = []
    for level in levels:
        tier = tier_of(level, tier_max)
        for role in roles:
            cands = boss_rush_candidates(runtime2, level, role, whitelist, tier_max)
            by_q = {q: 0 for q in whitelist}
            suit_count = defaultdict(int)
            for row in cands:
                by_q[iv(row, 2)] += 1
                link = row["values"][30]
                if isinstance(link, list) and iv(link, 1) >= 0:
                    suit_count[iv(link, 1)] += 1
            row_out = {"level": level, "tier": tier, "role": role}
            for q in whitelist:
                row_out["q%d" % q] = by_q.get(q, 0)
            row_out["total"] = len(cands)
            rows.append(row_out)
            for suit, cnt in suit_count.items():
                if cnt <= 2:
                    suits_low.append({"level": level, "role": role, "suit_id": suit, "pieces": cnt})
    return rows, suits_low


def run_enemy_coverage(t17):
    """表4 全怪覆盖基线：池引用有效性 / 金币概率 / 金币基数 / 经验基数。"""
    t4 = load_table("4")["rows"]
    pool_links = {}
    for p in t17:
        pool_links[int(p["id"])] = p.get("links") or []

    out = []
    summary = {"total": len(t4), "invalid_link": 0, "empty_pool": 0,
               "coin_chance_zero": 0, "coin_base_zero": 0, "exp_base_le0": 0}
    for row in t4:
        v = row["values"]
        pool = v[19] if len(v) > 19 else [-1, -1]
        pool_ok = isinstance(pool, list) and len(pool) >= 2 and iv(pool, 0) == 17 and iv(pool, 1) >= 0
        pool_id = iv(pool, 1) if pool_ok else -1
        pool_nonempty = pool_ok and len(pool_links.get(pool_id, [])) > 0

        v20 = iv(row, 20)  # 金币掉落概率（coin_drop chance_bonus 基准）
        v21 = iv(row, 21)  # 金币总量基数（_coin_total base）
        v22 = iv(row, 22)  # 经验基数（experience base）

        flags = []
        if not pool_ok:
            flags.append("invalid_link")
            summary["invalid_link"] += 1
        elif not pool_nonempty:
            flags.append("empty_pool")
            summary["empty_pool"] += 1
        if v20 == 0:
            flags.append("coin_chance_zero")
            summary["coin_chance_zero"] += 1
        if v21 == 0:
            flags.append("coin_base_zero")
            summary["coin_base_zero"] += 1
        if v22 <= 0:
            flags.append("exp_base_le0")
            summary["exp_base_le0"] += 1

        out.append({
            "enemy_id": int(row["id"]), "name": v[0], "level": iv(row, 2),
            "pool_id": pool_id, "pool_nonempty": pool_nonempty,
            "v20_coin_chance": v20, "v21_coin_base": v21, "v22_exp_base": v22,
            "flags": ";".join(flags),
        })
    return out, summary


def run_weapon_baseline(runtime2, tier_max):
    """武器（v[11]==0）品质 × 等级段分布。"""
    rows = []
    by_q_tier = defaultdict(int)
    for row in runtime2:
        if iv(row, 11) != 0:
            continue
        q = iv(row, 2)
        tier = tier_of(iv(row, 5), tier_max)
        by_q_tier[(q, tier)] += 1
    for (q, tier), cnt in sorted(by_q_tier.items()):
        rows.append({"quality": q, "tier": tier, "weapon_count": cnt})
    return rows


def write_csv(path, rows, fields):
    with open(path, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fields)
        w.writeheader()
        for r in rows:
            w.writerow(r)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--whitelist", default="3,4,5,6")
    ap.add_argument("--tier-max", type=int, default=6)
    ap.add_argument("--levels", default="10,20,30,40,50,60,80,88")
    ap.add_argument("--outdir", default=HERE)
    args = ap.parse_args()

    whitelist = [int(x) for x in args.whitelist.split(",") if x.strip()]
    levels = [int(x) for x in args.levels.split(",") if x.strip()]
    roles = [0, 1, 2, 3]
    outdir = args.outdir
    os.makedirs(outdir, exist_ok=True)

    runtime2, runtime13, t17, pink_items, suits = build_runtime_tables()

    matrix, suits_low = run_matrix(runtime2, levels, roles, whitelist, args.tier_max)
    enemy_rows, enemy_summary = run_enemy_coverage(t17)
    weapon_rows = run_weapon_baseline(runtime2, args.tier_max)

    q_fields = ["q%d" % q for q in whitelist]
    write_csv(os.path.join(outdir, "boss_rush_matrix.csv"), matrix,
              ["level", "tier", "role"] + q_fields + ["total"])
    write_csv(os.path.join(outdir, "boss_rush_suits_low.csv"), suits_low,
              ["level", "role", "suit_id", "pieces"])
    write_csv(os.path.join(outdir, "enemy_coverage.csv"), enemy_rows,
              ["enemy_id", "name", "level", "pool_id", "pool_nonempty",
               "v20_coin_chance", "v21_coin_base", "v22_exp_base", "flags"])
    write_csv(os.path.join(outdir, "weapon_baseline.csv"), weapon_rows,
              ["quality", "tier", "weapon_count"])

    # 摘要 MD
    lines = []
    lines.append("# 连战 / 怪物掉落 / 武器 现状基线摘要（仿真器复刻）\n")
    lines.append("- 运行时表2 行数：静态 1523 + 粉装 %d = %d；表13 套装 %d + 粉套装 %d = %d" % (
        len(pink_items), len(runtime2), len(load_table("13")["rows"]),
        len(suits), len(runtime13)))
    lines.append("- 连战白名单：%s；tier clamp 上界：%d；等级档：%s" % (whitelist, args.tier_max, levels))
    lines.append("- 概率：连战 %s（合计 %d）；单人 %s（合计 %d）\n" % (
        DROP_PERCENTAGES, sum(DROP_PERCENTAGES),
        SINGLE_DROP_PERCENTAGES, sum(SINGLE_DROP_PERCENTAGES)))

    lines.append("## 1. 职业 × 等级档 × 品质 可掉件数（连战池，同职业口径）\n")
    lines.append("| 等级 | tier | 职业 | " + " | ".join("q%d" % q for q in whitelist) + " | 合计 |")
    lines.append("|---|---|---|" + "---|" * (len(whitelist) + 1))
    for r in matrix:
        lines.append("| %d | %d | %d | %s | %d |" % (
            r["level"], r["tier"], r["role"],
            " | ".join(str(r["q%d" % q]) for q in whitelist), r["total"]))

    lines.append("\n## 2. 连战池内 ≤2 件的套装（职业×等级档）\n")
    if suits_low:
        lines.append("| 等级 | 职业 | 套装 id | 件数 |")
        lines.append("|---|---|---|---|")
        for r in suits_low:
            lines.append("| %d | %d | %d | %d |" % (r["level"], r["role"], r["suit_id"], r["pieces"]))
    else:
        lines.append("无。")

    lines.append("\n## 3. 表4 怪物覆盖基线\n")
    lines.append("| 指标 | 数量 |")
    lines.append("|---|---|")
    for k in ("total", "invalid_link", "empty_pool", "coin_chance_zero", "coin_base_zero", "exp_base_le0"):
        lines.append("| %s | %d |" % (k, enemy_summary[k]))
    bad = [r for r in enemy_rows if r["flags"]]
    lines.append("\n### 异常怪物清单（flags 非空）\n")
    lines.append("| enemy_id | 名称 | 等级 | 池id | 池非空 | v20 | v21 | v22 | flags |")
    lines.append("|---|---|---|---|---|---|---|---|---|")
    for r in bad:
        lines.append("| %d | %s | %d | %d | %s | %d | %d | %d | %s |" % (
            r["enemy_id"], r["name"], r["level"], r["pool_id"], r["pool_nonempty"],
            r["v20_coin_chance"], r["v21_coin_base"], r["v22_exp_base"], r["flags"]))

    lines.append("\n## 4. 武器（v[11]==0）品质 × 等级段分布\n")
    lines.append("| 品质 | tier | 武器数 |")
    lines.append("|---|---|---|")
    for r in weapon_rows:
        lines.append("| %d | %d | %d |" % (r["quality"], r["tier"], r["weapon_count"]))

    with open(os.path.join(outdir, "baseline_summary.md"), "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    # 控制台关键数字
    print("runtime table2 rows =", len(runtime2), "| pink items =", len(pink_items),
          "| runtime table13 =", len(runtime13))
    print("enemy summary =", enemy_summary)
    print("suits_low count =", len(suits_low))
    print("weapon rows =", len(weapon_rows))


if __name__ == "__main__":
    main()
