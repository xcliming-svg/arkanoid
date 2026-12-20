# Supplemental test-only correction. Preserve the in-flight immutable
# Phase14 full matrix, normal observer and full Guide recordings.
param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$base=Join-Path $root 'build/campaign_v3'
$prior=Join-Path $base 'foundation_20261219_233649_033'
$previous=Get-Content -Raw -LiteralPath (Join-Path $prior 'checks.json')|ConvertFrom-Json
if ($previous.status -ne 'FINISHED_FOUNDATION_ONLY') {throw 'Wait for original foundation snapshot and root-hash verification'}
$install=$previous.results|Where-Object {$_.name -eq 'v3_candidate_install'}
if ($install.status -ne 'PASS' -or $install.new_sha256 -ne 'EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9') {throw 'Wrong Phase14 candidate'}
if ((Get-FileHash -LiteralPath (Join-Path $root 'docs/arkanoid_campaign_v3.candidate.json') -Algorithm SHA256).Hash -ne $install.new_sha256) {throw 'Root candidate changed'}
$oldSnapshot=Join-Path $prior 'matrix_project'
$manifestPath=Join-Path $prior 'matrix_source_hashes.json'
$manifest=Get-Content -Raw -LiteralPath $manifestPath|ConvertFrom-Json
$run=Join-Path $base ('phase14_supplement_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Path $run|Out-Null
$snapshot=Join-Path $run 'project'
New-Item -ItemType Directory -Path $snapshot|Out-Null
$utf8=[Text.UTF8Encoding]::new($false)
$state=[ordered]@{run=$run;status='RUNNING';data_sha256=$install.new_sha256;prior_run=$prior;prior_manifest_sha256=(Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash;source_manifest_sha256='';runtime_source_identical=$false;results=@();error=''}
$latest=Join-Path $base 'phase14_supplement_latest.json'
$stateFile=Join-Path $run 'checks.json'
function Save-State {
    $json=$state|ConvertTo-Json -Depth 12
    [IO.File]::WriteAllText($stateFile,$json,$utf8)
    [IO.File]::WriteAllText("$latest.tmp",$json,$utf8)
    Move-Item -LiteralPath "$latest.tmp" -Destination $latest -Force
}
function Invoke-Checked([string]$Name,[string[]]$Arguments,[int]$Timeout,[string]$Marker) {
    $out=Join-Path $run "$Name.stdout.log";$err=Join-Path $run "$Name.stderr.log"
    $quoted=@($Arguments|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName=$Godot;$psi.Arguments=$quoted -join ' ';$psi.WorkingDirectory=$snapshot
    $psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $p=[Diagnostics.Process]::new();$p.StartInfo=$psi
    if (!$p.Start()) {throw "Cannot start $Name"}
    $stdoutTask=$p.StandardOutput.ReadToEndAsync();$stderrTask=$p.StandardError.ReadToEndAsync()
    $state.results+=@([ordered]@{name=$Name;status='RUNNING';pid=$p.Id;args=$Arguments;cwd=$snapshot;stdout=$out;stderr=$err})
    Save-State
    $timeoutHit=!$p.WaitForExit($Timeout*1000)
    if ($timeoutHit) {$p.Kill()}
    $p.WaitForExit()
    $exit=$p.ExitCode
    $stdout=$stdoutTask.GetAwaiter().GetResult();$stderr=$stderrTask.GetAwaiter().GetResult()
    $p.Dispose()
    [IO.File]::WriteAllText($out,$stdout,$utf8);[IO.File]::WriteAllText($err,$stderr,$utf8)
    $log=$stdout+"`n"+$stderr
    $bad=$log -match '(?m)SCRIPT ERROR:|^ERROR:|Parse Error|instances were leaked'
    $ok=!$timeoutHit -and $exit -eq 0 -and !$bad -and (!$Marker -or $log.Contains($Marker))
    $state.results[-1]=[ordered]@{name=$Name;status=$(if($ok){'PASS'}else{'FAIL'});exe=$Godot;args=$Arguments;cwd=$snapshot;exit=$exit;timeout=$timeoutHit;elapsed_s=$watch.Elapsed.TotalSeconds;stdout=$out;stderr=$err}
    Save-State
    return $ok
}
try {
    Save-State
    foreach ($name in @('assets','data','docs','scenes','scripts','tests','tools','local','project.godot','default_bus_layout.tres','export_presets.cfg','matrix_candidate.json')) {
        Copy-Item -LiteralPath (Join-Path $oldSnapshot $name) -Destination $snapshot -Recurse
    }
    # Original manifest paths and every copied project input must match.
    foreach ($item in $manifest.PSObject.Properties) {
        $rel=$item.Name
        $dest=Join-Path $snapshot $rel
        if (!(Test-Path -LiteralPath $dest -PathType Leaf) -or (Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash -ne $item.Value) {throw "Snapshot hash mismatch: $rel"}
    }
    $corrections=@('tests/campaign_v3_fixed_growth_runner.gd','tests/campaign_v3_guide_wall_runner.gd','tests/ui/monster_guide.gd','tests/campaign_v3_controlled_required_runner.gd','tests/campaign_v3_migration_stats_runner.gd','tools/ui/monster_guide_v3_browser.mjs')
    $changed=[ordered]@{}
    foreach ($rel in $corrections) {
        $dest=Join-Path $snapshot $rel
        Copy-Item -LiteralPath (Join-Path $root $rel) -Destination $dest -Force
        $hash=(Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash
        if ($hash -ne (Get-FileHash -LiteralPath (Join-Path $root $rel) -Algorithm SHA256).Hash) {throw "Correction readback hash $rel"}
        $changed[$rel]=$hash
    }
    foreach ($item in $manifest.PSObject.Properties) {
        if ($item.Name -in $corrections) {continue}
        if ((Get-FileHash -LiteralPath (Join-Path $snapshot $item.Name) -Algorithm SHA256).Hash -ne $item.Value) {throw "Non-test source drift $($item.Name)"}
    }
    $state.runtime_source_identical=$true
    $newManifest=[ordered]@{}
    foreach ($f in @(Get-ChildItem -LiteralPath $snapshot -Recurse -File)) {
        $rel=$f.FullName.Substring($snapshot.Length+1).Replace([char]92,[char]47)
        $newManifest[$rel]=(Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
    }
    $newManifestPath=Join-Path $run 'source_hashes.json'
    [IO.File]::WriteAllText($newManifestPath,($newManifest|ConvertTo-Json -Depth 5),$utf8)
    $state.source_manifest_sha256=(Get-FileHash -LiteralPath $newManifestPath -Algorithm SHA256).Hash
    $state.results+=@([ordered]@{name='test_only_snapshot';status='PASS';corrections=$changed})
    Save-State
    $oldApp=$env:APPDATA;$oldLocal=$env:LOCALAPPDATA
    $env:APPDATA=Join-Path $run 'appdata';$env:LOCALAPPDATA=Join-Path $run 'localappdata'
    New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA|Out-Null
    if (!(Invoke-Checked 'import' @('--headless','--path',$snapshot,'--import') 600 '')) {throw 'Supplement import failed'}
    $data=Join-Path $snapshot 'matrix_candidate.json'
    $legacy=Join-Path $base 'p0_20261218_235413_522/campaign_v2_legacy.json'
    $migrated=Join-Path $prior 'campaign_v2_migrated.json'
    if ((Get-FileHash -LiteralPath $legacy -Algorithm SHA256).Hash -ne $previous.source_sha256) {throw 'Protected legacy input differs'}
    $null=Invoke-Checked 'migration_numeric_625' @('--headless','--path',$snapshot,'--script','res://tests/campaign_v3_migration_stats_runner.gd','--','--legacy',$legacy,'--migrated',$migrated) 600 'ARKANOID_V3_MIGRATION_STATS_OK'
    $null=Invoke-Checked 'guide_wall_natural' @('--headless','--path',$snapshot,'--script','res://tests/campaign_v3_guide_wall_runner.gd','--','--candidate',$data) 600 'ARKANOID_V3_GUIDE_WALL_OK'
    $guideArgs=@('--path',$snapshot,'res://tests/ui/monster_guide.tscn','--',("--monster-guide-v3-data="+$data),("--monster-guide-replay-dir="+(Join-Path $prior 'guide_replays')),'--monster-guide-v3-smoke')
    $null=Invoke-Checked 'guide_ui_natural_headless' (@('--headless')+$guideArgs) 900 'ARKANOID_V3_MONSTER_GUIDE_SMOKE_OK'
    $null=Invoke-Checked 'guide_ui_natural_native' ($guideArgs + @("--monster-guide-v3-capture="+(Join-Path $run 'guide_native.png'))) 900 'ARKANOID_V3_MONSTER_GUIDE_SMOKE_OK'
    # Runs do not replace the original 240 matrix or no-player observer.
    $growth=Join-Path $run 'fixed_growth_full'
    $gArgs=@('--headless','--path',$snapshot,'--script','res://tests/campaign_v3_fixed_growth_runner.gd','--','--candidate',$data,'--output',$growth)
    $gQuoted=@($gArgs|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
    $g=Start-Process -FilePath $Godot -ArgumentList $gQuoted -WorkingDirectory $snapshot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $run 'fixed_growth_full.stdout.log') -RedirectStandardError (Join-Path $run 'fixed_growth_full.stderr.log')
    $state.results+=@([ordered]@{name='fixed_growth_16';status='RUNNING';pid=$g.Id;state=(Join-Path $growth 'state.json');args=$gArgs;source_manifest_sha256=$state.source_manifest_sha256})
    $controlled=Join-Path $run 'controlled_required_full'
    $cArgs=@('--headless','--path',$snapshot,'--script','res://tests/campaign_v3_controlled_required_runner.gd','--','--candidate',$data,'--output',$controlled)
    $cQuoted=@($cArgs|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
    $c=Start-Process -FilePath $Godot -ArgumentList $cQuoted -WorkingDirectory $snapshot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $run 'controlled_required_full.stdout.log') -RedirectStandardError (Join-Path $run 'controlled_required_full.stderr.log')
    $state.results+=@([ordered]@{name='controlled_required_16';status='RUNNING';pid=$c.Id;state=(Join-Path $controlled 'state.json');args=$cArgs;source_manifest_sha256=$state.source_manifest_sha256})
    $node=(Get-Command node -ErrorAction Stop).Source
    $env:ARKANOID_V3_EXPECTED_HASH=$install.new_sha256.ToLowerInvariant()
    $bArgs=@((Join-Path $snapshot 'tools/ui/monster_guide_v3_browser.mjs'),(Join-Path $prior 'guide_web_s01_export'),(Join-Path $run 'guide_browser_live_diagnostic'),'local','live','1','--diagnostic-600s')
    $bQuoted=@($bArgs|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
    $b=Start-Process -FilePath $node -ArgumentList $bQuoted -WorkingDirectory $snapshot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $run 'guide_browser_live_diagnostic.stdout.log') -RedirectStandardError (Join-Path $run 'guide_browser_live_diagnostic.stderr.log')
    $state.results+=@([ordered]@{name='guide_browser_live_diagnostic';status='RUNNING';pid=$b.Id;args=$bArgs;acceptance_timeout_s=120;diagnostic_timeout_s=600;note='Diagnostic only. Original 120-second browser test remains FAIL.'})
    $state.status='SUPPLEMENT_WORKERS_STARTED';Save-State
} catch {
    $state.status='BLOCKED';$state.error=$_.Exception.Message;Save-State
    throw
} finally {
    if (Test-Path Variable:oldApp) {$env:APPDATA=$oldApp}
    if (Test-Path Variable:oldLocal) {$env:LOCALAPPDATA=$oldLocal}
}
