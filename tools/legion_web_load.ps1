param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [ValidateSet(500,750,1000,1500)][int]$Count,
    [ValidateRange(60,3600)][int]$Frames = 120
)
$ErrorActionPreference = 'Stop'
$Project = Split-Path -Parent $PSScriptRoot
$Base = Join-Path $Project ('build\legion\web-load-' + [Guid]::NewGuid().ToString('N'))
$Stage = Join-Path $Base 'project'
$Web = Join-Path $Base 'export'
$Results = Join-Path $Base 'results'
New-Item -ItemType Directory -Force $Stage,$Web,$Results | Out-Null
# Separate project, never change public main scene/export or copy local art,
# tests, old build artifacts, saves, git metadata or docs.
foreach ($Dir in @('scripts','assets','data','scenes')) {
    Copy-Item -LiteralPath (Join-Path $Project $Dir) -Destination $Stage -Recurse
}
foreach ($File in @('project.godot','default_bus_layout.tres','export_presets.cfg')) {
    Copy-Item -LiteralPath (Join-Path $Project $File) -Destination $Stage
}
Copy-Item -LiteralPath (Join-Path $Project 'tests\legion_web_load.gd') -Destination (Join-Path $Stage 'legion_web_load.gd')
$Utf8 = [Text.UTF8Encoding]::new($false)
$Config = [IO.File]::ReadAllText((Join-Path $Stage 'project.godot'))
$OriginalMain = 'run/main_scene="res://scenes/main.tscn"'
if (-not $Config.Contains($OriginalMain)) { throw 'Unexpected project main scene; refusing to export a non-isolated fixture' }
$Config = $Config.Replace($OriginalMain,'run/main_scene="res://legion_web_load.tscn"')
[IO.File]::WriteAllText((Join-Path $Stage 'project.godot'),$Config,$Utf8)
$Scene = @'
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://legion_web_load.gd" id="1"]

[node name="LegionWebLoad" type="Node"]
script = ExtResource("1")
'@
[IO.File]::WriteAllText((Join-Path $Stage 'legion_web_load.tscn'),$Scene,$Utf8)
Write-Host "LEGION_WEB_LOAD_DIR $Base"
& $Godot --headless --path $Stage --editor --import --quit
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
& $Godot --headless --path $Stage --export-release Web (Join-Path $Web 'index.html')
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
if (-not (Test-Path (Join-Path $Web 'index.pck'))) { throw 'Isolated Web PCK missing' }
$Node = (Get-Command node -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$Selection = if ($Count) { "$Count" } else { 'all' }
$Arguments = @((Join-Path $PSScriptRoot 'legion_web_load.mjs'),$Web,$Results,$Selection,"$Frames")
& $Node @Arguments
exit $LASTEXITCODE
