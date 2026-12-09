param([Parameter(Mandatory=$true)][string]$Godot, [switch]$GuiAssetsAfter)
# Final requirement-based acceptance; no git staging/commit or deployment.
Set-Location (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
$env:ARKANOID_UI_QA_LOOP = if ($GuiAssetsAfter) { 'guiassets_after' } else { 'final' }
$WebBuild = if ($GuiAssetsAfter) { 'web_guiassets_after' } else { 'web' }
$LogDir = if ($GuiAssetsAfter) { 'build\ui_guiassets_after' } else { 'build\ui_standard_final' }
$env:ARKANOID_UI_GEOMETRY = Join-Path $LogDir 'assertions.json'
$env:ARKANOID_UI_WEB_BUILD = $WebBuild
New-Item -ItemType Directory -Force $LogDir | Out-Null
$Failures = [System.Collections.Generic.List[string]]::new()

function Run-Check {
    param([string]$Name,[string]$Exe,[string[]]$Arguments,[string]$Marker='')
    $Log = Join-Path $LogDir ($Name + '.log')
    # Windows PowerShell treats redirected native stderr as non-terminating
    # errors. Fault-injection warnings must not abort the acceptance runner.
    # Keep the caller's Stop policy for PowerShell operations, and judge native
    # commands by their exit code, required marker and complete logged errors.
    $PreviousErrorAction = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        & $Exe @Arguments *> $Log
        $Code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $PreviousErrorAction
    }
    $Body = Get-Content $Log -Raw
    if ($Code -ne 0 -or ($Marker -and $Body -notmatch $Marker) -or $Body -match '(?m)SCRIPT ERROR:|^ERROR:| : ERROR:|instances were leaked') {
        $Failures.Add($Name)
        Write-Host "ACCEPTANCE_FAIL $Name exit=$Code"
    } else {
        Write-Host "ACCEPTANCE_PASS $Name"
    }
    Get-Content $Log | Select-String 'GUIASSETS_GENERATOR_OK|ARKANOID_|PHASE6_.*FAIL|PHASE6_REAL_FOCUS|PHASE6_DETAIL_SCROLL|NATIVE_UI_FOCUS|WEB_QA_FAIL|WEB_QA_DIR|SCRIPT ERROR|ERROR:'
}
Run-Check -Name 'diff' -Exe 'git' -Arguments @('diff','--check')
Run-Check -Name 'guiassets' -Exe 'node' -Arguments @('tools/ui/generate_guiassets.mjs','--check') -Marker 'GUIASSETS_GENERATOR_OK --check'
if ($GuiAssetsAfter) {
    Run-Check -Name 'guiassets_source' -Exe 'node' -Arguments @('tools/ui/generate_guiassets.mjs','--check-source') -Marker 'GUIASSETS_GENERATOR_OK --check-source'
}
Run-Check -Name 'tokens' -Exe 'node' -Arguments @('tools/ui/generate_tokens.mjs','--check') -Marker 'ARKANOID_PHASE6_TOKENS_OK'
Run-Check -Name 'web_syntax' -Exe 'node' -Arguments @('--check','tools/web_qa.mjs')
try {
    .\tools\verify.ps1 -Godot $Godot *> "$LogDir\verify.log"
    if ((Get-Content "$LogDir\verify.log" -Raw) -notmatch 'ARKANOID_VERIFY_OK') { throw 'Missing verify marker' }
    Write-Host 'ACCEPTANCE_PASS verify'
} catch {
    $Failures.Add('verify')
    Write-Host "ACCEPTANCE_FAIL verify $_"
}
Run-Check -Name 'model' -Exe $Godot -Arguments @('--headless','--path','.','--script','res://tests/ui/phase6_model_runner.gd') -Marker 'ARKANOID_PHASE6_MODEL_OK'
Run-Check -Name 'foundation' -Exe $Godot -Arguments @('--headless','--path','.','--script','res://tests/foundation_runner.gd') -Marker 'ARKANOID_FOUNDATION_OK'
Run-Check -Name 'native' -Exe $Godot -Arguments @('--path','.','--script','res://tests/ui/phase6_native_runner.gd') -Marker 'ARKANOID_PHASE6_NATIVE_OK'
Run-Check -Name 'legacy_native' -Exe $Godot -Arguments @('--path','.','--script','res://tests/native_ui_runner.gd') -Marker 'ARKANOID_NATIVE_UI_OK'
$ExportOk = $false
try {
     .\tools\verify.ps1 -Godot $Godot -Export -WebBuild $WebBuild *> "$LogDir\export.log"
    if ((Get-Content "$LogDir\export.log" -Raw) -notmatch 'ARKANOID_VERIFY_OK') { throw 'Missing export marker' }
    $ExportOk = $true
    Write-Host 'ACCEPTANCE_PASS export'
} catch {
    $Failures.Add('export')
    Write-Host "ACCEPTANCE_FAIL export $_"
}
if ($ExportOk) {
    $pack = (Resolve-Path (Join-Path ('build\' + $WebBuild) 'index.pck')).Path
    $checker = (Resolve-Path .\tools\check_pack.gd).Path
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('arkanoid-pack-' + [guid]::NewGuid())
    New-Item -ItemType Directory $tmp | Out-Null
    Copy-Item $checker (Join-Path $tmp 'check_pack.gd')
    Set-Content -Path (Join-Path $tmp 'project.godot') -Encoding ASCII -Value 'config_version=5'
    Run-Check -Name 'pack' -Exe $Godot -Arguments @('--headless','--path',$tmp,'--script','res://check_pack.gd','--',$pack) -Marker 'ARKANOID_PACK_ISOLATION_OK'
    if (-not $Failures.Contains('native')) {
        Run-Check -Name 'web' -Exe 'node' -Arguments @('tools/web_qa.mjs') -Marker 'ARKANOID_WEB_QA_OK'
    } else {
        $Failures.Add('web_not_run')
        Write-Host 'ACCEPTANCE_NOT_RUN web native prerequisite failed'
    }
}
Write-Host "UI_FINAL_ACCEPTANCE_FAILED=$($Failures.Count)"
if ($Failures.Count -gt 0) {
    Write-Host ($Failures -join ', ')
    exit 1
}
exit 0
