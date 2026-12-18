param([string]$Godot = '', [ValidatePattern('^\d{8}_\d{6}_\d{3}$')][string]$QaRetryFrom, [switch]$ResumeBalance, [ValidatePattern('^\d{8}_\d{6}_\d{3}$')][string]$ResumeRowsFrom, [ValidateRange(0,64)][int]$ParallelJobs=1)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$oldLocation = Get-Location
$run = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$out = Join-Path $root "build\combat_rework\$run"
New-Item -ItemType Directory -Path $out -Force | Out-Null
$utf8 = [System.Text.UTF8Encoding]::new($false)
$results = [System.Collections.Generic.List[object]]::new()
$rows = [System.Collections.Generic.List[object]]::new()
$envNames = @('ARKANOID_UI_QA_LOOP','ARKANOID_COMBAT_RUN_DIR','ARKANOID_UI_WEB_BUILD','ARKANOID_UI_GEOMETRY','ARKANOID_DROP_QA_DIR')
$oldEnv = @{}
foreach ($key in $envNames) { $oldEnv[$key] = [Environment]::GetEnvironmentVariable($key,'Process') }
function Save-Json([string]$Name,$Value) {
    [IO.File]::WriteAllText((Join-Path $out $Name),(ConvertTo-Json -InputObject $Value -Depth 80),$utf8)
}
function Record([string]$Name,[string]$Status,[string]$Reason,[string]$Log='',[int]$Exit=-1,[int]$Warnings=0) {
    $results.Add([ordered]@{name=$Name;status=$Status;reason=$Reason;log=$Log;exit=$Exit;warnings=$Warnings})
    Save-Json 'checks.json' @($results.ToArray())
    Write-Host "CHECK_$Status $Name $Reason $Log"
}
function Quote-Arg([string]$Value) {
    if ($Value -match '[\s"]') { return '"' + ($Value -replace '"','\"') + '"' }
    return $Value
}
function Run-Check([string]$Name,[string]$Program,[string[]]$Arguments,[string]$Marker='', [int]$Seconds=600) {
    $logPath = Join-Path $out ($Name+'.log')
    $process = $null
    try {
        $start = [Diagnostics.ProcessStartInfo]::new()
        $start.FileName = $Program
        $start.WorkingDirectory = $root
        $start.Arguments = (($Arguments | ForEach-Object { Quote-Arg $_ }) -join ' ')
        $start.UseShellExecute = $false
        $start.RedirectStandardOutput = $true
        $start.RedirectStandardError = $true
        $process = [Diagnostics.Process]::Start($start)
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $timeout = -not $process.WaitForExit($Seconds*1000)
        if ($timeout) {
            & taskkill.exe /PID $process.Id /T /F 2>&1 | Out-Null
            $process.WaitForExit()
        }
        $log = $stdout.GetAwaiter().GetResult() + [Environment]::NewLine + $stderr.GetAwaiter().GetResult()
        [IO.File]::WriteAllText($logPath,$log,$utf8)
        $warnings = [regex]::Matches($log,'(?mi)^\s*WARNING:').Count
        $exit = $process.ExitCode
        $bad = $log -match '(?mi)SCRIPT ERROR:|^\s*ERROR:|Parse Error|instances were leaked|ObjectDB instances leaked|WEB_QA_CONSOLE_ERROR|DROP_ECONOMY_FAIL|BALANCE_RUN_FAIL'
        if ($timeout -or $exit -ne 0 -or $bad -or ($Marker -and $log -notmatch $Marker)) {
            Record $Name 'FAIL' "timeout=$timeout errors=$bad marker=$Marker" $logPath $exit $warnings
            return $false
        }
        Record $Name 'PASS' 'exit and marker checked' $logPath $exit $warnings
        return $true
    } catch {
        Record $Name 'FAIL' $_.Exception.Message $logPath
        return $false
    } finally { if ($process) { $process.Dispose() } }
}
function Generate-Assets {
    $source = Join-Path (Split-Path -Parent $root) 'pixel-cursors-icons-r4'
    $dst = Join-Path $root 'local\drop_economy'
    $license = Get-Content -LiteralPath (Join-Path $source 'LICENSE.txt') -Raw
    if ($license -notmatch 'Willosuna' -or $license -notmatch 'Modify, recolour' -or $license -notmatch 'redistribute') { throw 'Unexpected source license' }
    Add-Type -AssemblyName System.Drawing
    New-Item -ItemType Directory -Path $dst -Force | Out-Null
    $provenance = @('# V1 local game assets','Author: Willosuna / Pixel Cursors & Icons.','Source: sibling pixel-cursors-icons-r4/x1. Game use and recoloring allowed; asset pack redistribution forbidden. Public source inclusion not assumed.','Generated only into ignored local/drop_economy/.')
    foreach ($file in @('LICENSE.txt','x1\orb.png','x1\coin.png','x1\heart.png')) {
        $path = Join-Path $source $file
        $provenance += "$file SHA256: $((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash)"
    }
    $variants = [ordered]@{normal=@('F0EEF5','F0EEF5');fire=@('F59632','FAD246');ice=@('468CE6','5ADCF0');explosion=@('F59632','FAD246')}
    $orb = [System.Drawing.Bitmap]::new((Join-Path $source 'x1\orb.png'))
    try {
        if ($orb.Width -ne 7 -or $orb.Height -ne 7) { throw 'Unexpected orb dimensions' }
        $palette = @{}
        for ($y=0;$y -lt 7;$y++) { for ($x=0;$x -lt 7;$x++) {
            $c=$orb.GetPixel($x,$y)
            if ($c.A -gt 0) { $hex='{0:X2}{1:X2}{2:X2}' -f $c.R,$c.G,$c.B; $palette[$hex]=1+[int]$palette[$hex] }
        } }
        if ($palette.Count -ne 3 -or $palette['181420'] -ne 16 -or $palette['A064E6'] -ne 20 -or $palette['F0EEF5'] -ne 1) { throw 'Unexpected orb palette' }
        foreach ($name in $variants.Keys) {
            $bitmap = [System.Drawing.Bitmap]::new(7,7,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
            try {
                for ($y=0;$y -lt 7;$y++) { for ($x=0;$x -lt 7;$x++) {
                    $c=$orb.GetPixel($x,$y); $hex='{0:X2}{1:X2}{2:X2}' -f $c.R,$c.G,$c.B
                    $replacement=$null
                    if ($c.A -gt 0 -and $hex -eq 'A064E6') { $replacement=$variants[$name][0] }
                    if ($c.A -gt 0 -and $hex -eq 'F0EEF5') { $replacement=$variants[$name][1] }
                    if ($replacement) {
                        $c=[System.Drawing.Color]::FromArgb($c.A,[Convert]::ToInt32($replacement.Substring(0,2),16),[Convert]::ToInt32($replacement.Substring(2,2),16),[Convert]::ToInt32($replacement.Substring(4,2),16))
                    }
                    $bitmap.SetPixel($x,$y,$c)
                } }
                $tmp=Join-Path $out "$name.png"
                $bitmap.Save($tmp,[System.Drawing.Imaging.ImageFormat]::Png)
                $target=Join-Path $dst "$name.png"
                if ((Test-Path -LiteralPath $target) -and (Get-FileHash $target).Hash -ne (Get-FileHash $tmp).Hash) { throw "Existing local asset differs: $target" }
                Copy-Item -LiteralPath $tmp -Destination $target -Force
                $provenance += "$name.png: body $($variants[$name][0]); highlight $($variants[$name][1]); original alpha/outline unchanged."
            } finally { $bitmap.Dispose() }
        }
    } finally { $orb.Dispose() }
    foreach ($name in @('coin','heart')) {
        $src=Join-Path $source "x1\$name.png"
        $img=[System.Drawing.Bitmap]::new($src)
        try {
            $height=if ($name -eq 'coin') {9} else {8}
            if ($img.Width -ne 9 -or $img.Height -ne $height) { throw "Unexpected $name dimensions" }
        } finally { $img.Dispose() }
        $target=Join-Path $dst "$name.png"
        if ((Test-Path -LiteralPath $target) -and (Get-FileHash $target).Hash -ne (Get-FileHash $src).Hash) { throw "Existing local asset differs: $target" }
        Copy-Item -LiteralPath $src -Destination $target -Force
        $provenance += "$name.png: unmodified original."
    }
    foreach ($name in @('normal','fire','ice','explosion','coin','heart')) {
        $provenance += "$name.png SHA256: $((Get-FileHash (Join-Path $dst "$name.png") -Algorithm SHA256).Hash)"
    }
    [IO.File]::WriteAllLines((Join-Path $dst 'SOURCE.md'),$provenance,$utf8)
    [IO.File]::WriteAllLines((Join-Path $out 'asset_provenance.md'),$provenance,$utf8)
}
# HEAD alone cannot identify uncommitted changes made between balance runs.
function Get-BalanceSourceHash {
    $files = @(
        Get-Item -LiteralPath 'project.godot','docs/arkanoid_campaign.json','tools\verify_drop_economy.ps1','tests\combat_balance_runner.gd'
        Get-ChildItem -LiteralPath 'scripts','data','assets\ui\data','scenes' -File -Recurse |
            Where-Object { $_.Name -ne 'arkanoid_campaign.json' -and $_.Extension -in '.gd','.tscn','.tres','.json','.csv','.cfg' }
    )
    $entries = foreach ($file in ($files | Sort-Object FullName)) {
        $relative = $file.FullName.Substring($root.Length + 1)
        $digest = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
        "$relative=$digest"
    }
    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $utf8.GetBytes(($entries -join "`n"))
        return [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','')
    } finally { $sha.Dispose() }
}
function Quantile($Values,[double]$P) {
    $sorted=@($Values | Sort-Object)
    if ($sorted.Count -eq 0) { return $null }
    $idx=($sorted.Count-1)*$P
    $low=[int][Math]::Floor($idx); $high=[int][Math]::Ceiling($idx)
    return [double]$sorted[$low]+([double]$sorted[$high]-[double]$sorted[$low])*($idx-$low)
}
try {
    Set-Location $root
    Write-Output "RUN_DIR $out"
    if ($ResumeBalance -and -not $QaRetryFrom) { throw 'ResumeBalance requires QaRetryFrom' }
    if ($ResumeRowsFrom -and -not $ResumeBalance) { throw 'ResumeRowsFrom requires ResumeBalance' }
    if ((& git branch --show-current) -cne 'main') { throw 'Expected main' }
    $head=(& git rev-parse HEAD)
    $docNames=@('docs/ARKANOID_DROP_ECONOMY_IMPLEMENTATION_PLAN.md','docs/ARKANOID_DROP_ECONOMY_DEVELOPMENT_SPEC.md','docs/ARKANOID_CAMPAIGN_V2_SPEC.md','docs/ARKANOID_CAMPAIGN_V2_IMPLEMENTATION_PLAN.md','docs/arkanoid_campaign.json')
    $docHashes=@{}
    foreach ($doc in $docNames) { $docHashes[$doc]=(Get-FileHash -LiteralPath $doc).Hash }
    & git status --porcelain=v1 --untracked-files=all | Set-Content -LiteralPath (Join-Path $out 'git_before.txt') -Encoding UTF8
    $balanceSourceHash = Get-BalanceSourceHash
    Save-Json 'baseline.json' @{head=$head;documents=$docHashes;branch='main';balance_source_hash=$balanceSourceHash}
    if ($QaRetryFrom) {
        $priorDir=Join-Path $root "build\combat_rework\$QaRetryFrom"
        if (Test-Path -LiteralPath (Join-Path $priorDir 'INVALIDATED.md')) { throw 'Cannot reuse invalidated baseline' }
        $priorBaseline=Get-Content -LiteralPath (Join-Path $priorDir 'baseline.json') -Raw | ConvertFrom-Json
        $priorChecks=Get-Content -LiteralPath (Join-Path $priorDir 'checks.json') -Raw | ConvertFrom-Json
        if ($priorBaseline.head -cne $head -or $priorBaseline.branch -cne 'main') { throw 'QA retry baseline HEAD/branch mismatch' }
        if ($priorBaseline.balance_source_hash -cne $balanceSourceHash) { throw 'Missing or changed balance source hash. Start a fresh run.' }
        foreach ($doc in $docNames) {
            if ($priorBaseline.documents.PSObject.Properties[$doc].Value -ne $docHashes[$doc]) { throw "QA retry document changed: $doc" }
        }
        foreach ($name in @('assets','engine','verify_import_start_export','phase6_model','drop_economy','combat_integration','native_combat','pack_isolation')) {
            if (@($priorChecks | Where-Object { $_.name -eq $name -and $_.status -eq 'PASS' }).Count -ne 1) { throw "QA retry requires prior PASS: $name" }
        }
        $priorAssetLog=Get-Content -LiteralPath (Join-Path $priorDir 'asset_provenance.md') -Raw
        foreach ($name in @('normal','fire','ice','explosion','coin','heart')) {
            $match=[regex]::Match($priorAssetLog,('(?m)^'+[regex]::Escape("$name.png")+' SHA256: ([A-Fa-f0-9]{64})\s*$'))
            if (-not $match.Success -or (Get-FileHash -LiteralPath (Join-Path $root "local\drop_economy\$name.png")).Hash -ne $match.Groups[1].Value) { throw "QA retry asset changed: $name" }
        }
        Copy-Item -LiteralPath (Join-Path $priorDir 'asset_provenance.md') -Destination (Join-Path $out 'asset_provenance.md')
        Record 'baseline_reference' 'PASS' "zero-start verification run $QaRetryFrom, HEAD/docs and required prior results checked"
        Record 'assets' 'PASS' 'local texture hashes match passing baseline; no asset rewrite' (Join-Path $out 'asset_provenance.md')
    } else {
        try { Generate-Assets; Record 'assets' 'PASS' 'local PNG generation and source dimensions/palette verified' (Join-Path $out 'asset_provenance.md') } catch { Record 'assets' 'FAIL' $_.Exception.Message }
    }
    $candidates=@()
    if ($Godot) { $candidates+= $Godot }
    foreach ($name in @('godot','godot_console')) { $cmd=Get-Command $name -ErrorAction SilentlyContinue; if ($cmd) { $candidates+=$cmd.Source } }
    $candidates+= 'C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
    $exe=$null
    foreach ($candidate in $candidates) {
        $cmd=Get-Command $candidate -ErrorAction SilentlyContinue
        if ($cmd) {
            $version=(& $cmd.Source --version 2>&1) -join ' '
            if ($LASTEXITCODE -eq 0 -and $version -match '^4\.7\.2\.stable') { $exe=$cmd.Source; break }
        }
    }
    if (-not $exe) { throw 'Godot 4.7.2 stable console executable missing' }
    $templateCandidates=@((Join-Path $env:APPDATA 'Godot/export_templates/4.7.2.stable/web_nothreads_release.zip'),(Join-Path (Split-Path -Parent $exe) 'editor_data/export_templates/4.7.2.stable/web_nothreads_release.zip'))
    $template=$templateCandidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
    if (!$template) { Record 'templates' 'FAIL' "Missing single-thread release template: $templateCandidates" } else { Record 'templates' 'PASS' "$template SHA256=$((Get-FileHash -LiteralPath $template).Hash)" }
    Record 'engine' 'PASS' "$exe $version"
    $env:ARKANOID_UI_QA_LOOP='combat'
    $env:ARKANOID_COMBAT_RUN_DIR="res://build/combat_rework/$run"
    $env:ARKANOID_UI_WEB_BUILD='web'
    $env:ARKANOID_DROP_QA_DIR=$out
    $ps=(Get-Process -Id $PID).Path
    if ($ResumeBalance) {
        # Reuse only individually verified rows, never the interrupted result.
        # Windows PowerShell 5.1 emits a JSON array as one pipeline object.
        # Assign directly so foreach enumerates the rows, not an outer array.
        $rowDir=$priorDir
        $rowChecks=$priorChecks
        if ($ResumeRowsFrom) {
            $rowDir=Join-Path $root "build\combat_rework\$ResumeRowsFrom"
            if (Test-Path -LiteralPath (Join-Path $rowDir 'INVALIDATED.md')) { throw 'Cannot reuse invalidated row source' }
            $rowBaseline=Get-Content -LiteralPath (Join-Path $rowDir 'baseline.json') -Raw | ConvertFrom-Json
            if ($rowBaseline.head -cne $head -or $rowBaseline.branch -cne 'main') { throw 'Row source HEAD/branch mismatch' }
            if ($rowBaseline.balance_source_hash -cne $balanceSourceHash) { throw 'Cannot reuse balance rows from unknown or changed sources' }
            foreach ($doc in $docNames) { if ($rowBaseline.documents.PSObject.Properties[$doc].Value -ne $docHashes[$doc]) { throw "Row source document changed: $doc" } }
            $rowChecks=Get-Content -LiteralPath (Join-Path $rowDir 'checks.json') -Raw | ConvertFrom-Json
            if (@($rowChecks | Where-Object { $_.name -eq 'baseline_reference' -and $_.status -eq 'PASS' -and $_.reason -like "*$QaRetryFrom*" }).Count -ne 1) { throw 'Row source does not reference verified baseline' }
        }
        $priorRows=Get-Content -LiteralPath (Join-Path $rowDir 'balance_raw.json') -Raw | ConvertFrom-Json
        $seen=@{}
        foreach ($row in $priorRows) {
            if ($row.stage -notin (1..16) -or $row.seed -notin @(1234,2345,3456) -or $row.policy -notin @('none','legal','attack','defense','economy')) { throw ('Invalid prior matrix key: '+($row | ConvertTo-Json -Depth 3 -Compress)) }
            $name='balance_s{0:00}_{1}_{2}' -f [int]$row.stage,$row.seed,$row.policy
            if ($seen.ContainsKey($name)) { throw "Duplicate prior row: $name" }
            $seen[$name]=$true
            $match=@($rowChecks | Where-Object { $_.name -eq $name -and $_.status -eq 'PASS' -and $_.exit -eq 0 })
            if ($match.Count -ne 1) { throw "Prior row lacks successful check: $name" }
            $logPath=[IO.Path]::GetFullPath($match[0].log)
            $allowedRoot=[IO.Path]::GetFullPath((Join-Path $root 'build\combat_rework'))+'\'
            if (-not $logPath.StartsWith($allowedRoot,[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFileName($logPath) -cne "$name.log") { throw "Invalid prior log path: $name" }
            $log=Get-Content -LiteralPath $logPath -Raw
            if ($log -notmatch 'ARKANOID_BALANCE_RUN_OK' -or $log -match '(?mi)SCRIPT ERROR:|^\s*ERROR:|BALANCE_RUN_FAIL') { throw "Prior log failed: $name" }
            $line=($log -split '\r?\n' | Where-Object { $_.StartsWith('BALANCE_RUN ') } | Select-Object -Last 1)
            if (-not $line) { throw "Prior log has no raw row: $name" }
            $fromLog=$line.Substring(12) | ConvertFrom-Json
            if ((ConvertTo-Json -InputObject $row -Depth 80 -Compress) -cne (ConvertTo-Json -InputObject $fromLog -Depth 80 -Compress)) { throw "Prior raw row differs from log: $name" }
            if ($row.initial_budget -ne 0 -or $row.growth_source -ne 'independent_stage_budget_0_earned_only' -or -not $row.conserved -or $row.coins -ne ($row.drops.paid_coins-$row.spent)) { throw "Prior row violates zero-start accounting: $name" }
            $rows.Add($row)
            Record $name 'PASS' "reused verified row from $([IO.Path]::GetFileName($rowDir))" $logPath 0 $match[0].warnings
        }
        Save-Json 'balance_raw.json' @($rows.ToArray())
    } elseif ($QaRetryFrom) {
        # Test-only retry. Do not stop or repeat the existing zero-start balance
        # matrix. Keep the new Web export and all evidence in this run folder.
        $null=Run-Check 'native_ui' $exe @('--path','.','--script','res://tests/native_ui_runner.gd') 'ARKANOID_NATIVE_UI_OK' 900
        $native=Run-Check 'phase6_native' $exe @('--path','.','--script','res://tests/ui/phase6_native_runner.gd') 'ARKANOID_PHASE6_NATIVE_OK' 900
        $webDir=Join-Path $out 'web'
        New-Item -ItemType Directory -Path $webDir -Force | Out-Null
        $env:ARKANOID_UI_WEB_BUILD="combat_rework/$run/web"
        $verified=Run-Check 'web_export' $exe @('--headless','--path','.','--export-release','Web',(Join-Path $webDir 'index.html')) '' 1200
        $fresh=$verified
        foreach ($file in @('index.html','index.wasm','index.pck')) {
            $item=Get-Item -LiteralPath (Join-Path $webDir $file) -ErrorAction SilentlyContinue
            if (-not $item -or $item.Length -le 0) { $fresh=$false }
        }
        if ($fresh) {
            $pack=Join-Path $webDir 'index.pck'
            $null=Run-Check 'web_pack_startup' $exe @('--headless','--main-pack',$pack,'--quit-after','10') 'ARKANOID_SETUP_READY' 180
            $isolated=Join-Path $out 'pack_probe'
            New-Item -ItemType Directory -Path $isolated -Force | Out-Null
            Copy-Item -LiteralPath 'tools\check_pack.gd' -Destination (Join-Path $isolated 'check_pack.gd')
        Copy-Item 'docs/arkanoid_campaign.json' (Join-Path $isolated 'source.json')
            [IO.File]::WriteAllText((Join-Path $isolated 'project.godot'),'config_version=5',$utf8)
            $null=Run-Check 'pack_isolation' $exe @('--headless','--path',$isolated,'--script','res://check_pack.gd','--',$pack) 'ARKANOID_PACK_ISOLATION_OK' 180
            $geometry=Join-Path $out 'ui_regression\assertions.json'
            $node=Get-Command node -ErrorAction SilentlyContinue
            if ($node -and $native -and (Test-Path -LiteralPath $geometry)) {
                $env:ARKANOID_UI_GEOMETRY=$geometry
                $null=Run-Check 'browser_qa' $node.Source @('tools/web_qa.mjs') 'ARKANOID_WEB_QA_OK' 1800
            } else { Record 'browser_qa' 'NOT_RUN' 'Node or passing native geometry missing' }
        } else {
            Record 'web_pack_startup' 'NOT_RUN' 'isolated Web export incomplete'
            Record 'pack_isolation' 'NOT_RUN' 'isolated Web export incomplete'
            Record 'browser_qa' 'NOT_RUN' 'isolated Web export incomplete'
        }
    } else {
    $verifyStart=[DateTime]::UtcNow
    $verified=Run-Check 'verify_import_start_export' $ps @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $root 'tools\verify.ps1'),'-Godot',$exe,'-Export') 'ARKANOID_VERIFY_OK' 1200
    if (-not $verified) {
        # Export failure must not prevent independent headless/native tests.
        $imported=Run-Check 'import_recovery' $exe @('--headless','--path','.','--import') '' 600
        if ($imported) { $null=Run-Check 'startup_recovery' $exe @('--headless','--path','.','--quit-after','10') 'ARKANOID_SETUP_READY' 120 }
    }
    $testNames=[ordered]@{
        campaign_v2=@('campaign_v2_runner','ARKANOID_CAMPAIGN_V2_OK')
        environment=@('battlefield_environment_runner','ARKANOID_BATTLEFIELD_ENVIRONMENT_OK')
        foundation=@('foundation_runner','ARKANOID_FOUNDATION_OK')
        phase6_model=@('ui/phase6_model_runner','ARKANOID_PHASE6_MODEL_OK')
        battlefield=@('battlefield_runner','ARKANOID_BATTLEFIELD_OK')
        enemy_catalog=@('enemy_catalog_runner','ARKANOID_ENEMY_CATALOG_OK')
        legion_runtime=@('legion_runtime_runner','ARKANOID_LEGION_RUNTIME_OK')
        drop_economy=@('drop_economy_runner','ARKANOID_DROP_ECONOMY_OK')
        combat_integration=@('combat_integration_runner','ARKANOID_COMBAT_INTEGRATION_OK')
    }
    $testsOK=@{}
    foreach ($name in $testNames.Keys) {
        $spec=$testNames[$name]
        $testsOK[$name]=Run-Check $name $exe @('--headless','--path','.','--script',("res://tests/"+$spec[0]+'.gd')) $spec[1] 1800
    }
    # The isolated monster guide now shares V2 data and world behavior. Record a
    # complete S01 normal phase, validate every frame and exercise native replay.
    $guideDir=Join-Path $out 'monster_guide'
    New-Item -ItemType Directory -Force $guideDir | Out-Null
    $guideFile=Join-Path $guideDir 'stage-01.bin'
    $guideRecorded=Run-Check 'monster_guide_record_s01' $exe @('--headless','--path','.','--script','res://tools/ui/monster_guide_record.gd','--',$guideFile,'1') 'ARKANOID_MONSTER_REPLAY_OK' 3600
    if ($guideRecorded) {
        $null=Run-Check 'monster_guide_replay_s01' $exe @('--headless','--path','.','--script','res://tests/monster_guide_replay_runner.gd','--',$guideFile,'1') 'ARKANOID_MONSTER_GUIDE_REPLAY_VERIFY_OK' 600
        $null=Run-Check 'monster_guide_native' $exe @('--path','.','res://tests/ui/monster_guide.tscn','--','--monster-guide-smoke',("--monster-guide-replay-dir="+$guideDir)) 'ARKANOID_MONSTER_GUIDE_OK' 900
    } else {
        Record 'monster_guide_replay_s01' 'NOT_RUN' 'complete S01 recording failed'
        $null=Run-Check 'monster_guide_native' $exe @('--path','.','res://tests/ui/monster_guide.tscn','--','--monster-guide-smoke') 'ARKANOID_MONSTER_GUIDE_OK' 900
    }
    # All 506 scheduled waves, full 9,420 seconds, actual app transitions.
    $null=Run-Check 'campaign_timeline' $exe @('--headless','--path','.','--script','res://tests/combat_integration_runner.gd','--','--full-campaign') 'ARKANOID_COMBAT_INTEGRATION_OK' 3600
    $null=Run-Check 'native_ui' $exe @('--path','.','--script','res://tests/native_ui_runner.gd') 'ARKANOID_NATIVE_UI_OK' 900
    $native=Run-Check 'phase6_native' $exe @('--path','.','--script','res://tests/ui/phase6_native_runner.gd') 'ARKANOID_PHASE6_NATIVE_OK' 900
    $null=Run-Check 'native_combat' $exe @('--path','.','--script','res://tests/combat_integration_runner.gd','--','--capture') 'ARKANOID_COMBAT_INTEGRATION_OK' 900
    $geometry=Join-Path $out 'ui_regression\assertions.json'
    $fresh=$verified
    foreach ($file in @('index.html','index.wasm','index.pck')) {
        $item=Get-Item -LiteralPath (Join-Path $root "build\web\$file") -ErrorAction SilentlyContinue
        if (-not $item -or $item.Length -le 0 -or $item.LastWriteTimeUtc -lt $verifyStart.AddSeconds(-2)) { $fresh=$false }
    }
    if ($fresh) {
        if ($template) {
            try {
                Add-Type -AssemblyName System.IO.Compression.FileSystem
                $zip=[IO.Compression.ZipFile]::OpenRead($template)
                try {
                    $wasmEntry=$zip.Entries | Where-Object { $_.Name -like '*.wasm' } | Select-Object -First 1
                    if (!$wasmEntry) { throw 'WASM entry missing from template' }
                    $stream=$wasmEntry.Open()
                    try { $expected=(Get-FileHash -InputStream $stream -Algorithm SHA256).Hash } finally { $stream.Dispose() }
                } finally { $zip.Dispose() }
                $actual=(Get-FileHash -LiteralPath (Join-Path $root 'build/web/index.wasm')).Hash
                if ($actual -ceq $expected) { Record 'web_template_wasm' 'PASS' "WASM matches 4.7.2 template $actual" } else { Record 'web_template_wasm' 'FAIL' "Template=$expected output=$actual" }
            } catch { Record 'web_template_wasm' 'FAIL' $_.Exception.Message }
        } else { Record 'web_template_wasm' 'NOT_RUN' 'template missing' }
        $isolated=Join-Path $out 'pack_probe'
        New-Item -ItemType Directory -Path $isolated -Force | Out-Null
        Copy-Item -LiteralPath 'tools\check_pack.gd' -Destination (Join-Path $isolated 'check_pack.gd')
        Copy-Item 'docs/arkanoid_campaign.json' (Join-Path $isolated 'source.json')
        [IO.File]::WriteAllText((Join-Path $isolated 'project.godot'),'config_version=5',$utf8)
        $null=Run-Check 'pack_isolation' $exe @('--headless','--path',$isolated,'--script','res://check_pack.gd','--',(Join-Path $root 'build\web\index.pck')) 'ARKANOID_PACK_ISOLATION_OK' 180
        $node=Get-Command node -ErrorAction SilentlyContinue
        if ($node -and $native -and (Test-Path -LiteralPath $geometry)) {
            $env:ARKANOID_UI_GEOMETRY=$geometry
            $null=Run-Check 'browser_qa' $node.Source @('tools/web_qa.mjs') 'ARKANOID_WEB_QA_OK' 1800
        } else { Record 'browser_qa' 'NOT_RUN' 'Node or passing native geometry missing' }
    } else {
        Record 'pack_isolation' 'NOT_RUN' 'fresh export not confirmed'
        Record 'browser_qa' 'NOT_RUN' 'fresh export not confirmed'
    }
    }
    if (-not $ResumeBalance -and -not $QaRetryFrom) {
        # Test-only export, separate from build/web, with the exact production code/data/art.
        # No test scene or browser bridge is added to the release pack.
        try {
            $node=Get-Command node -ErrorAction SilentlyContinue
            if (-not $verified -or -not $node) { Record 'campaign_web_qa' 'NOT_RUN' 'production export or Node missing' }
            else {
                $probe=Join-Path $out 'campaign_probe_project'
                New-Item -ItemType Directory -Path $probe -Force | Out-Null
                foreach ($dir in @('assets','data','scenes','scripts','local')) {
                    Copy-Item -LiteralPath (Join-Path $root $dir) -Destination $probe -Recurse
                }
                Copy-Item -LiteralPath 'default_bus_layout.tres' -Destination $probe
                New-Item -ItemType Directory -Path (Join-Path $probe 'tests') -Force | Out-Null
                foreach ($name in @('campaign_web_qa.gd','campaign_web_qa.tscn')) {
                    Copy-Item -LiteralPath (Join-Path $root "tests/$name") -Destination (Join-Path $probe 'tests')
                }
                $project=(Get-Content -LiteralPath 'project.godot' -Raw).Replace('res://scenes/main.tscn','res://tests/campaign_web_qa.tscn')
                [IO.File]::WriteAllText((Join-Path $probe 'project.godot'),$project,$utf8)
                $preset=(Get-Content -LiteralPath 'export_presets.cfg' -Raw).Replace('tests/*,tests/**/*,','')
                [IO.File]::WriteAllText((Join-Path $probe 'export_presets.cfg'),$preset,$utf8)
                $qaWeb=Join-Path $out 'campaign_web'
                New-Item -ItemType Directory -Path $qaWeb -Force | Out-Null
                $probeImported=Run-Check 'campaign_web_import' $exe @('--headless','--path',$probe,'--import') '' 600
                if ($probeImported -and (Run-Check 'campaign_web_export' $exe @('--headless','--path',$probe,'--export-release','Web',(Join-Path $qaWeb 'index.html')) '' 900)) {
                    $env:ARKANOID_UI_WEB_BUILD="combat_rework/$run/campaign_web"
                    $null=Run-Check 'campaign_web_qa' $node.Source @('tools/web_qa.mjs') 'ARKANOID_WEB_QA_OK' 900
                    $env:ARKANOID_UI_WEB_BUILD='web'
                } else { Record 'campaign_web_qa' 'NOT_RUN' 'probe import/export failed' }
            }
        } catch { Record 'campaign_web_qa' 'FAIL' $_.Exception.Message }
    }
    if ($ResumeBalance -or (-not $QaRetryFrom -and $testsOK['drop_economy'] -and $testsOK['combat_integration'])) {
        $queue=[System.Collections.Generic.Queue[object]]::new()
        foreach ($stage in 1..16) {
            foreach ($seed in @(1234,2345,3456)) {
                foreach ($policy in @('none','legal','attack','defense','economy')) {
                    $name="balance_s{0:00}_{1}_{2}" -f $stage,$seed,$policy
                    if ($ResumeBalance -and $seen.ContainsKey($name)) { continue }
                    $queue.Enqueue([pscustomobject]@{name=$name;stage=$stage;seed=$seed;policy=$policy})
                }
            }
        }
        # Each worker runs the same complete deterministic production tick loop.
        # Only the parent writes result/check JSON; each child owns its log.
        if ($ParallelJobs -eq 0) {
            $hardware=Get-CimInstance Win32_ComputerSystem
            $os=Get-CimInstance Win32_OperatingSystem
            $physical=[int]$hardware.NumberOfLogicalProcessors
            $cores=[int]((Get-CimInstance Win32_Processor | Measure-Object NumberOfCores -Sum).Sum)
            $memorySlots=[int][Math]::Floor([Math]::Max(0,[double]$os.FreePhysicalMemory-2097152)/524288)
            $ParallelJobs=[Math]::Max(1,[Math]::Min(32,[Math]::Min([Math]::Max(1,$cores),$memorySlots)))
            Save-Json 'parallel_hardware.json' @{logical=$physical;cores=$cores;free_kib=$os.FreePhysicalMemory;workers=$ParallelJobs}
        }
        $active=[System.Collections.Generic.List[object]]::new()
        try {
            while ($queue.Count -gt 0 -or $active.Count -gt 0) {
                while ($queue.Count -gt 0 -and $active.Count -lt $ParallelJobs) {
                    $job=$queue.Dequeue()
                    $start=[Diagnostics.ProcessStartInfo]::new()
                    $start.FileName=$exe
                    $start.WorkingDirectory=$root
                    $argsList=@('--headless','--path','.','--script','res://tests/combat_balance_runner.gd','--',"--stage=$($job.stage)","--seed=$($job.seed)","--policy=$($job.policy)")
                    $start.Arguments=(($argsList | ForEach-Object { Quote-Arg $_ }) -join ' ')
                    $start.UseShellExecute=$false
                    $start.RedirectStandardOutput=$true
                    $start.RedirectStandardError=$true
                    $process=[Diagnostics.Process]::Start($start)
                    $active.Add([pscustomobject]@{job=$job;process=$process;stdout=$process.StandardOutput.ReadToEndAsync();stderr=$process.StandardError.ReadToEndAsync();started=[DateTime]::UtcNow})
                }
                foreach ($worker in $active.ToArray()) {
                    $expired=([DateTime]::UtcNow-$worker.started).TotalSeconds -gt 1800
                    if (-not $worker.process.HasExited -and -not $expired) { continue }
                    $name=$worker.job.name
                    $logPath=Join-Path $out "$name.log"
                    if ($expired -and -not $worker.process.HasExited) { & taskkill.exe /PID $worker.process.Id /T /F 2>&1 | Out-Null }
                    $worker.process.WaitForExit()
                    $log=$worker.stdout.GetAwaiter().GetResult()+[Environment]::NewLine+$worker.stderr.GetAwaiter().GetResult()
                    [IO.File]::WriteAllText($logPath,$log,$utf8)
                    $warnings=[regex]::Matches($log,'(?mi)^\s*WARNING:').Count
                    $exit=$worker.process.ExitCode
                    $worker.process.Dispose()
                    $null=$active.Remove($worker)
                    $bad=$log -match '(?mi)SCRIPT ERROR:|^\s*ERROR:|Parse Error|instances were leaked|ObjectDB instances leaked|BALANCE_RUN_FAIL'
                    $line=($log -split '\r?\n' | Where-Object { $_.StartsWith('BALANCE_RUN ') } | Select-Object -Last 1)
                    if ($expired -or $exit -ne 0 -or $bad -or $log -notmatch 'ARKANOID_BALANCE_RUN_OK' -or -not $line) {
                        Record $name 'FAIL' "timeout=$expired errors=$bad marker/row required" $logPath $exit $warnings
                        continue
                    }
                    $row=$line.Substring(12) | ConvertFrom-Json
                    if ($row.stage -ne $worker.job.stage -or $row.seed -ne $worker.job.seed -or $row.policy -cne $worker.job.policy -or $row.initial_budget -ne 0 -or $row.growth_source -ne 'independent_stage_budget_0_earned_only' -or -not $row.conserved -or $row.coins -ne ($row.drops.paid_coins-$row.spent)) {
                        Record $name 'FAIL' 'row identity/zero-start accounting mismatch' $logPath $exit $warnings
                        continue
                    }
                    Record $name 'PASS' 'exit, marker and accounting checked' $logPath $exit $warnings
                    $rows.Add($row)
                    Save-Json 'balance_raw.json' @($rows.ToArray())
                }
                if ($active.Count -gt 0) { Start-Sleep -Milliseconds 150 }
            }
        } finally {
            foreach ($worker in $active.ToArray()) {
                if (-not $worker.process.HasExited) { & taskkill.exe /PID $worker.process.Id /T /F 2>&1 | Out-Null }
                $worker.process.Dispose()
            }
        }
        $summary=@()
        foreach ($group in ($rows | Group-Object stage,policy)) {
            $measurements=@($group.Group)
            $item=[ordered]@{stage=$measurements[0].stage;policy=$measurements[0].policy;n=$measurements.Count;wins=@($measurements|Where-Object {$_.report.outcome -eq 'boss_defeated'}).Count;retry=@($measurements|Where-Object {$_.retry_required}).Count}
            foreach ($field in @('coins','coins_per_hour','purchase_count','spent','wall_hp','settlement_ticks','boss_share')) {
                $values=@($measurements | ForEach-Object { $_.$field })
                $item[$field]=@{p10=(Quantile $values 0.1);median=(Quantile $values 0.5);p90=(Quantile $values 0.9)}
            }
            foreach ($field in @('generated_coins','paid_coins','discarded_coins','generated_coin_tokens','generated_heart_tokens','effective_heal','excess_heal','discarded_heal')) {
                $values=@($measurements | ForEach-Object { $_.drops.$field })
                $item[$field]=@{p10=(Quantile $values 0.1);median=(Quantile $values 0.5);p90=(Quantile $values 0.9)}
            }
            foreach ($field in @('kills','entered','requested','entry_delay_ticks','max_entry_delay_ticks','not_admitted','wall_damage','kills_per_minute','boss_fight_ticks','generated_per_minute','collection_ratio')) {
                $values=@($measurements | ForEach-Object { $_.report.$field })
                $item[$field]=@{p10=(Quantile $values 0.1);median=(Quantile $values 0.5);p90=(Quantile $values 0.9)}
            }
            $summary+=$item
        }
        Save-Json 'balance_summary.json' $summary
        if ($rows.Count -eq 240 -and $summary.Count -eq 80) { Record 'balance_matrix' 'PASS' '240 raw rows, 80 stage/policy groups' (Join-Path $out 'balance_summary.json') }
        else { Record 'balance_matrix' 'FAIL' "$($rows.Count)/240 raw rows; $($summary.Count)/80 groups" }
    } elseif (-not $QaRetryFrom) { Record 'balance_matrix' 'NOT_RUN' 'dependent drop or integration tests failed' }
    $diff=& git -c core.safecrlf=false diff --check 2>&1
    $diffExit=$LASTEXITCODE
    $diff | Set-Content -LiteralPath (Join-Path $out 'git_diff_check.log') -Encoding UTF8
    if ($diffExit -eq 0) { Record 'git_diff_check' 'PASS' 'no whitespace errors' } else { Record 'git_diff_check' 'FAIL' 'git diff --check failed' }
    $preserved=((& git rev-parse HEAD) -ceq $head) -and ((& git branch --show-current) -ceq 'main')
    foreach ($doc in $docNames) { $preserved=$preserved -and ((Get-FileHash -LiteralPath $doc).Hash -eq $docHashes[$doc]) }
    $preserved = $preserved -and ((Get-BalanceSourceHash) -ceq $balanceSourceHash)
    if ($preserved) { Record 'preservation' 'PASS' 'HEAD, branch, plan documents and balance sources unchanged' } else { Record 'preservation' 'FAIL' 'protected baseline changed' }
    & git status --porcelain=v1 --untracked-files=all | Set-Content -LiteralPath (Join-Path $out 'git_after.txt') -Encoding UTF8
} catch {
    Record 'verification_exception' 'FAIL' $_.Exception.Message
} finally {
    foreach ($key in $envNames) { [Environment]::SetEnvironmentVariable($key,$oldEnv[$key],'Process') }
    Set-Location $oldLocation
    Save-Json 'checks.json' @($results.ToArray())
    $bad=@($results | Where-Object {$_.status -ne 'PASS'})
    Save-Json 'complete.json' @{run=$run;mode=$(if ($ResumeBalance) {'balance_resume'} elseif ($QaRetryFrom) {'qa_retry'} else {'full'});baseline_run=$QaRetryFrom;checks=$results.Count;failed_or_not_run=$bad.Count;balance_rows=$rows.Count;success=($bad.Count -eq 0)}
}
if ($bad.Count -ne 0) { Write-Output 'ARKANOID_DROP_VERIFY_FAILED'; exit 1 }
Write-Output 'ARKANOID_DROP_VERIFY_OK'
exit 0
