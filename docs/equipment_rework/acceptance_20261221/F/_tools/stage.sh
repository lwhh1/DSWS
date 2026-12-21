#!/usr/bin/env bash
# Stage temporary full-asset run trees under out/_run (pristine F copies stay untouched).
set -e
BASE=/home/user/XYDS_work/equip_20261221/accept/F
RUN=$BASE/out/_run
mkdir -p "$RUN"

stage() {
  local name="$1" src="$2" build="$3"
  local dst="$RUN/$name"
  rm -rf "$dst"
  mkdir -p "$dst"
  rsync -a --exclude 'assets/' --exclude '.godot/' "$src/" "$dst/"
  rsync -a "$build/assets/" "$dst/assets/"
  # keep F's per-branch current data baseline
  cp "$src/assets/compiled/tables.bin" "$dst/assets/compiled/tables.bin"
  cp "$src/assets/compiled/spawn_runtime.bin" "$dst/assets/compiled/spawn_runtime.bin"
  echo "staged $dst"
}

stage normal "$BASE/work_03_normal" /home/user/XYDS_work/build/dsxy_normal
stage easy   "$BASE/work_02_easy"   /home/user/XYDS_work/build/dsxy
