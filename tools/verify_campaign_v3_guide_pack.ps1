# Export a Guide-only pack after all 16 recordings are verified. This does
# not edit the imported source snapshot, official campaign or any deployment.
param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [Parameter(Mandatory=$true)][string]$Snapshot,
    [Parameter(Mandatory=$true)][string]$Recordings,
    [Parameter(Mandatory=$true)][string]$Output,
    [Parameter(Mandatory=$true)][string]$Data,
    [Parameter(Mandatory=$true)][string]$Manifest
)
$ErrorActionPreference='Stop'
$utf8=[Text.UTF8Encoding]::new($false)
New-Item -ItemType Directory -Path $Output|Out-Null
$state=[ordered]@{status='RUNNING';data_sha256=(Get-FileHash -LiteralPath $Data -Algorithm SHA256).Hash;source_manifest_sha256=(Get-FileHash -LiteralPath $Manifest -Algorithm SHA256).Hash;recordings=0;browser_stages=0;pack_bytes=0;error='';results=@()}
function Save-State {
    [IO.File]::WriteAllText((Join-Path $Output 'state.json'),($state|ConvertTo-Json -Depth 12),$utf8)
}
function Invoke-Probe([string]$Name,[string]$Exe,[string[]]$Arguments,[int]$Timeout,[string]$Marker,[string]$Cwd=$Snapshot) {
    $out=Join-Path $Output "$Name.stdout.log"; $err=Join-Path $Output "$Name.stderr.log"
    $quoted=@($Arguments|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName=$Exe; $psi.Arguments=$quoted -join ' '; $psi.WorkingDirectory=$Cwd
    $psi.UseShellExecute=$false; $psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true; $psi.RedirectStandardError=$true
    $p=[Diagnostics.Process]::new();$p.StartInfo=$psi
    if (!$p.Start()) {throw "Cannot start $Name"}
    $stdoutTask=$p.StandardOutput.ReadToEndAsync();$stderrTask=$p.StandardError.ReadToEndAsync()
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
    $state.results+=@([ordered]@{name=$Name;status=$(if($ok){'PASS'}else{'FAIL'});exe=$Exe;args=$Arguments;cwd=$Cwd;exit=$exit;timeout=$timeoutHit;elapsed_s=$watch.Elapsed.TotalSeconds;stdout=$out;stderr=$err})
    Save-State
    return $ok
}
try {
    Save-State
    $recordState=Get-Content -LiteralPath (Join-Path $Recordings 'state.json') -Raw|ConvertFrom-Json
    if ($recordState.verified -ne 16 -or $recordState.recordings.Count -ne 16 -or $recordState.data_sha256 -ne $state.data_sha256 -or $recordState.source_manifest_sha256 -ne $state.source_manifest_sha256) {throw 'Full verified same-source recordings required'}
    $project=Join-Path $Output 'guide_project'
    New-Item -ItemType Directory -Path $project|Out-Null
    foreach ($name in @('assets','data','scenes','scripts','local','project.godot','default_bus_layout.tres','export_presets.cfg')) {Copy-Item -LiteralPath (Join-Path $Snapshot $name) -Destination $project -Recurse}
    New-Item -ItemType Directory -Path (Join-Path $project 'tests'),(Join-Path $project 'scenes/debug/replays_v3') -Force|Out-Null
    Copy-Item -LiteralPath (Join-Path $Snapshot 'tests/ui') -Destination (Join-Path $project 'tests') -Recurse
    $expected=[ordered]@{replays=[ordered]@{};data=[ordered]@{}}
    foreach ($stage in 1..16) {
        $row=@($recordState.recordings|Where-Object {$_.stage -eq $stage})
        $name='stage-{0:00}.bin' -f $stage
        if ($row.Count -ne 1 -or $row[0].status -ne 'PASS') {throw "Missing recording $stage"}
        $from=Join-Path $Recordings $name
        $to=Join-Path $project "scenes/debug/replays_v3/$name"
        if ((Get-FileHash -LiteralPath $from -Algorithm SHA256).Hash -ne $row[0].sha256) {throw "Changed recording $stage"}
        Copy-Item -LiteralPath $from -Destination $to
        if ((Get-FileHash -LiteralPath $to -Algorithm SHA256).Hash -ne $row[0].sha256) {throw "Copy mismatch $stage"}
        $expected.replays[$name]=$row[0].sha256
        $state.recordings++
    }
    foreach ($name in @('arkanoid_campaign_v3.candidate.json','arkanoid_campaign_v3.schema.json')) {
        $from=if ($name -eq 'arkanoid_campaign_v3.candidate.json') {$Data} else {Join-Path $Snapshot "docs/$name"}
        $to=Join-Path $project "data/campaign/$name"
        Copy-Item -LiteralPath $from -Destination $to
        $expected.data[$name]=(Get-FileHash -LiteralPath $from -Algorithm SHA256).Hash
        if ((Get-FileHash -LiteralPath $to -Algorithm SHA256).Hash -ne $expected.data[$name]) {throw 'Data copy hash mismatch'}
    }
    [IO.File]::WriteAllText((Join-Path $Output 'expected_pack.json'),($expected|ConvertTo-Json -Depth 5),$utf8)
    $preset=Join-Path $project 'export_presets.cfg'
    $cfg=[IO.File]::ReadAllText($preset,$utf8).Replace('custom_features=""','custom_features="monster_guide_v3_candidate"').Replace('data/campaign/arkanoid_campaign.json"','data/campaign/arkanoid_campaign.json,data/campaign/arkanoid_campaign_v3.candidate.json,data/campaign/arkanoid_campaign_v3.schema.json,scenes/debug/replays_v3/*.bin"').Replace('tests/*,tests/**/*,','')
    [IO.File]::WriteAllText($preset,$cfg,$utf8)
    $pfile=Join-Path $project 'project.godot'
    $old=[IO.File]::ReadAllText($pfile,$utf8)
    $new=$old.Replace('run/main_scene="res://scenes/main.tscn"','run/main_scene="res://tests/ui/monster_guide.tscn"')
    if ($new -eq $old) {throw 'Cannot set Guide scene'}
    [IO.File]::WriteAllText($pfile,$new,$utf8)
    $export=Join-Path $Output 'web'
    New-Item -ItemType Directory -Path $export|Out-Null
    if (!(Invoke-Probe 'guide_full_import' $Godot @('--headless','--path',$project,'--import') 900 '')) {throw 'Guide import failed'}
    if (!(Invoke-Probe 'guide_full_export' $Godot @('--headless','--path',$project,'--export-release','Web',(Join-Path $export 'index.html')) 1800 '')) {throw 'Guide export failed'}
    $probe=Join-Path $Output 'probe'
    New-Item -ItemType Directory -Path $probe|Out-Null
    [IO.File]::WriteAllText((Join-Path $probe 'project.godot'),"config_version=5`n[application]`nconfig/name=`"V3 Guide pack probe`"`n",$utf8)
    Copy-Item -LiteralPath (Join-Path $Snapshot 'tools/ui/campaign_v3_guide_pack_probe.gd') -Destination (Join-Path $probe 'check.gd')
    if (!(Invoke-Probe 'guide_full_pack_hash' $Godot @('--headless','--path',$probe,'--script','res://check.gd','--',(Join-Path $export 'index.pck'),(Join-Path $Output 'expected_pack.json')) 300 'ARKANOID_V3_GUIDE_FULL_PACK_OK')) {throw 'Guide pack isolation/hash failed'}
    $node=Get-Command node -ErrorAction Stop
    $env:ARKANOID_V3_EXPECTED_HASH=$state.data_sha256.ToLowerInvariant()
    for ($stage=1; $stage -le 16; $stage++) {
        $label='guide_browser_stage_{0:00}' -f $stage
        if (Invoke-Probe $label $node.Source @((Join-Path $Snapshot 'tools/ui/monster_guide_v3_browser.mjs'),$export,(Join-Path $Output $label),'local','normal',"$stage") 300 'ARKANOID_MONSTER_GUIDE_BROWSER_OK') {$state.browser_stages++;Save-State}
    }
    foreach ($mode in @('replay','live')) {
        $null=Invoke-Probe "guide_browser_$mode" $node.Source @((Join-Path $Snapshot 'tools/ui/monster_guide_v3_browser.mjs'),$export,(Join-Path $Output "guide_browser_$mode"),'local',$mode,'1') 300 'ARKANOID_MONSTER_GUIDE_BROWSER_OK'
    }
    $state.pack_bytes=(Get-Item -LiteralPath (Join-Path $export 'index.pck')).Length
    $state.status=if ($state.browser_stages -eq 16 -and @($state.results|Where-Object {$_.status -ne 'PASS'}).Count -eq 0) {'MEASURED'} else {'FAIL'}
    Save-State
} catch {
    $state.status='FAIL';$state.error=$_.Exception.Message;Save-State
    throw
}
