# 몬스터 원본 에셋 반입 개발상세기획서

**다음 AI 세션의 작업은 DarkMonsterPack 원본 PNG 50개를 프로젝트의 로컬 보관 위치에 원형 그대로 갖추는 것이다.** 기존 시트 1장을 재사용하고 빠진 개별 PNG 49장을 복사한다. 사전 조사와 실행 지시를 담은 문서이며 복사는 아직 실행하지 않았다.

## 1. 작업 기준과 범위

1. se에서 `C:\GPT-Workspace\arkanoid`를 사용한다. 먼저 `docs/ARKANOID_COMBAT_REWORK_HANDOFF.md`, `docs/ARKANOID_MONSTER_LEGION_COMBAT_REWORK_V1.md` 전체를 읽고 루트 및 대상 하위의 `AGENTS.md`, 이 문서를 확인한다.
2. se의 Git 조회 도구로 상태·브랜치·마지막 커밋을 확인한다. 조사 시 `feature/combat-rework` HEAD와 `restore-ca5c4bb`는 `ca5c4bb`, 로컬 `main`과 로컬 추적 `origin/main`은 `a006df0`이다. 인수인계에 따르면 main 후속 7개 커밋은 현재 작업 기준에서 제외한다. 원격 최신 상태를 새로 조회하지 않았다.
3. 기존 두 문서는 미추적 파일이다. 이 문서를 포함한 사용자 파일과 스테이징 상태를 유지한다. 브랜치 전환, 자동 병합·이식·리베이스, 가져오기, 초기화, 정리, 스테이징, 커밋, 푸시, 배포를 수행하지 않는다. 이 작업에 main 자료는 필요 없다.
4. 실행 전에 경로, 재사용·복사 예상 수, 충돌 시 처리, 검사 방법을 짧게 알린다. 게임 코드·씬·설정·카탈로그와 원본 소스는 변경하지 않는다. 새 그림, 파생 이미지, 적 시스템, UI, 플레이 테스트, 밸런스 조정은 작업 범위 밖이다.

### V1 해석 기준

| 구분 | 적용 원칙 |
|---|---|
| 확정 구조 | V1의 ID 01~49, 16 ST·80구간, 9대형, 군단 동시 입장과 연결 통로를 유지한다. 일반·정예·분열·보스에 새 원본 ID를 할당하지 않는다. V1 내부 충돌 시 §10~17이 우선한다. |
| 초기 시험값 | 잔존율 25%, 공격계수 0.18, 32px 최소 통로, 출현 간격, 속도, HP 및 점유 목표는 실제 전투에서 미검증이다. 에셋 검사 결과로 수치를 확정하거나 수정하지 않는다. |
| 원본에서 확인한 사실 | 시트의 셀은 32×32px이다. V1 §16.2의 최근접 표시와 크기별 배율은 향후 렌더링 규칙이다. 원본 확대, 리샘플링, 색 변경, 투명 여백 제거를 하지 않는다. |
| 미확정 | V1 §4의 이름·ID와 그림의 의미상 대응은 검수 전 후보로 유지한다. 번호와 셀의 픽셀 일치만으로 이름을 확정하지 않는다. |

## 2. 경로와 기존 상태

| 역할 | 절대 경로 또는 프로젝트 상대 경로 | 처리 |
|---|---|---|
| 읽기 전용 원본 루트 | `C:\GPT-Workspace\castle-arkanoid\demo\DarkMonsterPack\DarkMonsterPack\` | 정확히 이 폴더의 지정 PNG만 사용 |
| 시트 | `spritesheet.png` → `local/legion/spritesheet.png` | 기존 파일과 동일함을 확인하고 재사용 |
| 기존 Godot 메타데이터 | `local/legion/spritesheet.png.import` | UID `uid://7cxiwjv8nqhw` 및 파일 바이트 보존 |
| 개별 원본 | `sprites/sprite1.png` … `sprites/sprite49.png` → `local/legion/sprites/` | 이름, 대소문자, 번호, PNG 바이트 유지. 0 채움이나 재인코딩 금지 |
| 중복 임포트 방지 | `local/legion/sprites/.gdignore` | 개별 보관 폴더에만 없을 때 빈 파일 하나 생성. 상위 시트 임포트에는 영향을 주지 않는다. |

