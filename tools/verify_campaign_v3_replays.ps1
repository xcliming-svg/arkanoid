# Complete natural V3 recordings. Run on an immutable imported project copy.
param(
    [Parameter(Mandatory=$true)][string]$Godot,
    [Parameter(Mandatory=$true)][string]$Snapshot,
    [Parameter(Mandatory=$true)][string]$Output,
    [Parameter(Mandatory=$true)][string]$Data,
    [Parameter(Mandatory=$true)][string]$Manifest
)
$ErrorActionPreference='Stop'
Set-Location -LiteralPath $Snapshot
New-Item -ItemType Directory -Path $Output -Force | Out-Null
$stateFile=Join-Path $Output 'state.json'
$script:recordingPid=0
$script:currentStage=0
$script:currentFile=""
$script:currentStep="start"
$recordings=New-Object System.Collections.Generic.List[object]
$watch=[Diagnostics.Stopwatch]::StartNew()
$dataHash=(Get-FileHash -LiteralPath $Data -Algorithm SHA256).Hash
$manifestHash=(Get-FileHash -LiteralPath $Manifest -Algorithm SHA256).Hash
$utf8=[Text.UTF8Encoding]::new($false)
function Save-State([string]$Status,[int]$Stage,[string]$Step) {
    $pass=@($recordings.ToArray()|Where-Object {$_.status -eq 'PASS'})
    [long]$sum=0
    foreach ($entry in $pass) {$sum += [long]$entry['bytes']}
    $state=[ordered]@{status=$Status;pid=$PID;stage=$Stage;step=$Step;active_child_pid=$script:recordingPid;partial_bytes=$(if ($script:currentFile -and (Test-Path -LiteralPath $script:currentFile)) {(Get-Item -LiteralPath $script:currentFile).Length} else {0});worker_sha256=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash;verified=$pass.Count;expected=16;bytes=[long]$sum;wall_seconds=$watch.Elapsed.TotalSeconds;within_5h=$watch.Elapsed.TotalSeconds -le 18000;within_850MB=$sum -le 850000000;data_sha256=$dataHash;source_manifest_sha256=$manifestHash;source_manifest=$Manifest;recordings=@($recordings.ToArray())}
    [IO.File]::WriteAllText("$stateFile.tmp",($state|ConvertTo-Json -Depth 10),$utf8)
    Move-Item -LiteralPath "$stateFile.tmp" -Destination $stateFile -Force
}
function Run-Godot([string]$Label,[string[]]$Arguments,[string]$Marker,[int]$Seconds) {
    $out=Join-Path $Output "$Label.stdout.log"
    $err=Join-Path $Output "$Label.stderr.log"
    $quoted=@($Arguments|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
    $mon=[Diagnostics.Stopwatch]::StartNew()
    $psi=[Diagnostics.ProcessStartInfo]::new()
    $psi.FileName=$Godot
    $psi.Arguments=$quoted -join ' '
    $psi.WorkingDirectory=$Snapshot
    $psi.UseShellExecute=$false
    $psi.CreateNoWindow=$true
    $psi.RedirectStandardOutput=$true
    $psi.RedirectStandardError=$true
    $p=[Diagnostics.Process]::new()
    $p.StartInfo=$psi
    if (!$p.Start()) {throw "Cannot run $Label"}
    $script:recordingPid=$p.Id
    $stdoutTask=$p.StandardOutput.ReadToEndAsync()
    $stderrTask=$p.StandardError.ReadToEndAsync()
    $timeout=$false
    try {
        Save-State 'RUNNING' $script:currentStage $script:currentStep
        while (!$p.WaitForExit(5000)) {
            Save-State 'RUNNING' $script:currentStage $script:currentStep
            if ($mon.Elapsed.TotalSeconds -ge $Seconds) {$timeout=$true;$p.Kill();$p.WaitForExit();break}
        }
        $p.WaitForExit()
        $stdout=$stdoutTask.GetAwaiter().GetResult()
        $stderr=$stderrTask.GetAwaiter().GetResult()
        $exit=$p.ExitCode
        [IO.File]::WriteAllText($out,$stdout,$utf8)
        [IO.File]::WriteAllText($err,$stderr,$utf8)
    } finally { $p.Dispose();$script:recordingPid=0 }
    $mon.Stop()
    $log=(Get-Content -LiteralPath $out -Raw)+"`n"+(Get-Content -LiteralPath $err -Raw)
    $bad=$log -match '(?m)SCRIPT ERROR:|^ERROR:|instances were leaked|Parse Error'
    return [ordered]@{status=$(if (!$timeout -and $exit -eq 0 -and !$bad -and $log.Contains($Marker)) {'PASS'} else {'FAIL'});args=$Arguments;exit=$exit;timeout=$timeout;engine_error=$bad;elapsed_s=$mon.Elapsed.TotalSeconds;stdout=$out;stderr=$err}
}
try {
    Save-State 'RUNNING' 1 'start'
    for ($stage=1; $stage -le 16; $stage++) {
        $label='stage-{0:00}' -f $stage
        $file=Join-Path $Output "$label.bin"
        $script:currentStage=$stage
        $script:currentFile=$file
        $script:currentStep='record'
        Save-State 'RUNNING' $stage 'record'
        $record=Run-Godot -Label "$label-record" -Arguments @('--headless','--path',$Snapshot,'--script','res://tools/ui/monster_guide_v3_record.gd','--',$file,"$stage",'--candidate',$Data) -Marker 'ARKANOID_V3_MONSTER_REPLAY_OK' -Seconds 18000
        $verify=$null
        if ($record.status -eq 'PASS') {
            $script:currentStep='verify'
            Save-State 'RUNNING' $stage 'verify'
            $verify=Run-Godot -Label "$label-verify" -Arguments @('--headless','--path',$Snapshot,'--script','res://tests/monster_guide_v3_replay_runner.gd','--',$file,"$stage",'--candidate',$Data) -Marker 'ARKANOID_V3_MONSTER_GUIDE_REPLAY_VERIFY_OK' -Seconds 18000
        }
        $bytes=if (Test-Path -LiteralPath $file) {(Get-Item -LiteralPath $file).Length} else {0}
        $recordings.Add([ordered]@{stage=$stage;status=$(if ($record.status -eq 'PASS' -and $verify.status -eq 'PASS') {'PASS'} else {'FAIL'});file=$file;bytes=$bytes;sha256=$(if ($bytes -gt 0) {(Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash} else {''});record=$record;verify=$verify})
        Save-State 'RUNNING' $stage 'recorded_result'
    }
    if ((Get-FileHash -LiteralPath $Data -Algorithm SHA256).Hash -ne $dataHash -or (Get-FileHash -LiteralPath $Manifest -Algorithm SHA256).Hash -ne $manifestHash) {throw 'Data or source manifest changed'}
    $all=@($recordings.ToArray()|Where-Object {$_.status -eq 'PASS'})
    [long]$total=0
    foreach ($entry in $all) {$total += [long]$entry['bytes']}
    Save-State $(if ($all.Count -eq 16 -and $total -le 850000000 -and $watch.Elapsed.TotalSeconds -le 18000) {'FULL_RECORDINGS_PASS'} else {'FAIL'}) 16 'finished'
    # Full recording timing is complete and remains unchanged by pack export.
    # Do not skip pack testing solely because recording speed missed its goal.
    if ($all.Count -eq 16) {
        try {
            & (Join-Path $Snapshot 'tools/verify_campaign_v3_guide_pack.ps1') -Godot $Godot -Snapshot $Snapshot -Recordings $Output -Output (Join-Path $Output 'pack') -Data $Data -Manifest $Manifest
        } catch {
            [IO.File]::WriteAllText((Join-Path $Output 'pack_error.txt'),$_.Exception.ToString(),$utf8)
        }
    }

} catch {
    [IO.File]::WriteAllText((Join-Path $Output 'worker_error.txt'),$_.Exception.ToString(),$utf8)
    Save-State 'BLOCKED' $stage 'error'
    throw
}
