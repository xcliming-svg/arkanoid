param(
    [string]$Godot = 'godot',
    [ValidateRange(1,16)][int]$ParallelWorkers=8,
    [switch]$ParallelSelfTest,
    [switch]$Full,
    [switch]$Diagnosis,
    [ValidateSet('Implementation','Contracts','Combat','Entry','All')][string]$DevTarget = 'Implementation',
    [switch]$Acceptance,
    [switch]$NaturalCombat,
    [switch]$Export,
    # Functional acceptance is prioritized by user request. Performance and
    # historical diagnostic experiments remain explicit opt-in scopes.
    [switch]$Performance,
    [switch]$HistoricalTrials,
    [switch]$Resume,
    [ValidateRange(0,86400)][int]$BudgetSeconds = 0,
    [string]$AssetRoot = 'C:\GPT-Workspace\castle-arkanoid\demo\DarkMonsterPack\DarkMonsterPack'
)
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)
$Project = (Get-Location).Path
$LogDir = Join-Path $Project 'build\legion'
New-Item -ItemType Directory -Force $LogDir | Out-Null
$Clock = [Diagnostics.Stopwatch]::StartNew()
$Failed = [Collections.Generic.List[string]]::new()
$Deferred = [Collections.Generic.List[string]]::new()
$Completed = [Collections.Generic.List[string]]::new()
# Match the previously verified local engine discovery contract (PATH or workspace install).
if ($Godot -eq 'godot') {
    $LocalGodot = Join-Path (Split-Path -Parent $Project) 'not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
    $Candidates = @($env:GODOT_CONSOLE,$env:GODOT,'godot_console.exe','godot_console','godot.exe','godot',$LocalGodot)
} else { $Candidates = @($Godot) }
$Exe = $null
foreach ($Candidate in $Candidates) {
    if (-not $Candidate) { continue }
    $Command = Get-Command $Candidate -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($Command) { $Exe = $Command.Source; break }
    if (Test-Path -LiteralPath $Candidate -PathType Leaf) { $Exe = (Resolve-Path -LiteralPath $Candidate).Path; break }
}
if (-not $Exe) { throw 'Godot console executable not found. Supply -Godot with the 4.7.2 console path.' }
$Version = (& $Exe --version | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $Version -notmatch '^4\.7\.2\.stable') { throw "Godot version mismatch: $Version" }
$Shell = (Get-Process -Id $PID).Path
$Files = @(Get-ChildItem scripts,data,tests,tools,assets,scenes -File -Recurse | Where-Object { $_.Extension -in '.gd','.json','.tscn','.tres','.ps1','.po','.mjs','.cfg','.png','.ttf' })
$Files += @(Get-Item project.godot,default_bus_layout.tres,export_presets.cfg,docs/ARKANOID_STAGE_LEGION_DESIGN_V2_1.md,docs/ARKANOID_LEGION_APPROVED_SCHEDULE_V2_1.md,docs/ARKANOID_STAGE_LEGION_DEVELOPMENT_SPEC_V2_1.md,docs/SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md,docs/SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md)
if (Test-Path local/legion/spritesheet.png) { $Files += Get-Item local/legion/spritesheet.png }
if (Test-Path local/legion/spritesheet.png.import) { $Files += Get-Item local/legion/spritesheet.png.import }
if (Test-Path assets/legion/spritesheet.png.import) { $Files += Get-Item assets/legion/spritesheet.png.import }
$Identity = (($Files | Sort-Object FullName | ForEach-Object { "$($_.FullName.Substring($Project.Length)) $((Get-FileHash -Algorithm SHA256 -LiteralPath $_.FullName).Hash)" }) -join "`n") + "`n$Version"
$Hasher = [Security.Cryptography.SHA256]::Create()
try { $Signature = [BitConverter]::ToString($Hasher.ComputeHash([Text.Encoding]::UTF8.GetBytes($Identity))).Replace('-','') } finally { $Hasher.Dispose() }

# Preserve superseded evidence before any result file is overwritten. Keep the
# active paths unchanged for -Resume and existing readers.
$ArchiveDir = Join-Path $LogDir ('archive\' + [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfffZ') + '-' + $Signature.Substring(0,8) + '-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $ArchiveDir -Force | Out-Null
@{new_signature=$Signature;engine=$Version;started_utc=[DateTime]::UtcNow.ToString('o');target=$DevTarget;full=[bool]$Full;export=[bool]$Export;resume=[bool]$Resume;acceptance=[bool]$Acceptance;performance=[bool]$Performance;diagnosis=[bool]$Diagnosis;historical_trials=[bool]$HistoricalTrials;budget_seconds=$BudgetSeconds} | ConvertTo-Json -Depth 4 | Set-Content -Encoding UTF8 (Join-Path $ArchiveDir 'run.json')
$PriorResults = Join-Path $ArchiveDir 'prior-results'
New-Item -ItemType Directory -Path $PriorResults -Force | Out-Null
Get-ChildItem -LiteralPath $LogDir -File -Filter '*.json' | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination $PriorResults -ErrorAction Stop
}

