param(
    [Parameter(Mandatory=$true)]
    [ValidateSet('Native','Web','Browser','Balance')]
    [string]$Mode
)
$ErrorActionPreference = 'Stop'
$root = 'C:\GPT-Workspace\arkanoid'
$exe = 'C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
if ((Get-Location).Path -ine $root) { throw 'Unexpected cwd' }
if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Godot missing' }

function Read-Git {
    $lines = & git -C $root @args
    if ($LASTEXITCODE -ne 0) { throw "Git failed: $args" }
    $lines
}
$baselineHead = Read-Git 'rev-parse' 'HEAD'
$baselineStatus = @(Read-Git 'status' '--porcelain' '--untracked-files=all')
function Confirm-Repo {
    if ((Read-Git 'branch' '--show-current') -cne 'feature/combat-rework' -or (Read-Git 'rev-parse' 'HEAD') -cne $baselineHead) { throw 'Unexpected branch/HEAD' }
    if (@(Read-Git 'diff' '--cached' '--name-only').Count -ne 0) { throw 'Staged changes' }
    $actual = @(Read-Git 'status' '--porcelain' '--untracked-files=all')
    if (($actual -join '|') -cne ($baselineStatus -join '|')) { throw 'Unexpected working tree change' }
}
function Source-Signature {
    $paths = @(
        Read-Git 'ls-files' '--' 'scripts' 'tests' 'tools' 'assets/ui/data' 'assets/i18n' 'data/battlefields' 'docs' 'README.md' 'project.godot' 'export_presets.cfg'
        Read-Git 'ls-files' '--others' '--exclude-standard'
    ) | Where-Object { $_ -match '\.(gd|tscn|tres|mjs|ps1|godot|cfg|md|po)$' }
    $paths = @($paths) + @(
        'local/legion/spritesheet.png'
        'local/legion/spritesheet.png.import'
    )
    # Comparison sprites are optional on a fresh clone; protect them when present.
    $paths = @($paths) + @(@('local/legion/sprites/.gdignore') + @(1..49 | ForEach-Object { "local/legion/sprites/sprite$_.png" }) | Where-Object { Test-Path -LiteralPath (Join-Path $root $_) -PathType Leaf })
    $result = [ordered]@{}
    foreach ($path in ($paths | Sort-Object -Unique)) {
        $result[$path] = (Get-FileHash -LiteralPath (Join-Path $root $path) -Algorithm SHA256).Hash
    }
    ConvertTo-Json -InputObject $result -Compress
}
Confirm-Repo
$signature = Source-Signature
$version = & $exe --version
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.7\.2\.stable') { throw 'Unexpected Godot version' }
Write-Output $version
$base = Join-Path $root 'build\combat_rework'
$pointer = Join-Path $base 'remaining_verified_native.txt'
if ($Mode -eq 'Native') {
    $run = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
    $out = Join-Path $base $run
    New-Item -ItemType Directory -Path $out | Out-Null
} else {
    $run = (Get-Content -LiteralPath $pointer -Raw).Trim()
    if ($run -notmatch '^\d{8}_\d{6}_\d{3}$') { throw 'Invalid native run ID' }
    $out = Join-Path $base $run
    if ((Get-Content -LiteralPath (Join-Path $out 'source_signature.json') -Raw).Trim() -cne $signature) { throw 'Sources changed since native acceptance; repeat Native' }
}
Write-Output "RUN_DIR $out"

function Run-Check {
    param([string]$Name,[string]$Program,[string[]]$Arguments,[string]$Marker='')
    $previous = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $output = & $Program @Arguments 2>&1
        $exit = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previous }
    $lines = @($output | ForEach-Object { "$_" })
    $log = $lines -join "`n"
    $logPath = Join-Path $out ($Name+'.log')
    if (Test-Path -LiteralPath $logPath) {
        $logPath = Join-Path $out ($Name+'_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff')+'.log')
    }
    $lines | Set-Content -LiteralPath $logPath -Encoding UTF8
    if ($exit -ne 0 -or $log -match '(?mi)SCRIPT ERROR:|^ERROR:|Parse Error|instances were leaked|ObjectDB instances leaked|WEB_QA_CONSOLE_ERROR' -or ($Marker -ne '' -and $log -notmatch $Marker)) {
        $lines | Select-Object -Last 80 | Write-Output
        throw "CHECK_FAIL $Name exit=$exit log=$logPath"
    }
    $lines | Where-Object { $_ -match 'checks=|failures=|failed=|ARKANOID_.*OK|ARKANOID_SETUP_READY|COMBAT_NATIVE_CAPTURE|BALANCE_RUN |BALANCE_PILOT |WEB_QA_DIR|PACK_SKILL_TEXTURES' } | Write-Output
    Write-Output "CHECK_PASS $Name log=$logPath"
}

