# Menjalankan semua uji Godot headless di Windows.
# Pakai: powershell -File godot\tests\run_tests.ps1 -Godot C:\jalur\Godot_v4.7.2-stable_win64_console.exe
param([string]$Godot = "godot")
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location (Join-Path $here "..")
& $Godot --headless --path . --import | Out-Null
$testsRoot = (Resolve-Path "tests").Path
$failed = 0
Get-ChildItem -Path "tests" -Recurse -Filter "test_*.gd" | ForEach-Object {
  $rel = "res://tests/" + ($_.FullName.Substring($testsRoot.Length + 1) -replace '\\', '/')
  Write-Host "== $rel"
  & $Godot --headless --path . --script $rel
  if ($LASTEXITCODE -ne 0) {
    Write-Host "GAGAL: $rel"
    $failed = 1
  }
}
exit $failed