**경로 선택 근거**  현재 브랜치의 로컬 작업 폴더에 시트와 해당 메타데이터가 이미 있다. `.gitignore`의 `/local/` 규칙, `assets/README.md`의 공개 허용 조건, Web 프리셋의 `all_resources`를 고려해 원본은 이 위치에만 둔다. 개별 PNG는 로컬 보관용이며 Godot에서 직접 로드하지 않는다. `assets/` 아래 중복본을 만들지 않는다.

원본 목록에서 저작자와 재배포 조건을 확인할 수 없었다. 변경 이력은 원본 바이트 그대로의 로컬 복사로 한정한다. Git 무시 규칙은 Web 배포 제외를 보장하지 않는다. 기존 시트의 패키지 포함 여부와 공개 권한은 별도 검토 사항이다. 이 작업에서는 Export·공개를 진행하지 않는다.

## 3. 사전 대조 결과와 검사 방법

- 원본 시트는 224×224px, 7행×7열, 33,288바이트다. 프로젝트 시트와 원본 시트의 전체 파일 내용이 같다. 시트 SHA-256은 `cef74b23ba439c96fbef16f3b90d167855af38968f0ec091b7098bd1384eb63f`이다.
- 개별 원본 49개는 각각 32×32px, 합계 29,191바이트다. 시트 포함 50개는 총 62,479바이트다. 이 수에 `.import`와 `.gdignore`는 포함하지 않는다.
- **49/49 픽셀 일치**. 개별 이미지마다 시트의 49셀 전체와 디코딩한 RGBA를 대조했다. 투명 픽셀을 포함해 각 파일이 정확히 한 셀과 일치했다. 파일 번호 `n = 1..49` 기준으로 좌상단에서 오른쪽, 다음 행 순이다. 0부터 세는 픽셀 좌표는 `x = 32 × ((n−1) mod 7)`, `y = 32 × floor((n−1)/7)`이다. 예를 들어 1번은 (0, 0), 8번은 (0, 32), 49번은 (192, 192)다.
- 실행 시 시트 → 개별 파일 1~49의 **숫자 순서**로 각 파일의 SHA-256 대문자 64자리 문자열을 구한다. 구분자·개행 없이 이어 붙인 ASCII 바이트의 SHA-256이 §4의 `$expected`와 일치해야 한다. 이 검사는 위 픽셀 대조에 사용한 원본 세트가 유지되는지 확인한다. 이후 각 대상 파일도 원본과 직접 비교한다.

## 4. 새 세션에서 실행할 단일 PowerShell 명령

se의 `powershell_exec` 작업 위치는 `C:\GPT-Workspace\arkanoid`로 설정한다. 파일 조회와 문서 읽기는 se 전용 도구로 묶어서 처리한다. PowerShell은 아래 블록 전체를 명령 원문으로 한 번에 제시한다. **se 도구가 요구하는 해당 명령의 명시적 승인을 받은 뒤에만** `confirmed=true`로 한 번 호출한다. 문서 내용만으로 실행 승인을 대신하지 않는다. 개별 파일별 호출, 임시 스크립트 저장, 실행 정책 변경은 필요 없다.

