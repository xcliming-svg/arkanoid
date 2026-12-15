param([switch]$Publish, [ValidatePattern('^\d{8}_\d{6}_\d{3}$')][string]$ResumeFrom)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
Set-Location $root
$run=Get-Date -Format 'yyyyMMdd_HHmmss_fff'
$out=Join-Path $root "build\combat_rework\$run"
New-Item -ItemType Directory -Path $out | Out-Null
$utf8=[Text.UTF8Encoding]::new($false)
$checks=[Collections.Generic.List[object]]::new()
$sha=''
$publishStatus='NOT_RUN'
$envKeys=@('ARKANOID_DROP_TEXTURES','ARKANOID_DROP_PROBE','ARKANOID_DROP_PROBE_SESSION','ARKANOID_DROP_QA_DIR','ARKANOID_UI_WEB_BUILD','ARKANOID_UI_GEOMETRY','ARKANOID_COMBAT_RUN_DIR','GH_PROMPT_DISABLED','GIT_TERMINAL_PROMPT','GCM_INTERACTIVE','GIT_PAGER')
$old=@{}
foreach($k in $envKeys){$old[$k]=[Environment]::GetEnvironmentVariable($k,'Process')}
function Save-Json($name,$data){[IO.File]::WriteAllText((Join-Path $out $name),(ConvertTo-Json -InputObject $data -Depth 20),$utf8)}
function Record($name,$status,$reason){
    $checks.Add([ordered]@{name=$name;status=$status;reason=$reason})
    Save-Json 'checks.json' @($checks.ToArray())
    Write-Host "CHECK_$status $name $reason"
}
function Run-Tool($name,$program,[string[]]$argv,$cwd=$root,$marker='',[int]$seconds=180,[string]$inputText='',[switch]$PrivateOutput){
    Write-Host "RUN_TOOL $name"
    Save-Json 'active_step.json' @{step=$name;time=(Get-Date).ToString('o')}
    $start=[Diagnostics.ProcessStartInfo]::new()
    $start.FileName=$program
    $start.WorkingDirectory=$cwd
    $start.Arguments=(($argv | ForEach-Object {if($_ -match '[\s"]'){'"'+($_ -replace '"','\"')+'"'}else{$_}})-join ' ')
    $start.UseShellExecute=$false
    $start.RedirectStandardOutput=$true
    $start.RedirectStandardError=$true
    $start.RedirectStandardInput=$true
    $p=[Diagnostics.Process]::Start($start)
    try{
        $a=$p.StandardOutput.ReadToEndAsync()
        $b=$p.StandardError.ReadToEndAsync()
        if($inputText){$p.StandardInput.WriteLine($inputText)}
        $p.StandardInput.Close()
        $timed=-not $p.WaitForExit($seconds*1000)
        if($timed){& taskkill.exe /PID $p.Id /T /F 2>&1 | Out-Null;$p.WaitForExit()}
        if(-not $a.Wait(10000) -or -not $b.Wait(10000)){throw "Output pipe did not close: $name"}
        $log=$a.GetAwaiter().GetResult()+[Environment]::NewLine+$b.GetAwaiter().GetResult()
        $safeLog=if($PrivateOutput){"exit=$($p.ExitCode) timeout=$timed (output withheld)"}else{$log}
        [IO.File]::WriteAllText((Join-Path $out "$name.log"),$safeLog,$utf8)
        $bad=$log -match '(?mi)SCRIPT ERROR:|^\s*ERROR:|Parse Error|instances were leaked|WEB_QA_CONSOLE_ERROR'
        return [pscustomobject]@{ok=(-not $timed -and $p.ExitCode -eq 0 -and -not $bad -and (-not $marker -or $log -match $marker));log=$log;stdout=$a.GetAwaiter().GetResult();exit=$p.ExitCode;timed=$timed}
    }finally{$p.Dispose()}
}
function Require-Tool($name,$program,[string[]]$argv,$cwd=$root,$marker='',[int]$seconds=180){
    $r=Run-Tool $name $program $argv $cwd $marker $seconds
    if(-not $r.ok){Record $name 'FAIL' "exit=$($r.exit) timeout=$($r.timed)";throw "Required check failed: $name"}
    Record $name 'PASS' 'exit, errors and marker checked'
    return $r
}
$gitCounter=0
function Git-Run([string[]]$argv){
    $script:gitCounter++
    $label='git_{0:00}_{1}' -f $script:gitCounter,$argv[0]
    $git=(Get-Command git -ErrorAction Stop).Source
    $r=Run-Tool $label $git (@('--no-pager')+$argv) $root '' 90 -PrivateOutput
    if(-not $r.ok){throw "Git failed: $($argv[0]) exit=$($r.exit) timeout=$($r.timed)"}
    # Git stdout is captured separately from stderr by the result helper.
    return @($r.stdout.TrimEnd("`r","`n") -split '\r?\n' | Where-Object {$_ -ne ''})
}
function Check-Live-Pack($name){
    $target=Join-Path $out "$name.pck"
    $uri="https://xcliming-svg.github.io/arkanoid/index.pck?qa=$run-$name"
    Invoke-WebRequest -UseBasicParsing -Uri $uri -Headers @{'Cache-Control'='no-cache'} -OutFile $target -TimeoutSec 90
    if((Get-Item -LiteralPath $target).Length -le 0){throw 'Empty live pack'}
    $r=Run-Tool $name $godot @('--headless','--path',$isolated,'--script','res://check_pack.gd','--',$target) $root 'ARKANOID_PACK_ISOLATION_OK'
    return $r
}
try{
    Write-Host "RUN_DIR $out"
    $env:GH_PROMPT_DISABLED='1'
    $env:GIT_TERMINAL_PROMPT='0'
    $env:GCM_INTERACTIVE='Never'
    $env:GIT_PAGER='cat'
    # Refuse concurrent publish attempts; an earlier detached process can
    # disappear without a finally marker if the host closes its console.
    $mutex=[Threading.Mutex]::new($false,'Local\ArkanoidDropDeploymentPublish')
    try{$locked=$mutex.WaitOne(0)}catch [Threading.AbandonedMutexException]{$locked=$true}
    if(-not $locked){throw 'Another deployment repair holds the publish lock'}
    $oldProcess=Get-CimInstance Win32_Process -Filter 'ProcessId = 7868' -ErrorAction SilentlyContinue
    if($oldProcess -and $oldProcess.ProcessId -ne $PID -and $oldProcess.CommandLine -like '*verify_drop_deployment.ps1*'){
        $children=@(Get-CimInstance Win32_Process -Filter 'ParentProcessId = 7868' -ErrorAction SilentlyContinue | ForEach-Object {$_.Name})
        throw ('Prior deployment process still active; children: '+($children -join ','))
    }
    $head=Git-Run @('rev-parse','HEAD')
    if($head -cne 'e4a738995094102d66d850b02cb3908d2aef3844' -or (Git-Run @('branch','--show-current')) -cne 'main'){throw 'Unexpected source HEAD/branch'}
    if(@(Git-Run @('diff','--cached','--name-only')).Count){throw 'Existing staged files; stopping'}
    $remote=Git-Run @('remote','get-url','origin')
    if($remote -notmatch '^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)xcliming-svg/arkanoid(\.git)?/?$'){throw 'Unexpected origin'}
    $protected=@('docs/ARKANOID_DROP_ECONOMY_IMPLEMENTATION_PLAN.md','docs/ARKANOID_DROP_ECONOMY_DEVELOPMENT_SPEC.md')
    $docHashes=@{}
    foreach($f in $protected){$docHashes[$f]=(Get-FileHash -LiteralPath $f).Hash}
    $node=(Get-Command node -ErrorAction Stop).Source
    $godot='C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
    if(-not (Test-Path -LiteralPath $godot)){throw 'Godot console executable missing'}
    $null=Require-Tool 'engine' $godot @('--version') $root '^4\.7\.2\.stable'
    $null=Require-Tool 'node_restore_syntax' $node @('--check','tools/restore_drop_assets.mjs')
    $null=Require-Tool 'node_browser_syntax' $node @('--check','tools/web_qa.mjs')
    $isolated=Join-Path $out 'pack_probe'
    New-Item -ItemType Directory -Path $isolated | Out-Null
    Copy-Item -LiteralPath 'tools\check_pack.gd' -Destination (Join-Path $isolated 'check_pack.gd')
    [IO.File]::WriteAllText((Join-Path $isolated 'project.godot'),'config_version=5',$utf8)
    # Resume only a completed local acceptance from the same source revision.
    # Historical runs without source hashes are revalidated against the clean
    # tracked checkout and the immutable approved texture hashes below.
    $reuse=$null
    if($Publish -or $ResumeFrom){
        $runs=Get-ChildItem -LiteralPath (Join-Path $root 'build\combat_rework') -Directory | Where-Object {$_.Name -match '^\d{8}_\d{6}_\d{3}$' -and $_.Name -ne $run} | Sort-Object Name -Descending
        foreach($candidate in $runs){
            if($ResumeFrom -and $candidate.Name -cne $ResumeFrom){continue}
            try{
                $prior=Get-Content -LiteralPath (Join-Path $candidate.FullName 'checks.json') -Raw | ConvertFrom-Json
                $needed=@('clean_import','drop_rules','combat_integration','probe_session','clean_web_export','restored_pack_startup','restored_pack_isolation','restored_browser','published_before_income')
                if(@($needed | Where-Object {$n=$_; @($prior | Where-Object {$_.name -eq $n -and $_.status -eq 'PASS'}).Count -ne 1}).Count){continue}
                $browserLog=Get-Content -LiteralPath (Join-Path $candidate.FullName 'restored_browser.log') -Raw
                $probeLog=Get-Content -LiteralPath (Join-Path $candidate.FullName 'probe_session.log') -Raw
                $oldLog=Get-Content -LiteralPath (Join-Path $candidate.FullName 'published_browser_before.log') -Raw
                $report=[regex]::Match($browserLog,'(?m)^DROP_PROBE_REPORT (\{[^\r\n]+\})')
                $oldReport=[regex]::Match($oldLog,'(?m)^DROP_PROBE_REPORT (\{[^\r\n]+\})')
                if(-not $report.Success -or -not $oldReport.Success -or $browserLog -notmatch 'ARKANOID_WEB_QA_OK' -or $browserLog -match 'WEB_QA_FAIL|WEB_QA_CONSOLE_ERROR'){continue}
                $rr=$report.Groups[1].Value | ConvertFrom-Json
                $oldR=$oldReport.Groups[1].Value | ConvertFrom-Json
                if(-not $rr.motion.coin -or -not $rr.motion.heart -or $rr.paid -le 0 -or $rr.observed.fallback_coin -or $rr.observed.fallback_heart -or $oldR.paid -le 0){continue}
                $candidateSession=[regex]::Match($probeLog,'DROP_PROBE_SESSION (drop_browser_fixture_\d+)').Groups[1].Value
                if(-not $candidateSession){continue}
                $candidateClean=Join-Path $candidate.FullName 'clean'
                $candidatePack=Join-Path $candidate.FullName 'web\index.pck'
                if(-not (Test-Path -LiteralPath $candidatePack)){continue}
                # All runtime inputs and the deterministic probe must match.
                $runtime=@(Git-Run @('ls-files','--','project.godot','export_presets.cfg','scripts','scenes','data','assets','local/legion','tests/drop_economy_runner.gd','tests/combat_integration_runner.gd'))
                $runtime+=@('tools/restore_drop_assets.mjs','tests/drop_probe_session_runner.gd')
                $same=$true
                foreach($f in $runtime){
                    $a=Join-Path $root $f;$b=Join-Path $candidateClean $f
                    if(-not (Test-Path -LiteralPath $b) -or (Get-FileHash -LiteralPath $a).Hash -cne (Get-FileHash -LiteralPath $b).Hash){$same=$false;break}
                }
                if(-not $same){continue}
                $reuse=$candidate
                $session=$candidateSession
                $beforeIncome=$oldR
                break
            }catch{continue}
        }
        if($ResumeFrom -and -not $reuse){throw 'Requested acceptance checkpoint is not reusable'}
    }
    if($reuse){
        Record 'resume_acceptance' 'PASS' ('Verified source and browser evidence from '+$reuse.Name)
        $uid='tests/drop_probe_session_runner.gd.uid'
        $webRun=$reuse.Name
        $pack=Join-Path $reuse.FullName 'web\index.pck'
        $null=Require-Tool 'restored_pack_isolation' $godot @('--headless','--path',$isolated,'--script','res://check_pack.gd','--',$pack) $root 'ARKANOID_PACK_ISOLATION_OK'
        $payload=(& $node tools/restore_drop_assets.mjs --encode) -join ''
        if($LASTEXITCODE -ne 0 -or -not $payload){throw 'Could not encode approved local textures'}
        Record 'restored_browser' 'PASS' 'Reused verified coin and heart motion and payment evidence; runtime files unchanged'
        $env:ARKANOID_DROP_QA_DIR=$out
        $env:ARKANOID_UI_WEB_BUILD="combat_rework/$webRun/web"
        $env:ARKANOID_UI_GEOMETRY=Join-Path $root 'build\combat_rework\20261215_114717_057\ui_regression\assertions.json'
        $env:ARKANOID_DROP_PROBE_SESSION=$session
    }else{
    try{
        $live=Check-Live-Pack 'published_before'
        $missing=@([regex]::Matches($live.log,'PACK_DROP_TEXTURE_MISSING_OR_SIZE (\w+)') | ForEach-Object {$_.Groups[1].Value})
        if($missing.Count){Record 'published_before_assets' 'FAIL' ("Missing approved textures: "+($missing -join ','))}
        elseif($live.ok){Record 'published_before_assets' 'PASS' 'All required textures present in downloaded live PCK'}
        else{Record 'published_before_assets' 'FAIL' 'Other isolated PCK check failure; see log'}
    }catch{Record 'published_before_assets' 'NOT_RUN' $_.Exception.Message}
    # Archive the tracked source only: reproduce the cloud checkout, not the
    # already-populated developer directory. Add only the current QA changes.
    $archive=Join-Path $out 'clean-source.zip'
    $null=Git-Run @('archive','--format=zip',"--output=$archive",$head)
    $clean=Join-Path $out 'clean'
    Expand-Archive -LiteralPath $archive -DestinationPath $clean
    if(Test-Path -LiteralPath (Join-Path $clean 'local\drop_economy\coin.png')){throw 'Clean archive unexpectedly contains private textures'}
    foreach($f in @('tools/restore_drop_assets.mjs','tests/drop_probe_session_runner.gd')){
        Copy-Item -LiteralPath (Join-Path $root $f) -Destination (Join-Path $clean $f)
    }
    [Environment]::SetEnvironmentVariable('ARKANOID_DROP_TEXTURES',$null,'Process')
    $negative=Run-Tool 'missing_secret_rejected' $node @('tools/restore_drop_assets.mjs','--restore') $clean
    if($negative.ok -or $negative.log -notmatch 'Missing or invalid protected drop-texture payload'){throw 'Missing payload did not fail closed'}
    Record 'missing_secret_rejected' 'PASS' 'Clean deployment cannot silently omit textures'
    # Never print or persist the encoded private payload.
    $payload=(& $node tools/restore_drop_assets.mjs --encode) -join ''
    if($LASTEXITCODE -ne 0 -or -not $payload){throw 'Could not encode approved local textures'}
    try{
        $env:ARKANOID_DROP_TEXTURES='{}'
        $negative=Run-Tool 'invalid_secret_rejected' $node @('tools/restore_drop_assets.mjs','--restore') $clean
        if($negative.ok -or $negative.log -notmatch 'Unexpected drop-texture payload keys'){throw 'Invalid payload did not fail closed'}
        Record 'invalid_secret_rejected' 'PASS' 'Malformed texture payload rejected'
        $env:ARKANOID_DROP_TEXTURES=$payload
        $null=Require-Tool 'restore_clean_textures' $node @('tools/restore_drop_assets.mjs','--restore') $clean 'ARKANOID_DROP_TEXTURES_READY 6/6'
    }finally{[Environment]::SetEnvironmentVariable('ARKANOID_DROP_TEXTURES',$null,'Process')}
    $null=Require-Tool 'clean_import' $godot @('--headless','--path',$clean,'--import') $clean '' 300
    $uid='tests/drop_probe_session_runner.gd.uid'
    $cleanUid=Join-Path $clean $uid
    if(-not (Test-Path -LiteralPath $cleanUid)){throw 'Godot did not create test UID'}
    if(Test-Path -LiteralPath (Join-Path $root $uid)){
        if((Get-Content -LiteralPath (Join-Path $root $uid) -Raw).Trim() -cne (Get-Content -LiteralPath $cleanUid -Raw).Trim()){throw 'Existing test UID differs'}
    }else{Copy-Item -LiteralPath $cleanUid -Destination (Join-Path $root $uid)}
    $env:ARKANOID_COMBAT_RUN_DIR='res://build/deployment_drop_probe'
    $null=Require-Tool 'drop_rules' $godot @('--headless','--path',$clean,'--script','res://tests/drop_economy_runner.gd') $clean 'ARKANOID_DROP_ECONOMY_OK' 300
    $null=Require-Tool 'combat_integration' $godot @('--headless','--path',$clean,'--script','res://tests/combat_integration_runner.gd') $clean 'ARKANOID_COMBAT_INTEGRATION_OK' 300
    $seedResult=Require-Tool 'probe_session' $godot @('--headless','--path',$clean,'--script','res://tests/drop_probe_session_runner.gd') $clean 'ARKANOID_DROP_PROBE_SESSION_OK' 180
    $session=[regex]::Match($seedResult.log,'DROP_PROBE_SESSION (drop_browser_fixture_\d+)').Groups[1].Value
    if(-not $session){throw 'Probe session marker missing'}
    $web=Join-Path $out 'web'
    New-Item -ItemType Directory -Path $web | Out-Null
    $null=Require-Tool 'clean_web_export' $godot @('--headless','--path',$clean,'--export-release','Web',(Join-Path $web 'index.html')) $clean '' 300
    $pack=Join-Path $web 'index.pck'
    $null=Require-Tool 'restored_pack_startup' $godot @('--headless','--main-pack',$pack,'--quit-after','10') $root 'ARKANOID_SETUP_READY'
    $null=Require-Tool 'restored_pack_isolation' $godot @('--headless','--path',$isolated,'--script','res://check_pack.gd','--',$pack) $root 'ARKANOID_PACK_ISOLATION_OK'
    $env:ARKANOID_DROP_QA_DIR=$out
    $env:ARKANOID_UI_WEB_BUILD="combat_rework/$run/web"
    $env:ARKANOID_UI_GEOMETRY=Join-Path $root 'build\combat_rework\20261215_114717_057\ui_regression\assertions.json'
    $env:ARKANOID_DROP_PROBE_SESSION=$session
    $env:ARKANOID_DROP_PROBE='deployed'
    $before=Run-Tool 'published_browser_before' $node @('tools/web_qa.mjs') $root 'ARKANOID_WEB_QA_OK' 180
    if($before.ok){Record 'published_browser_before' 'PASS' 'Approved drops and income already observed'}
    else{Record 'published_browser_before' 'FAIL' 'Current release browser probe failed; see screenshot and probe JSON'}
    $beforeIncome=$null
    $reportLine=[regex]::Match($before.log,'(?m)^DROP_PROBE_REPORT (\{[^\r\n]+\})')
    if($reportLine.Success){$beforeIncome=$reportLine.Groups[1].Value | ConvertFrom-Json}
    if($beforeIncome -and $beforeIncome.paid -gt 0){Record 'published_before_income' 'PASS' ('Actual live earned coins='+$beforeIncome.paid)}
    elseif($beforeIncome){Record 'published_before_income' 'FAIL' 'No earned coin in actual live deterministic probe'}
    else{Record 'published_before_income' 'NOT_RUN' 'Live probe did not finish; inspect browser log'}
    $env:ARKANOID_DROP_PROBE='restored'
    $null=Require-Tool 'restored_browser' $node @('tools/web_qa.mjs') $root 'ARKANOID_WEB_QA_OK' 180
    }
    Record 'local_acceptance' 'PASS' 'Approved textures, real drop motion and coin income confirmed'
    foreach($f in $protected){if((Get-FileHash -LiteralPath $f).Hash -cne $docHashes[$f]){throw "Protected document changed: $f"}}
    $null=Git-Run @('diff','--check')
    if($Publish){
        if($beforeIncome -and $beforeIncome.paid -le 0){throw 'Live deterministic probe saw no earned coins: investigate gameplay before publishing an asset-only repair'}
        # A report with observed zero live income needs further diagnosis, not
        # an asset-only success claim. Old missing textures themselves are
        # allowed as the reproduced defect, but the repaired browser must pass.
        Record 'publish_preflight' 'PASS' 'Starting bounded noninteractive GitHub checks'
        $gh=(Get-Command gh -ErrorAction SilentlyContinue)
        if(-not $gh){throw 'GitHub CLI unavailable: protected CI asset registration not performed'}
        $auth=Run-Tool 'github_auth' $gh.Source @('auth','status','--hostname','github.com') $root '' 30 -PrivateOutput
        if(-not $auth.ok){throw 'GitHub CLI is not authenticated or authentication timed out'}
        Record 'github_auth' 'PASS' 'Noninteractive GitHub CLI authentication verified'
        $files=@('.github/workflows/deploy-web.yml','README.md','tools/restore_drop_assets.mjs','tools/verify_drop_deployment.ps1','tools/web_qa.mjs','tests/drop_probe_session_runner.gd',$uid)
        if((Git-Run @('rev-parse','HEAD')) -cne $head -or (Git-Run @('branch','--show-current')) -cne 'main' -or @(Git-Run @('diff','--cached','--name-only')).Count){throw 'HEAD/branch/index changed'}
        $null=Git-Run @('fetch','origin','main')
        if((Git-Run @('rev-parse','origin/main')) -cne $head){throw 'Remote main changed; no automatic publish'}
        # stdin is encrypted by gh for this repository, and is not echoed.
        $secret=Run-Tool 'protected_ci_assets' $gh.Source @('secret','set','ARKANOID_DROP_TEXTURES','--repo','xcliming-svg/arkanoid') $root '' 60 -inputText $payload -PrivateOutput
        if(-not $secret.ok){throw ('Protected repository asset secret registration failed: exit='+$secret.exit+' timeout='+$secret.timed)}
        $secret=$null
        Record 'protected_ci_assets' 'PASS' 'Six approved PNGs registered through encrypted repository secret; raw payload not logged'
        $payload=$null
        $null=Git-Run (@('add','--')+$files)
        $staged=@(Git-Run @('diff','--cached','--name-only'))
        if($staged.Count -ne $files.Count -or @($staged | Where-Object {$_ -cnotin $files}).Count){throw 'Unexpected staged files'}
        $null=Git-Run @('diff','--cached','--check')
        $null=Git-Run @('commit','-m','Restore approved drop textures in deployed Web builds and verify visible drops')
        $sha=Git-Run @('rev-parse','HEAD')
        $publishStatus='COMMITTED'
        $null=Git-Run @('push','origin','main')
        $remoteRef=Git-Run @('ls-remote','origin','refs/heads/main')
        if(($remoteRef -split '\s+')[0] -cne $sha){throw 'Remote SHA differs'}
        $publishStatus='PUSHED'
        Record 'push' 'PASS' $sha
        # Verify the actual new workflow and deployed release, not only local export.
        $deadline=(Get-Date).AddMinutes(20)
        $workflowRun=$null
        while((Get-Date) -lt $deadline){
            $ci=Run-Tool 'workflow_poll' $gh.Source @('run','list','--repo','xcliming-svg/arkanoid','--workflow','deploy-web.yml','--branch','main','--commit',$sha,'--event','push','--json','databaseId,status,conclusion','--limit','3') $root '' 30
            if(-not $ci.ok){throw 'Cannot inspect workflow'}
            $list=$ci.stdout | ConvertFrom-Json
            if($list.Count -gt 0){$workflowRun=$list[0];if($workflowRun.status -eq 'completed'){break}}
            Start-Sleep -Seconds 10
        }
        if(-not $workflowRun -or $workflowRun.status -ne 'completed' -or $workflowRun.conclusion -ne 'success'){throw 'Deployment CI did not complete successfully'}
        Record 'deployment_ci' 'PASS' ("run="+$workflowRun.databaseId)
        $newLive=Check-Live-Pack 'published_after'
        if(-not $newLive.ok){throw 'Actual published PCK still fails isolated asset checks'}
        Record 'published_after_assets' 'PASS' 'Downloaded live PCK includes all approved textures'
        $env:ARKANOID_DROP_PROBE='deployed'
        $null=Require-Tool 'published_browser_after' $node @('tools/web_qa.mjs') $root 'ARKANOID_WEB_QA_OK' 180
        $publishStatus='DEPLOYED_VERIFIED'
    }else{Record 'publish' 'NOT_RUN' 'No Publish option supplied'}
}catch{
    Record 'deployment_repair' 'FAIL' $_.Exception.Message
    $publishStatus=if($sha){$publishStatus+'_VERIFICATION_FAILED'}else{'FAILED'}
}finally{
    $payload=$null
    if($locked -and $mutex){$mutex.ReleaseMutex()}
    if($mutex){$mutex.Dispose()}
    foreach($key in $envKeys){[Environment]::SetEnvironmentVariable($key,$old[$key],'Process')}
    Save-Json 'complete.json' @{run=$run;checks=$checks.Count;publish_status=$publishStatus;sha=$sha;success=($publishStatus -eq 'DEPLOYED_VERIFIED');historical_before_checks_are_diagnostic=$true}
}
if($publishStatus -eq 'DEPLOYED_VERIFIED'){Write-Output 'ARKANOID_DROP_DEPLOYMENT_OK';exit 0}
Write-Output "ARKANOID_DROP_DEPLOYMENT_$publishStatus"
exit 1
