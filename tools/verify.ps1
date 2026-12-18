param([string]$Godot = "godot", [switch]$Export, [ValidateSet("web", "web_guiassets_before", "web_guiassets_after", "web_v5")][string]$WebBuild = "web")
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
if ($Godot -eq "godot" -and -not (Get-Command $Godot -ErrorAction SilentlyContinue)) {
    $Godot = "godot_console"
}
$exe = (Get-Command $Godot -ErrorAction Stop).Source
$version = & $exe --version
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.7\.2\.stable') { throw "Expected Godot 4.7.2 stable: $version" }
function Invoke-CheckedGodot {
    param([string[]]$Arguments, [switch]$Ready)
    $output = & $exe @Arguments 2>&1
    $exit = $LASTEXITCODE
    $output | ForEach-Object { Write-Host $_ }
    $log = $output -join "`n"
    if ($exit -ne 0 -or $log -match '(?m)SCRIPT ERROR:|^ERROR:|instances were leaked') { throw "Godot failed: $exit" }
    if ($Ready -and $log -notmatch 'ARKANOID_SETUP_READY') { throw "Startup marker missing" }
}
Invoke-CheckedGodot -Arguments @('--headless','--path','.','--script','res://tools/generate_campaign.gd')
Invoke-CheckedGodot -Arguments @('--headless','--path','.','--import')
Invoke-CheckedGodot -Arguments @('--headless','--path','.','--quit-after','10') -Ready
if ($Export) {
    $WebDir = 'build/' + $WebBuild
    New-Item -ItemType Directory -Force $WebDir | Out-Null
    Invoke-CheckedGodot -Arguments @('--headless','--path','.','--export-release','Web',($WebDir + '/index.html'))
    foreach ($file in @('index.html','index.wasm','index.pck')) {
        $item = Get-Item ($WebDir + "/" + $file)
        if ($item.Length -eq 0) { throw "Empty export: $file" }
    }
    Invoke-CheckedGodot -Arguments @('--headless','--main-pack',($WebDir + '/index.pck'),'--quit-after','10') -Ready
}
Write-Host "ARKANOID_VERIFY_OK"