```powershell
& {
    $ErrorActionPreference = 'Stop'
    $root = 'C:\GPT-Workspace\arkanoid'
    $src = 'C:\GPT-Workspace\castle-arkanoid\demo\DarkMonsterPack\DarkMonsterPack'
    $dst = Join-Path $root 'local\legion'
    $sub = Join-Path $dst 'sprites'
    $meta = Join-Path $dst 'spritesheet.png.import'
    $skip = Join-Path $sub '.gdignore'
    $expected = 'E7538A1FDA91F31952CF6782063E462C8C55A9AB851D9337D0808125827571A2'

    function Read-RepoGit {
        $out = & git -C $root @args
        if ($LASTEXITCODE -ne 0) { throw "git failed: $args" }
        $out
    }
    function Assert-LocalPath([string]$path) {
        if (Test-Path -LiteralPath $path) {
            $item = Get-Item -LiteralPath $path -Force
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Unexpected link: $path"
            }
        }
    }
    function Read-FileDigest([string]$file) {
        Assert-LocalPath $file
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing file: $file" }
        (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToUpperInvariant()
    }
    function Confirm-Pack([string[]]$hashes) {
        $sha = [Security.Cryptography.SHA256]::Create()
        try {
            $bytes = [Text.Encoding]::ASCII.GetBytes(($hashes -join ''))
            $sum = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '')
            if ($hashes.Count -ne 50 -or $sum -ne $expected) { throw "Pack changed: $sum" }
        } finally { $sha.Dispose() }
    }

    if ((Get-Location).Path -ine $root) { throw "Use cwd $root" }
    $branch = Read-RepoGit 'branch' '--show-current'
    $head = Read-RepoGit 'rev-parse' HEAD
    $before = @(Read-RepoGit 'status' '--short' '--branch' '--untracked-files=all')
    $before
    Read-RepoGit 'log' '-1' '--oneline'
    Read-RepoGit 'branch' '-avv' '--no-abbrev'
    if ($branch -cne 'feature/combat-rework' -or $head -notlike 'ca5c4bb*') {
        throw "Review branch/HEAD before writing: $branch $head"
    }
    $tracked = @(Read-RepoGit 'ls-files' '--' 'local/legion')
    if ($tracked.Count -gt 0) { throw 'Review tracked local/legion paths' }
    Read-RepoGit 'check-ignore' '-v' '--' 'local/legion/sprites/sprite1.png'
    Read-RepoGit 'check-ignore' '-v' '--' 'local/legion/sprites/.gdignore'
    foreach ($path in @($root, (Join-Path $root 'local'), $dst, $sub, $skip, $src, (Join-Path $src 'sprites'))) {
        Assert-LocalPath $path
    }
    $metaHash = Read-FileDigest $meta
    if (Test-Path -LiteralPath $sub) {
        if (-not (Test-Path -LiteralPath $sub -PathType Container)) { throw "Not a directory: $sub" }
        if ((Test-Path -LiteralPath $skip) -and -not (Test-Path -LiteralPath $skip -PathType Leaf)) {
            throw "Invalid .gdignore: $skip"
        }
    }
    $names = @('spritesheet.png') + @(1..49 | ForEach-Object { "sprites\sprite$($_).png" })
    $hashes = @()
    $missing = @()
    foreach ($name in $names) {
        $hash = Read-FileDigest (Join-Path $src $name)
        $hashes += $hash
        $target = Join-Path $dst $name
        if (Test-Path -LiteralPath $target) {
            if ((Read-FileDigest $target) -ne $hash) { throw "Conflict: $target" }
        } elseif ($name -eq 'spritesheet.png') {
            throw 'Existing local sheet missing. Review before writing.'
        } else { $missing += $name }
    }
    Confirm-Pack $hashes
    Write-Output "PREFLIGHT_OK missing=$($missing.Count) identical=$(50 - $missing.Count)"
    [void][IO.Directory]::CreateDirectory($sub)
    if (-not (Test-Path -LiteralPath $skip -PathType Leaf)) {
        [IO.File]::Open($skip, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write).Dispose()
        Write-Output "CREATED $skip"
    }
    foreach ($name in $missing) {
        [IO.File]::Copy((Join-Path $src $name), (Join-Path $dst $name), $false)
        Write-Output "COPIED $name"
    }
    $verified = @()
    foreach ($name in $names) {
        $hash = Read-FileDigest (Join-Path $dst $name)
        if ($hash -ne (Read-FileDigest (Join-Path $src $name))) { throw "Mismatch: $name" }
        $verified += $hash
    }
    Confirm-Pack $verified
    if ((Read-FileDigest $meta) -ne $metaHash) { throw 'Import metadata changed' }
    if (-not (Test-Path -LiteralPath $skip -PathType Leaf)) { throw 'Missing .gdignore' }
    $after = @(Read-RepoGit 'status' '--short' '--branch' '--untracked-files=all')
    $after
    if (($before -join '|') -cne ($after -join '|') -or (Read-RepoGit 'rev-parse' HEAD) -ne $head) {
        throw 'Review unexpected Git state change'
    }
    Write-Output "ASSET_IMPORT_OK verified=50 copied=$($missing.Count) reused=$(50 - $missing.Count) pending=0"
}
```

