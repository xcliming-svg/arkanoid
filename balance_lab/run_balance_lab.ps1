#Requires -Version 5.1
[CmdletBinding()]
param(
    [ValidateSet('SelfTest','Plan','Run','Report','Compare','Impact','Suggest','Candidate')][string]$Mode='Plan',
    [ValidateSet('Representative','Screen','Holdout','Custom')][string]$Suite='Representative',
    [string]$Project='',
    [string]$Godot='',
    [string]$LabRoot='',
    [ValidateRange(0,16)][int]$Workers=0,
    [ValidateRange(0,86400)][int]$BudgetSeconds=0,
    [ValidateRange(30,1800)][int]$SliceSeconds=180,
    [ValidateRange(1,100)][int]$MaxSlices=30,
    [int[]]$Stages=@(),
    [string]$BaselineReport='',
    [string]$CaseFile='',
    [switch]$AllowHoldout,
    [string]$PatchManifest='',
    [string]$CandidateProject='',
    [switch]$ApproveCandidate,
    [switch]$VerifyParallel,
    [switch]$Propose,
    [switch]$RetryErrors
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version 2
$Schema=1
$LF=[string][char]10
$ScriptDir=Split-Path -Parent $PSCommandPath
if(-not $LabRoot){$LabRoot=$ScriptDir}
if(-not $Project){$Project=(Get-Item -LiteralPath $ScriptDir).Parent.Parent.Parent.FullName}
if([string]::IsNullOrWhiteSpace($Project) -or [string]::IsNullOrWhiteSpace($LabRoot)){throw 'Cannot resolve lab or project root'}
$Project=[IO.Path]::GetFullPath($Project).TrimEnd([char]92,[char]47)
$LabRoot=[IO.Path]::GetFullPath($LabRoot)
if(-not $Godot){
    $Godot=$env:GODOT_CONSOLE
    if(-not $Godot){$Godot=Join-Path (Split-Path -Parent $Project) 'not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'}
}
$Caps=@{spring=250;summer=480;autumn=900;winter=1600}
$RepStages=@(2,3,5,9,13,16)
$RngSeeds=@(501,502)
$ErrorPattern='(?im)SCRIPT ERROR:|^\s*ERROR:|ObjectDB instances leaked|instances were leaked|LEGION_CAMPAIGN_FAIL'
function Ensure([string]$Path){[IO.Directory]::CreateDirectory($Path)|Out-Null}
function Hash-Text([string]$Value){
    $h=[Security.Cryptography.SHA256]::Create()
    try{return [BitConverter]::ToString($h.ComputeHash([Text.Encoding]::UTF8.GetBytes($Value))).Replace('-','')}
    finally{$h.Dispose()}
}
function Json($Value){ConvertTo-Json -InputObject $Value -Depth 80 -Compress}
function Read-Json([string]$Path){$value=Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json;return $value}
function Write-Atomic([string]$Path,[string]$Value){
    Ensure (Split-Path -Parent $Path)
    $temp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    [IO.File]::WriteAllText($temp,$Value,[Text.UTF8Encoding]::new($false))
    if([IO.File]::Exists($Path)){
        # Windows PowerShell 5.1 marshals a null backup path as an invalid empty path.
        $backup=$temp+'.bak'
        [IO.File]::Replace($temp,$Path,$backup)
        [IO.File]::Delete($backup)
    }
    else{[IO.File]::Move($temp,$Path)}
}
function Write-Json([string]$Path,$Value){Write-Atomic $Path (Json $Value)}
function Prop($Object,[string]$Name,$Default=$null){
    if($null -eq $Object){return $Default}
    if($Object -is [Collections.IDictionary]){
        if($Object.Contains($Name)){return $Object[$Name]}
    }elseif($Object.PSObject.Properties[$Name]){return $Object.$Name}
    return $Default
}
function Sum-Field($Items,[string]$Name){
    $sum=0.0
    foreach($item in @($Items)){$sum+=[double](Prop $item $Name 0)}
    return $sum
}
function New-Case([int]$Stage,[int]$Seed,[string]$Policy,[int]$Tier,[string]$Aim='legacy',[string]$Upgrade='none',[string]$Element='mixed',[string]$Loadout='',[string]$Group='baseline'){
    [pscustomobject][ordered]@{stage=$Stage;seed=$Seed;policy=$Policy;tier=$Tier;aim_policy=$Aim;bottom_policy='legacy';admission_policy='strict-row';formation_policy='legacy';completion_policy='fixed-time';upgrade_policy=$Upgrade;element_policy=$Element;loadout=$Loadout;ordinary_rebound_limit=0;t1_slot='knock';diagnostic=1;group=$Group}
}
function Case-Key($C){
    $keys=@('stage','seed','policy','tier','aim_policy','bottom_policy','admission_policy','formation_policy','completion_policy','upgrade_policy','element_policy','loadout','ordinary_rebound_limit','t1_slot','diagnostic')
    $identity=[ordered]@{}
    foreach($key in $keys){$identity[$key]=Prop $C $key}
    return Hash-Text (Json $identity)
}
function Legacy-Key($C){
    $l=if($C.loadout){$C.loadout.Replace(',','-')}else{'default'}
    return ('S{0:D2}-{1}-{2}-T{3}-{4}-{5}-{6}-{7}' -f [int]$C.stage,$C.policy,$C.seed,$C.tier,$C.aim_policy,$C.upgrade_policy,$C.element_policy,$l)
}
function Get-Cases($StageRows,[string]$Which){
    $ts=@{};foreach($s in $StageRows){$ts[[int]$s.id]=[int]$s.tier}
    $rows=New-Object 'Collections.Generic.List[object]'
    if($Which -eq 'Custom'){
        if(-not $CaseFile){throw 'Custom suite requires CaseFile'}
        foreach($x in @(Read-Json $CaseFile)){
            $s=[int]$x.stage;$seed=[int]$x.seed;$t=[int]$x.tier
            if(-not $ts.ContainsKey($s) -or $seed -lt 0 -or $t -lt 0 -or $t -gt 7){throw 'Invalid custom stage, seed or tier'}
            $p=[string](Prop $x 'policy' 'P0');$a=[string](Prop $x 'aim_policy' 'legacy')
            $u=[string](Prop $x 'upgrade_policy' 'none');$e=[string](Prop $x 'element_policy' 'mixed');$l=[string](Prop $x 'loadout' '')
            if($p -notin @('P0','P1','P2','P3') -or $a -notin @('legacy','lead','lead-threat','skill-aware') -or $u -notin @('none','max') -or $e -notin @('mixed','physical','fire','ice')){throw 'Invalid custom policy'}
            if($l -and ($e -ne 'mixed' -or $l -notmatch '^[a-zA-Z][a-zA-Z0-9]*(,[a-zA-Z][a-zA-Z0-9]*)*$')){throw 'Invalid custom loadout'}
            $rows.Add((New-Case $s $seed $p $t $a $u $e $l -Group ([string](Prop $x 'group' 'custom'))))
        }
    }elseif($Which -eq 'Holdout'){
        foreach($s in $StageRows){foreach($seed in 521..524){foreach($policy in @('P0','P1')){
            $rows.Add((New-Case $s.id $seed $policy $s.tier -Group 'holdout'))
        }}}
    }else{
        foreach($s in $RepStages){foreach($seed in $RngSeeds){$rows.Add((New-Case $s $seed P0 $ts[$s] -Group 'baseline'))}}
        if($Which -eq 'Screen'){foreach($seed in $RngSeeds){$rows.Add((New-Case 1 $seed P0 $ts[1] -Group 'baseline'))}}
        foreach($seed in $RngSeeds){
            foreach($s in @(9,13,16)){$rows.Add((New-Case $s $seed P1 $ts[$s] -Group 'policy'))}
            if($Which -eq 'Screen'){continue}
            foreach($s in $RepStages){$rows.Add((New-Case $s $seed P2 $ts[$s] -Group 'policy'))}
            foreach($s in @(13,16)){$rows.Add((New-Case $s $seed P3 $ts[$s] -Group 'policy'))}
        }
        if($Which -eq 'Representative'){
            foreach($s in $RepStages){foreach($seed in $RngSeeds){
                foreach($aim in @('lead','skill-aware')){$rows.Add((New-Case $s $seed P0 $ts[$s] $aim -Group 'aim'))}
                foreach($delta in @(-1,1)){
                    $t=$ts[$s]+$delta
                    if($t -ge 0 -and $t -le 7){$rows.Add((New-Case $s $seed P0 $t -Group 'growth'))}
                }
                $rows.Add((New-Case $s $seed P0 $ts[$s] -Upgrade 'max' -Group 'upgrade'))
            }}
            foreach($s in @(5,9,13,16)){foreach($seed in $RngSeeds){foreach($e in @('physical','fire','ice')){
                $rows.Add((New-Case $s $seed P0 $ts[$s] -Element $e -Group 'element'))
            }}}
            foreach($seed in $RngSeeds){
                $rows.Add((New-Case 3 $seed P0 1 -Loadout 'crit,size,fire' -Group 'swap'))
                $rows.Add((New-Case 9 $seed P0 3 -Loadout 'bomb,split,ice,frost,fire' -Group 'swap'))
                $rows.Add((New-Case 16 $seed P0 7 -Loadout 'pierce,field,bomb,split,icicle,shield' -Group 'swap'))
            }
        }
    }
    $seen=@{}
    foreach($c in $rows){$k=Case-Key $c;if($seen.ContainsKey($k)){throw 'Duplicate case'};$seen[$k]=$true}
    return $rows.ToArray()
}
function Fingerprint([string]$Root,[string]$Version){
    $dirs=@('scripts','data','tests','tools','assets','scenes')|ForEach-Object{Join-Path $Root $_}
    $files=@(Get-ChildItem -LiteralPath $dirs -File -Recurse|Where-Object{$_.Extension -in '.gd','.json','.tscn','.tres','.ps1','.po','.mjs','.cfg','.png','.ttf'})
    $required=@('project.godot','default_bus_layout.tres','export_presets.cfg','docs/ARKANOID_STAGE_LEGION_DESIGN_V2_1.md','docs/ARKANOID_LEGION_APPROVED_SCHEDULE_V2_1.md','docs/ARKANOID_STAGE_LEGION_DEVELOPMENT_SPEC_V2_1.md','docs/SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md','docs/SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md')
    foreach($r in $required){$files+=Get-Item -LiteralPath (Join-Path $Root $r)}
    foreach($r in @('local/legion/spritesheet.png','local/legion/spritesheet.png.import','assets/legion/spritesheet.png.import')){
        $f=Join-Path $Root $r;if(Test-Path -LiteralPath $f){$files+=Get-Item -LiteralPath $f}
    }
    $manifest=@(foreach($f in ($files|Sort-Object FullName)){[pscustomobject]@{path=$f.FullName.Substring($Root.Length);sha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $f.FullName).Hash}})
    $identity=(($manifest|ForEach-Object{"$($_.path) $($_.sha256)"}) -join $LF)+$LF+$Version
    # Official signature imports historical stamps. An extra guard tracks any files
    # outside that extension allow-list inside the actual runtime resource roots.
    $runtimeDirs=@('scripts','data','tests','assets','scenes','local')|ForEach-Object{Join-Path $Root $_}|Where-Object{Test-Path -LiteralPath $_}
    $covered=@{};foreach($f in $manifest){$covered[$f.path]=$true}
    $extraInput=@(Get-ChildItem -LiteralPath $runtimeDirs -File -Recurse -Force)
    $extraInput+=@(Get-ChildItem -LiteralPath $Root -File -Force|Where-Object{$_.Extension -in '.gd','.json','.tscn','.tres','.res','.svg','.png','.ttf','.cfg','.import','.uid','.po','.gdignore'})
    $extra=@($extraInput|Sort-Object FullName -Unique|Where-Object{-not $covered.ContainsKey($_.FullName.Substring($Root.Length))}|ForEach-Object{[pscustomobject]@{path=$_.FullName.Substring($Root.Length);sha256=(Get-FileHash -Algorithm SHA256 -LiteralPath $_.FullName).Hash}})
    $sig=Hash-Text $identity
    $guard=Hash-Text ($sig+$LF+(Json $extra))
    return [pscustomobject]@{signature=$sig;guard=$guard;engine=$Version;files=$manifest;extra_files=$extra}
}
function Get-LineJson([string[]]$Lines,[string]$Prefix){
    $line=@($Lines|Where-Object{$_.StartsWith($Prefix)}|Select-Object -Last 1)
    if($line.Count -ne 1){throw "Missing $Prefix"}
    return $line[0].Substring($Prefix.Length)|ConvertFrom-Json
}
function Validate-Result([string]$Path,$Case,$Stage,[string]$Engine,[string]$Stderr=''){
    $body=Get-Content -LiteralPath $Path -Raw -Encoding UTF8
    if($body -notmatch '(?m)^ARKANOID_LEGION_CASE_OK\s*$' -or ($body+$LF+$Stderr) -match $ErrorPattern){throw 'Missing success marker or runtime error'}
    $lines=$body -split '\r?\n'
    $r=Get-LineJson $lines 'LEGION_CASE '
    $ev=Get-LineJson $lines 'LEGION_EVENT_REPORT '
    $mt=Get-LineJson $lines 'LEGION_METRIC_TOTALS '
    if($r.engine -ne '4.7.2-stable (official)' -or $Engine -notmatch '^4\.7\.2\.stable\.official\.'){throw 'Engine identity mismatch'}
    foreach($k in @('stage','seed','policy','tier','aim_policy','bottom_policy','admission_policy','formation_policy','completion_policy','upgrade_policy','element_policy','loadout','ordinary_rebound_limit','t1_slot')){
        if([string](Prop $r $k) -cne [string](Prop $Case $k)){throw "Case identity mismatch: $k"}
    }
    foreach($o in @($ev,$mt)){
        if($o.stage -ne $Case.stage -or $o.seed -ne $Case.seed){throw 'Diagnostic identity mismatch'}
    }
    $events=@($ev.events)
    if(-not $events.Count -or -not $r.entry_accounting.balanced){throw 'Event accounting missing or unbalanced'}
    $ids=@{}
    foreach($e in $events){
        if(-not $e.balanced -or -not $e.key -or $ids.ContainsKey([string]$e.key)){throw 'Unbalanced or duplicate event'}
        $ids[[string]$e.key]=$true
        if($e.planned -ne ($e.requested+$e.not_due) -or $e.requested -ne ($e.entered+$e.missed)){throw 'Event conservation error'}
    }
    foreach($pair in @(@('planned','expected_count'),@('requested','requested'),@('entered','entered'),@('missed','not_entered'),@('not_due','not_due'),@('killed','kills'))){
        $value=if($pair[1] -eq 'expected_count'){$Stage.expected_count}else{Prop $r $pair[1]}
        if((Sum-Field $events $pair[0]) -ne $value){throw "Event total mismatch: $($pair[0])"}
    }
    if($r.requested -ne ($r.entered+$r.not_entered) -or $r.requested+$r.not_due -ne $Stage.expected_count -or $r.enhanced_requested -ne ($r.enhanced_entered+$r.enhanced_not_entered) -or $r.enhanced_requested+$r.entry_accounting.enhanced_not_due -ne $Stage.expected_enhanced){throw 'Battle count mismatch'}
    $enhanced=@($events|Where-Object{$_.enhanced})
    if((Sum-Field $enhanced 'planned') -ne $Stage.expected_enhanced -or (Sum-Field $enhanced 'requested') -ne $r.enhanced_requested -or (Sum-Field $enhanced 'entered') -ne $r.enhanced_entered -or (Sum-Field $enhanced 'missed') -ne $r.enhanced_not_entered){throw 'Enhanced event accounting'}
    if($r.peak_in_world -gt $Caps[[string]$Stage.season]){throw 'Cap violated'}
    $end=[int]$Stage.duration*60
    if($r.won){if($r.ticks -ne $end -or $r.hp_end -le 0){throw 'Invalid victory'}}
    else{if($r.ticks -le 0 -or $r.ticks -gt $end -or $r.hp_end -gt 0){throw 'Invalid defeat'}}
    $m=$mt.metrics
    if((Prop $m 'skill/basic/bottom_rebounds' 0) -ne 0){throw 'Ordinary ball rebound detected'}
    if($Case.upgrade_policy -eq 'none' -and $r.upgrade_coins_spent -ne 0){throw 'Unexpected upgrade spending'}
    if($Case.upgrade_policy -eq 'max' -and $r.upgrade_coins_spent -le 0){throw 'Missing fixture upgrade spending'}
    $slots=@($r.equipped_slots|Where-Object{$_})
    if(-not $slots.Count -or @($slots|Sort-Object -Unique).Count -ne $slots.Count){throw 'Invalid equipped slots'}
    if($Case.element_policy -eq 'mixed' -and $slots.Count -ne (@(2,3,4,5,5,6,6,6))[[int]$Case.tier]){throw 'Mixed loadout slot count'}
    if($Case.loadout -and ($slots -join ',') -cne $Case.loadout){throw 'Explicit loadout mismatch'}
    if($Case.element_policy -ne 'mixed'){
        $allowed=switch($Case.element_policy){
            'physical'{@('crit','size','knock','frag','split','bomb','pierce','chainbomb')}
            'fire'{@('fire','firefrag','field')}
            'ice'{@('ice','frost','icicle')}
        }
        if(@($slots|Where-Object{$_ -notin $allowed}).Count){throw 'Element loadout mismatch'}
    }
    $last=@($events|Where-Object{$_.at -eq 743})
    $lastPacket=$null
    if($Case.stage -eq 16){
        $lastEnhanced=@($last|Where-Object{$_.enhanced})
        if((Sum-Field $last 'planned') -ne 190 -or (Sum-Field $lastEnhanced 'planned') -ne 64){throw 'S16 last-packet plan mismatch'}
        $lastPacket=[pscustomobject]@{planned=190;requested=(Sum-Field $last 'requested');entered=(Sum-Field $last 'entered');missed=(Sum-Field $last 'missed');not_due=(Sum-Field $last 'not_due');enhanced_planned=64;enhanced_entered=(Sum-Field $lastEnhanced 'entered')}
    }
    $seconds=[double]$r.ticks/60
    # Canonical HP comes from the actual V5 skill scalar, including an approved candidate.
    $hp0=$CastleBase+$CastleGrowth*[int]$TierRanks.castleHP[[int]$r.tier]
    if($hp0 -le 0){throw 'Nonpositive castle HP'}
    $recovery=[double](Prop $m 'castle/auto_repair_recovered' 0)+[double](Prop $m 'castle/emergency_recovered_on_hit' 0)+[double](Prop $m 'castle/emergency_recovered_on_tick' 0)
    $balance=$hp0-[double](Prop $m 'castle/hp_damage' 0)+$recovery-[double]$r.hp_end
    if([Math]::Abs($balance) -gt 0.0001){throw "Castle HP accounting: $balance"}
    $damage=0.0;foreach($v in $r.damage_by_skill.PSObject.Properties){$damage+=[double]$v.Value}
    return [pscustomobject]@{
        result=$r;metrics=$m;events=$events;trace_lines=@($lines|Where-Object{$_.StartsWith('LEGION_TRACE ')});
        derived=[pscustomobject]@{
            seconds=$seconds;progress=$seconds/[double]$Stage.duration;hp_end_ratio=[double]$r.hp_end/$hp0;hp_min_ratio=[double]$r.hp_min/$hp0
            dps=$damage/$seconds;basic_dps=[double](Prop $m 'skill/basic/applied' 0)/$seconds
            entry_rate=if($r.requested -gt 0){[double]$r.entered/$r.requested}else{$null}
            planned_entry_rate=[double]$r.entered/$Stage.expected_count
            kill_rate=if($r.entered -gt 0){[double]$r.kills/$r.entered}else{$null}
            full_entry=($r.entered -eq $Stage.expected_count -and $r.not_entered -eq 0 -and $r.not_due -eq 0 -and $r.enhanced_entered -eq $Stage.expected_enhanced)
            last_packet=$lastPacket;shield_absorbed=(Prop $m 'castle/shield_absorbed' 0);shield_expired=(Prop $m 'castle/shield_expired_unused' 0)
        }
    }
}
function Record-Result($Case,$Evidence,[string]$Log,[string]$Provenance,[string]$RunId,$PostFingerprint=$null){
    $key=Case-Key $Case
    $record=[pscustomobject]@{schema=$Schema;signature=$FP.signature;guard=$FP.guard;engine=$FP.engine;case_key=$key;case=$Case;status='COMPLETED';provenance=$Provenance;run_id=$RunId;raw_log=$Log;raw_sha256=(Get-FileHash -LiteralPath $Log -Algorithm SHA256).Hash;utc=[DateTime]::UtcNow.ToString('o');evidence=$Evidence}
    # New native records carry their own post-case integrity evidence. Old
    # records are still accepted only when their whole-run verification exists.
    if($Provenance -eq 'native-parallel'){
        $post=if($null -ne $PostFingerprint){$PostFingerprint}else{Fingerprint $Project $FP.engine}
        if($post.signature -ne $FP.signature -or $post.guard -ne $FP.guard){throw 'Source changed before case seal'}
        $attempt=Split-Path -Parent $Log
        $inputPath=Join-Path $attempt 'input.json'
        $stderrPath=Join-Path $attempt 'stderr.log'
        $manifestPath=Join-Path $RunRoot ('manifest-'+$RunId+'.json')
        $input=Read-Json $inputPath
        if($input.case_key -ne $key -or (Case-Key $input.case) -ne $key -or $input.guard -ne $FP.guard -or $input.signature -ne $FP.signature -or $input.parity){throw 'Attempt identity mismatch at seal'}
        $record|Add-Member -NotePropertyName case_verification -NotePropertyValue ([pscustomobject]@{
            status='VERIFIED';guard=$post.guard;signature=$post.signature;engine=$FP.engine;
            manifest_sha256=(Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash;
            input_sha256=(Get-FileHash -LiteralPath $inputPath -Algorithm SHA256).Hash;
            stderr_sha256=(Get-FileHash -LiteralPath $stderrPath -Algorithm SHA256).Hash;
            raw_sha256=$record.raw_sha256;utc=[DateTime]::UtcNow.ToString('o')
        })
    }
    # Raw log retains the exact time-window traces; avoid a third copy in JSON.
    $diskEvidence=[pscustomobject]@{result=$Evidence.result;metrics=$Evidence.metrics;events=$Evidence.events;derived=$Evidence.derived}
    $diskRecord=$record|Select-Object -Property * -ExcludeProperty evidence
    $diskRecord|Add-Member -NotePropertyName evidence -NotePropertyValue $diskEvidence
    Write-Json (Join-Path $RecordDir ($key+'.json')) $diskRecord
    return $record
}
function Recover-VerifiedState {
    # A failed atomic replacement may leave the already-written post-check state
    # beside its original RUNNING state. Recover only a matching VERIFIED journal,
    # never infer verification from partial records or checkpoints.
    foreach($file in @(Get-ChildItem -LiteralPath $RunRoot -File -Filter 'state-*.json')){
        $old=Read-Json $file.FullName
        if($old.status -ne 'RUNNING' -or $old.guard -ne $FP.guard){continue}
        $manifestPath=Join-Path $RunRoot ($file.Name.Replace('state-','manifest-'))
        if(-not (Test-Path -LiteralPath $manifestPath)){continue}
        $manifest=Read-Json $manifestPath
        if($manifest.guard -ne $FP.guard -or $manifest.signature -ne $FP.signature){continue}
        $journals=@(Get-ChildItem -LiteralPath $RunRoot -File -Filter ($file.Name+'.*.tmp'))
        $valid=@(foreach($journal in $journals){
            try{
                $j=Read-Json $journal.FullName
                if($j.status -eq 'VERIFIED' -and $j.guard -eq $FP.guard -and [DateTimeOffset]::Parse($j.utc) -ge [DateTimeOffset]::Parse($old.utc)){$journal}
            }catch{}
        })
        if($valid.Count -eq 1 -and $journals.Count -eq 1){
            $j=Read-Json $valid[0].FullName
            $j|Add-Member -NotePropertyName recovered_from -NotePropertyValue $valid[0].Name
            Write-Json $file.FullName $j
            Write-Host "RECOVERED_VERIFIED_STATE=$($file.Name)"
        }
    }
}
function Import-Caches($Cases){
    $map=@{};$wanted=@{}
    foreach($c in $Cases){$wanted[(Case-Key $c)]=$c}
    foreach($file in @(Get-ChildItem -LiteralPath $RecordDir -File -Filter '*.json')){
        try{
            $record=Read-Json $file.FullName
            if($record.schema -ne $Schema -or $record.signature -ne $FP.signature -or $record.guard -ne $FP.guard -or -not $wanted.ContainsKey([string]$record.case_key)){continue}
            if($record.status -ne 'COMPLETED' -or $record.engine -ne $FP.engine -or (Case-Key $record.case) -ne $record.case_key -or $file.BaseName -ne $record.case_key){throw 'Record identity mismatch'}
            $stderr=''
            if($record.provenance -eq 'native-parallel'){
                if($record.run_id -notmatch '^[a-fA-F0-9]{32}$'){throw 'Invalid run id'}
                $statePath=Join-Path $RunRoot ('state-'+$record.run_id+'.json')
                $manifestPath=Join-Path $RunRoot ('manifest-'+$record.run_id+'.json')
                if(-not (Test-Path -LiteralPath $statePath) -or -not (Test-Path -LiteralPath $manifestPath)){continue}
                $state=Read-Json $statePath;$manifest=Read-Json $manifestPath
                if($state.guard -ne $FP.guard -or $manifest.guard -ne $FP.guard -or $manifest.signature -ne $FP.signature -or $manifest.engine -ne $FP.engine){continue}
                if(@($manifest.cases|Where-Object{(Case-Key $_) -eq $record.case_key}).Count -ne 1){throw 'Manifest case identity mismatch'}
                $attempt=Split-Path -Parent $record.raw_log
                if((Split-Path -Leaf $record.raw_log) -ne 'stdout.log'){throw 'Unexpected native log filename'}
                if(-not ([IO.Path]::GetFullPath($attempt).StartsWith([IO.Path]::GetFullPath($AttemptDir)+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase))){throw 'Raw attempt outside guard'}
                $inputPath=Join-Path $attempt 'input.json';$stderrPath=Join-Path $attempt 'stderr.log'
                $input=Read-Json $inputPath
                if($input.case_key -ne $record.case_key -or (Case-Key $input.case) -ne $record.case_key -or $input.guard -ne $FP.guard -or $input.signature -ne $FP.signature -or $input.parity){throw 'Cached attempt identity mismatch'}
                $seal=Prop $record 'case_verification'
                if($state.status -notin @('VERIFIED','RUNNING')){continue}
                if($state.status -eq 'RUNNING' -and $null -eq $seal){continue}
                if($null -ne $seal){
                    if($seal.status -ne 'VERIFIED' -or $seal.guard -ne $FP.guard -or $seal.signature -ne $FP.signature -or $seal.engine -ne $FP.engine -or $seal.raw_sha256 -ne $record.raw_sha256){throw 'Case seal identity mismatch'}
                    if((Get-FileHash -LiteralPath $manifestPath -Algorithm SHA256).Hash -ne $seal.manifest_sha256 -or (Get-FileHash -LiteralPath $inputPath -Algorithm SHA256).Hash -ne $seal.input_sha256 -or (Get-FileHash -LiteralPath $stderrPath -Algorithm SHA256).Hash -ne $seal.stderr_sha256){throw 'Case seal evidence changed'}
                }
                $stderr=Get-Content -LiteralPath $stderrPath -Raw -Encoding UTF8
            }elseif($record.provenance -ne 'legacy-matching-stamp'){continue}
            if((Get-FileHash -LiteralPath $record.raw_log -Algorithm SHA256).Hash -ne $record.raw_sha256){throw 'Raw log changed'}
            $c=$wanted[$record.case_key]
            $record.evidence=Validate-Result $record.raw_log $c $StageById[[int]$c.stage] $FP.engine $stderr
            $map[$record.case_key]=$record
        }catch{Write-Warning ("Cache rejected: "+$file.Name+' '+$_.Exception.Message)}
    }
    # Legacy artifacts have an official signature but no extra resource hash.
    # Anchor their first import to this guard; do not reuse after guard changes.
    if(-not $LegacyAllowed){return $map}
    $legacy=Join-Path $Project 'build/legion'
    foreach($stamp in @(Get-ChildItem -LiteralPath $legacy -File -Filter '*.log.sha256')){
        if((Get-Content -LiteralPath $stamp.FullName -Raw).Trim() -ne $FP.signature){continue}
        $log=$stamp.FullName.Substring(0,$stamp.FullName.Length-7)
        if(-not (Test-Path -LiteralPath $log)){continue}
        try{
            $line=Get-Content -LiteralPath $log -Encoding UTF8 -Tail 6
            $r=Get-LineJson $line 'LEGION_CASE '
            $r|Add-Member -NotePropertyName diagnostic -NotePropertyValue 1 -Force
            $key=Case-Key $r
            if(-not $wanted.ContainsKey($key) -or $map.ContainsKey($key)){continue}
            $c=$wanted[$key]
            $e=Validate-Result $log $c $StageById[[int]$c.stage] $FP.engine
            $map[$key]=Record-Result $c $e $log 'legacy-matching-stamp' 'import'
        }catch{Write-Verbose ("Legacy skipped: "+$stamp.Name+' '+$_.Exception.Message)}
    }
    return $map
}
function Get-Checkpoint($C){
    $k=(Case-Key $C).Substring(0,24)
    if($LegacyAllowed){
        $old='balance-batch-E9678810-'+(Legacy-Key $C)+'.checkpoint'
        if(Test-Path -LiteralPath (Join-Path $Project ('build/legion/'+$old))){return $old}
    }
    return ('bl-'+$FP.guard.Substring(0,12)+'-'+$k+'.checkpoint')
}
function Get-Args($C,[string]$Checkpoint,[int]$Slice,[string]$EngineLog){
    $a=@('--headless','--path','.','--log-file',('"'+$EngineLog+'"'),'--script','res://tests/legion_campaign_runner.gd','--',
    "--stage=$($C.stage)","--seed=$($C.seed)","--policy=$($C.policy)","--tier=$($C.tier)","--aim=$($C.aim_policy)",
    '--bottom=legacy','--admission=strict-row','--formation=legacy','--completion=fixed-time',
    "--upgrades=$($C.upgrade_policy)","--element=$($C.element_policy)",'--diagnostic=1','--t1-slot=knock')
    if($C.loadout){$a+="--loadout=$($C.loadout)"}
    if($Checkpoint){$a+=@("--checkpoint=res://build/legion/$Checkpoint","--signature=$($FP.signature)","--slice-ms=$($Slice*1000)")}
    return $a
}
function Save-Failure($C,[string]$Reason,[string]$Attempt){
    $k=Case-Key $C
    Write-Json (Join-Path $FailureDir ($k+'.json')) ([pscustomobject]@{case=$C;case_key=$k;status='ERROR';reason=$Reason;attempt=$Attempt;utc=[DateTime]::UtcNow.ToString('o')})
    Write-Warning ((Legacy-Key $C)+': '+$Reason)
}
function Read-Progress([string]$Path){
    if(Test-Path -LiteralPath $Path){return Read-Json $Path}
    return [pscustomobject]@{slices=0;tick=-1}
}
# A batch shares one pool of engine slots across isolated candidate runners.
# OS-exclusive handles release automatically on process exit.
function Register-SharedRequest($Case){
    if(-not $env:LEGION_SHARED_SLOT_DIR){return ''}
    $key=Case-Key $Case
    $path=Join-Path $env:LEGION_SHARED_SLOT_DIR ('request-'+$RunId+'-'+$key+'.json')
    $owner=Get-Process -Id $PID
    Write-Json $path ([ordered]@{guard=$FP.guard;case_key=$key;stage=[int]$Case.stage;seed=[int]$Case.seed;policy=$Case.policy;target_ticks=([int]$StageById[[int]$Case.stage].duration*60);pid=$PID;pid_start_ticks=$owner.StartTime.ToUniversalTime().Ticks;run_id=$RunId})
    return $path
}
function Get-SharedSlot([string]$Request=''){
    if(-not $env:LEGION_SHARED_SLOT_DIR){return $null}
    $dir=$env:LEGION_SHARED_SLOT_DIR
    $ceiling=[int]$env:LEGION_SHARED_WORKERS
    if($ceiling -lt 1 -or $ceiling -gt 16){throw 'Invalid shared slot ceiling'}
    $dispatch=$null;$chosen=$null
    $free=New-Object 'Collections.Generic.List[object]'
    try{
        try{$dispatch=[IO.File]::Open((Join-Path $dir 'dispatch.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)}catch [IO.IOException]{return $null}
        $limit=$ceiling
        $limitPath=Join-Path $dir 'limit.txt'
        if(Test-Path -LiteralPath $limitPath){$limit=[int](Get-Content -LiteralPath $limitPath -Raw);if($limit -lt 1 -or $limit -gt $ceiling){throw 'Invalid adaptive slot limit'}}
        # Global priority across all registered candidate/case jobs. A stale
        # requester cannot block the queue after its exact process instance exits.
        if($Request){
            $waiting=@(foreach($f in @(Get-ChildItem -LiteralPath $dir -File -Filter 'request-*.json')){
                try{
                    $r=Read-Json $f.FullName
                    $owner=Get-Process -Id ([int]$r.pid) -ErrorAction SilentlyContinue
                    if($null -eq $owner -or $owner.StartTime.ToUniversalTime().Ticks -ne [long]$r.pid_start_ticks){[IO.File]::Delete($f.FullName);continue}
                    [pscustomobject]@{path=$f.FullName;stage=$r.stage;target_ticks=$r.target_ticks;seed=$r.seed;policy=$r.policy;case_key=$r.case_key}
                }catch{Write-Verbose "Request not readable: $($f.Name) $($_.Exception.Message)"}
            })
            $first=@($waiting|Sort-Object @{Expression='target_ticks';Descending=$true},@{Expression='stage';Descending=$true},seed,policy,case_key,path|Select-Object -First 1)
            if($first.Count -ne 1 -or $first[0].path -ne $Request){return $null}
        }
        # Count every physical slot, including high slots draining after a cap reduction.
        for($i=0;$i -lt $ceiling;$i++){
            try{$free.Add([IO.File]::Open((Join-Path $dir ("slot-$i.lock")),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None))}
            catch [IO.IOException]{}
        }
        if(($ceiling-$free.Count) -ge $limit -or -not $free.Count){return $null}
        if($Request){[IO.File]::Delete($Request)}
        $chosen=$free[0];$free.RemoveAt(0)
        return $chosen
    }finally{
        foreach($h in $free){$h.Dispose()}
        if($null -ne $dispatch){$dispatch.Dispose()}
    }
}
function Invoke-Queue($Cases,$Cache,[switch]$Parity){
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $queue=New-Object 'Collections.Generic.List[object]'
    $active=New-Object 'Collections.Generic.List[object]'
    $scheduled=if($Parity){$Cases}else{@($Cases|Sort-Object @{Expression='stage';Descending=$true},seed,policy)}
    foreach($c in $scheduled){
        $k=Case-Key $c
        if(-not $Parity -and ($Cache.ContainsKey($k) -or ((Test-Path -LiteralPath (Join-Path $FailureDir ($k+'.json'))) -and -not $RetryErrors))){continue}
        $queue.Add($c)
    }
    $requests=@{}
    if($env:LEGION_SHARED_SLOT_DIR){foreach($c in $queue){$requests[(Case-Key $c)]=Register-SharedRequest $c}}
    $result=@{};$pendingSlot=$null;$lastHeartbeat=[DateTime]::MinValue
    try{
        while($queue.Count -gt 0 -or $active.Count -gt 0){
            $left=if($BudgetSeconds -gt 0){$BudgetSeconds-$clock.Elapsed.TotalSeconds}else{[double]::PositiveInfinity}
            while($queue.Count -gt 0 -and $active.Count -lt $Workers -and $left -gt 20){
                $c=if($Parity){$queue[0]}else{@($queue|Sort-Object @{Expression={([int]$StageById[[int]$_.stage].duration*60)};Descending=$true},@{Expression='stage';Descending=$true},seed,policy,@{Expression={Case-Key $_}}|Select-Object -First 1)[0]}
                $key=Case-Key $c
                if($env:LEGION_SHARED_SLOT_DIR){
                    $pendingSlot=Get-SharedSlot $requests[$key]
                    if($null -eq $pendingSlot){break}
                }
                $null=$queue.Remove($c)
                $attempt=Join-Path $AttemptDir ($key.Substring(0,24)+'-'+[guid]::NewGuid().ToString('N'))
                Ensure $attempt
                $checkpoint=if($Parity){''}else{Get-Checkpoint $c}
                $slice=if($BudgetSeconds -gt 0){[int][Math]::Min($SliceSeconds,[Math]::Max(5,[Math]::Floor($left-15)))}else{$SliceSeconds}
                $progressPath=Join-Path $ProgressDir ($key+'.json')
                $progress=if($Parity){[pscustomobject]@{slices=0;tick=-1}}else{Read-Progress $progressPath}
                if($progress.slices -ge $MaxSlices){
                    if($null -ne $pendingSlot){$pendingSlot.Dispose();$pendingSlot=$null}
                    Save-Failure $c 'Maximum checkpoint slices reached; review progress' $attempt;continue
                }
                $argsList=Get-Args $c $checkpoint $slice (Join-Path $attempt 'godot.log')
                Write-Json (Join-Path $attempt 'input.json') ([pscustomobject]@{case=$c;case_key=$key;signature=$FP.signature;guard=$FP.guard;arguments=$argsList;parity=[bool]$Parity;utc=[DateTime]::UtcNow.ToString('o')})
                try{
                    $proc=Start-Process -FilePath $Godot -ArgumentList $argsList -WorkingDirectory $Project -RedirectStandardOutput (Join-Path $attempt 'stdout.log') -RedirectStandardError (Join-Path $attempt 'stderr.log') -PassThru -NoNewWindow
                    $handle=$proc.Handle
                    $active.Add([pscustomobject]@{case=$c;key=$key;process=$proc;handle=$handle;attempt=$attempt;checkpoint=$checkpoint;progress=$progress;progress_path=$progressPath;started=[DateTime]::UtcNow;timeout=($slice+60);slot=$pendingSlot})
                    $pendingSlot=$null
                    Write-Host ("LEGION_ENGINE_STARTED "+(Legacy-Key $c)+" pid="+$proc.Id)
                }catch{
                    if($null -ne $pendingSlot){$pendingSlot.Dispose();$pendingSlot=$null}
                    Save-Failure $c $_.Exception.Message $attempt
                }
                $left=if($BudgetSeconds -gt 0){$BudgetSeconds-$clock.Elapsed.TotalSeconds}else{[double]::PositiveInfinity}
            }
            # One fresh full fingerprint can seal all processes already exited at
            # this poll. A process that exits later is sealed in the next poll.
            $finished=@(foreach($a in $active.ToArray()){
                $a.process.Refresh()
                if($a.process.HasExited -or ([DateTime]::UtcNow-$a.started).TotalSeconds -gt $a.timeout){$a}
            })
            $postForFinished=$null
            foreach($a in $finished){
                $a.process.Refresh()
                $timedOut=(-not $a.process.HasExited -and ([DateTime]::UtcNow-$a.started).TotalSeconds -gt $a.timeout)
                if(-not $a.process.HasExited -and -not $timedOut){continue}
                $active.Remove($a)|Out-Null
                try{
                    if($timedOut){$a.process.Kill();$a.process.WaitForExit();throw 'Process timeout; previous checkpoint preserved'}
                    $a.process.WaitForExit()
                    $exitCode=$a.process.ExitCode
                    $out=Join-Path $a.attempt 'stdout.log';$err=Get-Content -LiteralPath (Join-Path $a.attempt 'stderr.log') -Raw -Encoding UTF8
                    $body=Get-Content -LiteralPath $out -Raw -Encoding UTF8
                    if(($body+$LF+$err) -match $ErrorPattern){throw 'Runtime error (see stdout/stderr)'}
                    if($exitCode -eq 3 -and -not $Parity -and $body -match '(?m)^LEGION_CHECKPOINT_SAVED (\d+)\s*$'){
                        $tick=[int]$Matches[1]
                        if($tick -le $a.progress.tick -or -not (Test-Path -LiteralPath (Join-Path $Project ('build/legion/'+$a.checkpoint)))){throw 'Checkpoint absent or no tick progress'}
                        Write-Json $a.progress_path ([pscustomobject]@{tick=$tick;slices=([int]$a.progress.slices+1);checkpoint=$a.checkpoint;attempt=$a.attempt})
                        Write-Host ("CHECKPOINT "+(Legacy-Key $a.case)+" tick=$tick")
                        $queue.Add($a.case)
                        if($env:LEGION_SHARED_SLOT_DIR){$requests[$a.key]=Register-SharedRequest $a.case}
                        continue
                    }
                    if($exitCode -ne 0){throw "Godot exit $exitCode"}
                    $e=Validate-Result $out $a.case $StageById[[int]$a.case.stage] $FP.engine $err
                    if($Parity){$result[$a.key]=$e}
                    else{
                        if($null -eq $postForFinished){$postForFinished=Fingerprint $Project $FP.engine}
                        $rec=Record-Result $a.case $e $out 'native-parallel' $RunId $postForFinished
                        $Cache[$a.key]=$rec
                        $result[$a.key]=$rec
                    }
                    Write-Host ("COMPLETE "+(Legacy-Key $a.case)+" won=$($e.result.won) ticks=$($e.result.ticks)")
                }catch{Save-Failure $a.case $_.Exception.Message $a.attempt}
                finally{$a.process.Dispose();if($null -ne $a.slot){$a.slot.Dispose()}}
            }
            if(([DateTime]::UtcNow-$lastHeartbeat).TotalSeconds -ge 10){
                $lastHeartbeat=[DateTime]::UtcNow
                $details=@(foreach($a in $active){
                    $a.process.Refresh()
                    $children=@(Get-CimInstance Win32_Process -Filter ("ParentProcessId="+$a.process.Id) -ErrorAction SilentlyContinue | Where-Object{$_.Name -match '^Godot'})
                    $engine=$a.process
                    if($children.Count -eq 1){$child=Get-Process -Id $children[0].ProcessId -ErrorAction SilentlyContinue;if($null -ne $child){$engine=$child}}
                    $cpuSeconds=$null;$ws=$null;$private=$null
                    try{$cpuSeconds=$engine.TotalProcessorTime.TotalSeconds;$ws=$engine.WorkingSet64;$private=$engine.PrivateMemorySize64}catch{}
                    $tick=$a.progress.tick
                    try{
                        $latest=@(Get-Content -LiteralPath (Join-Path $a.attempt 'stdout.log') -Tail 8 -Encoding UTF8|Where-Object{$_.StartsWith('LEGION_TRACE ')}|Select-Object -Last 1)
                        if($latest.Count){$trace=$latest[0].Substring(13)|ConvertFrom-Json;$tick=[Math]::Max($tick,[int]$trace.to_tick)}
                    }catch{Write-Verbose 'Live trace line not yet complete'}
                    [pscustomobject]@{stage=$a.case.stage;seed=$a.case.seed;policy=$a.case.policy;tick=$tick;checkpoint_tick=$a.progress.tick;target_tick=([int]$StageById[[int]$a.case.stage].duration*60);pid=$engine.Id;cpu_seconds=$cpuSeconds;working_set_bytes=$ws;private_bytes=$private;attempt=$a.attempt}
                })
                Write-Host ('LEGION_HEARTBEAT '+(Json ([ordered]@{utc=$lastHeartbeat.ToString('o');guard=$FP.guard;active=$active.Count;queued=$queue.Count;completed=$Cache.Count;new_completed=$result.Count;cases=$Cases.Count;engines=$details})))
            }
            if($active.Count -eq 0 -and ($queue.Count -eq 0 -or ($BudgetSeconds -gt 0 -and ($BudgetSeconds-$clock.Elapsed.TotalSeconds) -le 20))){break}
            if($active.Count -gt 0 -or $queue.Count -gt 0){Start-Sleep -Milliseconds 200}
        }
    }finally{
        # On a controlled cancellation only processes owned by this invocation are stopped.
        if($null -ne $pendingSlot){$pendingSlot.Dispose()}
        foreach($request in $requests.Values){if($request -and (Test-Path -LiteralPath $request)){[IO.File]::Delete($request)}}
        foreach($a in @($active.ToArray())){try{if(-not $a.process.HasExited){$a.process.Kill();$a.process.WaitForExit()}}finally{$a.process.Dispose();if($null -ne $a.slot){$a.slot.Dispose()}}}
    }
    return $result
}
function Semantic($E){
    $r=$E.result|Select-Object -Property * -ExcludeProperty compute_ms
    return Json ([ordered]@{result=$r;metrics=$E.metrics;events=$E.events;trace_lines=$E.trace_lines})
}
function Make-Report($Cases,$Cache){
    $rows=@(foreach($c in $Cases){
        $k=Case-Key $c;$b=New-Case $c.stage $c.seed P0 $StageById[[int]$c.stage].tier;$bk=Case-Key $b
        if($Cache.ContainsKey($k)){
            $e=$Cache[$k].evidence;$r=$e.result;$d=$e.derived
            $baseline=if($Cache.ContainsKey($bk)){$Cache[$bk].evidence.derived}else{$null}
            [pscustomobject][ordered]@{case_key=$k;stage=$c.stage;seed=$c.seed;tier=$c.tier;policy=$c.policy;aim=$c.aim_policy;upgrades=$c.upgrade_policy;element=$c.element_policy;loadout=$c.loadout;group=$c.group;status='COMPLETED';won=$r.won;seconds=$d.seconds;progress=$d.progress;hp_end_ratio=$d.hp_end_ratio;hp_min_ratio=$d.hp_min_ratio;dps=$d.dps;basic_dps=$d.basic_dps;requested=$r.requested;entered=$r.entered;missed=$r.not_entered;not_due=$r.not_due;kills=$r.kills;full_entry=$d.full_entry;planned_entry_rate=$d.planned_entry_rate;last_packet_entered=if($d.last_packet){$d.last_packet.entered}else{$null};delta_seconds=if($baseline){$d.seconds-$baseline.seconds}else{$null};delta_dps=if($baseline){$d.dps-$baseline.dps}else{$null};raw_log=$Cache[$k].raw_log;error=''}
        }else{
            $f=Join-Path $FailureDir ($k+'.json');$failure=if(Test-Path -LiteralPath $f){Read-Json $f}else{$null}
            [pscustomobject][ordered]@{case_key=$k;stage=$c.stage;seed=$c.seed;tier=$c.tier;policy=$c.policy;aim=$c.aim_policy;upgrades=$c.upgrade_policy;element=$c.element_policy;loadout=$c.loadout;group=$c.group;status=if($failure){'ERROR'}else{'PENDING'};won=$null;seconds=$null;progress=$null;hp_end_ratio=$null;hp_min_ratio=$null;dps=$null;basic_dps=$null;requested=$null;entered=$null;missed=$null;not_due=$null;kills=$null;full_entry=$null;planned_entry_rate=$null;last_packet_entered=$null;delta_seconds=$null;delta_dps=$null;raw_log='';error=if($failure){$failure.reason}else{''}}
        }
    })
    $done=@($rows|Where-Object{$_.status -eq 'COMPLETED'})
    $species=@{};$formations=@{};$skills=@{}
    foreach($r in $done){
        $e=$Cache[$r.case_key].evidence
        foreach($event in $e.events){
            if($event.entered -gt 0){$species[[int]$event.species]=$true;$formations[[string]$event.formation]=$true}
        }
        foreach($m in $e.metrics.PSObject.Properties){
            if($m.Name -match '^skill_family/([^/]+)/cast_ok$' -and [double]$m.Value -gt 0){$skills[$Matches[1]]=$true}
        }
    }
    $groupSummary=@(foreach($g in ($rows|Group-Object group)){
        $gd=@($g.Group|Where-Object{$_.status -eq 'COMPLETED'})
        [pscustomobject]@{group=$g.Name;planned=$g.Count;completed=$gd.Count;wins=@($gd|Where-Object{$_.won}).Count;full_entry=@($gd|Where-Object{$_.full_entry}).Count}
    })
    $summary=[pscustomobject]@{schema=$Schema;signature=$FP.signature;guard=$FP.guard;engine=$FP.engine;suite=$Suite;utc=[DateTime]::UtcNow.ToString('o');planned=$rows.Count;completed=$done.Count;wins=@($done|Where-Object{$_.won}).Count;losses=@($done|Where-Object{-not $_.won}).Count;errors=@($rows|Where-Object{$_.status -eq 'ERROR'}).Count;pending=@($rows|Where-Object{$_.status -eq 'PENDING'}).Count;full_entry=@($done|Where-Object{$_.full_entry}).Count;observed_species=@($species.Keys|Sort-Object);observed_formations=@($formations.Keys|Sort-Object);observed_active_families=@($skills.Keys|Sort-Object);groups=$groupSummary;representative_only=$true;acceptance='NOT_RUN';economy='NOT_RUN';manual_play='NOT_RUN';fingerprint=$FP;stage_snapshot=$StageRows;enemy_snapshot=$EnemyRows;rows=$rows}
    $name=$Suite.ToLowerInvariant()+$(if($Stages.Count){'-S'+($Stages -join '-')}else{''})
    if($Suite -eq 'Custom'){$name+='-'+(Hash-Text (($rows.case_key|Sort-Object) -join $LF)).Substring(0,12)}
    $reportPath=Join-Path $RunRoot ($name+'.report.json')
    Write-Json $reportPath $summary
    Write-Atomic (Join-Path $RunRoot ($name+'.report.csv')) (($rows|ConvertTo-Csv -NoTypeInformation) -join [Environment]::NewLine)
    Write-Host "REPORT_PATH=$reportPath"
    Write-Host "COMPLETED=$($summary.completed)/$($summary.planned) WINS=$($summary.wins) LOSSES=$($summary.losses) ERRORS=$($summary.errors) PENDING=$($summary.pending)"
    return $summary
}
function Compare-Reports($A,$B){
    $prior=@{};foreach($r in $A.rows){if($r.status -eq 'COMPLETED'){$prior[[string]$r.case_key]=$r}}
    return @(foreach($r in $B.rows){
        if($r.status -ne 'COMPLETED' -or -not $prior.ContainsKey([string]$r.case_key)){continue}
        $p=$prior[[string]$r.case_key]
        [pscustomobject]@{case_key=$r.case_key;stage=$r.stage;seed=$r.seed;group=$r.group;before_win=$p.won;after_win=$r.won;before_full_entry=$p.full_entry;after_full_entry=$r.full_entry;delta_seconds=$r.seconds-$p.seconds;delta_dps=$r.dps-$p.dps;delta_entered=$r.entered-$p.entered;delta_hp_end_ratio=$r.hp_end_ratio-$p.hp_end_ratio}
    })
}
function Impact-Report($Prior){
    $old=@{};foreach($f in @($Prior.fingerprint.files)+@($Prior.fingerprint.extra_files)){$old[$f.path]=$f.sha256}
    $now=@{};foreach($f in @($FP.files)+@($FP.extra_files)){$now[$f.path]=$f.sha256}
    $changes=@(@($old.Keys)+@($now.Keys)|Sort-Object -Unique|Where-Object{-not $old.ContainsKey($_) -or -not $now.ContainsKey($_) -or $old[$_] -ne $now[$_]})
    $dataPaths=@('\data\legion\stages.json','\data\legion\enemies.json')
    $global=@($changes|Where-Object{$_ -notin $dataPaths})
    $affected=@{}
    if($global.Count -or $Prior.engine -ne $FP.engine){foreach($s in $StageRows){$affected[[int]$s.id]=$true}}
    else{
        $oldStages=@{};foreach($s in $Prior.stage_snapshot){$oldStages[[int]$s.id]=$s}
        $oldEnemies=@{};foreach($e in $Prior.enemy_snapshot){$oldEnemies[[int]$e.id]=$e}
        $changedEnemies=@{};foreach($e in $EnemyRows){if(-not $oldEnemies.ContainsKey([int]$e.id) -or (Json $oldEnemies[[int]$e.id]) -cne (Json $e)){$changedEnemies[[int]$e.id]=$true}}
        foreach($s in $StageRows){
            if(-not $oldStages.ContainsKey([int]$s.id) -or (Json $oldStages[[int]$s.id]) -cne (Json $s)){$affected[[int]$s.id]=$true;continue}
            foreach($g in $s.segments){foreach($t in $g.troops){if($changedEnemies.ContainsKey([int]$t.enemy_id)){$affected[[int]$s.id]=$true}}}
        }
    }
    return [pscustomobject]@{previous_signature=$Prior.signature;current_signature=$FP.signature;changed_paths=$changes;global_changes=$global;priority_stages=@($affected.Keys|Sort-Object);reuse_rule='Historical comparison only across signatures; current acceptance requires current-signature evidence.'}
}
function Suggest-Candidates($Report){
    $outDir=Join-Path $RunRoot 'proposed'
    Ensure $outDir
    $index=New-Object 'Collections.Generic.List[object]'
    foreach($s in $RepStages){
        $rows=@($Report.rows|Where-Object{$_.stage -eq $s -and $_.group -eq 'baseline' -and $_.status -eq 'COMPLETED'})
        if($rows.Count -ne 2 -or @($rows|Where-Object{$_.won}).Count -ne 0){continue}
        foreach($field in @('hp_scale','damage_scale')){
            $before=[double](Prop $StageById[$s] $field)
            foreach($factor in @(0.85,0.70)){
                $name='S'+('{0:D2}' -f $s)+'-'+$field+'-'+([int]($factor*100))
                $p=[pscustomobject]@{name=$name;status='PROPOSED_NOT_APPROVED';baseline_signature=$FP.signature;baseline_guard=$FP.guard;hypothesis='One-factor exploratory screen; not a final balance value';affected_stages=@($s);seeds=@(501,502);changes=@([pscustomobject]@{table='stages';id=$s;field=$field;before=$before;after=[Math]::Round($before*$factor,6)})}
                $file=Join-Path $outDir ($name+'.json');Write-Json $file $p
                $index.Add([pscustomobject]@{name=$name;path=$file;stage=$s;field=$field;before=$before;after=$p.changes[0].after})
            }
        }
    }
    Write-Json (Join-Path $outDir 'index.json') ($index.ToArray())
    Write-Host "PROPOSED_CANDIDATES=$($index.Count); NOT_APPLIED"
}
function New-Candidate {
    if(-not $ApproveCandidate -or -not $PatchManifest -or -not $CandidateProject){throw 'Candidate requires explicitly approved patch manifest and new isolated project path'}
    $dest=[IO.Path]::GetFullPath($CandidateProject)
    $candidateParent=[IO.Path]::GetFullPath((Join-Path $LabRoot 'candidates'))
    if(-not $dest.StartsWith($candidateParent+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase) -or (Test-Path -LiteralPath $dest)){throw 'Candidate must be a new subdirectory of lab/candidates'}
    $patch=Read-Json $PatchManifest
    if($patch.baseline_signature -ne $FP.signature -or $patch.baseline_guard -ne $FP.guard){throw 'Candidate baseline mismatch'}
    # Windows PowerShell 5.1 wraps ConvertFrom-Json arrays in a PSObject.
    # Copy rows into fresh CLR arrays before serialization (never value/Count wrappers).
    $stageList=New-Object 'Collections.Generic.List[object]'
    foreach($row in ((Json $StageRows)|ConvertFrom-Json)){$stageList.Add($row)}
    $enemyList=New-Object 'Collections.Generic.List[object]'
    foreach($row in ((Json $EnemyRows)|ConvertFrom-Json)){$enemyList.Add($row)}
    $stageCopy=$stageList.ToArray();$enemyCopy=$enemyList.ToArray()
    if($stageCopy.Length -ne 16 -or $enemyCopy.Length -ne 49){throw 'Candidate catalog copy count mismatch'}
    $skillPath='assets/ui/data/skill_definitions.gd'
    $skillCopy=[IO.File]::ReadAllText((Join-Path $Project $skillPath))
    $changedTables=@{};$seen=@{}
    foreach($change in $patch.changes){
        $k="$($change.table)/$($change.id)/$($change.field)"
        if($seen.ContainsKey($k)){throw 'Duplicate parameter'};$seen[$k]=$true
        $v=[double]$change.after
        if([double]::IsNaN($v) -or [double]::IsInfinity($v)){throw "Invalid parameter: $k"}
        if($change.table -eq 'skills'){
            $allowedSkill=@('base','growth','cd','effect.damage_scale','effect.direct_scale','effect.radius','effect.duration','effect.lifetime','effect.slow_base','effect.slow_cap')
            if($change.field -notin $allowedSkill -or $change.id -notmatch '^[a-zA-Z][a-zA-Z0-9]*$'){throw 'Unapproved skill parameter'}
            if($change.field -ne 'growth' -and $v -lt 0){throw "Negative scalar: $k"}
            if($change.field -eq 'cd' -and [double]$change.before -gt 0 -and $v -le 0){throw "Zero active cooldown: $k"}
            if($change.field -in @('effect.slow_base','effect.slow_cap') -and $v -gt 1){throw "Invalid slow ratio: $k"}
            if($change.field -in @('effect.damage_scale','effect.direct_scale','effect.radius','effect.duration','effect.lifetime') -and $v -le 0){throw "Nonpositive skill effect: $k"}
            $linePattern='(?m)^[^\r\n]*\{"id":"'+[regex]::Escape([string]$change.id)+'"[^\r\n]*$'
            $line=[regex]::Matches($skillCopy,$linePattern)
            if($line.Count -ne 1){throw "Skill ID not unique: $k"}
            $fieldName=([string]$change.field -split '\.')[-1]
            $fieldPattern='("'+[regex]::Escape($fieldName)+'":)(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)'
            $m=[regex]::Matches($line[0].Value,$fieldPattern)
            if($m.Count -ne 1 -or [double]::Parse($m[0].Groups[2].Value,[Globalization.CultureInfo]::InvariantCulture) -ne [double]$change.before){throw "Before value mismatch: $k"}
            if($change.field.StartsWith('effect.') -and $m[0].Index -lt $line[0].Value.IndexOf('"effect":{')){throw "Not an effect field: $k"}
            $number=$v.ToString('R',[Globalization.CultureInfo]::InvariantCulture)
            $replacement=$m[0].Groups[1].Value+$number
            $newLine=$line[0].Value.Substring(0,$m[0].Index)+$replacement+$line[0].Value.Substring($m[0].Index+$m[0].Length)
            $skillCopy=$skillCopy.Substring(0,$line[0].Index)+$newLine+$skillCopy.Substring($line[0].Index+$line[0].Length)
        }else{
            if($change.table -eq 'stages' -and $change.field -in @('hp_scale','damage_scale')){$table=$stageCopy}
            elseif($change.table -eq 'enemies' -and $change.field -in @('hp','damage','speed','period')){$table=$enemyCopy}
            else{throw 'Unapproved parameter class'}
            if($v -le 0){throw "Nonpositive parameter: $k"}
            $obj=@($table|Where-Object{$_.id -eq $change.id})
            if($obj.Count -ne 1 -or [double](Prop $obj[0] $change.field) -ne [double]$change.before){throw "Before value mismatch: $k"}
            $obj[0].PSObject.Properties[$change.field].Value=$v
        }
        $changedTables[[string]$change.table]=$true
    }
    if(-not $seen.Count){throw 'Empty candidate'}
    Ensure $dest
    foreach($dir in @('scripts','data','tests','tools','assets','scenes','docs','local')){
        $src=Join-Path $Project $dir;if(Test-Path -LiteralPath $src){Copy-Item -LiteralPath $src -Destination $dest -Recurse}
    }
    foreach($f in @('project.godot','default_bus_layout.tres','export_presets.cfg')){
        Copy-Item -LiteralPath (Join-Path $Project $f) -Destination $dest
    }
    Ensure (Join-Path $dest 'build/legion')
    foreach($tableName in @('stages','enemies')){
        if(-not $changedTables.ContainsKey($tableName)){continue}
        $rows=if($tableName -eq 'stages'){$stageCopy}else{$enemyCopy}
        $fresh=New-Object 'Collections.Generic.List[object]'
        foreach($row in $rows){$fresh.Add($row)}
        $expected=if($tableName -eq 'stages'){16}else{49}
        $json=Json ($fresh.ToArray())
        if(-not $json.TrimStart().StartsWith('[')){throw "Candidate catalog must be a JSON array: $tableName"}
        $parsed=@($json|ConvertFrom-Json|ForEach-Object{$_})
        if($fresh.Count -ne $expected -or $parsed.Count -ne $expected){throw "Candidate catalog serialization count mismatch: $tableName"}
        $original=if($tableName -eq 'stages'){$StageRows}else{$EnemyRows}
        if(($parsed.id -join ',') -cne ($original.id -join ',')){throw "Candidate catalog ID/order mismatch: $tableName"}
        Write-Atomic (Join-Path $dest ("data/legion/"+$tableName+".json")) $json
    }
    if($changedTables.ContainsKey('skills')){Write-Atomic (Join-Path $dest $skillPath) $skillCopy}
    Write-Json (Join-Path $dest 'build/legion/candidate_manifest.json') $patch
    Write-Host "CANDIDATE_CREATED=$dest (isolated; requires separate Godot import and approved execution)"
}
function Self-Test {
    $fake=@(1..16|ForEach-Object{[pscustomobject]@{id=$_;tier=(@(0,0,1,1,2,2,2,3,3,4,4,4,5,5,6,7))[$_-1]}})
    if(@(Get-Cases $fake Representative).Count -ne 120){throw 'Representative matrix count'}
    if(@(Get-Cases $fake Screen).Count -ne 20){throw 'Screen matrix count'}
    if(@(Get-Cases $fake Holdout).Count -ne 128){throw 'Holdout matrix count'}
    $a=New-Case 2 501 P0 0;$b=New-Case 2 501 P0 0 -Group 'other'
    if((Case-Key $a) -ne (Case-Key $b)){throw 'Group must not affect cache identity'}
    if((Case-Key $a) -eq (Case-Key (New-Case 2 502 P0 0))){throw 'Seed must affect cache identity'}
    if((Case-Key $a) -eq (Case-Key (New-Case 2 501 P0 0 -Aim lead))){throw 'Aim must affect cache identity'}
    if((Hash-Text 'abc') -ne 'BA7816BF8F01CFEA414140DE5DAE2223B00361A396177A9CB410FF61F20015AD'){throw 'Hash self-test'}
    $TierRanks=Read-Json (Join-Path $Project 'tests/legion_tiers.json')
    $CastleBase=100.0;$CastleGrowth=20.0
    $stage=@(Read-Json (Join-Path $Project 'data/legion/stages.json')|Where-Object{$_.id -eq 2})[0]
    $known=Join-Path $Project 'build/legion/natural-S02-P0-501.log'
    $stamp=$known+'.sha256'
    if((Test-Path -LiteralPath $known) -and (Test-Path -LiteralPath $stamp) -and (Get-Content -LiteralPath $stamp -Raw).Trim() -eq 'E9678810F0D966FC947F1A5A3C3C6BAE6C8E284396857C6755BFD506B773A783'){
        $e=Validate-Result $known $a $stage '4.7.2.stable.official.ed1daf0bf'
        if($e.result.won -or $e.result.ticks -ne 4771 -or $e.result.entered -ne 114){throw 'Known reference check'}
        $rejected=$false
        try{$null=Validate-Result $known (New-Case 2 502 P0 0) $stage '4.7.2.stable.official.ed1daf0bf'}catch{$rejected=$true}
        if(-not $rejected){throw 'Identity mismatch not rejected'}
    }
    $candidateScript=Join-Path $PSScriptRoot 'run_candidate_batch.ps1'
    if(Test-Path -LiteralPath $candidateScript){
        $tokens=$null;$parseErrors=$null
        $null=[System.Management.Automation.Language.Parser]::ParseFile($candidateScript,[ref]$tokens,[ref]$parseErrors)
        if(@($parseErrors).Count){throw ('Candidate script parse error: '+(@($parseErrors|ForEach-Object{$_.Message}) -join '; '))}
    }
    $probe=Join-Path $ScriptDir ('selftest-atomic-'+[guid]::NewGuid().ToString('N')+'.json')
    try{
        Write-Json $probe ([pscustomobject]@{value=1})
        Write-Json $probe ([pscustomobject]@{value=2})
        if((Read-Json $probe).value -ne 2){throw 'Atomic replacement self-test'}
    }finally{if(Test-Path -LiteralPath $probe){[IO.File]::Delete($probe)}}
    $oldSlots=$env:LEGION_SHARED_SLOT_DIR;$oldCap=$env:LEGION_SHARED_WORKERS
    $slotTest=Join-Path $ScriptDir ('selftest-slots-'+[guid]::NewGuid().ToString('N'))
    [IO.Directory]::CreateDirectory($slotTest)|Out-Null
    $env:LEGION_SHARED_SLOT_DIR=$slotTest;$env:LEGION_SHARED_WORKERS='2'
    $slotA=$null;$slotB=$null;$slotC=$null
    try{
        $slotA=Get-SharedSlot;$slotB=Get-SharedSlot;$slotC=Get-SharedSlot
        if($null -eq $slotA -or $null -eq $slotB -or $null -ne $slotC){throw 'Global engine slot exhaustion self-test'}
        $slotA.Dispose();$slotA=$null
        $slotC=Get-SharedSlot
        if($null -eq $slotC){throw 'Global engine slot release self-test'}
        $slotB.Dispose();$slotB=$null;$slotC.Dispose();$slotC=$null
        $FP=[pscustomobject]@{guard='selftest'};$RunId='selftest'
        $StageById=@{2=[pscustomobject]@{duration=240};16=[pscustomobject]@{duration=900}}
        $short=Register-SharedRequest (New-Case 2 501 P0 0)
        $long=Register-SharedRequest (New-Case 16 501 P0 7)
        $slotA=Get-SharedSlot $short
        if($null -ne $slotA){throw 'Global longest-case priority self-test'}
        $slotB=Get-SharedSlot $long;$slotC=Get-SharedSlot $short
        if($null -eq $slotB -or $null -eq $slotC){throw 'Global request dispatch self-test'}
        Write-Json (Join-Path $slotTest 'limit.txt') 1
        $waiting=Register-SharedRequest (New-Case 2 502 P0 0)
        $slotA=Get-SharedSlot $waiting
        if($null -ne $slotA){throw 'Adaptive cap reduction self-test'}
        $slotB.Dispose();$slotB=$null
        $slotA=Get-SharedSlot $waiting
        if($null -ne $slotA){throw 'High slot drain self-test'}
        $slotC.Dispose();$slotC=$null
        $slotA=Get-SharedSlot $waiting
        if($null -eq $slotA){throw 'Adaptive cap release self-test'}
        Write-Host 'LEGION_GLOBAL_QUEUE_CAP_SELFTEST_OK'
        Write-Host 'LEGION_SHARED_SLOT_SELFTEST_OK'
    }finally{
        foreach($slot in @($slotA,$slotB,$slotC)){if($null -ne $slot){$slot.Dispose()}}
        $env:LEGION_SHARED_SLOT_DIR=$oldSlots;$env:LEGION_SHARED_WORKERS=$oldCap
        [IO.Directory]::Delete($slotTest,$true)
    }
    Write-Host 'BALANCE_LAB_SELFTEST_OK'
}
if($Mode -eq 'SelfTest'){Self-Test;return}
if(-not (Test-Path -LiteralPath $Godot)){throw "Godot not found: $Godot"}
$version=(& $Godot --version|Out-String).Trim()
if($LASTEXITCODE -ne 0 -or $version -ne '4.7.2.stable.official.ed1daf0bf'){throw "Unexpected engine: $version"}
if($Workers -eq 0){
    $cpu=[Environment]::ProcessorCount
    $os=Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $freeMiB=[Math]::Floor([double]$os.FreePhysicalMemory/1024.0)
    $Workers=[int][Math]::Min(16,[Math]::Min([Math]::Max(1,$cpu-1),[Math]::Max(1,[Math]::Floor(($freeMiB-768)/512))))
}
$StageRows=@(Read-Json (Join-Path $Project 'data/legion/stages.json'))
$EnemyRows=@(Read-Json (Join-Path $Project 'data/legion/enemies.json'))
$TierRanks=Read-Json (Join-Path $Project 'tests/legion_tiers.json')
$castleLine=@(Get-Content -LiteralPath (Join-Path $Project 'assets/ui/data/skill_definitions.gd') -Encoding UTF8|Where-Object{$_ -match '\{"id":"castleHP"'})
if($castleLine.Count -ne 1){throw 'Castle scalar definition missing'}
$castleMatch=[regex]::Match($castleLine[0],'"base":(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?),\s*"growth":(-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?)')
if(-not $castleMatch.Success){throw 'Castle scalar format changed'}
$CastleBase=[double]::Parse($castleMatch.Groups[1].Value,[Globalization.CultureInfo]::InvariantCulture)
$CastleGrowth=[double]::Parse($castleMatch.Groups[2].Value,[Globalization.CultureInfo]::InvariantCulture)
$StageById=@{};foreach($s in $StageRows){$StageById[[int]$s.id]=$s}
if($StageRows.Count -ne 16 -or $StageById.Count -ne 16 -or $EnemyRows.Count -ne 49){throw 'Unexpected catalog size'}
$FP=Fingerprint $Project $version
$RunRoot=Join-Path $LabRoot ('runs/'+$FP.guard)
$RecordDir=Join-Path $RunRoot 'records';$FailureDir=Join-Path $RunRoot 'errors';$ProgressDir=Join-Path $RunRoot 'progress';$AttemptDir=Join-Path $RunRoot 'attempts'
$RunId=[guid]::NewGuid().ToString('N')
foreach($d in @($RunRoot,$RecordDir,$FailureDir,$ProgressDir,$AttemptDir)){Ensure $d}
# Project-wide lock prevents concurrent orchestrators across different guards.
$lockPath=Join-Path $Project 'build/legion/balance-lab.lock'
Ensure (Split-Path -Parent $lockPath)
$lock=[IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try{
    $LegacyAllowed=$false
    if($FP.signature -eq 'E9678810F0D966FC947F1A5A3C3C6BAE6C8E284396857C6755BFD506B773A783'){
        $anchorPath=Join-Path $LabRoot 'legacy-import-anchor.json'
        if(-not (Test-Path -LiteralPath $anchorPath)){
            Write-Json $anchorPath ([pscustomobject]@{signature=$FP.signature;guard=$FP.guard;scope='official-signature legacy import; prior extra-file hashes unavailable'})
        }
        $anchor=Read-Json $anchorPath
        $LegacyAllowed=($anchor.signature -eq $FP.signature -and $anchor.guard -eq $FP.guard)
    }
    Write-Json (Join-Path $RunRoot 'fingerprint.json') $FP
    if($Mode -eq 'Candidate'){New-Candidate;return}
    if($Mode -eq 'Impact'){
        if(-not $BaselineReport){throw 'BaselineReport required'}
        $impact=Impact-Report (Read-Json $BaselineReport)
        Write-Json (Join-Path $RunRoot 'impact.json') $impact
        Write-Host (Json $impact);return
    }
    $cases=@(Get-Cases $StageRows $Suite)
    if($Stages.Count){$cases=@($cases|Where-Object{$_.stage -in $Stages})}
    if(-not $cases.Count){throw 'No cases selected'}
    if($Mode -eq 'Run' -and $Suite -eq 'Holdout' -and -not $AllowHoldout){throw 'Holdout requires separate approval with AllowHoldout'}
    Recover-VerifiedState
    $cache=Import-Caches $cases
    Write-Json (Join-Path $RunRoot ('manifest-'+$RunId+'.json')) ([pscustomobject]@{schema=$Schema;signature=$FP.signature;guard=$FP.guard;engine=$version;script_sha256=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash;suite=$Suite;workers=$Workers;cases=$cases})
    if($Mode -eq 'Run'){
        $statePath=Join-Path $RunRoot ('state-'+$RunId+'.json')
        Write-Json $statePath ([pscustomobject]@{status='RUNNING';guard=$FP.guard;utc=[DateTime]::UtcNow.ToString('o')})
        if($VerifyParallel -and $Workers -gt 1){
            $parityStamp=Join-Path $RunRoot 'parallel-parity.json'
            $scriptHash=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash
            $prior=if(Test-Path -LiteralPath $parityStamp){Read-Json $parityStamp}else{$null}
            if(-not $prior -or $prior.script_sha256 -ne $scriptHash){
                $pc=@($cases|Where-Object{$_.stage -in 2,3 -and $_.seed -eq 501 -and $_.group -eq 'baseline'})
                if($pc.Count -ne 2 -or @($pc|Where-Object{-not $cache.ContainsKey((Case-Key $_))}).Count){throw 'Parallel parity requires two current-signature baseline reference logs'}
                $parallel=Invoke-Queue $pc @{} -Parity
                foreach($c in $pc){
                    $key=Case-Key $c
                    if(-not $parallel.ContainsKey($key) -or (Semantic $parallel[$key]) -cne (Semantic $cache[$key].evidence)){throw "Parallel parity mismatch: $(Legacy-Key $c)"}
                }
                Write-Json $parityStamp ([pscustomobject]@{signature=$FP.signature;guard=$FP.guard;script_sha256=$scriptHash;cases=@($pc|ForEach-Object{Case-Key $_});passed=$true})
                Write-Host 'PARALLEL_PARITY_OK'
            }
        }
        $null=Invoke-Queue $cases $cache
        $post=Fingerprint $Project $version
        if($post.signature -ne $FP.signature -or $post.guard -ne $FP.guard){
            Write-Json $statePath ([pscustomobject]@{status='INVALID_SOURCE_CHANGED';guard=$FP.guard;utc=[DateTime]::UtcNow.ToString('o')})
            throw 'Source changed while running; do not accept this run'
        }
        Write-Json $statePath ([pscustomobject]@{status='VERIFIED';guard=$FP.guard;utc=[DateTime]::UtcNow.ToString('o')})
    }
    $report=Make-Report $cases $cache
    if($Mode -eq 'Suggest' -or ($Mode -eq 'Run' -and $Propose -and $report.errors -eq 0 -and $report.pending -eq 0)){Suggest-Candidates $report}
    if($Mode -eq 'Compare'){
        if(-not $BaselineReport){throw 'BaselineReport required'}
        $delta=Compare-Reports (Read-Json $BaselineReport) $report
        Write-Json (Join-Path $RunRoot ('comparison-'+$RunId+'.json')) @($delta)
        Write-Host "MATCHED_COMPARISONS=$(@($delta).Count)"
    }
    Write-Host "REPORT_DIR=$RunRoot"
    if($Mode -eq 'Run' -and ($report.errors -gt 0 -or $report.pending -gt 0)){exit 2}
}finally{$lock.Dispose()}
