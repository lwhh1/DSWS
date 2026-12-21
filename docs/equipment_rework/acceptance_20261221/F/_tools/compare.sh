#!/usr/bin/env bash
# Task F: read-only two-branch sync comparison
set -u
BASE=/home/user/XYDS_work/equip_20261221/accept/F
N=$BASE/work_03_normal
E=$BASE/work_02_easy
OUT=$BASE/out
EXCLUDE=( -path '*/.godot/*' -o -path '*/.git/*' -o -path '*/assets/*' -o -path '*/compiled/*' -o -name 'tables.bin' )

rel_list() {
  local root="$1"
  cd "$root" || return
  find . -type f \( "${EXCLUDE[@]}" \) -prune -o -type f -print | sed 's|^\./||' | sort
}

rel_list "$N" | sort > "$OUT/_tools/n_list.txt"
rel_list "$E" | sort > "$OUT/_tools/e_list.txt"

comm -23 "$OUT/_tools/n_list.txt" "$OUT/_tools/e_list.txt" > "$OUT/_tools/only_normal.txt"
comm -13 "$OUT/_tools/n_list.txt" "$OUT/_tools/e_list.txt" > "$OUT/_tools/only_easy.txt"
comm -12 "$OUT/_tools/n_list.txt" "$OUT/_tools/e_list.txt" > "$OUT/_tools/shared.txt"

echo "== counts =="
echo "only_normal: $(wc -l < "$OUT/_tools/only_normal.txt")"
echo "only_easy:   $(wc -l < "$OUT/_tools/only_easy.txt")"
echo "shared:      $(wc -l < "$OUT/_tools/shared.txt")"

: > "$OUT/_tools/shared_diff.txt"
: > "$OUT/_tools/shared_same.txt"
while read -r f; do
  hn=$(sha256sum "$N/$f" | awk '{print $1}')
  he=$(sha256sum "$E/$f" | awk '{print $1}')
  if [ "$hn" = "$he" ]; then
    echo "$f" >> "$OUT/_tools/shared_same.txt"
  else
    echo "$f" >> "$OUT/_tools/shared_diff.txt"
  fi
done < "$OUT/_tools/shared.txt"

echo "shared same: $(wc -l < "$OUT/_tools/shared_same.txt")"
echo "shared diff: $(wc -l < "$OUT/_tools/shared_diff.txt")"

# .uid pairing check for script/shader/tres resources
echo "== uid pairing (normal) =="
while read -r f; do
  case "$f" in
    *.gd|*.gdshader|*.tres|*.tscn)
      uid="${f}.uid"
      if [ ! -f "$N/$uid" ]; then echo "NO_UID $f" >> "$OUT/_tools/uid_missing_normal.txt"; fi
      ;;
  esac
done < "$OUT/_tools/n_list.txt"
echo "== uid pairing (easy) =="
while read -r f; do
  case "$f" in
    *.gd|*.gdshader|*.tres|*.tscn)
      uid="${f}.uid"
      if [ ! -f "$E/$uid" ]; then echo "NO_UID $f" >> "$OUT/_tools/uid_missing_easy.txt"; fi
      ;;
  esac
done < "$OUT/_tools/e_list.txt"
echo "normal missing uid: $(wc -l < "$OUT/_tools/uid_missing_normal.txt" 2>/dev/null || echo 0)"
echo "easy missing uid:   $(wc -l < "$OUT/_tools/uid_missing_easy.txt" 2>/dev/null || echo 0)"