function Quote-Arg([string]$Value) {
    if ($Value -match '[\s"]') { return '"' + $Value.Replace('"','\"') + '"' }
    return $Value
}
function Invoke-LegionCheck {
    param([string]$Name,[string]$Program,[string[]]$ArgsList,[string]$Marker,[int]$Timeout=180,[int]$SliceTicks=0,[switch]$NoCheckpoint,[int]$ReserveSeconds=0)
    $Log = Join-Path $LogDir ($Name + '.log')
    $Stamp = $Log + '.sha256'
    $DurationFile = $Log + '.seconds'
    $BudgetStamp = $Log + '.budget-timeout.json'
    $CanCheckpoint = $Resume -and -not $NoCheckpoint -and ($ArgsList -contains 'res://tests/legion_campaign_runner.gd')
    $CheckpointName = "$Name-$Signature.checkpoint"
    $CheckpointPath = Join-Path $LogDir $CheckpointName
    $HasCheckpoint = $CanCheckpoint -and (Test-Path -LiteralPath $CheckpointPath)
    if ($Resume -and (Test-Path $Stamp) -and (Test-Path $Log) -and (Get-Content $Stamp -Raw).Trim() -eq $Signature -and (Get-Content $Log -Raw) -match [regex]::Escape($Marker)) {
        $Completed.Add($Name)
        Write-Host "LEGION_RESUME $Name"
        return $true
    }
    if ($BudgetSeconds -gt 0) {
        $Remaining = $BudgetSeconds - [int]$Clock.Elapsed.TotalSeconds - $ReserveSeconds
        if ($Remaining -lt 6) {
            $Deferred.Add($Name)
            Write-Host "LEGION_NOT_RUN $Name budget"
            return $false
        }
        # Do not restart a previously measured long check with too little time.
        # Keep the budget available for independent checks. A new run gets a fresh budget.
        if (-not $CanCheckpoint -and (Test-Path $DurationFile)) {
            $PriorSeconds = 0
            if ([int]::TryParse((Get-Content $DurationFile -Raw).Trim(),[ref]$PriorSeconds) -and $PriorSeconds -lt $BudgetSeconds -and $Remaining -lt $PriorSeconds) {
                $Deferred.Add($Name)
                Write-Host "LEGION_NOT_RUN $Name remaining=$Remaining prior=$PriorSeconds"
                return $false
            }
        }
        # A case that already exhausted an almost fresh budget for this
        # exact source cannot finish with the same or a smaller budget.
        # Keep it incomplete, not failed or passed, and let other cases run.
        if (-not $CanCheckpoint -and $Resume -and (Test-Path $BudgetStamp)) {
            try { $PriorBudget = Get-Content $BudgetStamp -Raw | ConvertFrom-Json } catch { $PriorBudget = $null }
            if ($PriorBudget -and $PriorBudget.signature -eq $Signature -and [int]$PriorBudget.budget -ge $BudgetSeconds) {
                $Deferred.Add($Name)
                Write-Host "LEGION_NOT_RUN $Name requires longer uninterrupted budget (prior=$($PriorBudget.budget)s)"
                return $false
            }
        }
        $Timeout = [Math]::Min($Timeout,$Remaining)
    }
    if ($CanCheckpoint) {
        $ArgsList += @("--checkpoint=res://build/legion/$CheckpointName","--signature=$Signature")
        if ($BudgetSeconds -gt 0) {
            # Reserve startup/serialization/exit time; independent cases get a turn.
            $ArgsList += "--slice-ms=$([Math]::Min(30000,($Timeout-4)*1000))"
        }
        if ($SliceTicks -gt 0 -and -not $HasCheckpoint) { $ArgsList += "--slice-ticks=$SliceTicks" }
    }
    # Archive the prior attempt, including failures without a success stamp.
    # Each retry gets its own directory; checkpoint copies are not used for resume.
    $AttemptArchive = Join-Path $ArchiveDir ($Name + '-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $AttemptArchive -Force | Out-Null
    foreach ($PriorPath in @($Log,$Stamp,$DurationFile,$BudgetStamp,($Log+'.stdout'),($Log+'.stderr'),$CheckpointPath)) {
        if (Test-Path -LiteralPath $PriorPath -PathType Leaf) {
            Copy-Item -LiteralPath $PriorPath -Destination $AttemptArchive -ErrorAction Stop
        }
    }
    @{name=$Name;signature=$Signature;engine=$Version;program=$Program;arguments=$ArgsList;started_utc=[DateTime]::UtcNow.ToString('o')} | ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 (Join-Path $AttemptArchive 'next-attempt.json')
    # A new attempt supersedes an earlier deferred state (including parity retries).
    $null = $Deferred.Remove($Name)
    if (Test-Path $Stamp) { Remove-Item -LiteralPath $Stamp }
    $StdOut = $Log + '.stdout'
    $StdErr = $Log + '.stderr'
    $P = $null
    $ExitCode = -1
    $CheckClock = [Diagnostics.Stopwatch]::StartNew()
    try {
        $Quoted = ($ArgsList | ForEach-Object { Quote-Arg $_ }) -join ' '
        $P = Start-Process -FilePath $Program -ArgumentList $Quoted -WorkingDirectory $Project -RedirectStandardOutput $StdOut -RedirectStandardError $StdErr -NoNewWindow -PassThru
        # Keep the native handle alive before the process exits; otherwise Windows PowerShell may return a null ExitCode.
        $null = $P.Handle
        if (-not $P.WaitForExit($Timeout * 1000)) {
            # Terminate only this check's own child process tree; do not leave work running.
            $Deferred.Add($Name)
            if ($BudgetSeconds -gt 0 -and $Timeout -ge ($BudgetSeconds-15)) {
                @{signature=$Signature;budget=$BudgetSeconds;timeout=$Timeout} | ConvertTo-Json | Set-Content -Encoding UTF8 $BudgetStamp
            }
            # The console wrapper may exit between the timeout and termination.
            # Do not turn a termination race into an unrelated failed test.
            $PreviousError = $ErrorActionPreference
            try {
                $ErrorActionPreference = 'Continue'
                & taskkill.exe /PID $P.Id /T /F *> $null
            } finally { $ErrorActionPreference = $PreviousError }
            Write-Host "LEGION_NOT_RUN_OR_INCOMPLETE $Name timeout"
        } else {
            $P.WaitForExit()
            $P.Refresh()
            if ($null -eq $P.ExitCode) { throw "Exit code unavailable for $Name" }
            $ExitCode = $P.ExitCode
        }
    } catch {
        $_ | Out-String | Set-Content -Encoding UTF8 $StdErr
    }
    $OutputText = if (Test-Path $StdOut) { Get-Content $StdOut -Raw -Encoding UTF8 } else { '' }
    $ErrorText = if (Test-Path $StdErr) { Get-Content $StdErr -Raw -Encoding UTF8 } else { '' }
    $Body = $OutputText + "`n" + $ErrorText
    $Body | Set-Content -Encoding UTF8 $Log
    if ($CanCheckpoint -and $ExitCode -eq 3 -and $Body -match '(?m)^LEGION_CHECKPOINT_SAVED [1-9][0-9]*' -and $Body -notmatch '(?m)SCRIPT ERROR:|^ERROR:|instances were leaked|ObjectDB instances leaked' -and (Test-Path -LiteralPath $CheckpointPath)) {
        if (-not $Deferred.Contains($Name)) { $Deferred.Add($Name) }
        Write-Host "LEGION_CHECKPOINT_PENDING $Name"
        ($Body -split "`n" | Select-String 'LEGION_CHECKPOINT_(RESUMED|SAVED)') | ForEach-Object { Write-Host $_.Line }
        return $false
    }
    if (-not $Deferred.Contains($Name)) {
        ([int][Math]::Ceiling($CheckClock.Elapsed.TotalSeconds)).ToString() | Set-Content -Encoding ASCII $DurationFile
    }
    if ($ExitCode -eq 0 -and $Body -match [regex]::Escape($Marker) -and $Body -notmatch '(?m)SCRIPT ERROR:|^ERROR:|instances were leaked|ObjectDB instances leaked') {
        $Signature | Set-Content -Encoding ASCII $Stamp
        if (Test-Path $BudgetStamp) { Remove-Item -LiteralPath $BudgetStamp }
        if ($CanCheckpoint -and (Test-Path -LiteralPath $CheckpointPath)) { Remove-Item -LiteralPath $CheckpointPath }
        $null = $Deferred.Remove($Name)
        $Completed.Add($Name)
        Write-Host "LEGION_CHECK_PASS $Name"
        ($Body -split "`n" | Select-String 'ARKANOID_|LEGION_CASE |LEGION_LOAD ' | Select-Object -Last 5) | ForEach-Object { Write-Host $_.Line }
        return $true
    }
    if (-not $Deferred.Contains($Name)) {
        $Failed.Add($Name)
        Write-Host "LEGION_CHECK_FAIL $Name exit=$ExitCode"
        ($Body -split "`n" | Select-String 'SCRIPT ERROR|ERROR:|_FAIL|Parse Error' | Select-Object -First 20) | ForEach-Object { Write-Host $_.Line }
    }
    return $false
}


# Run the original Invoke-LegionCheck function, unchanged, in isolated runspaces.
# Each check keeps its own archive, log, checkpoint, and local outcome lists.
# The parent merges only returned outcomes; it does all official case assertions.
function Invoke-ParallelChecks($Jobs){
    $jobsArray=@($Jobs)
    $names=@($jobsArray|ForEach-Object{$_.Name})
    if(@($names|Sort-Object -Unique).Count -ne $names.Count){throw 'Duplicate parallel check name'}
    $done=@{}
    if($ParallelWorkers -eq 1 -or $BudgetSeconds -gt 0){
        foreach($job in $jobsArray){
            $done[$job.Name]=Invoke-LegionCheck -Name $job.Name -Program $Exe -ArgsList $job.Args -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800
            if($BudgetSeconds -gt 0 -and $Clock.Elapsed.TotalSeconds -ge ($BudgetSeconds-6)){break}
        }
        return $done
    }
    $context=@{LogDir=$LogDir;ArchiveDir=$ArchiveDir;Project=$Project;Signature=$Signature;Version=$Version;Resume=[bool]$Resume;BudgetSeconds=$BudgetSeconds;Clock=$Clock}
    $checkBody=${function:Invoke-LegionCheck}.ToString()
    $quoteBody=${function:Quote-Arg}.ToString()
    $workerBody={
        param($job,$ctx,$checkBody,$quoteBody,$program)
        $ErrorActionPreference='Stop'
        foreach($k in $ctx.Keys){Set-Variable -Name $k -Value $ctx[$k]}
        $Completed=[Collections.Generic.List[string]]::new()
        $Deferred=[Collections.Generic.List[string]]::new()
        $Failed=[Collections.Generic.List[string]]::new()
        Set-Item Function:\Quote-Arg ([scriptblock]::Create($quoteBody))
        Set-Item Function:\Invoke-LegionCheck ([scriptblock]::Create($checkBody))
        $ok=Invoke-LegionCheck -Name $job.Name -Program $program -ArgsList $job.Args -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800
        [pscustomobject]@{name=$job.Name;ok=[bool]$ok;completed=$Completed.ToArray();failed=$Failed.ToArray();deferred=$Deferred.ToArray()}
    }.ToString()
    $pool=[runspacefactory]::CreateRunspacePool(1,$ParallelWorkers)
    $pending=[Collections.Generic.Queue[object]]::new()
    foreach($job in $jobsArray){$pending.Enqueue($job)}
    $active=[Collections.Generic.List[object]]::new()
    Write-Host "LEGION_OFFICIAL_PARALLEL workers=$ParallelWorkers jobs=$($jobsArray.Count)"
    try{
        $pool.Open()
        while($pending.Count -or $active.Count){
            while($pending.Count -and $active.Count -lt $ParallelWorkers){
                $job=$pending.Dequeue()
                $ps=[powershell]::Create();$ps.RunspacePool=$pool
                $null=$ps.AddScript($workerBody).AddArgument($job).AddArgument($context).AddArgument($checkBody).AddArgument($quoteBody).AddArgument($Exe)
                $async=$ps.BeginInvoke()
                $active.Add([pscustomobject]@{job=$job;ps=$ps;async=$async})
            }
            foreach($a in @($active.ToArray())){
                if(-not $a.async.IsCompleted){continue}
                $active.Remove($a)|Out-Null
                try{
                    $out=@($a.ps.EndInvoke($a.async))
                    foreach($msg in $a.ps.Streams.Information){Write-Host $msg.MessageData}
                    if($a.ps.HadErrors -or $out.Count -ne 1 -or $out[0].name -ne $a.job.Name){throw "Parallel check returned invalid evidence: $($a.job.Name)"}
                    $row=$out[0]
                    foreach($n in $row.completed){if(-not $Completed.Contains($n)){$Completed.Add($n)}}
                    foreach($n in $row.failed){if(-not $Failed.Contains($n)){$Failed.Add($n)}}
                    foreach($n in $row.deferred){if(-not $Deferred.Contains($n)){$Deferred.Add($n)}}
                    $done[$a.job.Name]=[bool]$row.ok
                }catch{
                    $Failed.Add($a.job.Name);$done[$a.job.Name]=$false
                    Write-Warning ("Parallel check failed: "+$a.job.Name+" "+$_.Exception.Message)
                }finally{$a.ps.Dispose()}
            }
            if($pending.Count -or $active.Count){Start-Sleep -Milliseconds 100}
        }
    }finally{
        foreach($a in @($active.ToArray())){try{$a.ps.Stop()}finally{$a.ps.Dispose()}}
        $pool.Close();$pool.Dispose()
    }
    return $done
}
function Read-OfficialSemantic($Name){
    $body=Get-Content (Join-Path $LogDir ($Name+'.log')) -Raw -Encoding UTF8
    $lines=$body -split "\r?\n"
    $case=@($lines|Where-Object{$_ -like 'LEGION_CASE *'})
    if($case.Count -ne 1){throw "Missing or duplicate parity case $Name"}
    $row=$case[0].Substring(12)|ConvertFrom-Json|Select-Object -Property * -ExcludeProperty compute_ms
    $other=@($lines|Where-Object{$_ -match '^LEGION_(EVENT_REPORT|METRIC_TOTALS|TRACE) '})
    return (ConvertTo-Json -InputObject ([ordered]@{case=$row;other=$other}) -Depth 80 -Compress)
}

# A real-engine smoke test exercises the official worker pool before promotion.
# Dedicated log names do not contribute to the 738-case acceptance summary.
if($ParallelSelfTest){
    if($ParallelWorkers -lt 2 -or $BudgetSeconds -ne 0){throw 'Parallel self-test requires at least two workers and no global time budget'}
    $probe=@(foreach($stage in 1..2){
        $a=@('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$stage),'--seed=501','--policy=P0')
        [pscustomobject]@{Name=("official-pool-smoke-S{0:D2}" -f $stage);Args=$a}
    })
    $serial=@(foreach($j in $probe){
        $n=$j.Name+'-serial'
        if(-not (Invoke-LegionCheck -Name $n -Program $Exe -ArgsList $j.Args -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800)){throw "Official self-test serial reference failed: $n"}
        [pscustomobject]@{Name=$n;Args=$j.Args}
    })
    $check=Invoke-ParallelChecks $probe
    foreach($j in $probe){
        if(-not $check[$j.Name] -or (Read-OfficialSemantic ($j.Name+'-serial')) -cne (Read-OfficialSemantic $j.Name)){throw "Official pool self-test mismatch: $($j.Name)"}
    }
    Write-Host 'LEGION_OFFICIAL_POOL_SELFTEST_OK'
    exit 0
}

function Invoke-PlatformChecks {
    if ($Export) {
        $env:ARKANOID_UI_QA_LOOP = 'v5'
        $env:ARKANOID_UI_GEOMETRY = Join-Path $Project 'build\v5_acceptance\assertions.json'
        $env:ARKANOID_UI_WEB_BUILD = 'web_v5'
        $env:ARKANOID_REQUIRE_LEGION_ART = if (Test-Path assets/legion/spritesheet.png) { '1' } else { '0' }
        $Native = Invoke-LegionCheck -Name 'native-v5' -Program $Exe -ArgsList @('--path','.','--script','res://tests/ui/phase6_native_runner.gd') -Marker 'ARKANOID_PHASE6_NATIVE_OK' -Timeout 300
        $null = Invoke-LegionCheck -Name 'native-foundation' -Program $Exe -ArgsList @('--path','.','--script','res://tests/native_ui_runner.gd') -Marker 'ARKANOID_NATIVE_UI_OK' -Timeout 300
        $Exported = Invoke-LegionCheck -Name 'web-export' -Program $Shell -ArgsList ($Verify + @('-Export','-WebBuild','web_v5')) -Marker 'ARKANOID_VERIFY_OK' -Timeout 300
        if ($Exported) {
            $Probe = Join-Path $LogDir 'pack-probe'
            New-Item -ItemType Directory -Force $Probe | Out-Null
            'config_version=5' | Set-Content -Encoding ASCII (Join-Path $Probe 'project.godot')
            Copy-Item tools/check_pack.gd (Join-Path $Probe 'check_pack.gd') -Force
            $Pack = (Resolve-Path build/web_v5/index.pck).Path
            $null = Invoke-LegionCheck -Name 'pack-isolation' -Program $Exe -ArgsList @('--headless','--path',$Probe,'--script','res://check_pack.gd','--',$Pack) -Marker 'ARKANOID_PACK_ISOLATION_OK' -Timeout 120
            if ($Native -and (Test-Path -LiteralPath $env:ARKANOID_UI_GEOMETRY)) {
                $Node = (Get-Command node -ErrorAction Stop).Source
                $null = Invoke-LegionCheck -Name 'web-qa' -Program $Node -ArgsList @('tools/web_qa.mjs') -Marker 'ARKANOID_WEB_QA_OK' -Timeout 300
            } else { $Deferred.Add('web-qa native prerequisite') }
        } else { $Deferred.Add('pack-isolation/web-qa export prerequisite') }
    } else { $Deferred.Add('native/web (-Export not selected)') }
}

function Invoke-CheckpointParity {
    # Checkpoint parity is required in focused mode too: staging and first
    # screen-entry counters are new persisted state. Test both policies.
    if ($Full -and $Resume) {
        foreach ($Admission in @('strict-row','staged-row')) {
            $Prefix = if ($Admission -eq 'strict-row') { 'checkpoint' } else { 'checkpoint-staged' }
            $ParityArgs = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--','--stage=1','--seed=501','--policy=P0','--aim=lead',("--admission="+$Admission),'--diagnostic=1')
            $WholeName = "$Prefix-whole"
            $SplitName = "$Prefix-split"
            $Whole = Invoke-LegionCheck -Name $WholeName -Program $Exe -ArgsList $ParityArgs -Marker 'ARKANOID_LEGION_CASE_OK' -NoCheckpoint
            $Split = Invoke-LegionCheck -Name $SplitName -Program $Exe -ArgsList $ParityArgs -Marker 'ARKANOID_LEGION_CASE_OK' -SliceTicks 3600
            if (-not $Split -and $Deferred.Contains($SplitName)) {
                $Split = Invoke-LegionCheck -Name $SplitName -Program $Exe -ArgsList $ParityArgs -Marker 'ARKANOID_LEGION_CASE_OK' -SliceTicks 3600
            }
            if ($Whole -and $Split) {
                $A = @(Get-Content (Join-Path $LogDir ($WholeName+'.log')) -Encoding UTF8)
                $B = @(Get-Content (Join-Path $LogDir ($SplitName+'.log')) -Encoding UTF8)
                $CaseA = (($A | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1).Substring(12) | ConvertFrom-Json)
                $CaseB = (($B | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1).Substring(12) | ConvertFrom-Json)
                $CaseA.PSObject.Properties.Remove('compute_ms')
                $CaseB.PSObject.Properties.Remove('compute_ms')
                $TraceA = ($A | Where-Object { $_ -like 'LEGION_TRACE *' }) -join "`n"
                $TraceB = ($B | Where-Object { $_ -like 'LEGION_TRACE *' }) -join "`n"
                if (($B -match '^LEGION_CHECKPOINT_RESUMED 3600$') -and ($CaseA | ConvertTo-Json -Depth 20 -Compress) -ceq ($CaseB | ConvertTo-Json -Depth 20 -Compress) -and $TraceA -ceq $TraceB) {
                    $Completed.Add("$Prefix-parity")
                    Write-Host "LEGION_CHECKPOINT_PARITY_OK $Admission"
                } else { $Failed.Add("$Prefix-parity") }
            } else { $Deferred.Add("$Prefix-parity") }
        }
    }
}


# Independent natural battles: exactly one P0 case per stage and one seed.
# Resume only matching source/engine signatures; do not run core, balance,
# historical, platform or load suites in this scope.
if ($NaturalCombat) {
    if (-not $Resume -or $BudgetSeconds -lt 15 -or $BudgetSeconds -gt 110 -or $Full -or $Export -or $Acceptance -or $Diagnosis -or $HistoricalTrials -or $Performance) {
        throw 'NaturalCombat requires -Resume and -BudgetSeconds 15..110; do not combine with other scopes.'
    }
    $Stages = Get-Content data/legion/stages.json -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($Stages.Count -ne 16) { throw 'Expected 16 stages' }
    $Rows = [Collections.Generic.List[object]]::new()
    $Pending = [Collections.Generic.List[int]]::new()
    $RunErrors = [Collections.Generic.List[string]]::new()
    $NaturalDir = Join-Path $LogDir ('natural-' + $Signature)
    New-Item -ItemType Directory -Force $NaturalDir | Out-Null
    function Sum-NaturalProperty($Items,[string]$Key) {
        return [int](($Items | Measure-Object -Property $Key -Sum).Sum)
    }
    foreach ($Stage in $Stages) {
        $Name = "natural-S{0:D2}-P0-501" -f [int]$Stage.id
        $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Stage.id),'--seed=501','--policy=P0','--aim=legacy','--bottom=legacy','--admission=strict-row','--formation=legacy','--completion=fixed-time','--upgrades=none','--element=mixed','--diagnostic=1')
        $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 100
        if (-not $OK) {
            $Pending.Add([int]$Stage.id)
            if ($Failed.Contains($Name)) { $RunErrors.Add($Name) }
            continue
        }
        $Log = Join-Path $LogDir ($Name+'.log')
        $Lines = @(Get-Content -LiteralPath $Log -Encoding UTF8)
        $CaseLine = $Lines | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
        $EventLine = $Lines | Where-Object { $_ -like 'LEGION_EVENT_REPORT *' } | Select-Object -Last 1
        if (-not $CaseLine -or -not $EventLine) { $RunErrors.Add($Name); $Pending.Add([int]$Stage.id); continue }
        $Row = $CaseLine.Substring(12) | ConvertFrom-Json
        $Events = @(($EventLine.Substring('LEGION_EVENT_REPORT '.Length) | ConvertFrom-Json).events)
        if ($Row.stage -ne $Stage.id -or $Row.tier -ne $Stage.tier -or $Row.seed -ne 501 -or $Row.policy -ne 'P0' -or $Row.aim_policy -ne 'legacy' -or $Row.bottom_policy -ne 'legacy' -or $Row.admission_policy -ne 'strict-row' -or $Row.formation_policy -ne 'legacy' -or $Row.completion_policy -ne 'fixed-time' -or $Row.upgrade_policy -ne 'none' -or $Row.element_policy -ne 'mixed') {
            $RunErrors.Add($Name); $Pending.Add([int]$Stage.id); continue
        }
        $Balanced = $Events.Count -gt 0 -and @($Events | Where-Object { -not $_.balanced }).Count -eq 0 -and $Row.entry_accounting.balanced -and (Sum-NaturalProperty $Events 'planned') -eq $Stage.expected_count -and (Sum-NaturalProperty $Events 'requested') -eq $Row.requested -and (Sum-NaturalProperty $Events 'entered') -eq $Row.entered -and (Sum-NaturalProperty $Events 'missed') -eq $Row.not_entered -and ($Row.requested+$Row.not_due) -eq $Stage.expected_count
        $EndValid = if ($Row.won) { $Row.ticks -eq ([int]$Stage.duration*60) -and $Row.hp_end -gt 0 } else { $Row.hp_end -le 0 -and $Row.ticks -le ([int]$Stage.duration*60) }
        $Row | Add-Member -NotePropertyName event_accounting_pass -NotePropertyValue ([bool]$Balanced)
        $Row | Add-Member -NotePropertyName natural_end_pass -NotePropertyValue ([bool]$EndValid)
        if ($Stage.id -eq 16) {
            $Last = @($Events | Where-Object { $_.at -eq 743 })
            $Row | Add-Member -NotePropertyName last_packet -NotePropertyValue @{planned=(Sum-NaturalProperty $Last 'planned');requested=(Sum-NaturalProperty $Last 'requested');entered=(Sum-NaturalProperty $Last 'entered');missed=(Sum-NaturalProperty $Last 'missed');not_due=(Sum-NaturalProperty $Last 'not_due')}
        }
        ConvertTo-Json -InputObject $Events -Depth 20 | Set-Content -LiteralPath (Join-Path $NaturalDir ($Name+'.events.json')) -Encoding UTF8
        $Rows.Add($Row)
        Write-Host "NATURAL_CASE S$($Row.stage) won=$($Row.won) requested=$($Row.requested) entered=$($Row.entered) missed=$($Row.not_entered) not_due=$($Row.not_due) accounting=$Balanced natural_end=$EndValid"
    }
    $Summary = @{scope='16 independent natural runtime battles; P0 seed501 recommended tier; no tuning or load test';signature=$Signature;engine=$Version;completed=$Rows.Count;pending=$Pending.ToArray();execution_errors=$RunErrors.ToArray();wins=@($Rows | Where-Object {$_.won}).Count;losses=@($Rows | Where-Object {-not $_.won}).Count;entry_miss_cases=@($Rows | Where-Object {$_.not_entered -gt 0}).Count;accounting_failures=@($Rows | Where-Object {-not $_.event_accounting_pass -or -not $_.natural_end_pass}).Count;results=$Rows.ToArray();event_dir=$NaturalDir}
    $Summary | ConvertTo-Json -Depth 20 | Set-Content -Encoding UTF8 (Join-Path $NaturalDir 'summary.json')
    $Summary | ConvertTo-Json -Depth 20 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'natural-summary.json')
    Write-Host "NATURAL_SUMMARY $($Rows.Count)/16 wins=$($Summary.wins) losses=$($Summary.losses) errors=$($RunErrors.Count) accounting_failures=$($Summary.accounting_failures)"
    # A natural defeat is a valid observed result, not a script failure.
    # No whole-campaign, win-rate or full-entry acceptance claim here.
    exit 0
}

