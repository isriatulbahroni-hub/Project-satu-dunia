#!/usr/bin/env bash
# Menjalankan semua uji Godot headless. Pakai: GODOT=/jalur/ke/godot bash godot/tests/run_tests.sh
set -u
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.." || exit 1
"$GODOT" --headless --path . --import > /dev/null 2>&1 || true
failed=0
for t in tests/test_*.gd tests/*/test_*.gd; do
  [ -f "$t" ] || continue
  echo "== $t"
  if ! "$GODOT" --headless --path . --script "res://$t"; then
    echo "GAGAL: $t"
    failed=1
  fi
done
exit $failed
