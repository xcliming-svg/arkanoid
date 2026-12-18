param([switch]$ContractsOnly,[switch]$LoaderCandidate)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
Set-Location $root
$run=Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$out=Join-Path $root "build/combat_rework/$run"
New-Item -ItemType Directory -Path $out -Force | Out-Null
$utf8=[System.Text.UTF8Encoding]::new($false)
$results=[System.Collections.Generic.List[object]]::new()
Write-Host "RUN_DIR $out"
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
function Run-Check([string]$Name,[string]$Program,[string[]]$Arguments,[string]$Marker='', [int]$Seconds=600,[string]$ExpectedError='', [int]$ExpectedCount=0) {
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
        $checkedLog=$log
        $expectedOK=$true
        # A negative input probe must produce precisely its documented error;
        # all other errors, leaks, exit codes and markers remain hard failures.
        if ($ExpectedError) {
            $expectedOK=([regex]::Matches($log,$ExpectedError).Count -eq $ExpectedCount)
            $checkedLog=[regex]::Replace($log,$ExpectedError,'')
        }
        $bad = $checkedLog -match '(?mi)SCRIPT ERROR:|^\s*ERROR:|Parse Error|instances were leaked|ObjectDB instances leaked|WEB_QA_CONSOLE_ERROR|DROP_ECONOMY_FAIL|BALANCE_RUN_FAIL'
        if ($timeout -or $exit -ne 0 -or $bad -or (-not $expectedOK) -or ($Marker -and $log -notmatch $Marker)) {
            Record $Name 'FAIL' "timeout=$timeout errors=$bad expected=$expectedOK marker=$Marker" $logPath $exit $warnings
            return $false
        }
        Record $Name 'PASS' $(if ($ExpectedError) { "exit, marker and exactly $ExpectedCount expected errors checked" } else { 'exit and marker checked' }) $logPath $exit $warnings
        return $true
    } catch {
        Record $Name 'FAIL' $_.Exception.Message $logPath
        return $false
    } finally { if ($process) { $process.Dispose() } }
}
try {
    $candidates=@()
    foreach ($name in @('godot','godot_console')) { $cmd=Get-Command $name -ErrorAction SilentlyContinue; if ($cmd) { $candidates+=$cmd.Source } }
    $candidates+='C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
    $exe=$null
    foreach ($candidate in $candidates) {
        $cmd=Get-Command $candidate -ErrorAction SilentlyContinue
        if ($cmd) {
            $version=(& $cmd.Source --version 2>&1) -join ' '
            if ($LASTEXITCODE -eq 0 -and $version -match '^4\.7\.2\.stable') { $exe=$cmd.Source; break }
        }
    }
    if (!$exe) { throw 'Godot 4.7.2 stable console executable missing' }
    Record 'engine' 'PASS' "$exe $version"
    if ($LoaderCandidate) {
        # Isolate an input-validation candidate while a protected, full
        # campaign verification continues on the production working tree.
        $candidate=Join-Path $root 'build/campaign_v2/loader_candidate'
        $probe=Join-Path $out 'loader_candidate_project'
        New-Item -ItemType Directory -Force $probe | Out-Null
        foreach ($folder in @('assets','data','scenes','scripts','local','tests','docs')) {
            Copy-Item -LiteralPath (Join-Path $root $folder) -Destination $probe -Recurse
        }
        foreach ($file in @('project.godot','export_presets.cfg','default_bus_layout.tres')) {
            Copy-Item -LiteralPath (Join-Path $root $file) -Destination $probe
        }
        foreach ($file in @('scripts/world/campaign_data.gd','tests/campaign_v2_runner.gd')) {
            Copy-Item -LiteralPath (Join-Path $candidate ([IO.Path]::GetFileName($file))) -Destination (Join-Path $probe $file) -Force
            Record ('candidate_'+[IO.Path]::GetFileName($file)) 'PASS' (Get-FileHash -LiteralPath (Join-Path $probe $file)).Hash
        }
        New-Item -ItemType Directory -Force (Join-Path $probe 'tools') | Out-Null
        Copy-Item -LiteralPath 'tools/generate_campaign.gd' -Destination (Join-Path $probe 'tools')
        Copy-Item -LiteralPath 'tools/verify.ps1' -Destination (Join-Path $probe 'tools')
        $verified=Run-Check 'candidate_import_start_export' (Join-Path $PSHOME 'powershell.exe') @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $probe 'tools/verify.ps1'),'-Godot',$exe,'-Export') 'ARKANOID_VERIFY_OK' 1200
        if ($verified) {
            $null=Run-Check 'campaign_v2' $exe @('--headless','--path',$probe,'--script','res://tests/campaign_v2_runner.gd') 'ARKANOID_CAMPAIGN_V2_OK' 1800
            $isolated=Join-Path $out 'pack_probe'
            New-Item -ItemType Directory -Force $isolated | Out-Null
            Copy-Item -LiteralPath 'tools/check_pack.gd' -Destination $isolated
            Copy-Item -LiteralPath 'docs/arkanoid_campaign.json' -Destination (Join-Path $isolated 'source.json')
            [IO.File]::WriteAllText((Join-Path $isolated 'project.godot'),'config_version=5',$utf8)
            $null=Run-Check 'pack_isolation' $exe @('--headless','--path',$isolated,'--script','res://check_pack.gd','--',(Join-Path $probe 'build/web/index.pck')) 'ARKANOID_PACK_ISOLATION_OK' 180
            # Use only the clone; a fresh process cannot have a cached valid
            # campaign. Verify actual app entry points with isolated saves.
            $negativeScript=@'
extends SceneTree
const App = preload("res://scripts/main.gd")
const MainScene = preload("res://scenes/main.tscn")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const Session = preload("res://scripts/session/game_session.gd")
const Data = preload("res://scripts/world/campaign_data.gd")
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var fixture := "user://invalid_campaign_"+Crypto.new().generate_random_bytes(16).hex_encode()
	var ok := DirAccess.make_dir_recursive_absolute(fixture)==OK
	var progress_path := fixture.path_join("progress.json")
	var progress := Store.new(progress_path,Schemas.progress)
	var settings := Store.new(fixture.path_join("settings.json"),Schemas.settings)
	var session := Session.new(Crypto.new().generate_random_bytes(16).hex_encode())
	ok = progress.write(session.snapshot())==Store.OK_STATUS and ok
	var saved := FileAccess.get_file_as_bytes(progress_path)
	var app := MainScene.instantiate() as App
	app.configure(progress,settings)
	root.add_child(app)
	app.set_physics_process(false)
	ok = app.current_screen_id()=="title" and app._go_menu() and ok
	var screen := app._router.current
	ok = not app._new_game(true) and app._router.current==screen and app.current_screen_id()=="menu" and app._session==null and app._combat==null and FileAccess.get_file_as_bytes(progress_path)==saved and not saved.is_empty() and Data.error.contains("duplicate key version") and ok
	ok = not app._continue_game() and app._router.current==screen and app._session==null and app._combat==null and FileAccess.get_file_as_bytes(progress_path)==saved and Data.error.contains("duplicate key version") and ok
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(progress_path)
	DirAccess.remove_absolute(fixture.path_join("settings.json"))
	DirAccess.remove_absolute(fixture)
	if ok:
		print("ARKANOID_INVALID_CAMPAIGN_START_OK")
	quit(int(not ok))
'@
            [IO.File]::WriteAllText((Join-Path $probe 'tests/invalid_campaign_start_probe.gd'),$negativeScript,$utf8)
            $probeSource=Join-Path $probe 'docs/arkanoid_campaign.json'
            $originalBytes=[IO.File]::ReadAllBytes($probeSource)
            try {
                [IO.File]::WriteAllText($probeSource,'{"version":2,"version":2}',$utf8)
                $null=Run-Check 'invalid_campaign_start' $exe @('--headless','--path',$probe,'--script','res://tests/invalid_campaign_start_probe.gd') 'ARKANOID_INVALID_CAMPAIGN_START_OK' 120 '(?m)^ERROR: res://docs/arkanoid_campaign\.json line 1 duplicate key version\r?$' 2
            } finally { [IO.File]::WriteAllBytes($probeSource,$originalBytes) }
            if ((Get-FileHash -LiteralPath $probeSource).Hash -cne (Get-FileHash -LiteralPath 'docs/arkanoid_campaign.json').Hash) { throw 'Candidate source restore mismatch' }
            $env:ARKANOID_UI_QA_LOOP='combat'
            $env:ARKANOID_COMBAT_RUN_DIR="res://build/combat_rework/$run"
            $native=Run-Check 'phase6_native' $exe @('--path',$probe,'--script','res://tests/ui/phase6_native_runner.gd') 'ARKANOID_PHASE6_NATIVE_OK' 900
            $geometry=Join-Path $probe "build/combat_rework/$run/ui_regression/assertions.json"
            if ($native -and (Test-Path -LiteralPath $geometry)) {
                $node=Get-Command node -ErrorAction Stop
                Copy-Item -LiteralPath 'tools/web_qa.mjs' -Destination (Join-Path $probe 'tools')
                $env:ARKANOID_UI_GEOMETRY=$geometry
                $env:ARKANOID_UI_WEB_BUILD='web'
                Remove-Item Env:ARKANOID_DROP_QA_DIR -ErrorAction SilentlyContinue
                $null=Run-Check 'browser_qa' $node.Source @((Join-Path $probe 'tools/web_qa.mjs')) 'ARKANOID_WEB_QA_OK' 1800
            } else { Record 'browser_qa' 'NOT_RUN' 'candidate native geometry missing' }
        } else { Record 'campaign_v2' 'NOT_RUN' 'candidate export failed' }
        $bad=@($results | Where-Object { $_.status -ne 'PASS' })
        Save-Json 'complete.json' @{run=$run;mode='campaign_loader_candidate';checks=$results.Count;failed_or_not_run=$bad.Count;success=($bad.Count -eq 0)}
        if ($bad.Count) { exit 1 }
        Write-Output 'ARKANOID_CAMPAIGN_LOADER_CANDIDATE_OK'
        exit 0
    }
    if ($ContractsOnly) {
        $null=Run-Check 'campaign_v2' $exe @('--headless','--path','.','--script','res://tests/campaign_v2_runner.gd') 'ARKANOID_CAMPAIGN_V2_OK' 1800
        $bad=@($results | Where-Object { $_.status -ne 'PASS' })
        Save-Json 'complete.json' @{run=$run;mode='campaign_contract_retry';checks=$results.Count;failed_or_not_run=$bad.Count;success=($bad.Count -eq 0)}
        if ($bad.Count) { exit 1 }
        Write-Output 'ARKANOID_CAMPAIGN_CONTRACT_RETRY_OK'
        exit 0
    }
    $node=Get-Command node -ErrorAction Stop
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
    $source=(Get-FileHash -LiteralPath 'docs/arkanoid_campaign.json').Hash
    $packed=(Get-FileHash -LiteralPath (Join-Path $probe 'data/campaign/arkanoid_campaign.json')).Hash
    if ($source -cne $packed) { throw 'Probe data does not match original JSON' }
    Record 'probe_data' 'PASS' $source
    $project=(Get-Content -LiteralPath 'project.godot' -Raw).Replace('res://scenes/main.tscn','res://tests/campaign_web_qa.tscn')
    [IO.File]::WriteAllText((Join-Path $probe 'project.godot'),$project,$utf8)
    $preset=(Get-Content -LiteralPath 'export_presets.cfg' -Raw).Replace('tests/*,tests/**/*,','')
    [IO.File]::WriteAllText((Join-Path $probe 'export_presets.cfg'),$preset,$utf8)
    $qaWeb=Join-Path $out 'campaign_web'
    New-Item -ItemType Directory -Path $qaWeb -Force | Out-Null
    $import=Run-Check 'campaign_web_import' $exe @('--headless','--path',$probe,'--import') '' 600
    if ($import -and (Run-Check 'campaign_web_export' $exe @('--headless','--path',$probe,'--export-release','Web',(Join-Path $qaWeb 'index.html')) '' 900)) {
        $releaseHash=(Get-FileHash -LiteralPath 'build/web/index.wasm').Hash
        $probeHash=(Get-FileHash -LiteralPath (Join-Path $qaWeb 'index.wasm')).Hash
        if ($releaseHash -cne $probeHash) { Record 'probe_wasm' 'FAIL' "release=$releaseHash probe=$probeHash" } else { Record 'probe_wasm' 'PASS' $probeHash }
        $env:ARKANOID_UI_WEB_BUILD="combat_rework/$run/campaign_web"
        $env:ARKANOID_DROP_QA_DIR=$out
        $null=Run-Check 'campaign_web_qa' $node.Source @('tools/web_qa.mjs') 'ARKANOID_WEB_QA_OK' 900
    } else { Record 'campaign_web_qa' 'NOT_RUN' 'probe import/export failed' }
} catch { Record 'qa_exception' 'FAIL' $_.Exception.Message }
$bad=@($results | Where-Object { $_.status -ne 'PASS' })
Save-Json 'complete.json' @{run=$run;mode='campaign_web_retry';checks=$results.Count;failed_or_not_run=$bad.Count;success=($bad.Count -eq 0)}
if ($bad.Count) { exit 1 }
Write-Output 'ARKANOID_CAMPAIGN_WEB_RETRY_OK'
exit 0
