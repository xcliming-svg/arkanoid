# Separate trial against the verified immutable supplement project.
# No installation, production switch, worker cancellation, or Git writes.
param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$base=Join-Path $root 'build/campaign_v3'
$prior=Join-Path $base 'phase14_supplement_20261219_235745_305'
$previous=Get-Content -Raw -LiteralPath (Join-Path $prior 'checks.json')|ConvertFrom-Json
if ($previous.status -ne 'SUPPLEMENT_WORKERS_STARTED' -or !$previous.runtime_source_identical -or $previous.data_sha256 -ne 'EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9') {throw 'Wrong immutable supplement'}
$manifest=Join-Path $prior 'source_hashes.json'
if ((Get-FileHash -LiteralPath $manifest -Algorithm SHA256).Hash -ne $previous.source_manifest_sha256) {throw 'Source manifest changed'}
$snapshot=Join-Path $prior 'project'
$run=Join-Path $base ('phase14_speed_trial_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Path $run|Out-Null
$utf8=[Text.UTF8Encoding]::new($false)
$state=[ordered]@{run=$run;status='RUNNING';source_manifest_sha256=$previous.source_manifest_sha256;data_sha256=$previous.data_sha256;trial_sha256='';error='';pid=0;results=@();acceptance=$false}
$latest=Join-Path $base 'phase14_speed_trial_latest.json'
function Save-State {
    $json=$state|ConvertTo-Json -Depth 10
    [IO.File]::WriteAllText((Join-Path $run 'checks.json'),$json,$utf8)
    [IO.File]::WriteAllText("$latest.tmp",$json,$utf8)
    Move-Item -LiteralPath "$latest.tmp" -Destination $latest -Force
}
try {
    Save-State
    $source=Get-Content -Raw -LiteralPath $manifest|ConvertFrom-Json
    foreach ($item in $source.PSObject.Properties) {
        if ((Get-FileHash -LiteralPath (Join-Path $snapshot $item.Name) -Algorithm SHA256).Hash -ne $item.Value) {throw "Source differs: $($item.Name)"}
    }
    $version=(& $Godot --version|Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.7\.2\.stable') {throw "Wrong version $version"}
    $python=Get-Command python.exe -ErrorAction SilentlyContinue
    if (!$python) {$python=Get-Command py.exe -ErrorAction Stop}
    $candidate=Join-Path $run 'speed_trial.json'
    $trialManifest=Join-Path $run 'trial_manifest.json'
    $input=Join-Path $snapshot 'matrix_candidate.json'
    $generator=Join-Path $root 'tools/build_campaign_v3_fixed_speed_trial.py'
    & $python.Source $generator --source $input --output $candidate --manifest $trialManifest | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'generator.log')
    if ($LASTEXITCODE -ne 0) {throw 'Trial generator failed'}
    $trial=Get-Content -Raw -Encoding UTF8 -LiteralPath $trialManifest|ConvertFrom-Json
    $state.trial_sha256=(Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash
    if ($state.trial_sha256 -ne $trial.trial_sha256 -or !$trial.only_stage_speed_changed) {throw 'Trial hash or scope mismatch'}
    $state.results+=@([ordered]@{name='trial_generation';status='PASS';version=$version;manifest=$trialManifest;generator_sha256=(Get-FileHash -LiteralPath $generator -Algorithm SHA256).Hash})
    Save-State
    $oldApp=$env:APPDATA;$oldLocal=$env:LOCALAPPDATA
    $env:APPDATA=Join-Path $run 'appdata';$env:LOCALAPPDATA=Join-Path $run 'localappdata'
    New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA|Out-Null
    $output=Join-Path $run 'fixed_growth_full'
    $args=@('--headless','--path',$snapshot,'--script','res://tests/campaign_v3_fixed_growth_runner.gd','--','--candidate',$candidate,'--output',$output)
    $quoted=@($args|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
    $p=Start-Process -FilePath $Godot -ArgumentList $quoted -WorkingDirectory $snapshot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $run 'fixed_growth.stdout.log') -RedirectStandardError (Join-Path $run 'fixed_growth.stderr.log')
    $state.pid=$p.Id
    $state.results+=@([ordered]@{name='speed_trial_fixed_growth_16';status='RUNNING';pid=$p.Id;args=$args;state=(Join-Path $output 'state.json')})
    $state.status='TRIAL_WORKER_STARTED';Save-State
} catch {
    $state.status='BLOCKED';$state.error=$_.Exception.Message;Save-State
    throw
} finally {
    if (Test-Path Variable:oldApp) {$env:APPDATA=$oldApp}
    if (Test-Path Variable:oldLocal) {$env:LOCALAPPDATA=$oldLocal}
}