$oldLoop = $env:ARKANOID_UI_QA_LOOP
$oldRun = $env:ARKANOID_COMBAT_RUN_DIR
$oldWeb = $env:ARKANOID_UI_WEB_BUILD
$oldGeometry = $env:ARKANOID_UI_GEOMETRY
try {
    switch ($Mode) {
        'Native' {
            $env:ARKANOID_UI_QA_LOOP = 'combat'
            $env:ARKANOID_COMBAT_RUN_DIR = "res://build/combat_rework/$run"
            Run-Check import $exe @('--headless','--path','.','--import')
            Run-Check catalog $exe @('--headless','--path','.','--script','res://tests/enemy_catalog_runner.gd') 'ARKANOID_ENEMY_CATALOG_OK'
            Run-Check legion $exe @('--headless','--path','.','--script','res://tests/legion_runtime_runner.gd') 'ARKANOID_LEGION_RUNTIME_OK'
            Run-Check combat_integration $exe @('--headless','--path','.','--script','res://tests/combat_integration_runner.gd') 'ARKANOID_COMBAT_INTEGRATION_OK'
            Run-Check battlefield $exe @('--headless','--path','.','--script','res://tests/battlefield_runner.gd') 'ARKANOID_BATTLEFIELD_OK'
            Run-Check phase6_model $exe @('--headless','--path','.','--script','res://tests/ui/phase6_model_runner.gd') 'ARKANOID_PHASE6_MODEL_OK'
            Run-Check foundation $exe @('--headless','--path','.','--script','res://tests/foundation_runner.gd') 'ARKANOID_FOUNDATION_OK'
            Run-Check startup $exe @('--headless','--path','.','--quit-after','10') 'ARKANOID_SETUP_READY'
            Run-Check native_combat $exe @('--path','.','--script','res://tests/combat_integration_runner.gd','--','--capture') 'ARKANOID_COMBAT_INTEGRATION_OK'
            Run-Check native_ui $exe @('--path','.','--script','res://tests/ui/phase6_native_runner.gd') 'ARKANOID_PHASE6_NATIVE_OK'
            Run-Check balance_syntax $exe @('--headless','--path','.','--check-only','--script','res://tests/combat_balance_runner.gd')
            foreach ($file in @('s01_integration.png','s16_integration.png','ui_regression/assertions.json')) {
                if ((Get-Item -LiteralPath (Join-Path $out $file)).Length -le 0) { throw "Empty $file" }
            }
        }
        'Web' {
            $web = Join-Path $out 'web'
            New-Item -ItemType Directory -Path $web | Out-Null
            Run-Check export $exe @('--headless','--path','.','--export-release','Web',(Join-Path $web 'index.html'))
            foreach ($file in @('index.html','index.wasm','index.pck')) {
                if ((Get-Item -LiteralPath (Join-Path $web $file)).Length -le 0) { throw "Empty export $file" }
            }
            $pack = Join-Path $web 'index.pck'
            Run-Check pack_startup $exe @('--headless','--main-pack',$pack,'--quit-after','10') 'ARKANOID_SETUP_READY'
            $isolated = Join-Path $out 'pack_probe'
            New-Item -ItemType Directory -Path $isolated | Out-Null
            Copy-Item -LiteralPath 'tools\check_pack.gd' -Destination (Join-Path $isolated 'check_pack.gd')
    Copy-Item 'docs/arkanoid_campaign.json' (Join-Path $isolated 'source.json')
            Set-Content -LiteralPath (Join-Path $isolated 'project.godot') -Encoding ASCII -Value 'config_version=5'
            Run-Check pack $exe @('--headless','--path',$isolated,'--script','res://check_pack.gd','--',$pack) 'ARKANOID_PACK_ISOLATION_OK'
        }
        'Browser' {
            if (-not (Test-Path -LiteralPath (Join-Path $out 'web_pass.txt') -PathType Leaf)) { throw 'Web pack acceptance required' }
            $node = (Get-Command node -ErrorAction Stop).Source
            $env:ARKANOID_UI_WEB_BUILD = "combat_rework/$run/web"
            $env:ARKANOID_UI_GEOMETRY = Join-Path $out 'ui_regression\assertions.json'
            Run-Check web_syntax $node @('--check','tools/web_qa.mjs')
            Run-Check web_qa $node @('tools/web_qa.mjs') 'ARKANOID_WEB_QA_OK'
        }
        'Balance' {
            Run-Check balance_s02 $exe @('--headless','--path','.','--script','res://tests/combat_balance_runner.gd','--','--stage=2','--seed=1234') 'ARKANOID_BALANCE_RUN_OK'
        }
    }
} finally {
    $env:ARKANOID_UI_QA_LOOP = $oldLoop
    $env:ARKANOID_COMBAT_RUN_DIR = $oldRun
    $env:ARKANOID_UI_WEB_BUILD = $oldWeb
    $env:ARKANOID_UI_GEOMETRY = $oldGeometry
    Confirm-Repo
    if ((Source-Signature) -cne $signature) { throw 'Protected source or asset changed' }
    Write-Output 'PRESERVATION_OK'
}
if ($Mode -eq 'Native') {
    Set-Content -LiteralPath (Join-Path $out 'source_signature.json') -Value $signature -Encoding UTF8
    Set-Content -LiteralPath $pointer -Value $run -Encoding ASCII
} elseif ($Mode -eq 'Web') {
    Set-Content -LiteralPath (Join-Path $out 'web_pass.txt') -Value $run -Encoding ASCII
}
Write-Output "ARKANOID_REMAINING_$($Mode.ToUpperInvariant())_OK"