Write-Host "LEGION_ENGINE $Version SOURCE $Signature"
& git diff --check
if ($LASTEXITCODE -ne 0) { $Failed.Add('git-diff') }
& git check-ignore -- assets/legion/spritesheet.png
if ($LASTEXITCODE -ne 0 -or @(git ls-files -- local demo assets/legion/spritesheet.png).Count -gt 0) { $Failed.Add('asset-git-isolation') }
if (-not (Test-Path (Join-Path $AssetRoot 'LICENSE.txt'))) { $Failed.Add('asset-license') }
& git status --short
$Verify = @('-NoProfile','-File','tools/verify.ps1','-Godot',$Exe)
$Imported = Invoke-LegionCheck -Name 'verify' -Program $Shell -ArgsList $Verify -Marker 'ARKANOID_VERIFY_OK' -Timeout 180
if ($Imported) {
    $Node = Get-Command node -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($Node) {
        $null = Invoke-LegionCheck -Name 'design-source' -Program $Node.Source -ArgsList @('tools/verify_legion_design.mjs') -Marker 'ARKANOID_LEGION_DESIGN_SOURCE_OK' -Timeout 30
    } else { $Deferred.Add('design-source: node unavailable') }
    foreach ($Check in @(
        @('foundation','res://tests/foundation_runner.gd','ARKANOID_FOUNDATION_OK'),
        @('battlefield','res://tests/battlefield_runner.gd','ARKANOID_BATTLEFIELD_OK'),
        @('v5-model','res://tests/ui/phase6_model_runner.gd','ARKANOID_PHASE6_MODEL_OK'),
        @('legion-quick','res://tests/legion_runner.gd','ARKANOID_LEGION_OK'),
        @('legion-lifecycle','res://tests/legion_lifecycle_runner.gd','ARKANOID_LEGION_LIFECYCLE_OK')
    )) {
        $ArgsList = @('--headless','--path','.','--script',$Check[1])
        if ($Check[0] -eq 'legion-quick') { $ArgsList += @('--',("--asset-root=" + $AssetRoot)) }
        $null = Invoke-LegionCheck -Name $Check[0] -Program $Exe -ArgsList $ArgsList -Marker $Check[2] -Timeout 180
    }
    # Implementation-only is the default while balance is deferred by user.
    # This scope performs actual integration checks independent of win rates.
    if ($Full -and $DevTarget -eq 'Implementation' -and -not ($Diagnosis -or $Acceptance -or $HistoricalTrials -or $Performance)) {
        $CoreNames = @('verify','design-source','foundation','battlefield','v5-model','legion-quick','legion-lifecycle')
        $CoreReady = $Failed.Count -eq 0 -and @($CoreNames | Where-Object { -not $Completed.Contains($_) }).Count -eq 0
        if ($CoreReady) {
            Invoke-PlatformChecks
            Invoke-CheckpointParity
        } else { $Deferred.Add('platform/checkpoint checks: core prerequisite incomplete') }
        $Expected = @($CoreNames)
        if ($Export) { $Expected += @('native-v5','native-foundation','web-export','pack-isolation','web-qa') }
        if ($Resume) { $Expected += @('checkpoint-parity','checkpoint-staged-parity') }
        $Missing = @($Expected | Where-Object { -not $Completed.Contains($_) })
        foreach ($Name in $Missing) {
            if (-not $Failed.Contains($Name) -and -not $Deferred.Contains($Name)) { $Deferred.Add($Name) }
        }
        $ImplementationPass = $Failed.Count -eq 0 -and $Missing.Count -eq 0 -and $Export -and $Resume
        $Summary = @{scope='implementation-only';target=$DevTarget;signature=$Signature;engine=$Version;elapsed_seconds=[Math]::Round($Clock.Elapsed.TotalSeconds,3);core_ready=$CoreReady;implementation_checks_pass=$ImplementationPass;implementation_expected=$Expected;implementation_missing=$Missing;completed=$Completed.ToArray();failed=$Failed.ToArray();not_run_or_incomplete=$Deferred.ToArray();balance_scope='deferred by user; previous failures remain unresolved';entry_acceptance_scope='deferred by user; previous misses remain unresolved';representative_pass=$false;acceptance_scope='not executed';performance_scope='not executed'}
        $Summary | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'summary.json')
        Write-Host "LEGION_IMPLEMENTATION_CHECKS $($Expected.Count-$Missing.Count)/$($Expected.Count) FAIL $($Failed.Count)"
        if ($ImplementationPass) { Write-Host 'ARKANOID_LEGION_IMPLEMENTATION_CHECKS_OK' }
        if ($Failed.Count -gt 0) { exit 1 }
        # Implementation-only must never be reported as full acceptance.
        exit 2
    }
    # Explicit fast balance/development diagnostics.
    # It is not an acceptance run; never report known balance failures as passes.
    if ($Full -and -not ($Diagnosis -or $Acceptance -or $HistoricalTrials -or $Performance)) {
        $DevRows = [Collections.Generic.List[object]]::new()
        $DevEntryRows = [Collections.Generic.List[object]]::new()
        $DrainRows = [Collections.Generic.List[object]]::new()
        $LaneRows = [Collections.Generic.List[object]]::new()
        $FullLaneRows = [Collections.Generic.List[object]]::new()
        $HZRows = [Collections.Generic.List[object]]::new()
        $GrowthRows = [Collections.Generic.List[object]]::new()
        $CoreNames = @('verify','design-source','foundation','battlefield','v5-model','legion-quick','legion-lifecycle')
        $CoreReady = $Failed.Count -eq 0 -and @($CoreNames | Where-Object { -not $Completed.Contains($_) }).Count -eq 0
        if ($CoreReady -and $DevTarget -in @('Combat','All')) {
            # The earliest failing canonical case and resistant-melee case.
            # Both terminate quickly on the known failing product rules.
            foreach ($Stage in @(3,9)) {
                $Name = "dev-S$('{0:D2}' -f $Stage)-501-P0"
                $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Stage),'--seed=501','--policy=P0','--aim=legacy','--bottom=legacy','--admission=strict-row','--diagnostic=1')
                $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 180
                if ($OK) {
                    $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                    if (-not $Line) { $Failed.Add("dev-missing-$Name"); continue }
                    $Row = $Line.Substring(12) | ConvertFrom-Json
                    if ($Row.stage -ne $Stage -or $Row.seed -ne 501 -or $Row.policy -ne 'P0' -or $Row.aim_policy -ne 'legacy' -or $Row.bottom_policy -ne 'legacy' -or $Row.admission_policy -ne 'strict-row' -or $Row.completion_policy -ne 'fixed-time' -or $Row.formation_policy -ne 'legacy' -or $Row.upgrade_policy -ne 'none' -or $Row.element_policy -ne 'mixed') { $Failed.Add("dev-identity-$Name"); continue }
                    $DevRows.Add($Row)
                }
            }
        }
        if ($CoreReady -and $DevTarget -in @('Entry','All')) {
            # Four simulated seconds, not the 900-second entrance timeline.
            foreach ($Formation in @('legacy','z-two-front')) {
                $Name = "dev-S16-last-$Formation"
                $ArgsList = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16','--seed=501','--admission=strict-row',("--formation="+$Formation),'--last-packet=1')
                $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_ENTRY_PROBE_OK' -Timeout 180
                if ($OK) {
                    $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_PROBE *' } | Select-Object -Last 1
                    if (-not $Line) { $Failed.Add("dev-missing-$Name"); continue }
                    $Row = $Line.Substring(19) | ConvertFrom-Json
                    if ($Row.stage -ne 16 -or $Row.seed -ne 501 -or $Row.admission -ne 'strict-row' -or $Row.formation_policy -ne $Formation -or -not $Row.last_only -or $Row.ticks -ne 9420 -or $Row.entered -gt $Row.admitted -or $Row.not_entered -ne ($Row.requested-$Row.entered)) { $Failed.Add("dev-identity-$Name"); continue }
                    $DevEntryRows.Add($Row)
                }
            }
        }
        # Actual drain combat from the prior signature remains archived.
        # Do not restart it on every source edit; compare lane admission using
        # the same isolated approved 743..900s packet before long campaigns.
        if ($CoreReady -and $DevTarget -in @('Entry','All')) {
            $Name = 'dev-S16-last-z-two-front-lane-row'
            $ArgsList = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16','--seed=501','--admission=lane-row','--formation=z-two-front','--last-packet=1')
            $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_ENTRY_PROBE_OK' -Timeout 180
            if ($OK) {
                $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_PROBE *' } | Select-Object -Last 1
                if (-not $Line) { $Failed.Add("dev-missing-$Name") }
                else {
                    $Row = $Line.Substring(19) | ConvertFrom-Json
                    if ($Row.stage -ne 16 -or $Row.seed -ne 501 -or $Row.admission -ne 'lane-row' -or $Row.formation_policy -ne 'z-two-front' -or -not $Row.last_only -or $Row.ticks -ne 9420 -or $Row.requested -ne 190 -or $Row.enhanced_requested -ne 64 -or $Row.entered -gt $Row.admitted -or $Row.not_entered -ne ($Row.requested-$Row.entered) -or $Row.enhanced_not_entered -ne ($Row.enhanced_requested-$Row.enhanced_entered) -or $Row.peak_in_world -gt 1600) { $Failed.Add("dev-identity-$Name") }
                    else { $LaneRows.Add($Row) }
                }
            }
            if ($LaneRows.Count -lt 1) { $Deferred.Add('lane-row entry trial incomplete') }
        }
        ConvertTo-Json -InputObject ($LaneRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'dev-lane-entry-results.json')
        # Full original schedule remains an explicit Entry diagnostic.
        # Short matched segment comparisons are independent of prior backlog.
        if ($DevTarget -eq 'All') { $Deferred.Add('full lane-row entry diagnostic deferred to explicit Entry target') }
        if ($CoreReady -and $DevTarget -eq 'Entry') {
            $Name = 'dev-S16-full-z-two-front-lane-row'
            $ArgsList = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16','--seed=501','--admission=lane-row','--formation=z-two-front')
            $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_ENTRY_PROBE_OK' -Timeout 180
            if ($OK) {
                $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_PROBE *' } | Select-Object -Last 1
                if (-not $Line) { $Failed.Add("dev-missing-$Name") }
                else {
                    $Row = $Line.Substring(19) | ConvertFrom-Json
                    if ($Row.stage -ne 16 -or $Row.seed -ne 501 -or $Row.admission -ne 'lane-row' -or $Row.formation_policy -ne 'z-two-front' -or $Row.last_only -or $Row.ticks -ne 54000 -or $Row.requested -ne 13634 -or $Row.enhanced_requested -ne 2450 -or $Row.entered -gt $Row.admitted -or $Row.not_entered -ne ($Row.requested-$Row.entered) -or $Row.enhanced_not_entered -ne ($Row.enhanced_requested-$Row.enhanced_entered) -or $Row.peak_in_world -gt 1600) { $Failed.Add("dev-identity-$Name") }
                    else { $FullLaneRows.Add($Row) }
                }
            }
            if ($FullLaneRows.Count -lt 1) { $Deferred.Add('full lane-row entry trial incomplete') }
        }
        ConvertTo-Json -InputObject ($FullLaneRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'dev-full-lane-entry-results.json')
        # Matched original H and Z windows are now explicit Entry diagnostics.
        if ($DevTarget -eq 'All') { $Deferred.Add('matched H/Z windows deferred to explicit Entry target') }
        if ($CoreReady -and $DevTarget -eq 'Entry') {
            foreach ($Segment in @(3,5)) {
                foreach ($Formation in @('z-two-front','hz-columns')) {
                    $Name = "dev-S16-window$Segment-$Formation"
                    $ArgsList = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16','--seed=501','--admission=lane-row',("--formation="+$Formation),("--segment="+$Segment))
                    $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_ENTRY_PROBE_OK' -Timeout 180
                    if ($OK) {
                        $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_PROBE *' } | Select-Object -Last 1
                        if (-not $Line) { $Failed.Add("dev-missing-$Name"); continue }
                        $Row = $Line.Substring(19) | ConvertFrom-Json
                        $Expected = if ($Segment -eq 3) { 2700 } else { 2306 }
                        $Enhanced = if ($Segment -eq 3) { 504 } else { 794 }
                        $StartTick = if ($Segment -eq 3) { 18000 } else { 36000 }
                        $WindowTicks = if ($Segment -eq 3) { 9000 } else { 18000 }
                        if ($Row.stage -ne 16 -or $Row.seed -ne 501 -or $Row.admission -ne 'lane-row' -or $Row.formation_policy -ne $Formation -or $Row.last_only -or $Row.segment_only -ne $Segment -or $Row.start_tick -ne $StartTick -or $Row.ticks -ne $WindowTicks -or $Row.requested -ne $Expected -or $Row.enhanced_requested -ne $Enhanced -or $Row.entered -gt $Row.admitted -or $Row.not_entered -ne ($Row.requested-$Row.entered) -or $Row.enhanced_not_entered -ne ($Row.enhanced_requested-$Row.enhanced_entered) -or $Row.peak_in_world -gt 1600) { $Failed.Add("dev-identity-$Name"); continue }
                        $HZRows.Add($Row)
                    }
                }
            }
            if ($HZRows.Count -lt 4) { $Deferred.Add('H/Z matched entrance windows incomplete') }
        }
        ConvertTo-Json -InputObject ($HZRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'dev-hz-window-results.json')
        # Preserve the full H/Z measurement as an explicit Entry diagnostic.
        $FullHZRows = [Collections.Generic.List[object]]::new()
        if ($DevTarget -eq 'All') { $Deferred.Add('full H/Z entry diagnostic deferred to explicit Entry target') }
        if ($CoreReady -and $DevTarget -eq 'Entry') {
            $Name = 'dev-S16-full-hz-columns-lane-row'
            $ArgsList = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16','--seed=501','--admission=lane-row','--formation=hz-columns')
            $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_ENTRY_PROBE_OK' -Timeout 180
            if ($OK) {
                $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_PROBE *' } | Select-Object -Last 1
                if (-not $Line) { $Failed.Add("dev-missing-$Name") }
                else {
                    $Row = $Line.Substring(19) | ConvertFrom-Json
                    if ($Row.stage -ne 16 -or $Row.seed -ne 501 -or $Row.admission -ne 'lane-row' -or $Row.formation_policy -ne 'hz-columns' -or $Row.last_only -or $Row.segment_only -ne 0 -or $Row.ticks -ne 54000 -or $Row.requested -ne 13634 -or $Row.enhanced_requested -ne 2450 -or $Row.entered -gt $Row.admitted -or $Row.not_entered -ne ($Row.requested-$Row.entered) -or $Row.enhanced_not_entered -ne ($Row.enhanced_requested-$Row.enhanced_entered) -or $Row.peak_in_world -gt 1600) { $Failed.Add("dev-identity-$Name") }
                    else { $FullHZRows.Add($Row) }
                }
            }
            if ($FullHZRows.Count -lt 1) { $Deferred.Add('full H/Z geometry entry trial incomplete') }
        }
        ConvertTo-Json -InputObject ($FullHZRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'dev-full-hz-entry-results.json')
        # Matched Z-only window and last-packet check; the earlier 1969/2306
        # H/Z result is archived, not a current-source run.
        $ZStreamRows = [Collections.Generic.List[object]]::new()
        if ($CoreReady -and $DevTarget -in @('Entry','All')) {
            $StreamWindows = if ($DevTarget -eq 'Entry') { @('last','window5') } else { @('last') }
            if ($DevTarget -eq 'All') { $Deferred.Add('Z stream full window deferred to explicit Entry target') }
            foreach ($Window in $StreamWindows) {
                $Name = "dev-S16-$Window-z-stream"
                $ArgsList = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16','--seed=501','--admission=z-stream','--formation=hz-columns')
                if ($Window -eq 'last') { $ArgsList += '--last-packet=1' } else { $ArgsList += '--segment=5' }
                $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_ENTRY_PROBE_OK' -Timeout 180
                if ($OK) {
                    $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_PROBE *' } | Select-Object -Last 1
                    if (-not $Line) { $Failed.Add("dev-missing-$Name"); continue }
                    $Row = $Line.Substring(19) | ConvertFrom-Json
                    $Last = $Window -eq 'last'
                    $Expected = if ($Last) { 190 } else { 2306 }
                    $Enhanced = if ($Last) { 64 } else { 794 }
                    $Ticks = if ($Last) { 9420 } else { 18000 }
                    $Segment = if ($Last) { 0 } else { 5 }
                    if ($Row.stage -ne 16 -or $Row.seed -ne 501 -or $Row.admission -ne 'z-stream' -or $Row.formation_policy -ne 'hz-columns' -or $Row.last_only -ne $Last -or $Row.segment_only -ne $Segment -or $Row.ticks -ne $Ticks -or $Row.requested -ne $Expected -or $Row.enhanced_requested -ne $Enhanced -or $Row.entered -gt $Row.admitted -or $Row.not_entered -ne ($Row.requested-$Row.entered) -or $Row.enhanced_not_entered -ne ($Row.enhanced_requested-$Row.enhanced_entered) -or $Row.peak_in_world -gt 1600) { $Failed.Add("dev-identity-$Name"); continue }
                    $ZStreamRows.Add($Row)
                }
            }
            if ($ZStreamRows.Count -lt $StreamWindows.Count) { $Deferred.Add('Z stream entry comparison incomplete') }
        }
        ConvertTo-Json -InputObject ($ZStreamRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'dev-z-stream-results.json')
        # Independent actual combat variants, explicitly requested Combat target.
        # Canonical gates still require mixed slots and no purchased enhancements.
        if ($DevTarget -eq 'All') { $Deferred.Add('growth/element combat variants deferred to explicit Combat target') }
        if ($CoreReady -and $DevTarget -eq 'Combat') {
            foreach ($Arm in @(@{name='max-upgrades';upgrades='max';element='mixed'},@{name='fire-active';upgrades='none';element='fire'})) {
                $Name = "dev-S09-501-P0-$($Arm.name)"
                $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--','--stage=9','--seed=501','--policy=P0','--aim=legacy','--bottom=legacy','--admission=strict-row',("--upgrades="+$Arm.upgrades),("--element="+$Arm.element),'--diagnostic=1')
                $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 180
                if ($OK) {
                    $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                    if (-not $Line) { $Failed.Add("dev-missing-$Name"); continue }
                    $Row = $Line.Substring(12) | ConvertFrom-Json
                    if ($Row.stage -ne 9 -or $Row.seed -ne 501 -or $Row.policy -ne 'P0' -or $Row.aim_policy -ne 'legacy' -or $Row.bottom_policy -ne 'legacy' -or $Row.admission_policy -ne 'strict-row' -or $Row.formation_policy -ne 'legacy' -or $Row.completion_policy -ne 'fixed-time' -or $Row.upgrade_policy -ne $Arm.upgrades -or $Row.element_policy -ne $Arm.element -or ($Arm.upgrades -eq 'max' -and $Row.upgrade_coins_spent -le 0) -or ($Arm.upgrades -eq 'none' -and $Row.upgrade_coins_spent -ne 0) -or ($Arm.element -eq 'fire' -and @($Row.equipped_slots | Where-Object { $_ -and $_ -notin @('fire','firefrag','field') }).Count -gt 0)) { $Failed.Add("dev-identity-$Name"); continue }
                    $GrowthRows.Add($Row)
                }
            }
            if ($GrowthRows.Count -lt 2) { $Deferred.Add('independent growth/element combat trial incomplete') }
        }
        ConvertTo-Json -InputObject ($GrowthRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'dev-growth-results.json')
        # Keep the expensive independent full entrance diagnostic in the
        # explicit Entry target; unchanged acceptance gates remain separate.
        if ($DevTarget -eq 'All') { $Deferred.Add('full entrance drain diagnostic deferred to explicit Entry target') }
        if ($CoreReady -and $DevTarget -eq 'Entry') {
            $Name = 'dev-S16-full-drain-z-two-front'
            $ArgsList = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16','--seed=501','--admission=strict-row','--formation=z-two-front','--drain-profile=1')
            $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_ENTRY_DRAIN_OK' -Timeout 180
            if ($OK) {
                $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_DRAIN *' } | Select-Object -Last 1
                if (-not $Line) { $Failed.Add("dev-missing-$Name") }
                else {
                    $Row = $Line.Substring(19) | ConvertFrom-Json
                    if ($Row.stage -ne 16 -or $Row.seed -ne 501 -or $Row.admission -ne 'strict-row' -or $Row.formation_policy -ne 'z-two-front' -or $Row.tail_interval -ne 0 -or $Row.last_only -or $Row.deadline_ticks -ne 54000 -or $Row.requested -ne 13634 -or $Row.enhanced_requested -ne 2450 -or $Row.peak_in_world -gt 1600 -or ($Row.drained -and ($Row.final_entered -ne 13634 -or $Row.final_enhanced_entered -ne 2450 -or $Row.final_cleared -ne 13634 -or $Row.final_enhanced_cleared -ne 2450))) { $Failed.Add("dev-identity-$Name") }
                    else { $DrainRows.Add($Row) }
                }
            }
            if ($DrainRows.Count -lt 1) { $Deferred.Add('full entrance drain measurement incomplete') }
        }
        ConvertTo-Json -InputObject ($DrainRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'dev-full-drain-results.json')
        $DevExpected = if ($DevTarget -in @('Combat','All')) { 2 } else { 0 }
        $EntryExpected = if ($DevTarget -in @('Entry','All')) { 2 } else { 0 }
        $DevLosses = @($DevRows | Where-Object { -not $_.won })
        $EntryMisses = @($DevEntryRows | Where-Object { $_.formation_policy -eq 'legacy' -and ($_.not_entered -gt 0 -or $_.enhanced_not_entered -gt 0) })
        if ($DevLosses.Count -gt 0) { $Failed.Add('dev-combat-balance') }
        if ($EntryMisses.Count -gt 0) { $Failed.Add('dev-entry-deadline') }
        if (-not $CoreReady) { $Deferred.Add('development probes: core prerequisite failed or incomplete') }
        if ($DevRows.Count -lt $DevExpected) { $Deferred.Add("development combat remaining $($DevExpected-$DevRows.Count)") }
        if ($DevEntryRows.Count -lt $EntryExpected) { $Deferred.Add("development entry remaining $($EntryExpected-$DevEntryRows.Count)") }
        $Deferred.Add('representative gate, checkpoint parity, long diagnostics and 738-case acceptance not executed in fast development scope')
        if ($Export) { $Deferred.Add('native/web export deferred in fast development scope') }
        ConvertTo-Json -InputObject ($DevRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'dev-combat-results.json')
        ConvertTo-Json -InputObject ($DevEntryRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'dev-entry-results.json')
        $Summary = @{scope='fast-development';target=$DevTarget;signature=$Signature;engine=$Version;elapsed_seconds=[Math]::Round($Clock.Elapsed.TotalSeconds,3);core_ready=$CoreReady;combat_completed=$DevRows.Count;combat_failed=$DevLosses.Count;growth_trial_completed=$GrowthRows.Count;growth_trial_wins=@($GrowthRows | Where-Object { $_.won }).Count;hz_window_completed=$HZRows.Count;z_stream_completed=$ZStreamRows.Count;z_stream_zero_misses=@($ZStreamRows | Where-Object { $_.not_entered -eq 0 -and $_.enhanced_not_entered -eq 0 }).Count;full_hz_entry_completed=$FullHZRows.Count;full_hz_entry_zero_misses=@($FullHZRows | Where-Object { $_.not_entered -eq 0 -and $_.enhanced_not_entered -eq 0 }).Count;full_lane_entry_completed=$FullLaneRows.Count;full_lane_entry_zero_misses=@($FullLaneRows | Where-Object { $_.not_entered -eq 0 -and $_.enhanced_not_entered -eq 0 }).Count;lane_entry_completed=$LaneRows.Count;lane_entry_zero_misses=@($LaneRows | Where-Object { $_.not_entered -eq 0 -and $_.enhanced_not_entered -eq 0 }).Count;full_drain_completed=$DrainRows.Count;full_drain_zero_misses=@($DrainRows | Where-Object { $_.drained }).Count;entry_completed=$DevEntryRows.Count;product_entry_failed=$EntryMisses.Count;completed=$Completed.ToArray();failed=$Failed.ToArray();not_run_or_incomplete=$Deferred.ToArray();representative_pass=$false;acceptance_scope='not executed';performance_scope='not executed'}
        $Summary | ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'summary.json')
        Write-Host "LEGION_DEV_COMPLETE $DevTarget CORE $CoreReady COMBAT $($DevRows.Count)/$DevExpected LOSS $($DevLosses.Count) ENTRY $($DevEntryRows.Count)/$EntryExpected MISS $($EntryMisses.Count) SECONDS $($Summary.elapsed_seconds)"
        Write-Host "LEGION_CHECKS_COMPLETE $($Completed.Count) FAIL $($Failed.Count) NOT_RUN $($Deferred.Count)"
        if ($Failed.Count -gt 0) { exit 1 }
        exit 2
    }
    Invoke-CheckpointParity
    # Explicit diagnosis or acceptance only. Acceptance requires every
    # canonical representative, not repeated historical experiments.
    if ($Full) {
        $FocusCases = [Collections.Generic.List[object]]::new()
        # S03: canonical no-rebound and explicit historical comparison policies.
        foreach ($Aim in @('legacy','lead')) {
            foreach ($Bottom in @('legacy','single-rebound','lifetime-rebound')) {
                $FocusCases.Add(@{stage=3;seed=501;policy='P0';aim=$Aim;bottom=$Bottom;loadout='';admission='strict-row';gate=($Aim -eq 'legacy' -and $Bottom -eq 'legacy');name="focus-S03-501-P0-$Aim-$Bottom"})
            }
        }
        # The contact-rearm trial failed both representative battles and is
        # retained as historical opt-in, not a repeating fast-development test.
        if ($HistoricalTrials) {
            foreach ($Stage in @(3,9)) {
                $FocusCases.Add(@{stage=$Stage;seed=501;policy='P0';aim='legacy';bottom='contact-rebound';loadout='';admission='strict-row';gate=$false;name=("historical-contact-S{0:D2}-501-P0" -f $Stage)})
            }
        }
        # S09: one equipped skill differs. ID28 is physically resistant.
        # T3 budget, all other slots and aim/bottom rules remain identical.
        foreach ($Loadout in @('','bomb,split,ice,frost,fire')) {
            $Arm = if ($Loadout) { 'ice-for-pierce' } else { 'reference' }
            $FocusCases.Add(@{stage=9;seed=501;policy='P0';aim='lead-threat';bottom='lifetime-rebound';loadout=$Loadout;admission='strict-row';gate=$false;name="focus-S09-501-P0-$Arm"})
        }
        foreach ($Seed in 501..502) {
            foreach ($Stage in @(3,9,13,16)) {
                foreach ($Policy in @('P0','P1')) {
                    if ($Seed -eq 501 -and $Stage -eq 3 -and $Policy -eq 'P0') { continue }
                    $FocusCases.Add(@{stage=$Stage;seed=$Seed;policy=$Policy;aim='legacy';bottom='legacy';loadout='';admission='strict-row';gate=$true;name=("focus-canonical-S{0:D2}-{1}-{2}" -f $Stage,$Seed,$Policy)})
                }
            }
        }
        $RunDiagnostics = $Diagnosis -or $HistoricalTrials -or (-not $Acceptance)
        if (-not $RunDiagnostics) {
            $CanonicalCases = @($FocusCases | Where-Object { $_.gate })
            $FocusCases.Clear()
            foreach ($Case in $CanonicalCases) { $FocusCases.Add($Case) }
        }
        $FocusRows = [Collections.Generic.List[object]]::new()
        $Prerequisites = $Failed.Count -eq 0 -and $Completed.Contains('legion-quick') -and $Completed.Contains('v5-model') -and $Completed.Contains('legion-lifecycle') -and ((-not $Resume) -or ($Completed.Contains('checkpoint-parity') -and $Completed.Contains('checkpoint-staged-parity')))
        $EntryRows = [Collections.Generic.List[object]]::new()
        $DrainRows = [Collections.Generic.List[object]]::new()
        $ZRows = [Collections.Generic.List[object]]::new()
        if ($Prerequisites) {
            if ($RunDiagnostics) {
            # The entrance-only sink test uses the real 900s/60Hz schedule
            # and movement. Do not confuse its output with combat success.
            # The original two 900-second arms are already archived. First
            # reject staging if it only increases offscreen instantiation.
            foreach ($Admission in @('strict-row','available-row','staged-row')) {
                $Name = "entry-probe-S16-501-last-$Admission"
                $EntryArgs = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16','--seed=501',("--admission="+$Admission),'--last-packet=1')
                $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $EntryArgs -Marker 'ARKANOID_LEGION_ENTRY_PROBE_OK' -Timeout 180
                if ($OK) {
                    $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_PROBE *' } | Select-Object -Last 1
                    if (-not $Line) { $Failed.Add("entry-probe-missing-$Name"); continue }
                    $Row = $Line.Substring(19) | ConvertFrom-Json
                    if ($Row.stage -ne 16 -or $Row.seed -ne 501 -or $Row.admission -ne $Admission -or -not $Row.last_only -or $Row.ticks -ne 9420 -or $Row.entered -gt $Row.admitted -or $Row.not_entered -ne ($Row.requested-$Row.entered)) { $Failed.Add("entry-probe-identity-$Name"); continue }
                    $EntryRows.Add($Row)
                }
            }
            $Staged = @($EntryRows | Where-Object { $_.admission -eq 'staged-row' })
            if ($Staged.Count -eq 1 -and $Staged[0].not_entered -gt 0) {
                Write-Host "LEGION_STAGING_SCREEN_GATE_FAIL $($Staged[0].not_entered)"
                $Deferred.Add('staged-row full combat not selected: last-packet screen-entry gate failed')
            } elseif ($Staged.Count -eq 1) {
                $Deferred.Add('staged-row full combat comparison required before adoption')
            }
            # Determine physical lead-time requirements without changing a
            # real stage's schedule or terminal time. This is a diagnostic.
            foreach ($Seed in 501..502) {
                foreach ($Admission in @('strict-row','staged-row')) {
                    $Name = "entry-drain-S16-$Seed-$Admission"
                    $DrainArgs = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16',("--seed="+$Seed),("--admission="+$Admission),'--last-packet=1','--drain-profile=1')
                    $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $DrainArgs -Marker 'ARKANOID_LEGION_ENTRY_DRAIN_OK' -Timeout 180
                    if ($OK) {
                        $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_DRAIN *' } | Select-Object -Last 1
                        if (-not $Line) { $Failed.Add("entry-drain-missing-$Name"); continue }
                        $Row = $Line.Substring(19) | ConvertFrom-Json
                        if ($Row.stage -ne 16 -or $Row.seed -ne $Seed -or $Row.admission -ne $Admission -or $Row.deadline_ticks -ne 9420) { $Failed.Add("entry-drain-identity-$Name"); continue }
                        $DrainRows.Add($Row)
                    }
                }
            }
            # Z geometry changes only: original schedule, strict admission,
            # identical seed and 60Hz. Compare the final packet, then the
            # entire entrance timeline; this is never a combat success.
            foreach ($LastOnly in @($true,$false)) {
                foreach ($Formation in @('legacy','z-two-front')) {
                    $Arm = if ($LastOnly) { 'last' } else { 'full' }
                    $Name = "z-probe-S16-501-$Arm-$Formation"
                    $ZArgs = @('--headless','--path','.','--script','res://tests/legion_entry_probe_runner.gd','--','--stage=16','--seed=501','--admission=strict-row',("--formation="+$Formation))
                    if ($LastOnly) { $ZArgs += '--last-packet=1' }
                    $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ZArgs -Marker 'ARKANOID_LEGION_ENTRY_PROBE_OK' -Timeout 180
                    if ($OK) {
                        $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_ENTRY_PROBE *' } | Select-Object -Last 1
                        if (-not $Line) { $Failed.Add("z-probe-missing-$Name"); continue }
                        $Row = $Line.Substring(19) | ConvertFrom-Json
                        $ExpectedTicks = if ($LastOnly) { 9420 } else { 54000 }
                        if ($Row.stage -ne 16 -or $Row.seed -ne 501 -or $Row.admission -ne 'strict-row' -or $Row.formation_policy -ne $Formation -or $Row.last_only -ne $LastOnly -or $Row.ticks -ne $ExpectedTicks) { $Failed.Add("z-probe-identity-$Name"); continue }
                        $ZRows.Add($Row)
                    }
                }
            }
            }
            $ParallelFocus=$null
            if($Acceptance -and -not $RunDiagnostics -and $ParallelWorkers -gt 1 -and $BudgetSeconds -eq 0){
                $FocusJobs=@(foreach($Case in $FocusCases){
                    $argsList=@('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Case.stage),("--seed="+$Case.seed),("--policy="+$Case.policy),("--aim="+$Case.aim),("--bottom="+$Case.bottom),("--admission="+$Case.admission),'--diagnostic=1')
                    if($Case.loadout){$argsList+=("--loadout="+$Case.loadout)}
                    [pscustomobject]@{Name=$Case.name;Args=$argsList}
                })
                $ParallelFocus=Invoke-ParallelChecks $FocusJobs
            }
            foreach ($Case in $FocusCases) {
                # Final acceptance is fail-fast on a real canonical loss.
                # Diagnostic mode remains available to compare all arms.
                if ($null -eq $ParallelFocus -and $Acceptance -and -not $Diagnosis -and @($FocusRows | Where-Object { $_.representative_gate -and (-not $_.won -or ($_.stage -eq 16 -and ($_.expired -gt 0 -or $_.enhanced_expired -gt 0 -or $_.not_entered -gt 0 -or $_.enhanced_not_entered -gt 0))) }).Count -gt 0) { break }
                $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Case.stage),("--seed="+$Case.seed),("--policy="+$Case.policy),("--aim="+$Case.aim),("--bottom="+$Case.bottom),("--admission="+$Case.admission),'--diagnostic=1')
                if ($Case.loadout) { $ArgsList += ("--loadout="+$Case.loadout) }
                $OK = if($null -ne $ParallelFocus){[bool]$ParallelFocus[$Case.name]}else{Invoke-LegionCheck -Name $Case.name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800}
                if ($OK) {
                    $Line = Get-Content (Join-Path $LogDir ($Case.name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                    if (-not $Line) { $Failed.Add("focus-missing-case-$($Case.name)"); continue }
                    $Row = $Line.Substring(12) | ConvertFrom-Json
                    if ($Row.stage -ne $Case.stage -or $Row.seed -ne $Case.seed -or $Row.policy -ne $Case.policy -or $Row.aim_policy -ne $Case.aim -or $Row.bottom_policy -ne $Case.bottom -or $Row.admission_policy -ne $Case.admission -or $Row.loadout -ne $Case.loadout -or $Row.completion_policy -ne 'fixed-time' -or $Row.formation_policy -ne 'legacy' -or $Row.upgrade_policy -ne 'none' -or $Row.element_policy -ne 'mixed') { $Failed.Add("focus-identity-$($Case.name)"); continue }
                    $Row | Add-Member -NotePropertyName focus_name -NotePropertyValue $Case.name
                    $Row | Add-Member -NotePropertyName representative_gate -NotePropertyValue $Case.gate
                    $FocusRows.Add($Row)
                }
            }
        } else { $Deferred.Add('focus prerequisite failed or incomplete') }
        if ($RunDiagnostics) {
        ConvertTo-Json -InputObject ($ZRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'z-probe-results.json')
        Write-Host "LEGION_Z_PROBE_COMPLETE $($ZRows.Count)/4"
        if ($ZRows.Count -lt 4) { $Deferred.Add("z probe remaining $(4-$ZRows.Count)") }
        ConvertTo-Json -InputObject ($DrainRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'entry-drain-results.json')
        Write-Host "LEGION_ENTRY_DRAIN_COMPLETE $($DrainRows.Count)/4"
        if ($DrainRows.Count -lt 4) { $Deferred.Add("entry drain remaining $(4-$DrainRows.Count)") }
        ConvertTo-Json -InputObject ($EntryRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'entry-probe-results.json')
        Write-Host "LEGION_ENTRY_PROBE_COMPLETE $($EntryRows.Count)/3"
        if ($EntryRows.Count -lt 3) { $Deferred.Add("entry probe remaining $(3-$EntryRows.Count)") }
        }
        $FocusGate = @($FocusRows | Where-Object { $_.representative_gate })
        $GateFailures = @($FocusGate | Where-Object { -not $_.won -or ($_.stage -eq 16 -and ($_.expired -gt 0 -or $_.enhanced_expired -gt 0 -or $_.not_entered -gt 0 -or $_.enhanced_not_entered -gt 0)) })
        $GatePass = $Prerequisites -and $Failed.Count -eq 0 -and $FocusGate.Count -eq 16 -and $GateFailures.Count -eq 0
        ConvertTo-Json -InputObject ($FocusRows.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'focus-results.json')
        Write-Host "LEGION_FOCUS_COMPLETE $($FocusRows.Count)/$($FocusCases.Count) REPRESENTATIVE $($FocusGate.Count)/16 LOSS_OR_MISS $($GateFailures.Count)"
        if ($GateFailures.Count -gt 0) { $Failed.Add('representative-balance') }
        if ($FocusRows.Count -lt $FocusCases.Count) { $Deferred.Add("focus remaining $($FocusCases.Count-$FocusRows.Count)") }
        if (-not $Acceptance -or -not $GatePass) {
            $Deferred.Add('full 738-case acceptance deferred until representative gate passes and -Acceptance is selected')
            if ($Export) { $Deferred.Add('native/web export regression deferred in focus scope') }
            $Deferred.Add('manual balance/element-only and extra-upgrade acceptance require separate actual QA')
            $Summary = @{scope='focused-diagnosis';signature=$Signature;engine=$Version;completed=$Completed.ToArray();failed=$Failed.ToArray();not_run_or_incomplete=$Deferred.ToArray();representative_completed=$FocusGate.Count;representative_failed=$GateFailures.Count;representative_pass=$GatePass;performance_scope='deferred until functional gate';acceptance_scope='not executed'}
            $Summary | ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'summary.json')
            Write-Host "LEGION_FOCUS_GATE_PASS $GatePass"
            Write-Host "LEGION_CHECKS_COMPLETE $($Completed.Count) FAIL $($Failed.Count) NOT_RUN $($Deferred.Count)"
            if ($Failed.Count -gt 0) { exit 1 }
            exit 2
        }
    }
    # Checkpoint parity already ran before the focused gate.
    # Dense-grid trial is independent of production; run its correctness gate
    # and repeated single-variable A/B first. Each arm is 5 x 120 ticks.
    if ($Full -and $Performance) {
        $GridOK = Invoke-LegionCheck -Name 'grid-ab-contract' -Program $Exe -ArgsList @('--headless','--path','.','--script','res://tests/legion_grid_ab_runner.gd','--','--mode=contract') -Marker 'ARKANOID_LEGION_GRID_AB_OK' -Timeout 180
        $GridResults = [Collections.Generic.List[object]]::new()
        if ($GridOK) {
            foreach ($Count in @(1500,500,750,1000)) {
                foreach ($Repeat in 1..3) {
                    $Backends = if ($Repeat -eq 2) { @('dense','reference') } else { @('reference','dense') }
                    foreach ($Backend in $Backends) {
                        $Name = "grid-ab-$Count-r$Repeat-$Backend"
                        $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList @('--headless','--path','.','--script','res://tests/legion_grid_ab_runner.gd','--','--mode=bench',("--count=$Count"),("--backend=$Backend"),'--blocks=5') -Marker 'ARKANOID_LEGION_GRID_AB_OK' -Timeout 180
                        if ($OK) {
                            $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_GRID_AB *' } | Select-Object -Last 1
                            if ($Line) {
                                $Row = $Line.Substring(15) | ConvertFrom-Json
                                $Row | Add-Member -NotePropertyName repeat -NotePropertyValue $Repeat
                                $GridResults.Add($Row)
                            }
                        }
                    }
                }
            }
        } else { $Deferred.Add('grid-ab benchmark contract prerequisite') }
        ConvertTo-Json -InputObject ($GridResults.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'grid-ab-results.json')
        Write-Host "LEGION_GRID_AB_COMPLETE $($GridResults.Count)/24"
        if ($GridResults.Count -lt 24) { $Deferred.Add("grid-ab remaining $(24-$GridResults.Count)") }
        foreach ($Group in ($GridResults | Group-Object count)) {
            if (@($Group.Group | Select-Object -ExpandProperty digest -Unique).Count -ne 1) { $Failed.Add("grid-ab-state-mismatch-$($Group.Name)") }
        }
    }
    # Independent profiling controls: change one factor at a time against
    # baseline. The crossed arm isolates render cost with VSync disabled.
    # No diagnostic run can satisfy the canonical load/performance gate.
    if ($Full -and $Export -and $Performance) {
        $Profiles = [Collections.Generic.List[object]]::new()
        $DetailName = 'profile-1500-grid-detail'
        $OK = Invoke-LegionCheck -Name $DetailName -Program $Exe -ArgsList @('--path','.','--script','res://tests/legion_load_runner.gd','--','--count=1500','--native','--probe=grid-detail') -Marker 'ARKANOID_LEGION_PROFILE_OK' -Timeout 120
        if ($OK) {
            $Line = Get-Content (Join-Path $LogDir ($DetailName+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_PROFILE *' } | Select-Object -Last 1
            if ($Line) { $Profiles.Add(($Line.Substring(15) | ConvertFrom-Json)) }
        }
        foreach ($Count in @(500,1500)) {
            foreach ($Mode in @('baseline','vsync-off','hidden','hidden-uncapped')) {
                $Name = "profile-$Count-$Mode"
                $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList @('--path','.','--script','res://tests/legion_load_runner.gd','--',("--count=$Count"),'--native',("--probe=$Mode")) -Marker 'ARKANOID_LEGION_PROFILE_OK' -Timeout 120
                if ($OK) {
                    $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_PROFILE *' } | Select-Object -Last 1
                    if ($Line) { $Profiles.Add(($Line.Substring(15) | ConvertFrom-Json)) }
                }
            }
        }
        ConvertTo-Json -InputObject ($Profiles.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'profile-results.json')
        Write-Host "LEGION_PROFILE_COMPLETE $($Profiles.Count)/9"
        if ($Profiles.Count -lt 9) { $Deferred.Add("profile remaining $(9-$Profiles.Count)") }
    }
    # Trial cases are kept separate from the canonical P0/P1 acceptance matrix.
    # Explicit policies allow comparisons with the earlier production rule.
    if ($Full -and $HistoricalTrials) {
        $BottomResults = [Collections.Generic.List[object]]::new()
        foreach ($Seed in 501..502) {
            foreach ($Stage in @(2,3,1,5)) {
                $Name = "bottom-single-S{0:D2}-P0-{1}" -f $Stage,$Seed
                $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Stage),("--seed="+$Seed),'--policy=P0','--bottom=single-rebound')
                $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800
                if ($OK) {
                    $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                    if ($Line) { $BottomResults.Add(($Line.Substring(12) | ConvertFrom-Json)) }
                }
            }
        }
        ConvertTo-Json -InputObject ($BottomResults.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'bottom-trial-results.json')
        Write-Host "LEGION_BOTTOM_TRIAL_COMPLETE $($BottomResults.Count)/8"
        if ($BottomResults.Count -lt 8) { $Deferred.Add("bottom trial remaining $(8-$BottomResults.Count)") }
        $AimResults = [Collections.Generic.List[object]]::new()
        foreach ($Seed in 501..502) {
            foreach ($Stage in @(2,3,1,5)) {
                $Name = "aim-lead-S{0:D2}-P0-{1}" -f $Stage,$Seed
                $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Stage),("--seed="+$Seed),'--policy=P0','--aim=lead','--bottom=legacy')
                $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800
                if ($OK) {
                    $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                    if ($Line) { $AimResults.Add(($Line.Substring(12) | ConvertFrom-Json)) }
                }
            }
        }
        ConvertTo-Json -InputObject ($AimResults.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'aim-trial-results.json')
        Write-Host "LEGION_AIM_TRIAL_COMPLETE $($AimResults.Count)/8"
        if ($AimResults.Count -lt 8) { $Deferred.Add("aim trial remaining $(8-$AimResults.Count)") }
    }
    if ($Full -and $HistoricalTrials) {
        # Only the unresolved normal bottom reflection policy varies.
        $ReboundResults = [Collections.Generic.List[object]]::new()
        foreach ($Seed in 501..502) {
            foreach ($Stage in @(3,4)) {
                foreach ($Limit in @(2,4,-1)) {
                    $Policy = if ($Limit -lt 0) { 'lifetime-rebound' } else { 'limited-rebound' }
                    $Name = "rebound-S{0:D2}-{1}-L{2}" -f $Stage,$Seed,$Limit
                    $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Stage),("--seed="+$Seed),'--policy=P0',("--bottom="+$Policy),("--rebound-limit="+$Limit))
                    $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800
                    if ($OK) {
                        $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                        if ($Line) { $ReboundResults.Add(($Line.Substring(12) | ConvertFrom-Json)) }
                    }
                }
            }
        }
        ConvertTo-Json -InputObject ($ReboundResults.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'rebound-trial-results.json')
        Write-Host "LEGION_REBOUND_TRIAL_COMPLETE $($ReboundResults.Count)/12"
        if ($ReboundResults.Count -lt 12) { $Deferred.Add("rebound trial remaining $(12-$ReboundResults.Count)") }
    }
    if ($Full -and $HistoricalTrials) {
        # One variable comparison: existing legacy vs lead aim, both with
        # the same non-production lifetime rebound trial and all V5 values.
        $AimLifeResults = [Collections.Generic.List[object]]::new()
        foreach ($Seed in 501..502) {
            foreach ($Stage in @(3,4)) {
                foreach ($Aim in @('legacy','lead')) {
                    $Name = "aim-life-S{0:D2}-{1}-{2}" -f $Stage,$Seed,$Aim
                    $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Stage),("--seed="+$Seed),'--policy=P0','--bottom=lifetime-rebound',("--aim="+$Aim))
                    $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800
                    if ($OK) {
                        $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                        if ($Line) { $AimLifeResults.Add(($Line.Substring(12) | ConvertFrom-Json)) }
                    }
                }
            }
        }
        ConvertTo-Json -InputObject ($AimLifeResults.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'aim-life-results.json')
        Write-Host "LEGION_AIM_LIFE_COMPLETE $($AimLifeResults.Count)/8"
        if ($AimLifeResults.Count -lt 8) { $Deferred.Add("aim-life trial remaining $(8-$AimLifeResults.Count)") }
    }
    Invoke-PlatformChecks
    # Independent functional queues. Reserve part of each bounded invocation
    # for the canonical matrix instead of starving it behind diagnostic cases.
    $ReserveAfterAdmission = [int][Math]::Ceiling($BudgetSeconds * 0.45)
    $ReserveForCampaign = [int][Math]::Ceiling($BudgetSeconds * 0.25)
    if ($Full -and $HistoricalTrials) {
        $AdmissionResults = [Collections.Generic.List[object]]::new()
        if ($Completed.Contains('legion-quick')) {
            foreach ($Seed in 501..502) {
                foreach ($Admission in @('available-row','strict-row')) {
                    $Name = "admission-S16-$Seed-$Admission"
                    $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--','--stage=16',("--seed="+$Seed),'--policy=P0','--aim=lead','--bottom=lifetime-rebound',("--admission="+$Admission),'--diagnostic=1')
                    $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800 -ReserveSeconds $ReserveAfterAdmission
                    if ($OK) {
                        $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                        if ($Line) {
                            $Row = $Line.Substring(12) | ConvertFrom-Json
                            if ($Row.stage -ne 16 -or $Row.seed -ne $Seed -or $Row.policy -ne 'P0' -or $Row.aim_policy -ne 'lead' -or $Row.bottom_policy -ne 'lifetime-rebound' -or $Row.admission_policy -ne $Admission) { $Failed.Add("admission-identity-$Name"); continue }
                            $AdmissionResults.Add($Row)
                        }
                    }
                }
            }
        } else { $Deferred.Add('admission A/B quick contract prerequisite') }
        ConvertTo-Json -InputObject ($AdmissionResults.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'admission-results.json')
        Write-Host "LEGION_ADMISSION_COMPLETE $($AdmissionResults.Count)/4"
        if ($AdmissionResults.Count -lt 4) { $Deferred.Add("admission trial remaining $(4-$AdmissionResults.Count)") }
    }
    if ($Full -and $HistoricalTrials) {
        # S09 A/B: identical runtime, seed and loadout; only aim scoring differs.
        # The original lead arms are reused by the midlate suite below.
        $S09ThreatResults = [Collections.Generic.List[object]]::new()
        foreach ($Seed in 501..502) {
            foreach ($Policy in @('P0','P1')) {
                foreach ($Aim in @('lead','lead-threat')) {
                    $Name = if ($Aim -eq 'lead') { "midlate-life-S09-$Seed-$Policy" } else { "s09-threat-$Seed-$Policy" }
                    $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--','--stage=9',("--seed="+$Seed),("--policy="+$Policy),'--bottom=lifetime-rebound',("--aim="+$Aim),'--diagnostic=1')
                    $null = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800 -ReserveSeconds $ReserveForCampaign
                }
            }
        }
        foreach ($Seed in 501..502) {
            foreach ($Policy in @('P0','P1')) {
                $Name = "s09-threat-$Seed-$Policy"
                $Log = Join-Path $LogDir ($Name+'.log')
                if (-not (Test-Path $Log) -or -not (Test-Path ($Log+'.sha256')) -or (Get-Content ($Log+'.sha256') -Raw).Trim() -ne $Signature) { continue }
                $Body = Get-Content $Log -Raw -Encoding UTF8
                if ($Body -notmatch 'ARKANOID_LEGION_CASE_OK' -or $Body -match '(?m)SCRIPT ERROR:|^ERROR:|instances were leaked|ObjectDB instances leaked') { continue }
                $Line = $Body -split "`n" | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                if (-not $Line) { continue }
                $Row = $Line.Substring(12) | ConvertFrom-Json
                if ($Row.stage -ne 9 -or $Row.seed -ne $Seed -or $Row.policy -ne $Policy -or $Row.aim_policy -ne 'lead-threat' -or $Row.bottom_policy -ne 'lifetime-rebound') { $Failed.Add("s09-threat-identity-$Name"); continue }
                $S09ThreatResults.Add($Row)
            }
        }
        ConvertTo-Json -InputObject ($S09ThreatResults.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 's09-threat-results.json')
        Write-Host "LEGION_S09_THREAT_COMPLETE $($S09ThreatResults.Count)/4"
        if ($S09ThreatResults.Count -lt 4) { $Deferred.Add("s09-threat trial remaining $(4-$S09ThreatResults.Count)") }
    }
    if ($Full -and $HistoricalTrials) {
        # Carry the promising early-stage diagnostic into later stages.
        # The candidate is not used by canonical tests or product sessions.
        $MidLateCases = [Collections.Generic.List[object]]::new()
        foreach ($Seed in 501..502) {
            foreach ($Policy in @('P0','P1')) {
                $MidLateCases.Add(@{stage=9;seed=$Seed;policy=$Policy})
            }
        }
        foreach ($Stage in @(16,13,5,6)) {
            foreach ($Seed in 501..502) {
                $MidLateCases.Add(@{stage=$Stage;seed=$Seed;policy='P0'})
            }
        }
        foreach ($Stage in @(13,16)) {
            foreach ($Seed in 501..502) {
                $MidLateCases.Add(@{stage=$Stage;seed=$Seed;policy='P1'})
            }
        }
        foreach ($Case in $MidLateCases) {
            if ($Case.stage -eq 9) { continue } # already attempted above
            $Name = "midlate-life-S{0:D2}-{1}-{2}" -f $Case.stage,$Case.seed,$Case.policy
            $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Case.stage),("--seed="+$Case.seed),("--policy="+$Case.policy),'--bottom=lifetime-rebound','--aim=lead')
            if ($Case.stage -eq 9) { $ArgsList += '--diagnostic=1' }
            $null = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList $ArgsList -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800 -ReserveSeconds $ReserveForCampaign
        }
        $MidLateResults = [Collections.Generic.List[object]]::new()
        foreach ($Case in $MidLateCases) {
            $Name = "midlate-life-S{0:D2}-{1}-{2}" -f $Case.stage,$Case.seed,$Case.policy
            $Log = Join-Path $LogDir ($Name+'.log')
            if (-not (Test-Path $Log) -or -not (Test-Path ($Log+'.sha256')) -or (Get-Content ($Log+'.sha256') -Raw).Trim() -ne $Signature) { continue }
            $Body = Get-Content $Log -Raw -Encoding UTF8
            if ($Body -notmatch 'ARKANOID_LEGION_CASE_OK' -or $Body -match '(?m)SCRIPT ERROR:|^ERROR:|instances were leaked|ObjectDB instances leaked') { continue }
            $Line = $Body -split "`n" | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
            if (-not $Line) { continue }
            $Row = $Line.Substring(12) | ConvertFrom-Json
            if ($Row.stage -ne $Case.stage -or $Row.seed -ne $Case.seed -or $Row.policy -ne $Case.policy -or $Row.aim_policy -ne 'lead' -or $Row.bottom_policy -ne 'lifetime-rebound') { $Failed.Add("midlate-case-identity-$Name"); continue }
            $MidLateResults.Add($Row)
        }
        ConvertTo-Json -InputObject ($MidLateResults.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'midlate-life-results.json')
        Write-Host "LEGION_MIDLATE_LIFE_COMPLETE $($MidLateResults.Count)/$($MidLateCases.Count)"
        if ($MidLateResults.Count -lt $MidLateCases.Count) { $Deferred.Add("midlate-life trial remaining $($MidLateCases.Count-$MidLateResults.Count)") }
    }
    if ($Full -and $Performance) {
        foreach ($Count in @(500,750,1000,1500)) {
            $null = Invoke-LegionCheck -Name "load-headless-$Count" -Program $Exe -ArgsList @('--headless','--path','.','--script','res://tests/legion_load_runner.gd','--',("--count=$Count")) -Marker 'ARKANOID_LEGION_LOAD_OK' -Timeout 600
            if ($Export) {
                $null = Invoke-LegionCheck -Name "load-native-$Count" -Program $Exe -ArgsList @('--path','.','--script','res://tests/legion_load_runner.gd','--',("--count=$Count"),'--native') -Marker 'ARKANOID_LEGION_LOAD_OK' -Timeout 600
            }
        }
        $LoadResults = [Collections.Generic.List[object]]::new()
        foreach ($Count in @(500,750,1000,1500)) {
            foreach ($Mode in @('headless','native')) {
                $Name = "load-$Mode-$Count"
                if (-not $Completed.Contains($Name)) { continue }
                $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_LOAD *' } | Select-Object -Last 1
                if ($Line) {
                    $Load = $Line.Substring(12) | ConvertFrom-Json
                    $LoadResults.Add($Load)
                    if ($Mode -eq 'native' -and -not $Load.target_60fps_met) { $Failed.Add("performance-60fps-$Count") }
                }
            }
        }
        ConvertTo-Json -InputObject ($LoadResults.ToArray()) -Depth 8 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'load-results.json')
        if ($Export) {
            # Explicit performance scope only; separate local Web fixture PCK.
            # The actual exported game and its pack-isolation contract are untouched.
            $WebLoadOK = Invoke-LegionCheck -Name 'load-web' -Program $Shell -ArgsList @('-NoProfile','-File','tools/legion_web_load.ps1','-Godot',$Exe) -Marker 'ARKANOID_LEGION_WEB_LOAD_OK' -Timeout 1800
            if ($WebLoadOK) {
                $WebRows = @(Get-Content (Join-Path $LogDir 'load-web.log') -Encoding UTF8 | Where-Object { $_ -like 'LEGION_WEB_LOAD *' } | ForEach-Object { $_.Substring('LEGION_WEB_LOAD '.Length) | ConvertFrom-Json })
                ConvertTo-Json -InputObject $WebRows -Depth 16 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'load-web-results.json')
                if ($WebRows.Count -ne 4 -or @($WebRows | Where-Object { -not $_.measurement_valid }).Count -gt 0) { $Failed.Add('web-load-measurement') }
                foreach ($Row in $WebRows) {
                    if (-not $Row.web_60fps_met) { $Failed.Add("performance-web-60fps-$($Row.requested_active)") }
                }
            }
        } else { $Deferred.Add('Web load (-Export not selected)') }
    }
    if ($Full) {
        if ($HistoricalTrials) {
        # T1 slot alternatives are diagnostics, separate from canonical P0/P1.
        $T1Results = [Collections.Generic.List[object]]::new()
        foreach ($Seed in 501..502) {
            foreach ($Stage in @(3,4)) {
                foreach ($Slot in @('knock','fire','frag')) {
                    $Name = "t1-slot-S{0:D2}-{1}-{2}" -f $Stage,$Seed,$Slot
                    $OK = Invoke-LegionCheck -Name $Name -Program $Exe -ArgsList @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Stage),("--seed="+$Seed),'--policy=P0',("--t1-slot="+$Slot)) -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800
                    if ($OK) {
                        $Line = Get-Content (Join-Path $LogDir ($Name+'.log')) -Encoding UTF8 | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
                        if ($Line) { $T1Results.Add(($Line.Substring(12) | ConvertFrom-Json)) }
                    }
                }
            }
        }
        ConvertTo-Json -InputObject ($T1Results.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 't1-slot-results.json')
        Write-Host "LEGION_T1_SLOT_TRIAL_COMPLETE $($T1Results.Count)/12"
        if ($T1Results.Count -lt 12) { $Deferred.Add("t1 slot trial remaining $(12-$T1Results.Count)") }
        }
        $Cases = [Collections.Generic.List[object]]::new()
        # Seeds 501/502 for all ST/policies are scheduled first.
        foreach ($Seed in 501..520) {
            foreach ($Stage in 1..16) {
                foreach ($Policy in @('P0','P1')) { $Cases.Add(@{stage=$Stage;seed=$Seed;policy=$Policy;tier=-1}) }
            }
        }
        foreach ($Seed in 501..502) {
            foreach ($Stage in 1..16) { $Cases.Add(@{stage=$Stage;seed=$Seed;policy='P2';tier=-1}) }
            foreach ($Stage in 13..16) { $Cases.Add(@{stage=$Stage;seed=$Seed;policy='P3';tier=-1}) }
        }
        $TierByStage = @(0,0,1,1,2,2,2,3,3,4,4,4,5,5,6,7)
        foreach ($Seed in 501..502) {
            foreach ($Stage in 1..16) {
                $Tier = $TierByStage[$Stage-1]
                if ($Tier -gt 0) { $Cases.Add(@{stage=$Stage;seed=$Seed;policy='P0';tier=($Tier-1)}) }
                if ($Tier -lt 7) { $Cases.Add(@{stage=$Stage;seed=$Seed;policy='P0';tier=($Tier+1)}) }
            }
        }
        $Results = [Collections.Generic.List[object]]::new()
        $CampaignDone = 0
        $CampaignJobs=@(foreach($Case in $Cases){
            $Name = "case-S{0:D2}-{1}-{2}-T{3}" -f $Case.stage,$Case.policy,$Case.seed,$Case.tier
            $ArgsList = @('--headless','--path','.','--script','res://tests/legion_campaign_runner.gd','--',("--stage="+$Case.stage),("--seed="+$Case.seed),("--policy="+$Case.policy))
            if ($Case.tier -ge 0) { $ArgsList += ("--tier="+$Case.tier) }
            [pscustomobject]@{Name=$Name;Args=$ArgsList}
        })
        if($CampaignJobs.Count -ne 738){throw 'Official campaign case count changed'}
        if($ParallelWorkers -gt 1 -and $BudgetSeconds -eq 0){
            # Actual official commands: compare serial reference and concurrent
            # replays, excluding only the pre-existing nondeterministic compute_ms.
            $ProbeJobs=@($CampaignJobs|Select-Object -First 2)
            $parallelProbes=@(foreach($j in $ProbeJobs){
                $refName='parallel-reference-'+$j.Name
                $refOk=Invoke-LegionCheck -Name $refName -Program $Exe -ArgsList $j.Args -Marker 'ARKANOID_LEGION_CASE_OK' -Timeout 1800
                if(-not $refOk){throw "Serial parity reference failed: $refName"}
                [pscustomobject]@{Name=('parallel-replay-'+$j.Name);Args=$j.Args}
            })
            $probeResults=Invoke-ParallelChecks $parallelProbes
            foreach($j in $ProbeJobs){
                $refName='parallel-reference-'+$j.Name;$probeName='parallel-replay-'+$j.Name
                if(-not $probeResults[$probeName] -or (Read-OfficialSemantic $refName) -cne (Read-OfficialSemantic $probeName)){throw "Official serial/parallel parity mismatch: $($j.Name)"}
            }
            Write-Host 'LEGION_OFFICIAL_PARALLEL_PARITY_OK'
        }
        $null=Invoke-ParallelChecks $CampaignJobs
        # Aggregate every expected current-signature case, including valid
        # prior cases located after this invocation's budget break.
        foreach ($Case in $Cases) {
            $Name = "case-S{0:D2}-{1}-{2}-T{3}" -f $Case.stage,$Case.policy,$Case.seed,$Case.tier
            $Log = Join-Path $LogDir ($Name+'.log')
            $Stamp = $Log+'.sha256'
            if (-not (Test-Path $Stamp) -or -not (Test-Path $Log) -or (Get-Content $Stamp -Raw).Trim() -ne $Signature) { continue }
            $Body = Get-Content $Log -Raw -Encoding UTF8
            if ($Body -notmatch 'ARKANOID_LEGION_CASE_OK' -or $Body -match '(?m)SCRIPT ERROR:|^ERROR:|instances were leaked|ObjectDB instances leaked') { continue }
            $Line = $Body -split "`n" | Where-Object { $_ -like 'LEGION_CASE *' } | Select-Object -Last 1
            if (-not $Line) { continue }
            try { $Row = $Line.Substring(12) | ConvertFrom-Json } catch { $Failed.Add("invalid-case-json-$Name"); continue }
            $ExpectedTier = if ($Case.tier -lt 0) { $TierByStage[$Case.stage-1] } else { $Case.tier }
            if ($Row.stage -ne $Case.stage -or $Row.seed -ne $Case.seed -or $Row.policy -ne $Case.policy -or $Row.tier -ne $ExpectedTier -or $Row.aim_policy -ne 'legacy' -or $Row.bottom_policy -ne 'legacy' -or $Row.admission_policy -ne 'strict-row' -or $Row.completion_policy -ne 'fixed-time' -or $Row.formation_policy -ne 'legacy' -or $Row.upgrade_policy -ne 'none' -or $Row.element_policy -ne 'mixed') { $Failed.Add("case-identity-$Name"); continue }
            $Results.Add($Row)
            $CampaignDone++
            if (-not $Completed.Contains($Name)) { $Completed.Add($Name) }
            $null = $Deferred.Remove($Name)
        }
        ConvertTo-Json -InputObject ($Results.ToArray()) -Depth 12 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'campaign-results.json')
        Write-Host "LEGION_CAMPAIGN_COMPLETE $CampaignDone/$($Cases.Count)"
        if ($CampaignDone -lt $Cases.Count) { $Deferred.Add("campaign remaining $($Cases.Count-$CampaignDone)") }
        $Recommended = @($Results | Where-Object { $_.policy -in 'P0','P1' -and $_.tier -eq $TierByStage[$_.stage-1] })
        $Losses = @($Recommended | Where-Object { -not $_.won })
        $FinalMiss = @($Recommended | Where-Object { $_.stage -eq 16 -and ($_.expired -gt 0 -or $_.enhanced_expired -gt 0 -or $_.not_entered -gt 0 -or $_.enhanced_not_entered -gt 0) })
        Write-Host "LEGION_RECOMMENDED_CASES $($Recommended.Count) LOSS $($Losses.Count) FINAL_MISS $($FinalMiss.Count)"
        if ($Losses.Count -gt 0 -or $FinalMiss.Count -gt 0) { $Failed.Add('campaign-balance') }
        $Deferred.Add('manual balance/element-only and extra-upgrade acceptance require separate actual QA')
        # Web load is handled in the explicit -Full -Performance -Export scope above.
    } else { $Deferred.Add('campaign (-Full not selected)') }
} else { $Deferred.Add('engine-dependent checks (import prerequisite failed or incomplete)') }
$Summary = @{signature=$Signature;engine=$Version;completed=$Completed.ToArray();failed=$Failed.ToArray();not_run_or_incomplete=$Deferred.ToArray();performance_scope= $(if ($Performance) {'included'} else {'deferred-by-user; not a performance pass'});historical_trials_scope= $(if ($HistoricalTrials) {'included'} else {'not requested'})}
$Summary | ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 (Join-Path $LogDir 'summary.json')
Write-Host "LEGION_CHECKS_COMPLETE $($Completed.Count) FAIL $($Failed.Count) NOT_RUN $($Deferred.Count)"
if ($Failed.Count -gt 0) { exit 1 }
if ($Deferred.Count -gt 0) { exit 2 }
Write-Host 'ARKANOID_LEGION_VERIFY_OK'
exit 0
