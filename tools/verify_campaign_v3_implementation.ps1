# Phase 15 implementation-only functional installation. User waived further
# performance verification; no benchmark, balance matrix, or full replay run
# is launched. All prior evidence remains untouched.
param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$base=Join-Path $root 'build/campaign_v3'
$run=Join-Path $base ('implementation_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Path $run|Out-Null
$utf8=[Text.UTF8Encoding]::new($false)
$latest=Join-Path $base 'implementation_latest.json'
$oldData=Join-Path $root 'docs/arkanoid_campaign_v3.candidate.json'
$legacy=Join-Path $base 'p0_20261218_235413_522/campaign_v2_legacy.json'
$legacyRoot=Join-Path $root 'docs/arkanoid_campaign.json'
$oldHash='EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9'
$legacyHash='415DB435AB5E2470D95D5EA11E6FF7B032D9FECEF40DBB61FAC1FDA200370580'
$state=[ordered]@{run=$run;status='RUNNING';version='';old_sha256=$oldHash;new_sha256='';source_hashes=@{};results=@();scope='implementation_functional_only';performance='NOT_RUN_USER_WAIVED';full_acceptance=$false;error=''}
function Save-State {
    $json=$state|ConvertTo-Json -Depth 12
    [IO.File]::WriteAllText((Join-Path $run 'checks.json'),$json,$utf8)
    [IO.File]::WriteAllText("$latest.tmp",$json,$utf8)
    Move-Item -LiteralPath "$latest.tmp" -Destination $latest -Force
}
function Run-Checked([string]$Name,[string]$Exe,[string[]]$Arguments,[int]$Timeout,[string]$Marker) {
    $out=Join-Path $run "$Name.stdout.log";$err=Join-Path $run "$Name.stderr.log"
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName=$Exe;$psi.Arguments=(@($Arguments|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}}) -join ' ')
    $psi.WorkingDirectory=$root;$psi.UseShellExecute=$false;$psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true;$psi.RedirectStandardError=$true
    $p=[Diagnostics.Process]::new();$p.StartInfo=$psi
    $watch=[Diagnostics.Stopwatch]::StartNew()
    if (!$p.Start()) {throw "Cannot start $Name"}
    $stdoutTask=$p.StandardOutput.ReadToEndAsync();$stderrTask=$p.StandardError.ReadToEndAsync()
    $state.results+=@([ordered]@{name=$Name;status='RUNNING';exe=$Exe;args=$Arguments;pid=$p.Id;stdout=$out;stderr=$err})
    Save-State
    $timedOut=!$p.WaitForExit($Timeout*1000)
    if ($timedOut) {$p.Kill()}
    $p.WaitForExit()
    $exit=$p.ExitCode
    $stdout=$stdoutTask.GetAwaiter().GetResult();$stderr=$stderrTask.GetAwaiter().GetResult()
    $p.Dispose()
    [IO.File]::WriteAllText($out,$stdout,$utf8);[IO.File]::WriteAllText($err,$stderr,$utf8)
    $all=$stdout+"`n"+$stderr
    $bad=$all -match '(?m)SCRIPT ERROR:|^ERROR:|Parse Error|instances were leaked'
    $ok=!$timedOut -and $exit -eq 0 -and !$bad -and (!$Marker -or $all.Contains($Marker))
    $state.results[-1]=[ordered]@{name=$Name;status=$(if ($ok) {'PASS'} else {'FAIL'});exe=$Exe;args=$Arguments;cwd=$root;exit=$exit;elapsed_s=$watch.Elapsed.TotalSeconds;timeout=$timedOut;stdout=$out;stderr=$err}
    Save-State
    if (!$ok) {throw "Functional gate failed: $Name"}
}
$oldApp=$env:APPDATA;$oldLocal=$env:LOCALAPPDATA
$env:APPDATA=Join-Path $run 'appdata';$env:LOCALAPPDATA=Join-Path $run 'localappdata'
New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA|Out-Null
$installed=$false
try {
    Save-State
    $head=(& git -C $root rev-parse HEAD|Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $head -ne '7ed0922418bcf05d09625dc1c068783ac97329f5') {throw 'Unexpected HEAD'}
    if ((Get-FileHash -LiteralPath $oldData -Algorithm SHA256).Hash -ne $oldHash) {throw 'Candidate changed before install'}
    foreach ($p in @($legacy,$legacyRoot)) {
        if ((Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ne $legacyHash) {throw 'V2 original changed'}
    }
    $state.version=(& $Godot --version|Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $state.version -notmatch '^4\.7\.2\.stable') {throw 'Godot version mismatch'}
    $tracked=@('scripts/world/campaign_v3_data.gd','scripts/world/campaign_v3_movement.gd','scripts/world/campaign_v3_unit.gd','scripts/world/campaign_v3_simulation.gd','tools/generate_campaign_v3_schema.py','tools/build_campaign_v3_candidate.py','docs/arkanoid_campaign_v3.schema.json','tests/campaign_v3_tactical_timing_runner.gd','tests/campaign_v3_tactical_roles_runner.gd','tests/campaign_v3_candidate_runner.gd','tools/verify_campaign_v3_implementation.ps1')
    foreach ($f in $tracked) {$state.source_hashes[$f]=(Get-FileHash -LiteralPath (Join-Path $root $f) -Algorithm SHA256).Hash}
    & git -C $root status --short --branch | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'git_before.txt')
    Save-State
    $python=Get-Command python.exe -ErrorAction SilentlyContinue
    if (!$python) {$python=Get-Command py.exe -ErrorAction Stop}
    $regen=Join-Path $run 'schema_canonical'
    New-Item -ItemType Directory -Path (Join-Path $regen 'tools'),(Join-Path $regen 'docs')|Out-Null
    Copy-Item -LiteralPath (Join-Path $root 'tools/generate_campaign_v3_schema.py') -Destination (Join-Path $regen 'tools')
    Run-Checked 'schema_regenerate' $python.Source @((Join-Path $regen 'tools/generate_campaign_v3_schema.py')) 120 ''
    if ((Get-FileHash -LiteralPath (Join-Path $regen 'docs/arkanoid_campaign_v3.schema.json') -Algorithm SHA256).Hash -ne $state.source_hashes['docs/arkanoid_campaign_v3.schema.json']) {throw 'Regenerated schema differs'}
    $candidate=Join-Path $run 'campaign_v3_design_candidate.json'
    Run-Checked 'candidate_compile' $python.Source @((Join-Path $root 'tools/build_campaign_v3_candidate.py'),'--source',$legacy,'--candidate',$candidate,'--manifest',(Join-Path $run 'candidate_manifest.json')) 120 'ARKANOID_V3_DESIGN_CANDIDATE'
    Run-Checked 'import' $Godot @('--headless','--path',$root,'--import') 300 ''
    $previous=Join-Path $base 'foundation_20261219_233649_033/campaign_v2_migrated.json'
    Run-Checked 'schema_fixture' $Godot @('--headless','--path',$root,'--script','res://tests/campaign_v3_schema_runner.gd','--','--migrated',$previous) 180 'ARKANOID_CAMPAIGN_V3_SCHEMA_FOUNDATION_OK'
    Run-Checked 'behavior_fixture' $Godot @('--headless','--path',$root,'--script','res://tests/campaign_v3_behavior_runner.gd') 180 'ARKANOID_CAMPAIGN_V3_BEHAVIOR_FOUNDATION_OK'
    Run-Checked 'candidate_functional' $Godot @('--headless','--path',$root,'--script','res://tests/campaign_v3_candidate_runner.gd','--','--candidate',$candidate,'--functional-only') 300 'ARKANOID_V3_CANDIDATE_FUNCTIONAL_OK'
    Run-Checked 'tactical_roles' $Godot @('--headless','--path',$root,'--script','res://tests/campaign_v3_tactical_roles_runner.gd','--','--candidate',$candidate) 300 'ARKANOID_V3_TACTICAL_ROLES_OK'
    Run-Checked 'tactical_timing' $Godot @('--headless','--path',$root,'--script','res://tests/campaign_v3_tactical_timing_runner.gd','--','--candidate',$candidate) 300 'ARKANOID_V3_TACTICAL_TIMING_OK'
    Run-Checked 'economy' $Godot @('--headless','--path',$root,'--script','res://tests/campaign_v3_economy_manifest_runner.gd','--','--candidate',$candidate,'--legacy',$legacy) 300 'ARKANOID_V3_ECONOMY_MANIFEST_OK'
    foreach ($f in $tracked) {
        if ((Get-FileHash -LiteralPath (Join-Path $root $f) -Algorithm SHA256).Hash -ne $state.source_hashes[$f]) {throw "Concurrent source edit $f"}
    }
    if ((Get-FileHash -LiteralPath $oldData -Algorithm SHA256).Hash -ne $oldHash) {throw 'Candidate edited before installation'}
    $backup=Join-Path $run 'previous_candidate.json'
    Copy-Item -LiteralPath $oldData -Destination $backup
    $temp=Join-Path $run 'install_candidate.tmp'
    Copy-Item -LiteralPath $candidate -Destination $temp
    $state.new_sha256=(Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash
    Move-Item -LiteralPath $temp -Destination $oldData -Force
    $installed=$true
    if ((Get-FileHash -LiteralPath $oldData -Algorithm SHA256).Hash -ne $state.new_sha256) {throw 'Candidate readback hash mismatch'}
    $state.results+=@([ordered]@{name='candidate_install';status='PASS';old_sha256=$oldHash;new_sha256=$state.new_sha256;backup=$backup})
    Save-State
    Run-Checked 'headless_product' $Godot @('--headless','--path',$root,'--script','res://tests/campaign_v3_product_runner.gd','--','--campaign-v3-data=res://docs/arkanoid_campaign_v3.candidate.json') 180 'ARKANOID_V3_PRODUCT_OK'
    Run-Checked 'native_product' $Godot @('--path',$root,'--script','res://tests/campaign_v3_product_runner.gd','--','--campaign-v3-data=res://docs/arkanoid_campaign_v3.candidate.json',("--capture="+(Join-Path $run 'product_native.png'))) 180 'ARKANOID_V3_PRODUCT_OK'
    if ((Get-FileHash -LiteralPath $legacyRoot -Algorithm SHA256).Hash -ne $legacyHash) {throw 'V2 original changed after execution'}
    & git -C $root status --short --branch | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'git_after.txt')
    & git -C $root diff --stat | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'git_diff_stat.txt')
    $state.status='IMPLEMENTATION_INSTALLED';Save-State
} catch {
    $state.status='BLOCKED';$state.error=$_.Exception.Message
    if ($installed -and (Get-FileHash -LiteralPath $oldData -Algorithm SHA256).Hash -eq $state.new_sha256) {
        $restore=Join-Path $run 'restore_candidate.tmp'
        Copy-Item -LiteralPath $backup -Destination $restore
        Move-Item -LiteralPath $restore -Destination $oldData -Force
        $state.results+=@([ordered]@{name='candidate_rollback';status='PASS';sha256=(Get-FileHash -LiteralPath $oldData -Algorithm SHA256).Hash})
    }
    Save-State
    throw
} finally {
    $env:APPDATA=$oldApp;$env:LOCALAPPDATA=$oldLocal
}