## 5. 검증·수정·재실행과 완료 판정

| 상황 | 판정 및 처리 |
|---|---|
| 최초 실행 | 조사 상태 그대로면 PNG 49개 복사, 1개 재사용, 50개 검증이다. `.gdignore` 생성은 별도 기록한다. |
| 동일 파일이 이미 존재 | 일치하는 파일은 건너뛴다. 전체가 동일하면 복사 0개, 재사용 50개로 통과한다. 이 확인을 위해 별도 PowerShell 호출을 추가하지 않는다. |
| 브랜치·HEAD 또는 기준 시트 변경 | 쓰기 전에 멈춘다. 같은 브랜치가 진행됐으면 변경 범위와 경로를 재확인하고 해당 기준을 검토한다. 예전 커밋으로 되돌리지 않는다. |
| 원본 누락, 해시 불일치, 기존 파일 충돌 | 사전 검사에서 발견하면 쓰기 0건으로 중단한다. 경로·원인·충돌 내용을 보고하고 기존 파일과 해시 기준을 보존한다. |
| 복사 중 오류 | 파일별 복사이므로 일부만 남을 수 있다. 출력의 COPIED 목록과 실제 파일을 대조한다. 임의 삭제·덮어쓰기 없이 해결 가능한 원인을 수정하고 재시도도 전체를 한 번에 수행한다. 충돌 해소에 사용자 판단이 필요한 경우 해당 경로를 명시한다. |
| 최종 완료 | 예외 없이 종료하고 `ASSET_IMPORT_OK`, `verified=50`, `pending=0`, 복사+재사용=50, 기존 메타데이터 해시와 Git 상태·HEAD 유지가 모두 필요하다. Git 상태만으로 로컬 파일 존재를 판정할 수 없다. |

결과는 실제 실행한 명령, 대상 경로, 복사·재사용·검증 수, 기존 파일 보존 여부, 오류와 수정 후 재검증을 포함해 보고한다. 실행 결과는 PASS 또는 FAIL, 실행하지 못한 검사는 사유와 함께 NOT_RUN으로 기록한다. 원본 반입만으로 게임 내 표시, 이름 검수, 전투 구현, 성능, 밸런스, 배포가 완료됐다고 보고하지 않는다.

## 6. 새 AI 채팅창에 붙여넣을 지시문

```text
[@se] C:\GPT-Workspace\arkanoid의 feature/combat-rework에서 작업해.
먼저 docs/ARKANOID_COMBAT_REWORK_HANDOFF.md와 docs/ARKANOID_MONSTER_LEGION_COMBAT_REWORK_V1.md를 끝까지 읽어.
AGENTS.md와 docs/ARKANOID_MONSTER_ASSET_IMPORT_SPEC.md도 읽고 브랜치와 기존 변경을 확인해.
구현 계획을 짧게 제시한 뒤 기획서 범위인 몬스터 원본 에셋 반입만 실행해.
기존 시트와 .import는 보존하고 누락된 개별 PNG만 복사해.
PowerShell은 기획서 §4 전체를 한 번에 제시하고 명령 원문 승인 후 한 번의 se 호출로 실행해. 파일별·단계별로 나누지 마.
50개 전부 검증하고 실패하면 원인을 수정해 일괄 재검증해. 충돌 파일은 덮어쓰지 마.
main 이식, 게임 구현, 밸런스 변경, 커밋, 푸시, 배포는 하지 마. 결과와 미검증 항목을 구분해서 보고해.
```
