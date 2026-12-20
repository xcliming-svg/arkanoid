# Foundation checkpoint only. This intentionally cannot emit the final V3
# acceptance marker. No Git writes, export, publishing, or production-data switch.
param(
    [string]$Godot = 'C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $root
$base = Join-Path $root 'build\campaign_v3'
# Explicit, one-time test-only supplement request. The default invocation
# continues to run the full foundation without skipping any checks.
$pendingSupplement=Join-Path $base 'phase14_supplement.request'
if (Test-Path -LiteralPath $pendingSupplement -PathType Leaf) {
    if ((Get-Content -Raw -LiteralPath $pendingSupplement).Trim() -ne 'EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9') {throw 'Unexpected supplement request'}
    $consumed=Join-Path $base ('phase14_supplement.consumed.'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
    Move-Item -LiteralPath $pendingSupplement -Destination $consumed
    & (Join-Path $root 'tools/verify_campaign_v3_phase14_supplement.ps1') -Godot $Godot
    return
}

# Fixed-speed hypothesis trial only, with a separate hash-bound request.
$pendingSpeedTrial=Join-Path $base 'phase14_speed_trial.request'
if (Test-Path -LiteralPath $pendingSpeedTrial -PathType Leaf) {
    if ((Get-Content -Raw -LiteralPath $pendingSpeedTrial).Trim() -ne 'EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9') {throw 'Unexpected speed trial request'}
    $consumed=Join-Path $base ('phase14_speed_trial.consumed.'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
    Move-Item -LiteralPath $pendingSpeedTrial -Destination $consumed
    & (Join-Path $root 'tools/verify_campaign_v3_speed_trial.ps1') -Godot $Godot
    return
}

# Explicit user-scoped implementation-only run. Existing full default remains.
$pendingImplementation=Join-Path $base 'phase15_implementation.request'
if (Test-Path -LiteralPath $pendingImplementation -PathType Leaf) {
    if ((Get-Content -Raw -LiteralPath $pendingImplementation).Trim() -ne 'EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9') {throw 'Unexpected implementation request'}
    $consumed=Join-Path $base ('phase15_implementation.consumed.'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
    Move-Item -LiteralPath $pendingImplementation -Destination $consumed
    & (Join-Path $root 'tools/verify_campaign_v3_implementation.ps1') -Godot $Godot
    return
}

# Learning implementation functional check; no performance run.
$pendingLearning=Join-Path $base 'phase15_learning.request'
if (Test-Path -LiteralPath $pendingLearning -PathType Leaf) {
    if ((Get-Content -Raw -LiteralPath $pendingLearning).Trim() -ne '95B103639DBF02F5478A730D380EDD25880D55D8210BD45AAE89C7DFF3CBAA77') {throw 'Unexpected learning request'}
    $consumed=Join-Path $base ('phase15_learning.consumed.'+(Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
    Move-Item -LiteralPath $pendingLearning -Destination $consumed
    & (Join-Path $root 'tools/verify_campaign_v3_learning.ps1') -Godot $Godot
    return
}

$baseline = Join-Path $base 'p0_20261218_235413_522'
$id = Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$run = Join-Path $base "foundation_$id"
New-Item -ItemType Directory -Path $run | Out-Null
$results = New-Object System.Collections.Generic.List[object]
$commands = New-Object System.Collections.Generic.List[object]
$oldApp = $env:APPDATA
$oldLocal = $env:LOCALAPPDATA
$env:APPDATA = Join-Path $run 'isolated_appdata'
$env:LOCALAPPDATA = Join-Path $run 'isolated_localappdata'
New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
$state = Join-Path $base 'foundation_latest.json'
function Save-State {
    param([string]$Status)
    $report = [ordered]@{
        run=$run; status=$Status; pid=$PID; head=$head; source_sha256=$sourceHash
        version=$version; results=@($results.ToArray()); commands=@($commands.ToArray())
        full_v3_acceptance=$false
    }
    $report | ConvertTo-Json -Depth 12 | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'checks.json')
    $report | ConvertTo-Json -Depth 12 | Set-Content -Encoding UTF8 -LiteralPath $state
}
function Invoke-Logged {
    param([string]$Name,[string]$Exe,[string[]]$Arguments,[int]$TimeoutSeconds,[string]$Marker)
    $out = Join-Path $run "$Name.stdout.log"
    $err = Join-Path $run "$Name.stderr.log"
    $quoted = @($Arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } })
    $commands.Add([ordered]@{name=$Name;exe=$Exe;args=$Arguments;cwd=$root;timeout_s=$TimeoutSeconds})
    Write-Host "RUN $Name"
    Save-State 'RUNNING'
    $watch = [Diagnostics.Stopwatch]::StartNew()
    # ProcessStartInfo owns the native process handle from start to exit.
    # Start-Process -PassThru may yield a Process whose ExitCode is null for
    # short-lived executables on Windows PowerShell 5.1.
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.Arguments = $quoted -join ' '
    $psi.WorkingDirectory = $root
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    if (-not $p.Start()) { throw "Could not start $Name" }
    $stdoutTask = $p.StandardOutput.ReadToEndAsync()
    $stderrTask = $p.StandardError.ReadToEndAsync()
    $timedOut = -not $p.WaitForExit($TimeoutSeconds * 1000)
    if ($timedOut) { $p.Kill() }
    $p.WaitForExit()
    $exitCode = $p.ExitCode
    $stdout = $stdoutTask.GetAwaiter().GetResult()
    $stderr = $stderrTask.GetAwaiter().GetResult()
    [IO.File]::WriteAllText($out,$stdout,[Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText($err,$stderr,[Text.UTF8Encoding]::new($false))
    $p.Dispose()
    $watch.Stop()
    $combined = $stdout + "`n" + $stderr
    $detected = $combined -match '(?m)SCRIPT ERROR:|^ERROR:|instances were leaked|Traceback \(most recent call last\)'
    $markerFound = (-not $Marker) -or $combined.Contains($Marker)
    $status = if (-not $timedOut -and $exitCode -eq 0 -and -not $detected -and $markerFound) { 'PASS' } else { 'FAIL' }
    $results.Add([ordered]@{name=$Name;status=$status;exit=$exitCode;timeout=$timedOut;elapsed_s=$watch.Elapsed.TotalSeconds;marker_found=$markerFound;engine_error=$detected;stdout=$out;stderr=$err})
    Write-Host "$Name $status ($($watch.Elapsed.TotalSeconds)s)"
    Save-State 'RUNNING'
    return $status
}
try {
    $head = (git rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or $head -ne '7ed0922418bcf05d09625dc1c068783ac97329f5') { throw "HEAD changed: $head" }
    $source = Join-Path $root 'docs\arkanoid_campaign.json'
    $sourceHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $source).Hash
    $backupHash = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $baseline 'campaign_v2_legacy.json')).Hash
    if ($sourceHash -ne '415DB435AB5E2470D95D5EA11E6FF7B032D9FECEF40DBB61FAC1FDA200370580' -or $backupHash -ne $sourceHash) { throw 'V2 source/baseline changed' }
    $archiveHash = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $baseline 'source_snapshot.zip')).Hash
    if ($archiveHash -ne '66FDE4E4CC86244A4FE6780F19C2B00773773BC371BF5249786FC11DFE67BBC9') { throw 'Baseline archive changed' }
    $statusBefore = @(git status --short --branch)
    $statusBefore | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'git_before.txt')
    if (@(git diff --cached --name-only).Count -ne 0) { throw 'Unexpected staged changes; abort verification' }
    foreach ($changed in @(git diff --name-only)) {
        if ($changed -notin @('.github/workflows/deploy-web.yml','README.md','scripts/main.gd','scripts/world/combat_world.gd','scripts/world/player_ball_world.gd','tests/ui/monster_guide.gd','tests/ui/monster_guide_replay_reader.gd')) { throw "Unexpected tracked change: $changed" }
    }
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $root 'scripts/world/combat_world.gd')).Hash -ne '2C71B8DEC0B209F0EA41FAF294B2BF7140894B2B79ABCF7D877B45242D9E2DBD') { throw 'CombatWorld candidate changed; abort verification' }
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $root 'scripts/world/player_ball_world.gd')).Hash -ne '05064EFECBEB248D7A084C1B6FF7F8C4CC14DC1324771C9609CFD2BC757C14E5') { throw 'PlayerBallWorld candidate changed; abort verification' }
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $root 'tests/ui/monster_guide.gd')).Hash -ne '35C6B02350CFFB1BAEF925AF565B738B8C40D0FDF1E821B71E5A341F0919925B') { throw 'Guide candidate changed; abort verification' }
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $root 'tests/ui/monster_guide_replay_reader.gd')).Hash -ne 'FA3FF81728E463969BC341AE32DBBBB51BE04E4950049C9AD397AAFEAADA0871') { throw 'Guide candidate changed; abort verification' }
    $exe = (Get-Item -LiteralPath $Godot).FullName
    $version = (& $exe --version | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.7\.2\.stable') { throw "Required Godot 4.7.2 not found: $version" }
    $results.Add([ordered]@{name='baseline_version_hash';status='PASS';version=$version;source_sha256=$sourceHash;backup_sha256=$backupHash;archive_sha256=$archiveHash})
    $commands.Add([ordered]@{name='baseline_version_hash';exe=$exe;args=@('--version');cwd=$root})
    $candidateFiles = @(
        'docs/arkanoid_campaign_v3.schema.json',
        'tools/generate_campaign_v3_schema.py',
        'tools/convert_campaign_v2.py',
        'tools/build_campaign_v3_candidate.py',
        'tools/build_campaign_v3_test_fixtures.py',
        'scripts/world/player_ball_world.gd',
        'tests/campaign_v3_data_only_runner.gd',
        'tests/campaign_v3_data_only_suite_runner.gd',
        'tests/campaign_v3_motion_equivalence_runner.gd',
        'tests/campaign_v3_legacy_edge_runner.gd',
        'tests/campaign_v3_guide_wall_runner.gd',
        'tests/ui/monster_guide.gd',
        'tests/ui/monster_guide_replay_reader.gd',
        'tests/monster_guide_v3_replay_runner.gd',
        'tools/ui/monster_guide_v3_record.gd',
        'tests/campaign_v3_balance_matrix_runner.gd',
        'tests/campaign_v3_stress_runner.gd',
        'scripts/world/combat_world.gd',
        'tests/campaign_v3_world_runner.gd',
        'tests/campaign_v3_boss_fixture_runner.gd',
        'tests/campaign_v3_combat_fixture_runner.gd',
        'tests/campaign_v3_candidate_runner.gd',
        'tests/campaign_v3_corridor_runner.gd',
        'tools/verify_campaign_v3_foundation.ps1',
        'tests/campaign_v3_schema_runner.gd',
        'tests/campaign_v3_behavior_runner.gd',
        'tests/campaign_v3_melee_lane_runner.gd',
        'tests/campaign_v3_queue_priority_runner.gd',
        'tests/campaign_v3_future_reservation_runner.gd',
        'tests/campaign_v3_tactical_timing_runner.gd',
        'tests/campaign_v3_program_index_runner.gd',
        'tests/campaign_v3_fixed_growth_runner.gd',
        'tests/campaign_v3_controlled_required_runner.gd',
        'tests/campaign_v3_migration_stats_runner.gd',
        'tools/verify_campaign_v3_phase14_supplement.ps1',
        'tests/campaign_v3_economy_manifest_runner.gd',
        'tests/campaign_v3_all_maps_observer_runner.gd',
        'tests/campaign_v3_product_runner.gd',
        'scripts/main.gd',
        'tools/verify_campaign_v3_replays.ps1',
        'tools/verify_campaign_v3_guide_pack.ps1',
        'tools/ui/campaign_v3_guide_pack_probe.gd',
        'tools/v3_web_product_qa.mjs',
        'tools/ui/monster_guide_v3_browser.mjs'
    ) + @(Get-ChildItem -LiteralPath (Join-Path $root 'scripts/world') -Filter 'campaign_v3_*.gd' | ForEach-Object { 'scripts/world/' + $_.Name })
    $candidateHashes = [ordered]@{}
    foreach ($file in $candidateFiles) { $candidateHashes[$file] = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $root $file)).Hash }
    $candidateHashes | ConvertTo-Json | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'candidate_hashes.json')
    Save-State 'RUNNING'
    # V2 is still the active production source. Read-only test fixtures
    # cover the preserved V2 baseline and the new isolated V3 foundation.
    $null = Invoke-Logged -Name 'v2_generate' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tools/generate_campaign.gd') -TimeoutSeconds 60 -Marker ''
    $null = Invoke-Logged -Name 'v2_import' -Exe $exe -Arguments @('--headless','--path','.','--import') -TimeoutSeconds 180 -Marker ''
    $null = Invoke-Logged -Name 'v2_startup' -Exe $exe -Arguments @('--headless','--path','.','--quit-after','10') -TimeoutSeconds 60 -Marker 'ARKANOID_SETUP_READY'
    $null = Invoke-Logged -Name 'v2_contract' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v2_runner.gd') -TimeoutSeconds 240 -Marker 'ARKANOID_CAMPAIGN_V2_OK'
    $null = Invoke-Logged -Name 'v2_combat_integration' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/combat_integration_runner.gd') -TimeoutSeconds 300 -Marker 'ARKANOID_COMBAT_INTEGRATION_OK'
    $null = Invoke-Logged -Name 'v2_drop_economy' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/drop_economy_runner.gd') -TimeoutSeconds 300 -Marker 'ARKANOID_DROP_ECONOMY_OK'
    $python = Get-Command python.exe -ErrorAction SilentlyContinue
    if (-not $python) { $python = Get-Command py.exe -ErrorAction SilentlyContinue }
    if ($python) {
        $schemaProbe=Join-Path $run 'schema_probe'
        New-Item -ItemType Directory -Path (Join-Path $schemaProbe 'tools'),(Join-Path $schemaProbe 'docs') -Force|Out-Null
        Copy-Item -LiteralPath (Join-Path $root 'tools/generate_campaign_v3_schema.py') -Destination (Join-Path $schemaProbe 'tools/generate_campaign_v3_schema.py')
        $schemaBuilt=Invoke-Logged 'v3_schema_regenerate' $python.Source @((Join-Path $schemaProbe 'tools/generate_campaign_v3_schema.py')) 120 ''
        $canonical=[IO.File]::ReadAllText((Join-Path $schemaProbe 'docs/arkanoid_campaign_v3.schema.json')).Replace("`r`n","`n")
        $checked=[IO.File]::ReadAllText((Join-Path $root 'docs/arkanoid_campaign_v3.schema.json')).Replace("`r`n","`n")
        if ($schemaBuilt -ne 'PASS' -or $canonical -ne $checked) {throw 'Schema generator/output drift'}
    }
    $fixture = Join-Path $run 'campaign_v2_migrated.json'
    $diff = Join-Path $run 'migration_diff.json'
    $migration = 'NOT_RUN'
    if ($python) {
        $migration = Invoke-Logged -Name 'v3_v2_migration' -Exe $python.Source -Arguments @('tools/convert_campaign_v2.py','--source',(Join-Path $baseline 'campaign_v2_legacy.json'),'--fixture',$fixture,'--report',$diff) -TimeoutSeconds 120 -Marker 'ARKANOID_V3_MIGRATION_WRITTEN'
    } else {
        $results.Add([ordered]@{name='v3_v2_migration';status='NOT_RUN';reason='Python not in PATH; no dependency installed'})
    }
    $schemaArgs = @('--headless','--path','.','--script','res://tests/campaign_v3_schema_runner.gd')
    if ($migration -eq 'PASS') { $schemaArgs += @('--','--migrated',$fixture) }
    $null = Invoke-Logged -Name 'v3_schema_foundation' -Exe $exe -Arguments $schemaArgs -TimeoutSeconds 240 -Marker 'ARKANOID_CAMPAIGN_V3_SCHEMA_FOUNDATION_OK'
    $null = Invoke-Logged -Name 'v3_behavior_foundation' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_behavior_runner.gd') -TimeoutSeconds 120 -Marker 'ARKANOID_CAMPAIGN_V3_BEHAVIOR_FOUNDATION_OK'
    $null = Invoke-Logged -Name 'v3_world_fixture' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_world_runner.gd') -TimeoutSeconds 300 -Marker 'ARKANOID_CAMPAIGN_V3_WORLD_FIXTURE_OK'
    $null = Invoke-Logged -Name 'v3_combat_fixture' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_combat_fixture_runner.gd') -TimeoutSeconds 120 -Marker 'ARKANOID_CAMPAIGN_V3_COMBAT_FIXTURE_OK'
    if ($migration -eq 'PASS') {
        $null = Invoke-Logged -Name 'v3_boss_fixture' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_boss_fixture_runner.gd','--','--migrated',$fixture) -TimeoutSeconds 300 -Marker 'ARKANOID_CAMPAIGN_V3_BOSS_FIXTURE_OK'
        $null = Invoke-Logged -Name 'v3_legacy_edge' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_legacy_edge_runner.gd','--','--migrated',$fixture) -TimeoutSeconds 300 -Marker 'ARKANOID_V3_LEGACY_EDGE_OK'
    } else {
        $results.Add([ordered]@{name='v3_boss_fixture';status='NOT_RUN';reason='Migration fixture unavailable'})
    }
    if ($python) {
        $designCandidate = Join-Path $run 'campaign_v3_design_candidate.json'
        $manifest = Join-Path $run 'candidate_manifest.json'
        $compiler = Invoke-Logged -Name 'v3_candidate_compile' -Exe $python.Source -Arguments @('tools/build_campaign_v3_candidate.py','--source',(Join-Path $baseline 'campaign_v2_legacy.json'),'--candidate',$designCandidate,'--manifest',$manifest) -TimeoutSeconds 120 -Marker 'ARKANOID_V3_DESIGN_CANDIDATE'
        if ($compiler -eq 'PASS') {
            $compiledHash=(Get-FileHash -LiteralPath $designCandidate -Algorithm SHA256).Hash
            if ($compiledHash -ne 'EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9') {throw "Unexpected compiled phase14 candidate hash $compiledHash"}
            $lane = Invoke-Logged -Name 'v3_melee_lane' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_melee_lane_runner.gd','--','--candidate',$designCandidate) -TimeoutSeconds 600 -Marker 'ARKANOID_V3_MELEE_LANE_OK'
            $queue=Invoke-Logged 'v3_queue_priority' $exe @('--headless','--path','.','--script','res://tests/campaign_v3_queue_priority_runner.gd','--','--candidate',$designCandidate) 180 'ARKANOID_V3_QUEUE_PRIORITY_OK'
            $budget=Invoke-Logged 'v3_economy_manifest' $exe @('--headless','--path','.','--script','res://tests/campaign_v3_economy_manifest_runner.gd','--','--candidate',$designCandidate,'--legacy',(Join-Path $baseline 'campaign_v2_legacy.json')) 240 'ARKANOID_V3_ECONOMY_MANIFEST_OK'
            $corridor=Invoke-Logged 'v3_corridor' $exe @('--headless','--path','.','--script','res://tests/campaign_v3_corridor_runner.gd','--','--candidate',$designCandidate) 300 'ARKANOID_V3_CORRIDOR_OK'
            $reservation=Invoke-Logged 'v3_future_reservation' $exe @('--headless','--path','.','--script','res://tests/campaign_v3_future_reservation_runner.gd') 120 'ARKANOID_V3_FUTURE_RESERVATION_OK'
            $tactical=Invoke-Logged 'v3_tactical_timing' $exe @('--headless','--path','.','--script','res://tests/campaign_v3_tactical_timing_runner.gd','--','--candidate',$designCandidate) 300 'ARKANOID_V3_TACTICAL_TIMING_OK'
            $observerPilot=Invoke-Logged 'v3_s01_normal_observer' $exe @('--headless','--path','.','--script','res://tests/campaign_v3_all_maps_observer_runner.gd','--','--candidate',$designCandidate,'--output',(Join-Path $run 'normal_observer_s01'),'--pilot') 900 'ARKANOID_V3_OBSERVER_PILOT_OK'

            if ($lane -eq 'PASS' -and $queue -eq 'PASS' -and $budget -eq 'PASS' -and $corridor -eq 'PASS' -and $reservation -eq 'PASS' -and $tactical -eq 'PASS' -and $observerPilot -eq 'PASS') {
                $rootCandidate=Join-Path $root 'docs/arkanoid_campaign_v3.candidate.json'
                $previousHash=(Get-FileHash -LiteralPath $rootCandidate -Algorithm SHA256).Hash
                if ($previousHash -notin @('B1BF949D84CAFDEBAD7C710D3620D0C327B0F752A24CD217184FD84D124F3E25',$compiledHash)) {throw 'Unexpected user candidate data modification'}
                Copy-Item -LiteralPath $rootCandidate -Destination (Join-Path $run 'previous_candidate.json')
                Copy-Item -LiteralPath $designCandidate -Destination $rootCandidate -Force
                if ((Get-FileHash -LiteralPath $rootCandidate -Algorithm SHA256).Hash -ne $compiledHash) {throw 'Candidate installation mismatch'}
                $candidateFiles+=@('docs/arkanoid_campaign_v3.candidate.json')
                $candidateHashes['docs/arkanoid_campaign_v3.candidate.json']=$compiledHash
                $candidateHashes|ConvertTo-Json|Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'candidate_hashes.json')
                $results.Add([ordered]@{name='v3_candidate_install';status='PASS';old_sha256=$previousHash;new_sha256=$compiledHash;backup=(Join-Path $run 'previous_candidate.json')})
                $prodArgs=@('--path','.','--script','res://tests/campaign_v3_product_runner.gd','--','--campaign-v3-data=res://docs/arkanoid_campaign_v3.candidate.json')
                $pHead=Invoke-Logged 'v3_product_headless' $exe (@('--headless')+$prodArgs) 180 'ARKANOID_V3_PRODUCT_OK'
                if ($pHead -eq 'PASS') {
                    $null=Invoke-Logged 'v3_product_native' $exe ($prodArgs+@("--capture="+(Join-Path $run 'product_native.png'))) 180 'ARKANOID_V3_PRODUCT_OK'
                }
            } else {throw 'Lane, queue, economy, corridor, reservation, tactical or natural S01 observation failed; previous data retained'}
            $null = Invoke-Logged -Name 'v3_candidate_smoke' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_candidate_runner.gd','--','--candidate',$designCandidate) -TimeoutSeconds 300 -Marker 'ARKANOID_CAMPAIGN_V3_CANDIDATE_SMOKE_OK'
            $null = Invoke-Logged -Name 'v3_guide_wall' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_guide_wall_runner.gd','--','--candidate',$designCandidate) -TimeoutSeconds 300 -Marker 'ARKANOID_V3_GUIDE_WALL_OK'
            $replayDir = Join-Path $run 'guide_replays'
            New-Item -ItemType Directory -Path $replayDir | Out-Null
            $replayFile = Join-Path $replayDir 'stage-01.bin'
            $rec = Invoke-Logged -Name 'v3_guide_s01_record' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tools/ui/monster_guide_v3_record.gd','--',$replayFile,'1','--candidate',$designCandidate) -TimeoutSeconds 600 -Marker 'ARKANOID_V3_MONSTER_REPLAY_OK'
            if ($rec -eq 'PASS') {
                $replayCheck = Invoke-Logged -Name 'v3_guide_s01_verify' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/monster_guide_v3_replay_runner.gd','--',$replayFile,'1','--candidate',$designCandidate) -TimeoutSeconds 300 -Marker 'ARKANOID_V3_MONSTER_GUIDE_REPLAY_VERIFY_OK'
                if ($replayCheck -eq 'PASS') {
                    $guideArgs = @('--path','.','res://tests/ui/monster_guide.tscn','--',("--monster-guide-v3-data=" + $designCandidate),("--monster-guide-replay-dir=" + $replayDir),'--monster-guide-v3-smoke')
                    $guideHeadless = Invoke-Logged -Name 'v3_guide_ui_headless' -Exe $exe -Arguments (@('--headless') + $guideArgs) -TimeoutSeconds 600 -Marker 'ARKANOID_V3_MONSTER_GUIDE_SMOKE_OK'
                    if ($guideHeadless -eq 'PASS') {
                        $null = Invoke-Logged -Name 'v3_guide_ui_native' -Exe $exe -Arguments ($guideArgs + @("--monster-guide-v3-capture=" + (Join-Path $run 'guide_native.png'))) -TimeoutSeconds 600 -Marker 'ARKANOID_V3_MONSTER_GUIDE_SMOKE_OK'
                    }
                }
            }
            $pilot = Invoke-Logged -Name 'v3_balance_pilot' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_balance_matrix_runner.gd','--','--candidate',$designCandidate,'--output',(Join-Path $run 'matrix_pilot'),'--pilot') -TimeoutSeconds 600 -Marker 'ARKANOID_V3_MATRIX_PILOT_MEASURED'
            $fixedPilot=Invoke-Logged 'v3_fixed_growth_pilot' $exe @('--headless','--path','.','--script','res://tests/campaign_v3_fixed_growth_runner.gd','--','--candidate',$designCandidate,'--output',(Join-Path $run 'fixed_growth_pilot'),'--pilot') 600 'ARKANOID_V3_FIXED_GROWTH_PILOT_MEASURED'

            $t1 = Join-Path $run 'campaign_v3_t1_fixture.json'
            $stress = Join-Path $run 'campaign_v3_1225_stress_fixture.json'
            $suite = Join-Path $run 'data_only_suite'
            $testBuild = Invoke-Logged -Name 'v3_test_fixtures' -Exe $python.Source -Arguments @('tools/build_campaign_v3_test_fixtures.py','--example','docs/arkanoid_campaign_v3.example.json','--candidate',$designCandidate,'--t1',$t1,'--stress',$stress,'--suite-dir',$suite) -TimeoutSeconds 120 -Marker 'ARKANOID_V3_TEST_FIXTURES_WRITTEN'
            if ($testBuild -eq 'PASS') {
                $null = Invoke-Logged -Name 'v3_t1_fixture' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_data_only_runner.gd','--','--t1',$t1) -TimeoutSeconds 120 -Marker 'ARKANOID_CAMPAIGN_V3_T1_FIXTURE_OK'
                $null = Invoke-Logged -Name 'v3_t2_t10_suite' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_data_only_suite_runner.gd','--','--suite',$suite) -TimeoutSeconds 120 -Marker 'ARKANOID_CAMPAIGN_V3_T2_T10_FIXTURE_OK'
                $null = Invoke-Logged -Name 'v3_motion_equivalence' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_motion_equivalence_runner.gd','--','--stress',$stress) -TimeoutSeconds 180 -Marker 'ARKANOID_CAMPAIGN_V3_MOTION_EQ_OK'
                $programIndex=Invoke-Logged 'v3_program_index' $exe @('--headless','--path','.','--script','res://tests/campaign_v3_program_index_runner.gd','--','--stress',$stress) 300 'ARKANOID_V3_PROGRAM_INDEX_OK'


                $null = Invoke-Logged -Name 'v3_stress_1225' -Exe $exe -Arguments @('--headless','--path','.','--script','res://tests/campaign_v3_stress_runner.gd','--','--stress',$stress,'--metrics',(Join-Path $run 'stress_metrics.json')) -TimeoutSeconds 300 -Marker 'ARKANOID_CAMPAIGN_V3_STRESS_MEASURED'
            }

        } else {
            $results.Add([ordered]@{name='v3_candidate_smoke';status='NOT_RUN';reason='Candidate compile failed'})
        }
    } else {
        $results.Add([ordered]@{name='v3_candidate_compile';status='NOT_RUN';reason='Python unavailable'})
        $results.Add([ordered]@{name='v3_candidate_smoke';status='NOT_RUN';reason='Python unavailable'})
    }
    foreach ($file in $candidateFiles) {
        if ((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $root $file)).Hash -ne $candidateHashes[$file]) { throw "Candidate changed during verification: $file" }
    }
    $after = (Get-FileHash -Algorithm SHA256 -LiteralPath $source).Hash
    if ($after -ne $sourceHash) { throw 'Production source modified during verification' }
    @(git status --short --branch) | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'git_after.txt')
    @(git diff --stat) | Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'git_diff_stat.txt')
    # Run the full 240-case diagnostic only after the pilot and runtime checks
    # pass. A performance FAIL is retained; it does not excuse skipping data.
    # Copy the Godot project inputs to an isolated immutable run directory
    # rather than running the long matrix against a mutable working tree.
    $failedFunctional = @($results.ToArray() | Where-Object { $_.status -ne 'PASS' -and $_.name -ne 'v3_stress_1225' })
    if ($pilot -eq 'PASS' -and $fixedPilot -eq 'PASS' -and $programIndex -eq 'PASS' -and $lane -eq 'PASS' -and $queue -eq 'PASS' -and $budget -eq 'PASS' -and $corridor -eq 'PASS' -and $reservation -eq 'PASS' -and $tactical -eq 'PASS' -and $observerPilot -eq 'PASS' -and ($results.ToArray() | Where-Object {$_.name -eq 'v3_candidate_smoke'}).status -eq 'PASS') {
        $snapshot = Join-Path $run 'matrix_project'
        New-Item -ItemType Directory -Path $snapshot | Out-Null
        foreach ($name in @('assets','data','docs','scenes','scripts','tests','tools','local','project.godot','default_bus_layout.tres','export_presets.cfg')) {
            Copy-Item -LiteralPath (Join-Path $root $name) -Destination $snapshot -Recurse
        }
        $snapshotData = Join-Path $snapshot 'matrix_candidate.json'
        Copy-Item -LiteralPath $designCandidate -Destination $snapshotData
        $snapshotHashes = [ordered]@{}
        foreach ($file in @(Get-ChildItem -LiteralPath $snapshot -Recurse -File)) {
            $rel = $file.FullName.Substring($snapshot.Length+1).Replace('\','/')
            $snapshotHashes[$rel] = (Get-FileHash -Algorithm SHA256 -LiteralPath $file.FullName).Hash
        }
        foreach ($file in $candidateFiles) {
            if ($snapshotHashes[$file] -ne $candidateHashes[$file]) { throw "Matrix snapshot source mismatch: $file" }
        }
        $snapshotManifest = Join-Path $run 'matrix_source_hashes.json'
        $snapshotHashes | ConvertTo-Json | Set-Content -Encoding UTF8 -LiteralPath $snapshotManifest
        $import = Invoke-Logged -Name 'v3_matrix_snapshot_import' -Exe $exe -Arguments @('--headless','--path',$snapshot,'--import') -TimeoutSeconds 600 -Marker ''
        if ($import -eq 'PASS') {
            # Preserve the completed 240-row old matrix and failed old Guide as separate source evidence.
            $oldRun=Join-Path $base 'foundation_20261219_083910_078'
            $oldState=Get-Content -Raw -LiteralPath (Join-Path $oldRun 'matrix_full/state.json')|ConvertFrom-Json
            if ($oldState.status -ne 'MEASURED' -or $oldState.rows -ne 240) {throw 'Prior completed evidence not found'}
            $results.Add([ordered]@{name='v3_previous_full_matrix';status='FAIL';reason='Old candidate measured 240 defeats; preserve independently';rows=$oldState.rows;groups=$oldState.groups;prior_run=$oldRun})
            # Supersede only our own exact immutable older runs AFTER new
            # candidate gates and snapshot import. Keep all raw rows/replays.
            $older=Join-Path $base 'foundation_20261219_141337_541'
            $olderSnapshot=Join-Path $older 'matrix_project'
            $olderChecks=Get-Content -Raw -LiteralPath (Join-Path $older 'checks.json')|ConvertFrom-Json
            $phase13Matrix=Get-Content -Raw -LiteralPath (Join-Path $older 'matrix_full/state.json')|ConvertFrom-Json
            if ($phase13Matrix.rows -ne 240 -or $phase13Matrix.groups -ne 80 -or $phase13Matrix.defeats -ne 240) {throw 'Phase13 full matrix evidence missing'}
            $results.Add([ordered]@{name='v3_phase13_full_matrix';status='FAIL';reason='Prior candidate B1BF full 240 defeats; retained independently';rows=$phase13Matrix.rows;groups=$phase13Matrix.groups;prior_run=$older})

            $olderMatrix=$olderChecks.results|Where-Object {$_.name -eq 'v3_matrix_full'}
            $olderGuide=$olderChecks.results|Where-Object {$_.name -eq 'v3_guide_full'}
            $olderObserver=$olderChecks.results|Where-Object {$_.name -eq 'v3_observer_full'}
            $engineGui=$exe.Replace('_console.exe','.exe')
            $conhost=Join-Path $env:SystemRoot 'System32/conhost.exe'
            function Stop-V3Owned([int]$OwnedPid,[string]$Kind) {
                $proc=Get-CimInstance Win32_Process -Filter "ProcessId=$OwnedPid"
                if (!$proc) {return}
                if (!$proc.CommandLine -or !$proc.CommandLine.Contains($olderSnapshot)) {return}
                if ($Kind -eq 'matrix') {
                    if ($proc.ExecutablePath -notin @($exe,$engineGui) -or !$proc.CommandLine.Contains('campaign_v3_balance_matrix_runner.gd')) {throw 'Unverified matrix PID; no termination'}
                } elseif ($Kind -eq 'observer') {
                    if ($proc.ExecutablePath -notin @($exe,$engineGui) -or !$proc.CommandLine.Contains('campaign_v3_all_maps_observer_runner.gd')) {throw 'Unverified observer PID; no termination'}
                } else {
                    if ($proc.ExecutablePath -ne (Join-Path $PSHOME 'powershell.exe') -or !$proc.CommandLine.Contains('verify_campaign_v3_replays.ps1')) {throw 'Unverified Guide PID; no termination'}
                }
                $children=@(Get-CimInstance Win32_Process -Filter "ParentProcessId=$OwnedPid"|Where-Object {$_.ExecutablePath -ne $conhost})
                $descendants=@()
                foreach ($child in $children) {
                    if ($child.ExecutablePath -notin @($exe,$engineGui) -or !$child.CommandLine -or !$child.CommandLine.Contains($olderSnapshot)) {throw 'Unexpected child; no termination'}
                    $descendants+=@(Get-CimInstance Win32_Process -Filter "ParentProcessId=$($child.ProcessId)"|Where-Object {$_.ExecutablePath -ne $conhost})
                }
                foreach ($child in $descendants) {
                    if ($child.ExecutablePath -notin @($exe,$engineGui) -or !$child.CommandLine -or !$child.CommandLine.Contains($olderSnapshot)) {throw 'Unexpected grandchild; no termination'}
                }
                [ordered]@{root=($proc|Select-Object ProcessId,ExecutablePath,CommandLine);children=@($children|Select-Object ProcessId,ExecutablePath,CommandLine);descendants=@($descendants|Select-Object ProcessId,ExecutablePath,CommandLine)}|ConvertTo-Json -Depth 6|Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run "prior_${Kind}_owned_process.json")
                # Stop the owning worker first so it cannot issue another child.
                if ($Kind -eq 'guide') {Stop-Process -Id $OwnedPid -ErrorAction SilentlyContinue;Wait-Process -Id $OwnedPid -Timeout 20 -ErrorAction SilentlyContinue}
                foreach ($child in ($descendants+$children)) {
                    $current=Get-CimInstance Win32_Process -Filter "ProcessId=$($child.ProcessId)"
                    if ($current -and $current.ExecutablePath -eq $child.ExecutablePath -and $current.CommandLine -eq $child.CommandLine) {Stop-Process -Id $current.ProcessId -ErrorAction SilentlyContinue}
                }
                if ($Kind -in @('matrix','observer')) {Stop-Process -Id $OwnedPid -ErrorAction SilentlyContinue;Wait-Process -Id $OwnedPid -Timeout 20 -ErrorAction SilentlyContinue}
            }
            foreach ($item in @(@{kind='matrix';record=$olderMatrix;file=(Join-Path $older 'matrix_full/state.json')},@{kind='guide';record=$olderGuide;file=(Join-Path $older 'guide_full/state.json')},@{kind='observer';record=$olderObserver;file=(Join-Path $older 'normal_observer_full/state.json')})) {
                if ($item.record -and (Test-Path -LiteralPath $item.file)) {
                    $old=Get-Content -Raw -LiteralPath $item.file|ConvertFrom-Json
                    if ($old.status -eq 'RUNNING') {
                        Stop-V3Owned ([int]$item.record.pid) $item.kind
                        $old=Get-Content -Raw -LiteralPath $item.file|ConvertFrom-Json
                        if ($old.status -eq 'RUNNING') {
                            $old.status='SUPERSEDED_PARTIAL'
                            $old|Add-Member -NotePropertyName superseded_by -NotePropertyValue $run -Force
                            $old|ConvertTo-Json -Depth 12|Set-Content -Encoding UTF8 -LiteralPath $item.file
                        }
                        $results.Add([ordered]@{name="v3_prior_$($item.kind)_preserved";status='NOT_RUN';reason='New runtime and data; no previous results reused';prior_state=$item.file})
                    }
                }
            }
            # The exact same fixture, after verified previous job termination and before new worker launch.
            if ($testBuild -eq 'PASS') {
                $null=Invoke-Logged 'v3_stress_1225_isolated' $exe @('--headless','--path','.','--script','res://tests/campaign_v3_stress_runner.gd','--','--stress',$stress,'--metrics',(Join-Path $run 'stress_metrics_isolated.json')) 300 'ARKANOID_CAMPAIGN_V3_STRESS_MEASURED'
            }
            $workerFile=Join-Path $snapshot 'tools/verify_campaign_v3_replays.ps1'
            $guideOutput=Join-Path $run 'guide_full'
            $workerArgs=@('-NoProfile','-ExecutionPolicy','Bypass','-File',$workerFile,'-Godot',$exe,'-Snapshot',$snapshot,'-Output',$guideOutput,'-Data',$snapshotData,'-Manifest',$snapshotManifest)
            $workerQuoted=@($workerArgs|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
            $guideWorker=Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -ArgumentList $workerQuoted -WorkingDirectory $snapshot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $run 'guide_full.stdout.log') -RedirectStandardError (Join-Path $run 'guide_full.stderr.log')
            $commands.Add([ordered]@{name='v3_guide_full';exe=(Join-Path $PSHOME 'powershell.exe');args=$workerArgs;cwd=$snapshot;timeout_s=$null})
            $results.Add([ordered]@{name='v3_guide_full';status='RUNNING';pid=$guideWorker.Id;state=(Join-Path $guideOutput 'state.json');source_manifest_sha256=(Get-FileHash -LiteralPath $snapshotManifest -Algorithm SHA256).Hash;data_sha256=$compiledHash})
            $matrixOutput = Join-Path $run 'matrix_full'
            $matrixArgs = @('--headless','--path',$snapshot,'--script','res://tests/campaign_v3_balance_matrix_runner.gd','--','--candidate',$snapshotData,'--output',$matrixOutput)
            $matrixOut = Join-Path $run 'v3_matrix_full.stdout.log'
            $matrixErr = Join-Path $run 'v3_matrix_full.stderr.log'
            $quoted = @($matrixArgs | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } })
            $matrix = Start-Process -FilePath $exe -ArgumentList $quoted -WorkingDirectory $snapshot -WindowStyle Hidden -PassThru -RedirectStandardOutput $matrixOut -RedirectStandardError $matrixErr
            $commands.Add([ordered]@{name='v3_matrix_full';exe=$exe;args=$matrixArgs;cwd=$snapshot;timeout_s=$null})
            $results.Add([ordered]@{name='v3_matrix_full';status='RUNNING';pid=$matrix.Id;raw=(Join-Path $matrixOutput 'raw.ndjson');groups=(Join-Path $matrixOutput 'groups.ndjson');state=(Join-Path $matrixOutput 'state.json');stdout=$matrixOut;stderr=$matrixErr;source_manifest=$snapshotManifest;source_manifest_sha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $snapshotManifest).Hash;data_sha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $snapshotData).Hash})
            $observerOutput=Join-Path $run 'normal_observer_full'
            $observerArgs=@('--headless','--path',$snapshot,'--script','res://tests/campaign_v3_all_maps_observer_runner.gd','--','--candidate',$snapshotData,'--output',$observerOutput)
            $observerQuoted=@($observerArgs|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
            $observer=Start-Process -FilePath $exe -ArgumentList $observerQuoted -WorkingDirectory $snapshot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $run 'v3_observer_full.stdout.log') -RedirectStandardError (Join-Path $run 'v3_observer_full.stderr.log')
            $commands.Add([ordered]@{name='v3_observer_full';exe=$exe;args=$observerArgs;cwd=$snapshot;timeout_s=$null})
            $results.Add([ordered]@{name='v3_observer_full';status='RUNNING';pid=$observer.Id;state=(Join-Path $observerOutput 'state.json');source_manifest_sha256=(Get-FileHash -LiteralPath $snapshotManifest -Algorithm SHA256).Hash;data_sha256=$compiledHash})
            $fixedOutput=Join-Path $run 'fixed_growth_full'
            $fixedArgs=@('--headless','--path',$snapshot,'--script','res://tests/campaign_v3_fixed_growth_runner.gd','--','--candidate',$snapshotData,'--output',$fixedOutput)
            $fixedQuoted=@($fixedArgs|ForEach-Object {if ($_ -match '\s') {'"'+$_+'"'} else {$_}})
            $fixed=Start-Process -FilePath $exe -ArgumentList $fixedQuoted -WorkingDirectory $snapshot -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $run 'v3_fixed_growth_full.stdout.log') -RedirectStandardError (Join-Path $run 'v3_fixed_growth_full.stderr.log')
            $commands.Add([ordered]@{name='v3_fixed_growth_full';exe=$exe;args=$fixedArgs;cwd=$snapshot;timeout_s=$null})
            $results.Add([ordered]@{name='v3_fixed_growth_full';status='RUNNING';pid=$fixed.Id;state=(Join-Path $fixedOutput 'state.json');source_manifest_sha256=(Get-FileHash -LiteralPath $snapshotManifest -Algorithm SHA256).Hash;data_sha256=$compiledHash})
            Save-State 'RUNNING'

        } else {
            $results.Add([ordered]@{name='v3_matrix_full';status='NOT_RUN';reason='Snapshot import failed'})
        }
    } else {
        $results.Add([ordered]@{name='v3_matrix_full';status='NOT_RUN';reason='Pilot, lane or candidate smoke failed'})
    }
    # Local Web exports only; use isolated projects and installed exact Godot templates. No deployment.
    if ($lane -eq 'PASS' -and $queue -eq 'PASS' -and $budget -eq 'PASS' -and $corridor -eq 'PASS' -and $reservation -eq 'PASS' -and $tactical -eq 'PASS' -and $observerPilot -eq 'PASS') {
        $utf8=[Text.UTF8Encoding]::new($false)
        $installed=Join-Path $oldApp 'Godot/export_templates/4.7.2.stable'
        $isolated=Join-Path $env:APPDATA 'Godot/export_templates/4.7.2.stable'
        New-Item -ItemType Directory -Path $isolated -Force|Out-Null
        foreach ($template in @('web_nothreads_debug.zip','web_nothreads_release.zip')) {
            $from=Join-Path $installed $template; $to=Join-Path $isolated $template
            if (!(Test-Path -LiteralPath $from -PathType Leaf)) {throw "Missing installed 4.7.2 template $template"}
            Copy-Item -LiteralPath $from -Destination $to
            if ((Get-FileHash -LiteralPath $to -Algorithm SHA256).Hash -ne (Get-FileHash -LiteralPath $from -Algorithm SHA256).Hash) {throw 'Template hash mismatch'}
        }
        $results.Add([ordered]@{name='v3_web_templates';status='PASS'})
        $node=Get-Command node -ErrorAction Stop
        $webProbe=Join-Path $run 'web_probe_project'
        New-Item -ItemType Directory -Path $webProbe|Out-Null
        foreach ($name in @('assets','data','scenes','scripts','local','project.godot','default_bus_layout.tres','export_presets.cfg')) {Copy-Item -LiteralPath (Join-Path $root $name) -Destination $webProbe -Recurse}
        New-Item -ItemType Directory -Path (Join-Path $webProbe 'tools')|Out-Null
        foreach ($name in @('v3_web_product_qa.mjs','web_qa.mjs')) {Copy-Item -LiteralPath (Join-Path $root "tools/$name") -Destination (Join-Path $webProbe 'tools')}
        foreach ($name in @('arkanoid_campaign_v3.candidate.json','arkanoid_campaign_v3.schema.json')) {
            $dest=Join-Path $webProbe "data/campaign/$name"
            Copy-Item -LiteralPath (Join-Path $root "docs/$name") -Destination $dest
            if ((Get-FileHash -LiteralPath $dest -Algorithm SHA256).Hash -ne $candidateHashes["docs/$name"]) {throw 'Web copy hash mismatch'}
        }
        $preset=Join-Path $webProbe 'export_presets.cfg'
        $cfg=[IO.File]::ReadAllText($preset,$utf8)
        $cfg=$cfg.Replace('custom_features=""','custom_features="campaign_v3_candidate"').Replace('data/campaign/arkanoid_campaign.json"','data/campaign/arkanoid_campaign.json,data/campaign/arkanoid_campaign_v3.candidate.json,data/campaign/arkanoid_campaign_v3.schema.json"')
        [IO.File]::WriteAllText($preset,$cfg,$utf8)
        $normalWeb=Join-Path $webProbe 'build/web_v5'
        New-Item -ItemType Directory -Path $normalWeb -Force|Out-Null
        $webImport=Invoke-Logged 'v3_candidate_export_import' $exe @('--headless','--path',$webProbe,'--import') 600 ''
        if ($webImport -eq 'PASS' -and (Invoke-Logged 'v3_candidate_local_export' $exe @('--headless','--path',$webProbe,'--export-release','Web',(Join-Path $normalWeb 'index.html')) 900 '') -eq 'PASS') {
            $priorPack=Join-Path $base 'foundation_20261219_085643_005/pack_probe'
            $pack=Join-Path $run 'pack_probe'
            New-Item -ItemType Directory -Path $pack|Out-Null
            foreach ($name in @('project.godot','check_pack.gd','check_v3.gd','source.json')) {Copy-Item -LiteralPath (Join-Path $priorPack $name) -Destination $pack}
            $pck=Join-Path $normalWeb 'index.pck'
            $null=Invoke-Logged 'v3_candidate_pack_existing_assets' $exe @('--headless','--path',$pack,'--script','res://check_pack.gd','--',$pck) 300 'ARKANOID_PACK_ISOLATION_OK'
            $null=Invoke-Logged 'v3_candidate_pack_hash' $exe @('--headless','--path',$pack,'--script','res://check_v3.gd','--',$pck,$compiledHash.ToLowerInvariant(),$candidateHashes['docs/arkanoid_campaign_v3.schema.json'].ToLowerInvariant()) 180 'ARKANOID_V3_CANDIDATE_PACK_OK'
            $env:ARKANOID_UI_WEB_BUILD='web_v5'
            $env:ARKANOID_V3_PRODUCT_WEB='1'
            $env:ARKANOID_V3_EXPECTED_HASH=$compiledHash.ToLowerInvariant()
            Remove-Item Env:ARKANOID_DROP_PROBE,Env:ARKANOID_DROP_QA_DIR -ErrorAction SilentlyContinue
            $null=Invoke-Logged 'v3_web_product_browser' $node.Source @((Join-Path $webProbe 'tools/v3_web_product_qa.mjs')) 900 'ARKANOID_WEB_QA_OK'
            Remove-Item Env:ARKANOID_V3_PRODUCT_WEB -ErrorAction SilentlyContinue
            # QA-only forced-boundary pack: same engine wasm, normal release unaffected.
            Copy-Item -LiteralPath (Join-Path $root 'tests') -Destination $webProbe -Recurse
            $testFile=Join-Path $webProbe 'tests/campaign_web_qa.gd'
            $originalTest=[IO.File]::ReadAllText((Join-Path $root 'tests/campaign_web_qa.gd'),$utf8)
            $test=$originalTest.Replace('app.set_physics_process(false)',"app.set_physics_process(false)`n`tcheck(app._campaign_v3_database!=null,`"candidate database`")").Replace('if world==null or world.stage!=stage:','if world==null or world.stage!=stage or not world.sim is World.SimV3:')
            [IO.File]::WriteAllText($testFile,$test,$utf8)
            if ([IO.File]::ReadAllText($testFile,$utf8) -ne $test) {throw 'QA UTF8 readback mismatch'}
            $project=Join-Path $webProbe 'project.godot'
            $projectText=[IO.File]::ReadAllText($project,$utf8)
            $qaProject=$projectText.Replace('run/main_scene="res://scenes/main.tscn"','run/main_scene="res://tests/campaign_web_qa.tscn"')
            if ($qaProject -eq $projectText) {throw 'Cannot set QA-only main scene'}
            [IO.File]::WriteAllText($project,$qaProject,$utf8)
            [IO.File]::WriteAllText($preset,$cfg.Replace('tests/*,tests/**/*,',''),$utf8)
            $qaOut=Join-Path $webProbe "build/combat_rework/$id"; $qaWeb=Join-Path $qaOut 'campaign_web'
            New-Item -ItemType Directory -Path $qaWeb -Force|Out-Null
            $qaImport=Invoke-Logged 'v3_web_qa_import_utf8' $exe @('--headless','--path',$webProbe,'--import') 600 ''
            if ($qaImport -eq 'PASS' -and (Invoke-Logged 'v3_web_qa_export_utf8' $exe @('--headless','--path',$webProbe,'--export-release','Web',(Join-Path $qaWeb 'index.html')) 900 '') -eq 'PASS') {
                $same=(Get-FileHash -LiteralPath (Join-Path $normalWeb 'index.wasm')).Hash -eq (Get-FileHash -LiteralPath (Join-Path $qaWeb 'index.wasm')).Hash
                $results.Add([ordered]@{name='v3_web_same_wasm';status=$(if($same){'PASS'}else{'FAIL'})})
                $env:ARKANOID_UI_WEB_BUILD="combat_rework/$id/campaign_web"; $env:ARKANOID_DROP_QA_DIR=$qaOut
                $null=Invoke-Logged 'v3_web_campaign_browser_utf8' $node.Source @((Join-Path $webProbe 'tools/web_qa.mjs')) 900 'ARKANOID_WEB_QA_OK'
                Remove-Item Env:ARKANOID_DROP_QA_DIR -ErrorAction SilentlyContinue
            }
        }
        # S01 true full replay from this exact candidate; whole Guide export waits for all stages.
        if ($replayCheck -eq 'PASS') {
            $guide=Join-Path $run 'guide_web_project'
            New-Item -ItemType Directory -Path $guide|Out-Null
            foreach ($name in @('assets','data','scenes','scripts','local','project.godot','default_bus_layout.tres','export_presets.cfg')) {Copy-Item -LiteralPath (Join-Path $root $name) -Destination $guide -Recurse}
            New-Item -ItemType Directory -Path (Join-Path $guide 'tests'),(Join-Path $guide 'scenes/debug/replays_v3') -Force|Out-Null
            Copy-Item -LiteralPath (Join-Path $root 'tests/ui') -Destination (Join-Path $guide 'tests') -Recurse
            Copy-Item -LiteralPath $replayFile -Destination (Join-Path $guide 'scenes/debug/replays_v3/stage-01.bin')
            foreach ($name in @('arkanoid_campaign_v3.candidate.json','arkanoid_campaign_v3.schema.json')) {Copy-Item -LiteralPath (Join-Path $root "docs/$name") -Destination (Join-Path $guide "data/campaign/$name")}
            $gPreset=Join-Path $guide 'export_presets.cfg'
            $gCfg=[IO.File]::ReadAllText($gPreset,$utf8).Replace('custom_features=""','custom_features="monster_guide_v3_candidate"').Replace('data/campaign/arkanoid_campaign.json"','data/campaign/arkanoid_campaign.json,data/campaign/arkanoid_campaign_v3.candidate.json,data/campaign/arkanoid_campaign_v3.schema.json,scenes/debug/replays_v3/*.bin"').Replace('tests/*,tests/**/*,','')
            [IO.File]::WriteAllText($gPreset,$gCfg,$utf8)
            $gProject=Join-Path $guide 'project.godot'
            $gOld=[IO.File]::ReadAllText($gProject,$utf8)
            $gNew=$gOld.Replace('run/main_scene="res://scenes/main.tscn"','run/main_scene="res://tests/ui/monster_guide.tscn"')
            if ($gNew -eq $gOld) {throw 'Cannot set Guide-only main scene'}
            [IO.File]::WriteAllText($gProject,$gNew,$utf8)
            $guideExport=Join-Path $run 'guide_web_s01_export'
            New-Item -ItemType Directory -Path $guideExport|Out-Null
            $gImport=Invoke-Logged 'v3_guide_web_import' $exe @('--headless','--path',$guide,'--import') 600 ''
            if ($gImport -eq 'PASS' -and (Invoke-Logged 'v3_guide_web_s01_export' $exe @('--headless','--path',$guide,'--export-release','Web',(Join-Path $guideExport 'index.html')) 900 '') -eq 'PASS') {
                $env:ARKANOID_V3_EXPECTED_HASH=$compiledHash.ToLowerInvariant()
                foreach ($mode in @('normal','replay','live')) {
                    $null=Invoke-Logged "v3_guide_browser_$mode" $node.Source @((Join-Path $root 'tools/ui/monster_guide_v3_browser.mjs'),$guideExport,(Join-Path $run "guide_browser_$mode"),'local',$mode) 300 'ARKANOID_MONSTER_GUIDE_BROWSER_OK'
                }
            }
        }
    }
    foreach ($path in $candidateFiles) {if ((Get-FileHash -LiteralPath (Join-Path $root $path) -Algorithm SHA256).Hash -ne $candidateHashes[$path]) {throw "Root source changed after tests: $path"}}
    if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $sourceHash) {throw 'Protected V2 source changed'}
    @(git status --short --branch)|Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'git_after.txt')
    @(git diff --stat)|Set-Content -Encoding UTF8 -LiteralPath (Join-Path $run 'git_diff_stat.txt')
    Save-State 'FINISHED_FOUNDATION_ONLY'
} catch {
    $results.Add([ordered]@{name='verification_blocker';status='FAIL';reason=$_.Exception.Message})
    Save-State 'BLOCKED'
    throw
} finally {
    $env:APPDATA = $oldApp
    $env:LOCALAPPDATA = $oldLocal
}
Write-Host "FOUNDATION_CHECKPOINT $run"
