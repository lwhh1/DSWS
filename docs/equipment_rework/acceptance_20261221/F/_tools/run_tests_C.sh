#!/usr/bin/env bash
# Task F: replay full suite against C-thread staged copies (final candidate state).
# Read-only audit; source in C copies untouched, temporary trees under out/_runC.
set -u
BASE=/home/user/XYDS_work/equip_20261221/accept/F
RUN=$BASE/out/_runC
GODOT=/home/user/XYDS_work/godot/Godot_v4.7.2-stable_linux.x86_64
OUT=$BASE/out
SKIP="compile_spawn_runtime.gd probe_keyboard.gd"

run_branch() {
  local branch="$1" logfile="$2"
  local tsv="$OUT/test_summary_C.tsv"
  : > "$OUT/$logfile"
  local tests_dir="$RUN/$branch/docs/spawn_rework/tests"
  local xdg="$RUN/$branch/.xdg"
  mkdir -p "$xdg"
  for f in "$tests_dir"/test_*.gd; do
    local name; name=$(basename "$f")
    local skip=0
    for s in $SKIP; do [ "$name" = "$s" ] && skip=1; done
    if [ "$skip" = 1 ]; then
      echo -e "$name\t$branch\t0\t0\t0\t0\tSKIP\tnon-assert probe/compile script" >> "$tsv"
      echo "### SKIP $name (non-assert probe)" >> "$OUT/$logfile"
      continue
    fi
    local timeout_s=240
    case "$name" in
      test_all_scenes_runtime.gd|test_bulk_scenes.gd) timeout_s=300 ;;
    esac
    echo "### RUN $name (timeout ${timeout_s}s)" >> "$OUT/$logfile"
    local start; start=$(date +%s)
    local out_path; out_path=$(mktemp)
    local exit_code
    XDG_DATA_HOME="$xdg" timeout "$timeout_s" "$GODOT" --headless --path "$RUN/$branch" \
      -s "res://docs/spawn_rework/tests/$name" --quit > "$out_path" 2>&1
    exit_code=$?
    local elapsed=$(( $(date +%s) - start ))
    cat "$out_path" >> "$OUT/$logfile"
    echo "" >> "$OUT/$logfile"
    local summary; summary=$(grep -Eo 'passed=[0-9]+ failed=[0-9]+' "$out_path" | tail -1)
    local passed="-" failed="-" status="RUN" note=""
    if [ -n "$summary" ]; then
      passed=$(echo "$summary" | sed -E 's/.*passed=([0-9]+).*/\1/')
      failed=$(echo "$summary" | sed -E 's/.*failed=([0-9]+).*/\1/')
    fi
    if [ "$exit_code" = 124 ]; then
      status="TIMEOUT"; note="killed after ${timeout_s}s"
    elif [ -z "$summary" ]; then
      status="NO_SUMMARY"; note="no passed/failed line"
      tail -3 "$out_path" | sed 's/\t/ /g' >> "$out_path"
    elif [ "$failed" != "0" ]; then
      status="FAIL"; note="assertions failed"
    elif [ "$exit_code" != 0 ]; then
      status="EXIT_NONZERO"; note="godot exit=$exit_code"
    else
      status="PASS"
    fi
    echo -e "$name\t$branch\t$exit_code\t$passed\t$failed\t$elapsed\t$status\t$note" >> "$tsv"
    rm -f "$out_path"
  done
}

: > "$OUT/test_summary_C.tsv"
echo -e "script\tbranch\texit\tpassed\tfailed\telapsed_s\tstatus\tnote" >> "$OUT/test_summary_C.tsv"
run_branch normal normal_tests_C.log
run_branch easy   easy_tests_C.log
