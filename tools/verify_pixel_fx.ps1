# Narrow FX gate, no deployment, matrix, replay generation or real save access.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$godot = 'C:/GPT-Workspace/not use/godot/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
$run = Join-Path $root ('build/pixel_fx/' + (Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Path $run -Force | Out-Null
$env:APPDATA=Join-Path $run 'appdata'
$env:LOCALAPPDATA=Join-Path $run 'localappdata'
New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA -Force | Out-Null
function Check([string]$Name,[string[]]$ArgsList,[string]$Marker,[int]$Timeout) {
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName=$godot
    $psi.Arguments=(@($ArgsList|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}}) -join ' ')
    $psi.WorkingDirectory=$root
    $psi.UseShellExecute=$false
    $psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true
    $psi.RedirectStandardError=$true
    $p=[Diagnostics.Process]::new()
    $p.StartInfo=$psi
    $null=$p.Start()
    $stdoutTask=$p.StandardOutput.ReadToEndAsync()
    $stderrTask=$p.StandardError.ReadToEndAsync()
    $ok=$p.WaitForExit($Timeout*1000)
    if (!$ok) {$p.Kill()}
    $p.WaitForExit()
    $result=$stdoutTask.GetAwaiter().GetResult()+"`n"+$stderrTask.GetAwaiter().GetResult()
    $result | Set-Content -LiteralPath (Join-Path $run "$Name.log") -Encoding UTF8
    $pass=$ok -and $p.ExitCode -eq 0 -and $result -notmatch '(?m)SCRIPT ERROR:|^ERROR:|Parse Error|FX_FAIL' -and (!$Marker -or $result.Contains($Marker))
    Write-Output "$Name status=$(if ($pass) {'PASS'}else{'FAIL'}) exit=$($p.ExitCode) log=$run/$Name.log"
    $result -split "`n" | Select-String -Pattern 'SCRIPT ERROR:|^ERROR:|Parse Error|FX_FAIL|PIXEL_FX|FX_DENSITY|FX_CHECKS|4\.7\.2' | Select-Object -First 65 | ForEach-Object { $_.Line }
    $p.Dispose()
    if (!$pass) {throw "Failed $Name"}
}
Check 'version' @('--version') '4.7.2.stable' 10
Check 'import' @('--headless','--path',$root,'--import') '' 65
Check 'startup' @('--headless','--path',$root,'--quit-after','10') '' 20
Check 'fixture' @('--headless','--path',$root,'--script','res://tests/pixel_fx_runner.gd') 'PIXEL_FX_RUNNER_OK' 35
Check 'native' @('--path',$root,'--script','res://tests/pixel_fx_runner.gd','--','--campaign-v3-data=res://docs/arkanoid_campaign_v3.fx_density.candidate.json','--native-density') 'PIXEL_FX_RUNNER_OK' 60
Write-Output "PIXEL_FX_MINIMUM_OK $run"
