# Short functional verification of the learning gate and live telemetry.
# No performance, balance, or long replay job.
param([Parameter(Mandatory=$true)][string]$Godot)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$base=Join-Path $root 'build/campaign_v3'
$run=Join-Path $base ('learning_implementation_'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
New-Item -ItemType Directory -Path $run|Out-Null
$utf8=[Text.UTF8Encoding]::new($false)
$latest=Join-Path $base 'learning_implementation_latest.json'
$candidate=Join-Path $root 'docs/arkanoid_campaign_v3.candidate.json'
$hash='95B103639DBF02F5478A730D380EDD25880D55D8210BD45AAE89C7DFF3CBAA77'
$state=[ordered]@{run=$run;status='RUNNING';version='';data_sha256=$hash;source_hashes=@{};results=@();performance='NOT_RUN_USER_WAIVED';full_acceptance=$false;error=''}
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
try {
    Save-State
    if ((Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash -ne $hash) {throw 'Wrong candidate'}
    $legacy=Join-Path $root 'docs/arkanoid_campaign.json'
    if ((Get-FileHash -LiteralPath $legacy -Algorithm SHA256).Hash -ne '415DB435AB5E2470D95D5EA11E6FF7B032D9FECEF40DBB61FAC1FDA200370580') {throw 'V2 source changed'}
    $state.version=(& $Godot --version|Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $state.version -notmatch '^4\.7\.2\.stable') {throw 'Wrong Godot version'}
    $tracked=@('scripts/world/campaign_v3_data.gd','scripts/world/campaign_v3_simulation.gd','tests/campaign_v3_learning_gate_runner.gd')
    foreach ($f in $tracked) {$state.source_hashes[$f]=(Get-FileHash -LiteralPath (Join-Path $root $f) -Algorithm SHA256).Hash}
    Run-Checked 'learning_gate' $Godot @('--headless','--path',$root,'--script','res://tests/campaign_v3_learning_gate_runner.gd','--','--candidate',$candidate) 180 'ARKANOID_V3_LEARNING_GATE_OK'
    Run-Checked 'headless_product' $Godot @('--headless','--path',$root,'--script','res://tests/campaign_v3_product_runner.gd','--','--campaign-v3-data=res://docs/arkanoid_campaign_v3.candidate.json') 180 'ARKANOID_V3_PRODUCT_OK'
    foreach ($f in $tracked) {if ((Get-FileHash -LiteralPath (Join-Path $root $f) -Algorithm SHA256).Hash -ne $state.source_hashes[$f]) {throw "Concurrent edit: $f"}}
    if ((Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash -ne $hash) {throw 'Candidate changed'}
    $state.status='LEARNING_IMPLEMENTED';Save-State
} catch {
    $state.status='BLOCKED';$state.error=$_.Exception.Message;Save-State
    throw
} finally {
    $env:APPDATA=$oldApp;$env:LOCALAPPDATA=$oldLocal
}
