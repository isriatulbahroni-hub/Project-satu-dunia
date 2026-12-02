#!/usr/bin/env bash
# Menjalankan uji kendaraan dan MENDETEKSI kegagalan yang bisa lolos dari kode keluar Godot:
# galat sintaks/parse, galat skrip, atau uji yang tidak mencetak penanda lulus.
# Pakai: GODOT=/jalur/ke/godot bash godot/tests/vehicles/check_vehicle_tests.sh
set -u
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/../.." || exit 1
"$GODOT" --headless --path . --import > /dev/null 2>&1 || true

declare -A MARKERS=(
  [tests/vehicles/test_fuel_and_catalog.gd]="Uji kendaraan lulus."
  [tests/vehicles/test_damage_state.gd]="Uji kerusakan kendaraan lulus."
  [tests/vehicles/test_scripts_load.gd]="Uji pemuatan skrip kendaraan lulus."
  [tests/vehicles/test_drive_smoke.gd]="Uji berkendara kendaraan lulus."
)

failed=0
for t in "${!MARKERS[@]}"; do
  echo "== $t"
  out="$("$GODOT" --headless --path . --script "res://$t" 2>&1)"
  code=$?
  echo "$out"
  if [ "$code" -ne 0 ]; then
    echo "DETEKSI: kode keluar $code pada $t"; failed=1
  fi
  if echo "$out" | grep -qE "SCRIPT ERROR|Parse Error|Failed to load script|ERROR:"; then
    echo "DETEKSI: ada galat pada keluaran $t"; failed=1
  fi
  if ! echo "$out" | grep -qF "${MARKERS[$t]}"; then
    echo "DETEKSI: penanda lulus tidak muncul pada $t"; failed=1
  fi
done

if [ "$failed" -eq 0 ]; then
  echo "SEMUA UJI KENDARAAN TERDETEKSI LULUS"
fi
exit "$failed"
