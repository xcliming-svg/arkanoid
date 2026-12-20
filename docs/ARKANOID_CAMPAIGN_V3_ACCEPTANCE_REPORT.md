# Arkanoid Campaign V3 인수 보고서 — 개발 중간 체크포인트

갱신일: 2026-12-19 (KST)

> **전체 인수 불합격/미완료. 현재 생산 캠페인은 V2이다.** V3 공통 엔진, 명시적 전투 진입점, 49종·16맵 후보 데이터와 실동작 검증이 작성되었으나 전체 P0~P7 인수 기준 중 다수가 미충족이다. 후보 데이터와 예시·이관·확장성·성능 fixture를 생산 파일에 적용하지 않는다. 기초 성공 마커는 전체 V3 인수 마커가 아니다.

## 1. P0 원본 보호

- 프로젝트 `C:\GPT-Workspace\arkanoid`, `main...origin/main`, HEAD `7ed0922418bcf05d09625dc1c068783ac97329f5`.
- V2 source/backup SHA-256 `415DB435AB5E2470D95D5EA11E6FF7B032D9FECEF40DBB61FAC1FDA200370580`.
- P0 Windows snapshot: `build/campaign_v3/p0_20261218_235413_522/`, `baseline.json`, `campaign_v2_legacy.json`, `source_snapshot.zip`(506,461 bytes, 138 source files; SHA-256 `66FDE4E4CC86244A4FE6780F19C2B00773773BC371BF5249786FC11DFE67BBC9`). 최신 실행 시작/종료 해시 검사 성공.
- 원래 사용자 untracked 4개 설계 문서/예시 및 Guide UID 4개 보존. P5 기준 tracked 수정은 `scripts/world/combat_world.gd`, `scripts/world/player_ball_world.gd` 두 파일이었다. P6에서 `tests/ui/monster_guide.gd`, `tests/ui/monster_guide_replay_reader.gd`, P7 진행 중 `scripts/main.gd`를 추가 수정(5개). 기존 V2 기본 시작 경로와 플레이어 기존 broadphase fallback 보존. Git stage/commit/push/deploy/branch 전환 없음. 실행 중 생성된 신규 Godot UID와 Python __pycache__는 별도 비추적 생성물.
- 엔진 실제 실행: Windows `4.7.2.stable.official.ed1daf0bf`. Linux Godot 4.8.0 보조 결과는 별도 구분.

## 2. 실제 구현 범위

- P1: strict JSON schema(21 등록부)/lexical parser, 참조·순환·profile·variant gate, resolved freeze/override, case/role/lane footprint. V2 이관 fixture 변환.
- P2: 조건/typed selector/trigger/action/효과/attack reservation/phase/독립 movement/timeline. V3 live simulation(60Hz), swept 충돌, 실제 발사/성 피해/공 및 효과 연결.
- P3: 16개 V2 보스 행동의 JSON 매핑 후보와 실 실행 smoke, phase/호위 링크, 단일 보스 outcome 및 일반·강화 증원 후보. 특수 패턴의 정밀 동등성 미확정.
- P4/P5: V2 원본과 V3 설계표 기반 후보 compiler. 49종, 16맵, 9,420초, 975 예약 이벤트, 46 학습, 46 MB, 12 split, 10 전술 태그/경로 후보, 맵별 boss I/R/cap/P. 시작 셀 실제 16개 전부 일치. 실제 보스 최초 증원 수 16개 전부 일치. 예시 JSON은 후보 데이터 생성 입력으로 사용하지 않았으며 T1~T10 및 샘플 전투 검사에만 활용.
- P6: `CombatWorld.start_v3` 명시적 경로(기존 default `start`는 V2); 기존 V2 플레이어 broadphase fallback 유지. V3 공유 grid와 selector index, 상태 스냅샷, 정렬·공간 질의 성능 개선. 생산 전환/경제/UI/Guide 완성 아님.
- P7: Windows 일괄 runner, T1~T10 JSON-only 실제 신규 적·대형·효과·MB·페이즈·증원·링크·가중 선택·patch·부정 입력과 별도 1,225셀 부하 fixture 및 이동 등가 검사. 240 balance 독립 후보 snapshot 실제 실행 시작(완료 미확인). Native GUI/Web/Guide 16 full replay 미실시.

## 3. 실제 실행 및 수정 재실행

실제 실행 폴더: `build/campaign_v3/foundation_20261219_083015_611/`. `checks.json`에 전체 exe/args/cwd/timeout/exit/marker/error/status, `candidate_hashes.json`에 파일 SHA 및 `git_before.txt`, `git_after.txt`, `git_diff_stat.txt`에 확인 내용. 실측 raw `stress_metrics.json`에 300개 tick sample.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/verify_campaign_v3_foundation.ps1
```

| 체크 | 판정 | 실행 초 | exit | success/measurement marker | 엔진 오류 |
|---|---|---:|---:|---|---|
| baseline_version_hash | PASS | — | — | — | — |
| v2_generate | PASS | 0.892 | 0 | true | false |
| v2_import | PASS | 7.324 | 0 | true | false |
| v2_startup | PASS | 1.685 | 0 | true | false |
| v2_contract | PASS | 11.973 | 0 | true | false |
| v2_combat_integration | PASS | 49.821 | 0 | true | false |
| v2_drop_economy | PASS | 27.887 | 0 | true | false |
| v3_v2_migration | PASS | 0.791 | 0 | true | false |
| v3_schema_foundation | PASS | 18.275 | 0 | true | false |
| v3_behavior_foundation | PASS | 0.767 | 0 | true | false |
| v3_world_fixture | PASS | 37.139 | 0 | true | false |
| v3_combat_fixture | PASS | 1.881 | 0 | true | false |
| v3_boss_fixture | PASS | 15.381 | 0 | true | false |
| v3_legacy_edge | PASS | 9.573 | 0 | true | false |
| v3_candidate_compile | PASS | 0.828 | 0 | true | false |
| v3_candidate_smoke | PASS | 29.279 | 0 | true | false |
| v3_guide_wall | PASS | 20.024 | 0 | true | false |
| v3_balance_pilot | PASS | 59.643 | 0 | true | false |
| v3_test_fixtures | PASS | 0.757 | 0 | true | false |
| v3_t1_fixture | PASS | 1.332 | 0 | true | false |
| v3_t2_t10_suite | PASS | 5.846 | 0 | true | false |
| v3_motion_equivalence | PASS | 30.206 | 0 | true | false |
| v3_stress_1225 | FAIL | 28.161 | 1 | true | false |
| v3_matrix_snapshot_import | PASS | 9.433 | 0 | true | false |
| v3_matrix_full | RUNNING | — | — | — | — |

실제 runner 명령(정확한 실행 절대경로와 옵션은 checks.json의 commands):
```text
baseline_version_hash: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --version
v2_generate: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/generate_campaign.gd
v2_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
v2_startup: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit-after 10
v2_contract: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v2_runner.gd
v2_combat_integration: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/combat_integration_runner.gd
v2_drop_economy: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/drop_economy_runner.gd
v3_v2_migration: C:\Users\user\AppData\Local\Programs\Python\Python311\python.exe tools/convert_campaign_v2.py --source C:\GPT-Workspace\arkanoid\build\campaign_v3\p0_20261218_235413_522\campaign_v2_legacy.json --fixture C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v2_migrated.json --report C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\migration_diff.json
v3_schema_foundation: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_schema_runner.gd -- --migrated C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v2_migrated.json
v3_behavior_foundation: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_behavior_runner.gd
v3_world_fixture: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_world_runner.gd
v3_combat_fixture: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_combat_fixture_runner.gd
v3_boss_fixture: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_boss_fixture_runner.gd -- --migrated C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v2_migrated.json
v3_legacy_edge: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_legacy_edge_runner.gd -- --migrated C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v2_migrated.json
v3_candidate_compile: C:\Users\user\AppData\Local\Programs\Python\Python311\python.exe tools/build_campaign_v3_candidate.py --source C:\GPT-Workspace\arkanoid\build\campaign_v3\p0_20261218_235413_522\campaign_v2_legacy.json --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_design_candidate.json --manifest C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\candidate_manifest.json
v3_candidate_smoke: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_candidate_runner.gd -- --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_design_candidate.json
v3_guide_wall: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_guide_wall_runner.gd -- --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_design_candidate.json
v3_balance_pilot: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_balance_matrix_runner.gd -- --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_design_candidate.json --output C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\matrix_pilot --pilot
v3_test_fixtures: C:\Users\user\AppData\Local\Programs\Python\Python311\python.exe tools/build_campaign_v3_test_fixtures.py --example docs/arkanoid_campaign_v3.example.json --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_design_candidate.json --t1 C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_t1_fixture.json --stress C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_1225_stress_fixture.json --suite-dir C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\data_only_suite
v3_t1_fixture: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_data_only_runner.gd -- --t1 C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_t1_fixture.json
v3_t2_t10_suite: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_data_only_suite_runner.gd -- --suite C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\data_only_suite
v3_motion_equivalence: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_motion_equivalence_runner.gd -- --stress C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_1225_stress_fixture.json
v3_stress_1225: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_stress_runner.gd -- --stress C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\campaign_v3_1225_stress_fixture.json --metrics C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\stress_metrics.json
v3_matrix_snapshot_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\matrix_project --import
v3_matrix_full: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\matrix_project --script res://tests/campaign_v3_balance_matrix_runner.gd -- --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\matrix_project\matrix_candidate.json --output C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\matrix_full
```

공식 결과:
- V2 캠페인 계약 10,361/0, 기존 combat 550/0, drop economy 4,295/0. V2 입력 506+306 이벤트, 17,030기, 기준 coin 165,850.
- V3 migration 49/16/506 → schema 980/0, 497 핵심 stat records; behavior 64/0.
- S08 소규모 **예시** fixture: 36,000 일반 tick, boss entry 36,000, death 37,802, 본체 처치 1, 일반+반복 증원 44, peak 55셀, 기하 0, 18/0. 일반전 성 피해 779.028 및 총 839.024(테스트 sink 무제한; 밸런스 점수 아님). 실제 `CombatWorld` 공 충돌/차단선 12/0.
- 16 migrated boss fixture: 강제 boundary entry, 각 2,101틱, 모두 positive wall damage, 기하 0, 113/0. 이는 모든 고유 행동의 동등성 테스트나 자연 full battle이 아니다.
- V3 후보 smoke 85/0: 시작 환산셀 [104,116,125,133,218,224,231,238,343,353,363,373,668,687,705,724], 보스 최초 증원 [24,28,32,36,50,54,60,64,78,84,90,96,128,140,152,168] 전부 실측 설계와 일치. 후보 S16 600틱 peak 838셀 p50 32.880ms/p95 46.863ms/p99 50.183ms, static mem 91,870,303 bytes.
- T1 새 ID `fixture_raider`: 기존 sprite 2, 실제 이동/치유 2.25/성 공격 0.389, 10/0. T2~T10 별도 suite 127/0 (T1 포함 137/0). 새 대형 독립 이동 좌 0/우 17.639923px, heal 거리 2.25/0, MB 타이머/승패, 예약 phase 공격, 증원·무보상, guard any_alive, 가중 seed/TTL 요청 9/만료 7/peak pending 2, patch 및 잘못된 op/ref/range/role/unlock/cycle 경로 오류. 실제 JSON-only 검사 중 source hash 고정. 별도 1,225셀 빠른 경로/일반 sweep 150틱 비교 453/0, fast 144틱.
- **A40 FAIL**: 실제 1,225 환산셀·1,225기 300틱 유지, 공 최대 16, 적 탄 최대 18, support/action events 1,806, geometry 0, p50 66.738ms / p95 86.483ms / p99 93.035ms, 입장 502.323ms, static memory 100,659,951 bytes, 성 피해 61.33. 60Hz tick 예산 16.667ms 미달. Headless의 wall-clock 측정; Native renderer/Web 부하·하드웨어 비교 미실시. `within_60hz_tick_budget=false`, stress runner exit 1 (측정 마커를 PASS로 간주하지 않음).
- 수정 이력: Windows PowerShell `Start-Process -PassThru` ExitCode null 문제 → ProcessStartInfo 실제 exit 및 async stdout/stderr 검사로 변경 (003038 재실행 통과). 004506 실행 이관 인자 배열 잘못된 인자 추가 문제 → 원복 후 이관 0.813초 PASS, boss fixture 113/0. 신규 sprite 명시적 카탈로그 구문 지원. 스트레스 fixture break_rule 필수 필드 누락 수정. selector snapshot scope/radius index 및 공유 collision grid, no-op skip, snapshot 재사용, stable native sorting 개선; 실제 838셀 p95 140.602ms → 55.371ms, 1,225셀 stress 공식 p95 120.118ms → 85.383ms 개선(목표 미달). 단일 정렬 32px 수직 경로 최적화는 실제 저장된 f32 좌표를 사용하도록 수정해 동등성 453/0. T6에서 발견한 reward none의 상속 coin_base 문제를 0으로 교정 후 127/0 재실행. 개발 보조 Linux Godot 4.8에서 검증 중 발견한 parse/type/fixture 검증 오류 및 correction은 별도 공식 측정과 혼합하지 않음.

- Windows V3 보스 승인 경계 부분 회귀 44/0: S05 75/50 동시 통과 → 서로 다른 once ID → 두 원자적 쌍 FIFO 대기 및 재입장, 무보상, 본체 사망 취소; S10 호위 한 기 정지/복귀와 마지막 사망 정지; S06 부모+2 자식 3 용량, split 후 2, 소멸 후 0. D1~D7 전체 판정 아님.
- Guide 후보 엔진 실제 wall departure 7/0: S01 2,111틱, 16기 이탈, 실제 성 피해 2.304, death/reward 0. Native UI/replay/browser 검사 아님.
- **밸런스 파일럿 실제**: S01 seed 1234 policy none, zero-coin, 중앙 자동 발사. tick 7,524 패배, 성 HP 0, 지불 코인 38, 생성/지불/예외 보존, 종료 192셀 = 장부 192셀, 실제 elapsed 52.177초, 60틱 간격 static memory peak 81,207,552bytes, C(t*) 46.1538%, t* window 1,224/1,801 samples(불완전). `matrix_pilot/raw.ndjson` 원본. 1건은 240건 전체의 완료 증거 아님.
- **240건 독립 실행 시작**: Windows Godot 4.7.2 PID 22472, `matrix_full/state.json` 상태 {"censored":0,"data_sha256":"a4d70ad32065c00ff764fcee92169f11827f68e2c9a0c8ecfb77fd0419814ddc","defeats":0,"expected_groups":80,"expected_rows":240,"groups":0,"invalid":0,"mode":"full","rows":0,"status":"RUNNING","wins":0}, raw/groups NDJSON 즉시 flush. 16×3×5 실제 정책, 데이터 SHA-256 `A4D70AD32065C00FF764FCEE92169F11827F68E2C9A0C8ECFB77FD0419814DDC`, 복제본 전체 입력 manifest `matrix_source_hashes.json` SHA-256 `1CFA458ACB979B7EA48F47A2B19B8A6E5BF01ABADA9D42868A5D82AEA5CA3F44`. 전체 결과·80그룹·밸런스 기준 미확정(A39 NOT_RUN). 이후 엔진/데이터 변경 시 현 실행 결과를 신규 source로 합산하지 않는다.

## 4. A01~A48 판정

최신 공식 설치 후보 B1BF… 기준 (2026-12-19 23:12 KST): **PASS 7 / FAIL 7 / NOT_RUN 34**, 인수 완료율 **7/48 = 14.58%** (기술 7/47 = 14.89%; 사용자 QA 0/1). 이전 후보 결과는 별도 해시 기록을 참고. A15는 실제 16개 초기 통로와 전체 관측에서의 geometry 위반 0을 충족한 범위이며, 임의 진행 시각에서 언제나 가로 통로 유지 여부까지 증명하지 않는다. 전체 인수 미완료.

| ID | 단계 | 인수 조건 | 판정 | 근거/미충족 |
|---|---|---|---|---|
| A01 | P0 | 현재 Git/사용자 변경/엔진 버전 확인, V2 원본 및 기준 해시 보호 | PASS | 공식 4.7.2, HEAD/원본/백업/zip SHA 일치, staging 없음, 허용 변경 파일 확인. |
| A02 | P1 | 21개 등록부·schema version/profile 및 strict JSON Schema 작성·실행 | PASS | 21개 등록부 Draft 2020-12, strict runtime validator, 980 checks/0 failures, profile fixture 거부 확인. 생산 pack은 A05에서 별도 검증. |
| A03 | P1 | UTF-8/중복키/refs/타입/범위/unknown/순환/variant 오류의 실제 거부 및 메뉴·저장 보호 | NOT_RUN | schema 부정 입력 실제 거부 검증; 오류 범위 전체 및 메뉴·저장 보호 미검증. |
| A04 | P1 | V2→V3 regression fixture 변환, 기존 49종 stage/variant stats 필드 대조 | NOT_RUN | 49종/16맵/506 원본 이벤트, 497 핵심 레코드 대조. 전 필드·특수 행동 동등성 미검증. |
| A05 | P1 | production 원본→검증된 generated pack SHA 일치, fixture/미승인 리소스 거부 | NOT_RUN | fixture production 거부 구현. 실제 production JSON 및 pack 전환 미완료. |
| A06 | P1 | immutable resolved 정의/독립 runtime 상태/override 합성 검증 | NOT_RUN | resolved freeze/override 및 실제 독립 단위 상태 구현; 전 사례 및 T9 PASS, 그 외 세부 범위 미검증. |
| A07 | P2 | trigger와 조건 evaluator: interval/HP/피격/공격/guard 등 유한 실행 및 once/cooldown | NOT_RUN | 64 행동 단언 및 실제 S08/16 boss fixture 동작; 모든 trigger/조건·경계 미검증. |
| A08 | P2 | typed selector 실제 거리·tag·대상 수·stable 정렬·본체 제외 | NOT_RUN | selector 거리/tag/정렬 일부 검사 및 T1 실제 heal; 전체 selector 조건·인덱스 동일성 미검증. |
| A09 | P2 | 공격 예고·주기·원자 발사·투사체/요격/분리·탈락 소스·상한 | NOT_RUN | 방향·windup/용량 기반 실제 투사체 및 공 요격 경로 구현; 분리·취소·상한 모든 실제 사례 미검증. |
| A10 | P2 | 방패·장막·저항·회복·오라/상태효과·만료·분리와 중첩 | NOT_RUN | 실제 효과 ledger/HP/저항/방패 및 T1 heal+1,225셀 지원 이벤트; 모든 상태 중첩·bridge 미검증. |
| A11 | P2 | typed action/volley sequence, 소환·예산·취소·채널/race, 미지원 op 거부 | NOT_RUN | action interpreter 및 spawn/phase 연결, 실행 budget 기초. 모든 race/취소 및 spawn generation 실제 사례 미검증. |
| A12 | P2 | 독립 movement steps/개인 속도/정지·밀림·차단선의 실제 60Hz 행동 | NOT_RUN | 60Hz swept 이동 및 차단선 실제 공통 전투 12 checks 통과; 모든 이동/정지/밀림 경로와 고유 행동 미검증. |
| A13 | P4 | formation 슬롯/row_grid/크기/대칭/참조·역할 구성 및 footprint | NOT_RUN | 형상/row_grid 및 16맵 후보 initial, 기하 검사; 역할·대칭·footprint 전체 요구 미검증. |
| A14 | P4 | 입장 group/전체 시작/구역 독립·FIFO/TTL/과밀 취소 및 폭발 방지 | NOT_RUN | 4.7.2 실제 priority/TTL/preemption 11/0, 16 opening 85/0. 정상 S01 필수 실패 로그(soft cap/TTL), 전체 FIFO/과밀 폭발·독립 그룹 전수 미검증. |
| A15 | P4 | 공 실제 통과 가능한 2세로·가로 경로 및 동적 충돌/안전 경계 0위반 | PASS | B1BF… 4.7.2 실제 16맵 opening 48경로 최대 63px 공 98/0; 정상 관찰 16 전시간+boss60s, 240 matrix, 1225 stress geometry 0. 10초 후 추가 4맵(보조 4.8) 26/0. 모든 시점 통로 유지 자체를 보장하는 결과는 아님. |
| A16 | P4 | squad 상태/붕괴/교대·서로 다른 속도/시간차/독립 역할 작동 | NOT_RUN | 독립 squad speed/path, break 조건/단위 상태 구현. 실제 10종 교대·재편/붕괴 전수 테스트 미실시. |
| A17 | P4 | F01 F02 F03 F04 F05의 각각 실제 핵심 공략/행동 검증 | NOT_RUN | F01~F05 후보 편성 및 경로; 각각 핵심 공략 전수 검증 미실시. |
| A18 | P4 | F06 F07 F08 F09 F10의 각각 실제 핵심 공략/행동 검증 | NOT_RUN | F06~F10 후보 편성 및 경로; 각각 핵심 공략 전수 검증 미실시. |
| A19 | P3 | 일반시간→보스 정확 경계, 상태/드롭 보존, 본체 단일 조건·승리/패배 | NOT_RUN | S08 예시 fixture 정상 36,000틱→보스, 단일 victory 37,802틱. 실제 16맵·동시 패배·드롭 보존 미검증. |
| A20 | P3 | S01~04 기존 특수 보스 행동 재현 테스트 | NOT_RUN | S01~04 forced boundary 2,101틱씩/기하 0; 원래 고유 행동 D1~D7 포함 동등성 미검증. |
| A21 | P3 | S05~08 기존 특수 보스 행동 재현 테스트 | NOT_RUN | S05~08 forced boundary 2,101틱씩/기하 0; 고유 행동 동등성 미검증. |
| A22 | P3 | S09~12 기존 특수 보스 행동 재현 테스트 | NOT_RUN | S09~12 forced boundary 2,101틱씩/기하 0; 고유 행동 동등성 미검증. |
| A23 | P3 | S13~16 기존 특수 보스 행동 재현 테스트 | NOT_RUN | S13~16 forced boundary 2,101틱씩/기하 0; 고유 행동 동등성 미검증. |
| A24 | P3 | D1~D7 승인 경계 7개 모두 실제 회귀 PASS | NOT_RUN | V2 회귀 10,361/550/4,295 통과; V3 S05/D1·S10/S11/D2·37/D3·S06/D5·D6 일부 68/0. D1~D7 전수 정확 동등성 미완료. |
| A25 | P3/P5 | 보스 initial/repeat/강화 alternatives 및 phase/용량/TTL/우선순위 | NOT_RUN | S08 예시 initial+repeat 합 44, phase 전환. 16 후보 보스 초기 수 실제 일치. 전체 repeat/강화/cap/TTL 미검증. |
| A26 | P3 | 전용 호위와 일반군 독립 이동·지원 범위 및 보스 회복/부활 제한 | NOT_RUN | 전용 호위/guard link 및 지원 제한 로직 작성; 링크·복귀·회복 한도 전수 미검증. |
| A27 | P4 | MB 4유형·단일 활성·대기/만료·호위 상호작용·타이머/승패 미변경 | FAIL | B1BF… 공식 정상 무공격 관찰 46 MB 예약 중 4 입장, 42 미입장. 한 기 상한 유지. 전체 4형 행동 및 정상 입장 기준 미충족. |
| A28 | P5 | 49종 일반/변형/해금·46 일반 최초 소개/3 보스 최초 및 복습 학습 게이트 | FAIL | 공식 observer 16맵 합계 missing learn ID 16 및 required group 128 누락. 보조 S01 lookahead 수정은 10,800+3,600틱 필수 그룹/ID 모두 실제 입장하였으나 아직 공식 source 미적용. |
| A29 | P5 | production 16맵·157분 시간표·명시 이벤트/반복·랜덤/시드 전개 | NOT_RUN | V2 원본과 설계표로 16맵 9420초/975이벤트 후보 생성; production 아님. 전체 자연 진행/시드 미검증. |
| A30 | P5 | 46 MB 예약, S05~16 12 분열, 정예/학습/혼성 실제 편성 | FAIL | 정적 46 MB/12 split/975 events 검사 PASS; 공식 observer 필수 MB/학습/분열 group 입장 누락 128, 16/16 FAIL. |
| A31 | P5 | 전체 맵 초기 환산셀 ±2 및 실제 공략 통로·초기 그룹 | PASS | 4.7.2 B1BF… 16 initial cells 설계 정확 일치 85/0 및 48 actual routes safety width 98/0; initial 원자 그룹 완료. |
| A32 | P5/P6 | S05~16 밀도 t*/window 기준 측정/JSON 조정/목표 통과 또는 승인된 재설계 | FAIL | B1BF… 240 fixed-center matrix 0/240 window 완료, 전 행 패배. 정상 무공격 관찰 16맵 window 실측 완료, 고정 성장 정책과 별개이며 기준 밀도 승인 미완료. |
| A33 | P5 | 16맵 보스 I/R/cap/P·초기/반복/강화 병종 수량/실제 배치 및 무보상 | NOT_RUN | B1BF… 16 normal observer 보스 정확 자연 진입 및 initial I/R 실제 추가량 전부 일치, 각 60s. 강화 alternatives/phase/cap/TTL 전수 자연 전개 및 무보상 검증 미완료. |
| A34 | P6 | baseline/신규 코인 raw/scale 대조, 실제 드롭/하트/정산/부모·자식·MB/E 보존 | NOT_RUN | B1BF… 실제 resolver raw/scale 79,536/0; 240 row coins/heal/settlement 로그와 conserved240. 실제 본체 승리/MB/분열 등 전체 보상·정산 전수 미검증. |
| A35 | P6 | 스킬·공·성·전장·진격 선·저항 및 기본 발사/GUI 기존 회귀 | NOT_RUN | V2 계약/기존 공·드롭 runner PASS, V3 독립 CombatWorld 12 checks. V3 기존 전 기능·GUI 미검증. |
| A36 | P6 | 저장/시드/재도전/16맵 진행/최종 보상·동시 파괴 및 정상 저장 보호 | NOT_RUN | 후보 Native/Headless 시작·저장·이어하기·다음(S02) 14/15 단언, 실제 Web 후보의 16 forced-stage 진입·S16 defeat/retry/final PASS. 전체 자연 진행, 동시 파괴 보호 등 미검증. |
| A37 | P6 | 생산 UI 및 Native 실제 화면/입력/보스 HUD/MB/시간·예고 가독성 | NOT_RUN | 명시적 후보 앱 Native 15/0, S01 보스 HUD 실제 스크린샷 확인. 16개 Native 제품 전체 입력/가독성 및 MB 화면 전수 미검증. |
| A38 | P7 | JSON-only T1~T10 실제 실행, 코드 해시 변경 없이 확장성 입증 | PASS | 공식 Godot 4.7.2 T1 10/0 + T2~T10 127/0, 생성 JSON 독립 및 시작/종료 source hash 일치. |
| A39 | P7 | 기준 16×3×5=240 balance raw / 80 groups 완료 및 정량 결과 | FAIL | B1BF… 공식 240/240·80/80, 240 valid/conserved, 승0/패240, 보스 진입0, window 완성0, geometry0; 실제 matrix 전수 완료이나 밸런스 불합격. |
| A40 | P6/P7 | 고밀도 겨울 실제 1,225셀급 성능·메모리·tick p95/p99 및 60Hz 적합성 | FAIL | B1BF… 공식 1225/300틱/16balls/18shots/1806events/geometry0. 병행 p95 69.588/p99 74.840ms, 자체 long worker 정리 후 p95 61.116/p99 64.894ms, 16.667ms FAIL. |
| A41 | P7 | production export, isolated PCK/공식 source 검증·fixture/자산 제외 | NOT_RUN | B1BF… isolated local candidate PCK existing assets/source V2 hash, V3 candidate/schema hash 모두 PASS 재확인. production V3 전환/정식 release는 미실시. |
| A42 | P7 | 실제 Web 제품 browser QA, 정상 입력/화면·console 오류/보스 전투 | PASS | B1BF… 4.7.2 Web release 실제 Chrome 정상 제품, 16-stage forced-boundary 동일 wasm QA PASS, console clean. 자연 전체 플레이/production 배포 아님. |
| A43 | P6/P7 | Monster Guide Live/제품 동일 코드, 벽 exit/보스 증원·속도 확인 | PASS | B1BF… Guide wall/S01 record 및 reader, 16 map UI Headless/Native, Web S01 Normal/Replay/Live PASS. 선택 속도와 실제 속도 구분, 성능 실패 별도. |
| A44 | P7 | Guide 16개 full replay 보스-entry 정확, 버전/cache·브라우저 재생·격리 pack | FAIL | B1BF… 16/16 full replay record/reader 검사 완료, 63,178,391 bytes(850MB 이내), wall 26,983.498s=7.495h(5h 초과), 16-pack browser 전수 검증 미실시. A44 FAIL. |
| A45 | P7 | 기존 및 신규 runner·검증 스크립트·CI fast check 실제 연결, 오류 없는 로컬 실행 | NOT_RUN | Windows 실행/runner 실제 연결, CI fast check 추가 후 YAML 및 Bash syntax PASS(원격 실행 미실시). A40 FAIL, 전체 runner 불완료. |
| A46 | P7 | production 실제 스테이지/전술 manifest 완성, 해시 기반 재현, 문서/README 갱신 | NOT_RUN | B1BF… actual SHA·16 initial·보상 raw/scale·975 이벤트 전개표 갱신. production 전환 및 자연 전개 불합격. |
| A47 | P7 | 요구사항별 증거와 실패 수정 재실행·git diff·최종 수치/미검증을 담은 인수 보고서 | NOT_RUN | 본 보고서는 개발 진행 증거이며 전체 인수 완료 보고서 아님. 전체 검증 후 최종 갱신 필요. |
| A48 | 사용자 QA | 사용자가 실제 사람 플레이에서 학습/전술 의미/난이도/재도전·재미 평가하여 인수 | NOT_RUN | 사람 실제 플레이 및 사용자 평가 미실시. |

## 5. 변경 목록/남은 위험

- 신규 GDScript `scripts/world/campaign_v3_{schema,data,rules,timeline,program,effects,phase,movement,attack,unit,simulation}.gd`, `docs/arkanoid_campaign_v3.schema.json`, `tools/generate_campaign_v3_schema.py`, `tools/convert_campaign_v2.py`, `tools/build_campaign_v3_candidate.py`, `tools/build_campaign_v3_test_fixtures.py`, `tools/verify_campaign_v3_foundation.ps1`, `tests/campaign_v3_{schema,behavior,world,boss_fixture,combat_fixture,candidate,data_only,stress}_runner.gd`.
- 초기 기존 코드 변경 2개: 명시적 V3 시작 연결 및 선택적 공유 질의 경로. 이후 Guide 2개/앱 진입 1개 추가(아래 최신 근거). 사용자 기존 데이터 및 V2 생산 경로 변경 없음. 실제 candidate hash 목록은 해당 run 디렉터리에 기록.
- 설계표에서 확정하지 않은 MB HP 범위 중간값·지원/병종 수·시간표 후보 구성/경로 구현값을 시험값으로 사용. F01~F10 개별 공략, 고유 보스 D1~D7, 학습/MB/split 전수, 정확한 raw 경제/밀도, 저장 및 Guide 기능은 더 검증하고 조정해야 한다.
- 1,225셀 성능 불합격이 해결되기 전에 240건 생산 밸런스/제품 release 완료 처리 금지. 모든 raw result 및 목표 대조 저장 필요. 사용자 승인된 이전 규칙 유지.
- 사용자 실제 플레이/Web 제품/Guide 16 full replay/240매트릭스는 완료되지 않았다. Guide Native smoke는 통과했으나 제품 Native 및 전체 인수 아님. 전체 인수 승인 전 생산 V3 전환/배포 금지.


## 6. 최신 P6 실측 (2026-12-19, 08:50 KST 기준)

실제 실행 폴더 `C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078`. 실행은 `FINISHED_FOUNDATION_ONLY`, full acceptance false. P5 기록은 비교 기준으로 보존한다.

| 체크 | 판정 | 초 | exit | 엔진 오류 |
|---|---|---:|---:|---|
| baseline_version_hash | PASS | — | — | — |
| v2_generate | PASS | 0.902 | 0 | false |
| v2_import | PASS | 7.569 | 0 | false |
| v2_startup | PASS | 1.784 | 0 | false |
| v2_contract | PASS | 11.963 | 0 | false |
| v2_combat_integration | PASS | 50.190 | 0 | false |
| v2_drop_economy | PASS | 28.704 | 0 | false |
| v3_v2_migration | PASS | 0.850 | 0 | false |
| v3_schema_foundation | PASS | 18.531 | 0 | false |
| v3_behavior_foundation | PASS | 0.647 | 0 | false |
| v3_world_fixture | PASS | 38.876 | 0 | false |
| v3_combat_fixture | PASS | 2.141 | 0 | false |
| v3_boss_fixture | PASS | 15.944 | 0 | false |
| v3_legacy_edge | PASS | 9.761 | 0 | false |
| v3_candidate_compile | PASS | 0.829 | 0 | false |
| v3_candidate_smoke | PASS | 31.122 | 0 | false |
| v3_guide_wall | PASS | 19.623 | 0 | false |
| v3_guide_s01_record | PASS | 107.176 | 0 | false |
| v3_guide_s01_verify | PASS | 15.212 | 0 | false |
| v3_guide_ui_headless | PASS | 42.786 | 0 | false |
| v3_guide_ui_native | PASS | 22.231 | 0 | false |
| v3_balance_pilot | PASS | 59.171 | 0 | false |
| v3_test_fixtures | PASS | 0.713 | 0 | false |
| v3_t1_fixture | PASS | 1.416 | 0 | false |
| v3_t2_t10_suite | PASS | 5.757 | 0 | false |
| v3_motion_equivalence | PASS | 30.467 | 0 | false |
| v3_stress_1225 | FAIL | 28.163 | 1 | false |
| v3_matrix_snapshot_import | PASS | 9.685 | 0 | false |
| v3_prior_matrix_superseded | NOT_RUN | — | — | — |
| v3_matrix_full | RUNNING | — | — | — |

실제 실행 명령은 해당 `checks.json` commands 및 다음 로그와 일치한다.

```text
baseline_version_hash: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --version
v2_generate: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/generate_campaign.gd
v2_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
v2_startup: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit-after 10
v2_contract: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v2_runner.gd
v2_combat_integration: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/combat_integration_runner.gd
v2_drop_economy: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/drop_economy_runner.gd
v3_v2_migration: C:\Users\user\AppData\Local\Programs\Python\Python311\python.exe tools/convert_campaign_v2.py --source C:\GPT-Workspace\arkanoid\build\campaign_v3\p0_20261218_235413_522\campaign_v2_legacy.json --fixture C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v2_migrated.json --report C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\migration_diff.json
v3_schema_foundation: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_schema_runner.gd -- --migrated C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v2_migrated.json
v3_behavior_foundation: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_behavior_runner.gd
v3_world_fixture: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_world_runner.gd
v3_combat_fixture: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_combat_fixture_runner.gd
v3_boss_fixture: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_boss_fixture_runner.gd -- --migrated C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v2_migrated.json
v3_legacy_edge: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_legacy_edge_runner.gd -- --migrated C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v2_migrated.json
v3_candidate_compile: C:\Users\user\AppData\Local\Programs\Python\Python311\python.exe tools/build_campaign_v3_candidate.py --source C:\GPT-Workspace\arkanoid\build\campaign_v3\p0_20261218_235413_522\campaign_v2_legacy.json --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_design_candidate.json --manifest C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\candidate_manifest.json
v3_candidate_smoke: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_candidate_runner.gd -- --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_design_candidate.json
v3_guide_wall: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_guide_wall_runner.gd -- --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_design_candidate.json
v3_guide_s01_record: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/ui/monster_guide_v3_record.gd -- C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\guide_replays\stage-01.bin 1 --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_design_candidate.json
v3_guide_s01_verify: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/monster_guide_v3_replay_runner.gd -- C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\guide_replays\stage-01.bin 1 --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_design_candidate.json
v3_guide_ui_headless: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . res://tests/ui/monster_guide.tscn -- --monster-guide-v3-data=C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_design_candidate.json --monster-guide-replay-dir=C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\guide_replays --monster-guide-v3-smoke
v3_guide_ui_native: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --path . res://tests/ui/monster_guide.tscn -- --monster-guide-v3-data=C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_design_candidate.json --monster-guide-replay-dir=C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\guide_replays --monster-guide-v3-smoke --monster-guide-v3-capture=C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\guide_native.png
v3_balance_pilot: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_balance_matrix_runner.gd -- --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_design_candidate.json --output C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\matrix_pilot --pilot
v3_test_fixtures: C:\Users\user\AppData\Local\Programs\Python\Python311\python.exe tools/build_campaign_v3_test_fixtures.py --example docs/arkanoid_campaign_v3.example.json --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_design_candidate.json --t1 C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_t1_fixture.json --stress C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_1225_stress_fixture.json --suite-dir C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\data_only_suite
v3_t1_fixture: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_data_only_runner.gd -- --t1 C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_t1_fixture.json
v3_t2_t10_suite: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_data_only_suite_runner.gd -- --suite C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\data_only_suite
v3_motion_equivalence: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_motion_equivalence_runner.gd -- --stress C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_1225_stress_fixture.json
v3_stress_1225: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_stress_runner.gd -- --stress C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\campaign_v3_1225_stress_fixture.json --metrics C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\stress_metrics.json
v3_matrix_snapshot_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\matrix_project --import
v3_matrix_full: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\matrix_project --script res://tests/campaign_v3_balance_matrix_runner.gd -- --candidate C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\matrix_project\matrix_candidate.json --output C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\matrix_full
```

- V3 legacy edge 68/0: D3 세번째 피격 즉시 노출·같은 tick 연속 hit 및 노출 중 카운트 금지, S07/S12 barrier 종류별 break, S11 guard 이동체 기준 out-and-back과 실제 복귀. S11 max_offset=239.883056640625px, barrier=103.6 restored. 모든 D1~D7 동등성 통과로 과대해석 금지.
- 1225 실제 부하 300 ticks, min=1225, units=1225, balls=16/projectiles=18, events=1806, 기하 위반=0, p50=65.869ms, p95=85.176ms, p99=91.069ms, 입장=525.343ms, peak static 100742008bytes. 목표 16.667ms에 실패(exit 1). source hash 시작/종료 같음. Linux 보조 측정은 공식 Windows 값에 합산하지 않는다.
- S01 Guide 실제 record 전체 10800/10800 ticks, 2701 frames, 1,534,317 bytes, 557 exits, elapsed 99.35s. 실제 replay 검증 13,511/0, V2/MGR3 형식 및 wrong source hash 거부. Native 실제 화면 `guide_native.png` 확인. 스냅샷 단계에서는 테스트 smoke의 상태 텍스트가 갱신되지 않아 화면과 시계 표시가 다름을 확인하여 P7 smoke에서 상태 갱신·실제 speed loop를 추가. 전체 replay 16개 및 Web 아직 확인하지 않음.
- 설계 기반 수정 가능한 JSON 후보 `docs/arkanoid_campaign_v3.candidate.json` 실파일 3,058,004 bytes(phase6 컴파일 결과 복사), 데이터 SHA-256 `F5D7C657A07D598283C05BB23B20C0CDF280CF0C12B4807E3DF00A5E39C801C7` (검증용 example과 다름). `meta.profile=fixture`, `qa.allow_production=false`, 기본 제품은 V2 유지.
- 밸런스 P5 raw 12건(12패, 0승, 4/80그룹, invalid=0) 보존: `C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083015_611\matrix_full\state.json` = SUPERSEDED_PARTIAL; source/data 변경으로 최신 실행과 합치지 않음.
- 최신 실제 240건: PID 23928, manifest `E81E86BBF2B06BFF7E1D656861A5AB02A76455C4AFE300787E86B24FA70B6AB5`, `matrix_full/state.json` {"censored":0,"data_sha256":"f5d7c657a07d598283c05bb23b20c0cdf280cf0c12b4807e3df00a5e39c801c7","defeats":3,"expected_groups":80,"expected_rows":240,"groups":1,"invalid":0,"mode":"full","rows":3,"status":"RUNNING","wins":0}. 실제 raw rows만 확인하며 240건 완료 아님.

## 7. P7 후보 제품 및 장기간 검증 진행 중

- `scripts/main.gd` 명시적인 후보 시작 인자 `--campaign-v3-data=res://docs/arkanoid_campaign_v3.candidate.json`, 각 source hash로 저장/설정 이름 분리, 시작/이어하기/다음 맵/재도전 전투 공통 V3 entry. 일반 V2 옵션 없는 경로 유지. 명시적 후보 앱 연결은 작성 후 실제 Windows 검사 진행 중이며 성공 여부 아직 미확정.
- `tests/campaign_v3_product_runner.gd`: 실제 앱에서 신규/저장/이어하기/초기 90틱/보스 진입(강제 경계)/실제 hit/정산/다음 맵 검사. `tools/verify_campaign_v3_replays.ps1`: 모든 16맵 full normal tick 기록 및 exact hash/frame 검증, 총 5시간/850MB 기준을 별도 판정하고 raw 로그 보존. P7 verifier PID 14516 시작, 기초 core unchanged hash 대조 후 import/기존 V2 regression/제품 Native/Guide/격리 Web local export+PCK/실제 browser 실행하도록 작성. 진행 중 또는 실행하지 못한 사례를 PASS로 표시하지 않음.
- 별도 Web export는 로컬 격리 복제에만 수행한다. 사용자의 실제 생산 V2 파일 및 기본 export preset 변경 없음. 생산 배포·Git staging/commit/push/branch 전환 없음.


## 8. P7–P10 제품·Guide·Web 실제 수정/재실행 (2026-12-19 09:06 KST 기준)

아래 실행은 동일한 phase6 후보 게임 데이터/공통 전투 코어 SHA(`F5D7C657A07D598283C05BB23B20C0CDF280CF0C12B4807E3DF00A5E39C801C7`)이다. 앱 진입·Guide UI·runner의 변경은 독립 해시로 검증했다. P0 원본/기본 V2/production preset 유지.

### `foundation_20261219_085034_448` — FINISHED_FOUNDATION_ONLY

| 검사 | 판정 | 초 | exit | 비고 |
|---|---|---:|---:|---|
| baseline_version_hash | PASS | — | — |  |
| v3_product_import | PASS | 7.637 | 0 |  |
| v2_startup | PASS | 1.761 | 0 |  |
| v2_contract | PASS | 12.049 | 0 |  |
| v2_combat_integration | PASS | 50.914 | 0 |  |
| v2_drop_economy | PASS | 28.613 | 0 |  |
| v3_product_headless | PASS | 9.363 | 0 |  |
| v3_product_native | PASS | 5.442 | 0 |  |
| v3_guide_ui_headless | PASS | 43.796 | 0 |  |
| v3_guide_ui_native | PASS | 22.525 | 0 |  |
| v3_replay_snapshot_import | PASS | 9.781 | 0 |  |
| v3_guide_full | RUNNING | — | — |  |
| v3_candidate_export_import | PASS | 10.557 | 0 |  |
| v3_candidate_local_export | FAIL | 5.631 | 1 |  |
| v3_web_qa_import | PASS | 7.363 | 0 |  |
| v3_web_qa_export | FAIL | 5.731 | 1 |  |

실제 명령:
```text
v3_product_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --import
v2_startup: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --quit-after 10
v2_contract: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v2_runner.gd
v2_combat_integration: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/combat_integration_runner.gd
v2_drop_economy: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/drop_economy_runner.gd
v3_product_headless: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/campaign_v3_product_runner.gd -- --campaign-v3-data=C:\GPT-Workspace\arkanoid\docs\arkanoid_campaign_v3.candidate.json
v3_product_native: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --path . --script res://tests/campaign_v3_product_runner.gd -- --campaign-v3-data=C:\GPT-Workspace\arkanoid\docs\arkanoid_campaign_v3.candidate.json --capture=C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\product_native.png
v3_guide_ui_headless: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path . res://tests/ui/monster_guide.tscn -- --monster-guide-v3-data=C:\GPT-Workspace\arkanoid\docs\arkanoid_campaign_v3.candidate.json --monster-guide-replay-dir=C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\guide_replays --monster-guide-v3-smoke
v3_guide_ui_native: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --path . res://tests/ui/monster_guide.tscn -- --monster-guide-v3-data=C:\GPT-Workspace\arkanoid\docs\arkanoid_campaign_v3.candidate.json --monster-guide-replay-dir=C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\guide_replays --monster-guide-v3-smoke --monster-guide-v3-capture=C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\guide_native.png
v3_replay_snapshot_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\replay_project --import
v3_guide_full: C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\replay_project\tools\verify_campaign_v3_replays.ps1 -Godot "C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" -Snapshot C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\replay_project -Output C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\guide_full -Data C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\replay_project\docs\arkanoid_campaign_v3.candidate.json -Manifest C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\replay_source_hashes.json
v3_candidate_export_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\web_probe_project --import
v3_candidate_local_export: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\web_probe_project --export-release Web C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\candidate_local_export\index.html
v3_web_qa_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\web_probe_project --import
v3_web_qa_export: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\web_probe_project --export-release Web C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085034_448\web_probe_project\build\combat_rework\20261219_085034_448\campaign_web\index.html
```

### `foundation_20261219_085643_005` — FINISHED_FOUNDATION_ONLY

| 검사 | 판정 | 초 | exit | 비고 |
|---|---|---:|---:|---|
| baseline_version_hash | PASS | — | — |  |
| web_templates | PASS | — | — |  |
| v3_candidate_export_import | PASS | 10.701 | 0 |  |
| v3_candidate_local_export | PASS | 9.054 | 0 |  |
| v3_candidate_pack_existing_assets | PASS | 0.682 | 0 |  |
| v3_candidate_pack_hash | PASS | 0.474 | 0 |  |
| v3_web_product_browser | PASS | 38.276 | 0 |  |
| v3_web_qa_import | PASS | 7.838 | 0 |  |
| v3_web_qa_export | PASS | 8.775 | 0 |  |
| v3_web_same_wasm | PASS | — | — |  |
| v3_web_campaign_browser | FAIL | 50.689 | 1 |  |
| v3_guide_web_import | PASS | 10.177 | 0 |  |
| v3_guide_web_s01_export | PASS | 9.588 | 0 |  |
| v3_guide_browser_normal | FAIL | 15.349 | 1 |  |
| v3_guide_browser_replay | FAIL | 14.489 | 1 |  |
| v3_guide_browser_live | FAIL | 65.778 | 1 |  |

실제 명령:
```text
v3_candidate_export_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project --import
v3_candidate_local_export: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project --export-release Web C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project\build\web_v5\index.html
v3_candidate_pack_existing_assets: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\pack_probe --script res://check_pack.gd -- C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project\build\web_v5\index.pck
v3_candidate_pack_hash: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\pack_probe --script res://check_v3.gd -- C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project\build\web_v5\index.pck f5d7c657a07d598283c05bb23b20c0cdf280cf0c12b4807e3df00a5e39c801c7 8a7b75c64dfe8c4658040d129067def8cbb19698c7b90013a7af49caf971c1fb
v3_web_product_browser: C:\Program Files\nodejs\node.exe C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project\tools\v3_web_product_qa.mjs
v3_web_qa_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project --import
v3_web_qa_export: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project --export-release Web C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project\build\combat_rework\20261219_085643_005\campaign_web\index.html
v3_web_campaign_browser: C:\Program Files\nodejs\node.exe C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\web_probe_project\tools\web_qa.mjs
v3_guide_web_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_web_project --import
v3_guide_web_s01_export: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_web_project --export-release Web C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_web_s01_export\index.html
v3_guide_browser_normal: C:\Program Files\nodejs\node.exe C:\GPT-Workspace\arkanoid\tools\ui\monster_guide_v3_browser.mjs C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_web_s01_export C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_browser_normal local normal
v3_guide_browser_replay: C:\Program Files\nodejs\node.exe C:\GPT-Workspace\arkanoid\tools\ui\monster_guide_v3_browser.mjs C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_web_s01_export C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_browser_replay local replay
v3_guide_browser_live: C:\Program Files\nodejs\node.exe C:\GPT-Workspace\arkanoid\tools\ui\monster_guide_v3_browser.mjs C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_web_s01_export C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_browser_live local live
```

### `foundation_20261219_090203_762` — BLOCKED

| 검사 | 판정 | 초 | exit | 비고 |
|---|---|---:|---:|---|
| baseline_version_hash | PASS | — | — |  |
| web_templates | PASS | — | — |  |
| verification_blocker | FAIL | — | — | Unexpected child process; refuse to stop |

실제 명령:
```text

```

### `foundation_20261219_090307_447` — FINISHED_FOUNDATION_ONLY

| 검사 | 판정 | 초 | exit | 비고 |
|---|---|---:|---:|---|
| baseline_version_hash | PASS | — | — |  |
| web_templates | PASS | — | — |  |
| v3_guide_worker_start_diagnosis | FAIL | — | — | Prior worker did not create S01 data; preserve raw state and restart corrected argument binding and progress polling |
| v3_replay_snapshot_import | PASS | 10.208 | 0 |  |
| v3_guide_full | RUNNING | — | — |  |
| v3_web_qa_import_utf8 | PASS | 10.930 | 0 |  |
| v3_web_qa_export_utf8 | PASS | 8.989 | 0 |  |
| v3_web_same_wasm | PASS | — | — |  |
| v3_web_campaign_browser_utf8 | PASS | 51.943 | 0 |  |
| v3_guide_browser_normal_retry | PASS | 20.447 | 0 |  |
| v3_guide_browser_replay_retry | PASS | 19.761 | 0 |  |
| v3_guide_browser_live_retry | PASS | 72.482 | 0 |  |

실제 명령:
```text
v3_replay_snapshot_import: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\replay_project --import
v3_guide_full: C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\replay_project\tools\verify_campaign_v3_replays.ps1 -Godot "C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" -Snapshot C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\replay_project -Output C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\guide_full -Data C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\replay_project\docs\arkanoid_campaign_v3.candidate.json -Manifest C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\replay_source_hashes.json
v3_web_qa_import_utf8: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\web_qa_utf8_project --import
v3_web_qa_export_utf8: C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe --headless --path C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\web_qa_utf8_project --export-release Web C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\web_qa_utf8_project\build\combat_rework\20261219_090307_447\campaign_web\index.html
v3_web_campaign_browser_utf8: C:\Program Files\nodejs\node.exe C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\web_qa_utf8_project\tools\web_qa.mjs
v3_guide_browser_normal_retry: C:\Program Files\nodejs\node.exe C:\GPT-Workspace\arkanoid\tools\ui\monster_guide_v3_browser.mjs C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_web_s01_export C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\guide_browser_normal local normal
v3_guide_browser_replay_retry: C:\Program Files\nodejs\node.exe C:\GPT-Workspace\arkanoid\tools\ui\monster_guide_v3_browser.mjs C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_web_s01_export C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\guide_browser_replay local replay
v3_guide_browser_live_retry: C:\Program Files\nodejs\node.exe C:\GPT-Workspace\arkanoid\tools\ui\monster_guide_v3_browser.mjs C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_085643_005\guide_web_s01_export C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\guide_browser_live local live
```


### 결과 해석 / 오류 수정

- P7 후보 실제 앱: Headless 14/0, Native 15/0 (AMD Radeon Compatibility). 새 게임, 실제 90틱, 저장/이어하기 seed, forced boss 경계, 실제 본체 hit, 정산, S02, Native screenshot 확인. V2 실제 regression 10,361/550/4,295 재통과. Guide Headless/Native 16개 맵 60틱 선택 및 모든 8개 실제 speed accumulator, S01 자연 2700틱 68 wall exits, boss adds. 이전 Guide Native 화면에서 stale status 발견 → 갱신 및 Live 선택 표시 수정 후 재실행 PASS.
- P7 Web export FAIL: 격리 APPDATA에 Godot 4.7.2 Web template 두 zip 부재. P8 기존 설치 파일만 격리 폴더에 복제·해시 검사 → 실제 release export, PCK 기존 자산 검사, V3 JSON/schema SHA 검사 PASS. 로컬 Chrome 159.0.8154.108 실제 제품 keyboard title/menu/new game, pause/resume/IndexedDB hash-isolated save/refresh-continue, console clean 11/0. 배포하지 않음.
- P8 Web 16-stage forced-boundary QA 64 중 2 browser assertion FAIL. 4개 boss HUD 비교 Korean literal이 PowerShell 5.1 ANSI Get-Content에서 변형(`경과 시간` → 깨진 문자열) 확인. 테스트 조건 완화 없이 원본 UTF-8 읽기·복제 변경 후 P10 export 및 wasm 동일 해시 PASS, 실제 browser 64/0, console clean. S01/08/09/16 normal/boss/warning/shot/60min HUD/Stage16 defeat/retry/final result 캡처. 이는 자연 전체 전투 시간/난이도 검사가 아님.
- P8 S01 Web Guide 실제 정상/Replay/Live assertions 및 화면 결과 생성되었지만 Chrome Windows profile 정리 EPERM로 exit!=0(FAIL). child close 대기 및 자체 profile rm retry만 수정, P10 같은 pack 실제 재실행 3모드 모두 PASS. P8 관찰된 32x selected에서 replay actual speed 29.636x, Live actual speed 0.507x, Live actual render 9.609fps; 설정과 실제 속도를 구분. P10 actual 측정은 각 `guide_browser_*/report.json`에 저장. S01만 포함된 guide pack이며 16-pack으로 간주하지 않음.
- 장시간 Guide 첫 worker PID 25096: `$Args` PowerShell 예약 변수 사용으로 Godot child command line에 인자가 없음을 실제 process diagnosis로 확인. P9 안전 검사에서 conhost를 일반 child로 발견하여 BLOCKED/중단하지 않음. P10 정확한 자체 worker와 engine child만 확인하여 중단하고 기존 state `FAILED_START_SUPERSEDED` 보존, 예약 변수명/명시 argument binding/child progress 업데이트 수정, immutable snapshot import PASS. 새 PID 7976, 현재 state `C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_090307_447\guide_full\state.json`: {"status":"RUNNING","stage":1,"step":"verify","verified":0,"partial_bytes":1534317,"wall_seconds":149.4658371,"source_manifest_sha256":"3CEA31138D4A110194B7989CD1D5CEA716BC8D622CE172AD5DA64EE6D13C9CED"}. 진행 중이며 16개 full replay 미완료.
- 실제 balance 최신 `C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\matrix_full\state.json`: {"censored":0,"data_sha256":"f5d7c657a07d598283c05bb23b20c0cdf280cf0c12b4807e3df00a5e39c801c7","defeats":21,"expected_groups":80,"expected_rows":240,"groups":7,"invalid":0,"mode":"full","rows":21,"status":"RUNNING","wins":0}. S01의 5정책×3시드 15/15 패배, 세 seed 전부 t*=46.1538% (window 불완전, 설계 목표 평균 36% 15초 window와 직접 비교 불가), none 평균 7,582.333틱/38 coins, 다른 4정책 평균 동일 ticks/18 coins(공격 1랭크 가격20), 실제 initial 104셀. 아직 stage16 및 240/80 완료 아님. 발견한 부족: V3 설계 §10의 96px lane 동시 근접 공격 예고 1기 제한 누락 → 별도 Linux 보조 후보에 일반 행동/JSON lane-config 추가하여 검증 중, 원격 공식 후보 source에는 아직 적용하지 않음. 기존 피해/주기/성 HP 변경 없이 원인 수정 시도. 반영 시에는 이전 matrix/guide 결과를 별도 hash로 유지하고 재검증해야 함.
- 후보 전개표 `docs/ARKANOID_CAMPAIGN_V3_CONTENT_MANIFEST.md` 및 `C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_083910_078\resolved_stage_manifest.json` 생성/읽기 재검증: 16맵, 975 이벤트, 342 고유 편성, 599,331 bytes. Windows CRLF candidate exact SHA 확인. 실측 초기 셀과 보스 I, 예약·설계 값 별도 표시. README 후보 실행·해시별 저장·MGR3 replay 안내 추가. Workflow에 V3 candidate fast 체크를 분리 연결, YAML parse 및 Bash syntax PASS. 기존 V2 deployment 경로와 V2 재생 캐시 유지. 실제 원격 CI 미실행, production 변경 없음.

**현재 인수 전체 미완료.** A40 60Hz 실패, A39 240건 실행 완료/밸런스 FAIL, A44 16개 full record 집계 오류로 중단, A46 production 전환 미실시, 다수 실제 전수 행동·통로·학습·경제 미검증, 사용자 플레이 A48 미실시. 개발 완료율 산정은 A01~A48 기준 그대로 유지. 위 로그는 확인된 현재 source에 대해서만 유효하며 향후 게임 소스 변경 시 재실행 필요. Git stage/commit/push/deploy/branch 전환 없음.

## P7 후속 — 공식 240건 전수 결과 및 replay 집계 오류

- 공식 후보 SHA-256 `F5D7C657A07D598283C05BB23B20C0CDF280CF0C12B4807E3DF00A5E39C801C7`, Godot 4.7.2, 독립 immutable source manifest `E81E86BBF2B06BFF7E1D656861A5AB02A76455C4AFE300787E86B24FA70B6AB5`. `build/campaign_v3/foundation_20261219_083910_078/matrix_full/{state.json,raw.ndjson,groups.ndjson}` 실파일 전수 readback. 240 raw / 80 groups, 240 valid, 240 defeats, 0 wins / censored / invalid, 모든 row 환산셀 보존 true, geometry violations 0. 규정된 fixed-center/zero budget/3 seed/5 policy 유지. 결과는 **A39 FAIL** (실행 완료와 합격 분리); 240 모두 보스 진입 전 성 HP 0, 밀도 관측 창 완료 0. 통과 수 5/48은 그대로, FAIL 2, NOT_RUN 41. 해당 표는 위 SHA 후보에 대한 검증판이다.

| Stage | 건수 | 최소 ticks | 최대 ticks | 평균 ticks(반올림) | 평균 획득 후 coin(반올림) | 보스 진입 | 관측창 완료 |
|---|---:|---:|---:|---:|---:|---:|---:|
| S01 | 15 | 7498 | 7725 | 7582 | 22 | 0 | 0 |
| S02 | 15 | 3977 | 4141 | 4032 | 11 | 0 | 0 |
| S03 | 15 | 2736 | 2854 | 2780 | 21 | 0 | 0 |
| S04 | 15 | 2178 | 2178 | 2178 | 20 | 0 | 0 |
| S05 | 15 | 2141 | 2141 | 2141 | 23 | 0 | 0 |
| S06 | 15 | 2827 | 2979 | 2886 | 20 | 0 | 0 |
| S07 | 15 | 1867 | 1867 | 1867 | 21 | 0 | 0 |
| S08 | 15 | 1998 | 1998 | 1998 | 21 | 0 | 0 |
| S09 | 15 | 2283 | 2283 | 2283 | 17 | 0 | 0 |
| S10 | 15 | 1938 | 2043 | 1977 | 18 | 0 | 0 |
| S11 | 15 | 1951 | 2001 | 1968 | 9 | 0 | 0 |
| S12 | 15 | 1698 | 1698 | 1698 | 11 | 0 | 0 |
| S13 | 15 | 2025 | 2025 | 2025 | 20 | 0 | 0 |
| S14 | 15 | 1855 | 1964 | 1880 | 19 | 0 | 0 |
| S15 | 15 | 1635 | 1635 | 1635 | 8 | 0 | 0 |
| S16 | 15 | 1800 | 1800 | 1800 | 16 | 0 | 0 |

- `foundation_20261219_090307_447/guide_full`: S01 실제 기록 및 reader 검증 13,511/0, 2,701 frames, 557 exits 성공. Worker의 ordered dictionary `Measure-Object -Property bytes`가 PS5.1에서 예외를 발생시키고 catch 내부 동일 집계에서 재실패하여 stale `RUNNING` 상태임을 stderr 및 worker_error.txt로 확인. S01 증거 보존. 직접 dictionary index를 사용하는 64bit 합산으로 수정. 아직 전수 기록 재실행 미완료이며 16개 PASS로 간주하지 않음.

## P7 후속 개발 — 96px 예고 제한 및 이동 최적화 (재검증 진행 중)

- 변경: arena JSON `melee_windup_limit`(lane_px=96,max_windups=1), 일반/증원 melee attack 시작 전 lane 예약, 보스 본체 제외, 완료·정지/사망/Guide exit/보스 전환/reset에서 해제. 기존 공격 피해·주기·성 HP 변경 없음. schema와 candidate compiler, attack/simulation/unit/movement 및 실제 lane 전용 runner 수정. JSON fixture/example은 제한 필드가 없을 때 이전 동작 유지.
- 이동 최적화: 단일 직진 `advance → at_front_limit`로 증명된 32px 정렬 column fast path에서만 경로 속도 계산 및 정적 역할·사거리 캐시. 복잡 경로/대시/넉백/호위는 generic sweep 유지. Linux Godot 4.8 보조 환경: 150틱·1,225셀 실제 fast/generic 비교 453/0, lane 4200틱 실제 11/0(693 waits, peak windup 1, 피해 46.944, geometry 0). Stress 300틱·1,225셀·공16·탄18·events1806, p50 23.485/p95 35.012/p99 43.716ms, 여전히 60Hz FAIL. 이는 Windows 4.7.2 수치가 아니다.
- 실제 V2 공식 보고서의 동일 240행 고정 중앙조준・0코인 독립 스테이지 결과: S01 15/15 승, S02–16 225패. V3 이전 240행 모두 패배는 사람의 정상 조준/스킬/누적 성장 결과와 다르지만 기존 S01 기준 악화를 확인. 고정 파라미터 보조 실험 S01 speed 6.6px/s(기준 8.8) seed1234 none 8,111틱 패배/coin38, 밀도 관측창 완성, t*=46.15%; 합격 아님. 실험값은 실제 candidate에 반영하지 않음.
- 실제 Windows 재실행 PID 24852, `build/campaign_v3/foundation_20261219_134222_813`. 예정 공식 SHA `0736E1F0F76B90BA85EC22254FE625DCE7071B6D61D7D24A77473B08991D87C6`는 보조 compiler CRLF 해시; 실제 compile 및 lane PASS 이후 기존 F5D7… candidate 백업 후 설치를 검증 스크립트에 구성. 스크립트는 이전 240/80 기록을 변경 없이 보존하고 변경 후보 별도 240 및 16개 Guide 기록을 수행. 이전 A38/A42/A43의 결과를 새 입력으로 자동 재사용하지 않는다. 다음 공식 로그로 표 갱신 필요.

- **실제 Windows 4.7.2 13:45 후속 설치 검증**: `v3_candidate_compile`, `v3_melee_lane` PASS(11/0, 4200ticks, 693 waits, damage46.944, lane peak1), `v3_candidate_install` PASS 실제 SHA `0736E1F0F76B90BA85EC22254FE625DCE7071B6D61D7D24A77473B08991D87C6`, 3,058,368 bytes. 이전 후보 `previous_candidate.json` 별도 저장. V2 source+P0 archive+HEAD 체크/생성/시작/contract/combat/drop 모두 PASS. V3 schema/behavior/world/combat/16boss/legacy edge 모두 PASS, 최신 product Headless/Native PASS, 16맵 실제 85/0 opening/boss-initial/smoke, manifest 46MB/12split/46learn/9420s. 겨울 600틱 후보 probe p50=31.601/p95=42.911/p99=45.840ms, 최고838셀. 1225 공식 stress 결과는 별도 진행 중. 이전 240 결과와 새 데이터 결과를 합치지 않음.

## 후속 공식 검증 완료 및 두 번째 보정 후보

- P7 재실행 `build/campaign_v3/foundation_20261219_134222_813` 종료 `FINISHED_FOUNDATION_ONLY`. F5D7…→0736… 공식 4.7.2 1,225셀 300틱 p50 65.869→51.700ms, p95 85.176→65.775ms(22.78% 개선), p99 91.069→69.877ms. 실제 1225기·공16·적탄18·events1806·geometry0, 입장398.057ms, sampled static memory101,210,186 bytes; **60Hz FAIL 유지**. Native/Headless 제품, Guide wall, S01 full record/read and 16 맵 UI, T1/T2~10, motion equivalence 모두 PASS. Source와 데이터 해시는 해당 run checks.json/candidate_hashes.json 참조. 0736… pilot S01 seed1234 none 7,590틱 패배, t*=46.154%, window 불완전, 627 waits; 이전 F5D7… 7,524틱 대비 미미한 개선, 승리 및 밀도 목표 아님. 0736… source manifest `9946E32CBFDF6C7D87C4B666E3272EABEDC6856566B886233183B51C7C84F358` 새 240 및 Guide 전수 작업 시작. Guide worker 직접 index 합산 수정 후 S01 검증 PASS 상태 진행을 실제 관찰(2개 이상의 녹화 진행 확인). 이전 완료 240/80은 별도 보존하며 새 결과로 세지 않음.

- 추가 발견/수정 (현 Windows 재검증 PID11252, `build/campaign_v3/foundation_20261219_135741_425`):
  - 일반 반복 예약이 동일 admission group의 필수 learn 예약을 pending cap으로 거절하는 문제: 고우선순위가 더 낮은 `wait_then_expire` 예약만 `priority_preempted` 이유로 만료시킴, 기존 필수 예약은 강제 취소 금지, TTL 경계·공간/soft cap 유지. 보조 4.8 실제 예약 컨트롤러 11/0. 관찰 runner `tests/campaign_v3_all_maps_observer_runner.gd`는 **실제 normal 규칙・무공격・비종료 피해 sink**, 시간 점프 0, Guide wall exit 사용 금지. S01 10,800+3,600틱 관찰에서는 0736… 원본 편성에서 필수 `learn_0034`/`learn_0071` center 및 MB escort 만료, `learn_0071` pending_cap, 보스初24/추가12, missing learned 02; 개발 보조 실험이며 240 승패에 합치지 않음.
  - compiler 첫 명시 학습에서 신규 ID가 일반 filler까지 차지하는 문제: 기존 학습된 ID만 filler 재선택, 지정 2개 표적+14기 기존군(16셀, 2행). 신규 지원/사수/돌격의 전용 경로 유지, 특정 ID의 고유 HP·피해·주기 변경 없음. 초기 16맵 셀/일반전 9420초/975 이벤트/46 MB/12 split/46 intro 예약 유지. 보조 관찰에서 learn_0034는 입장했지만 learn_0071/MB leader/escort 여전히 만료; 정상 입장 문제 해결 완료 아님.
  - V3 명세 §10 경제식 누락 수정: V2 primary layout raw W_old와 V3 실제 전개 all-killed raw W_new (일반·E·MB, split parent 및 두 children 한 번씩)를 독립 합산, `scale_new=round(scale_old×W_old/W_new,4)`. 기존 성/공/skill/보상 지급 규칙 변경 없음. raw/scale 계산은 실제 드롭/승률 보장 아님. 보조 Godot 4.8 런타임 resolver 독립 검사 79,536/0, 506/975 events 31 explicit learn, 12 split; S01 426→920 raw, 1.2676→0.5870; S16 12097→47266 raw, 2.0336→0.5205. V2 report baseline raw 값과 일치 확인. 새 후보 예상 SHA `729F83585797B186D157D10A4C81CED6E9E347A5F84413CBE5FC951897893D77` (Linux CRLF compiler output, 공식 compile/install 전에는 미확정).
  - interval next due 캐시, unit-reference state list 및 변화 없는 위치의 state geometry cache; source snapshot 조건/효과/공격 시계 유지. 보조 4.8 schema 980/0, behavior64/0, boss113/0, legacy68/0, T1 10/0, T2~10 127/0, candidate85/0, lane11/0, queue11/0, 동일 1225셀/150tick fast/generic 453/0. 동일 부하 1,225 cells/300ticks/16 balls/18 projectiles/1806 events/geometry0 보조 p50 18.700,p95 26.854,p99 30.642ms (동시 보조 lane 실행, 60Hz FAIL). 별도 직전 단독 보조 17.881/22.724/27.994ms도 목표 미달. Windows 수치가 아니다.
  - `tools/verify_campaign_v3_foundation.ps1` 동일 승인 launcher로 실행, P12: 공식 V2/V3 회귀 + priority/economy + candidate install/readback + Native/Guide + stress/pilot; 검증된 복제본 독립 240 행, 16 Guide record, 16 normal observer; 별도 로컬 Web 제품 export / PCK 격리·hash / 실제 브라우저 16-stage QA / S01 Guide browser. 이전 source의 process identity 확인 후 자체 run만 중단·partial 보존하도록 구성. 배포하지 않음.

**인수 판정 주의:** 요구사항 48행 상단 표는 이전 공식 측정판의 누적 증거이며, 새 source+candidate에 아직 동일한 전체 검증을 완료하지 못했다. 5/48은 최종 후보 합격률이 아니라 현재까지 완료된 검증 범위의 보수적인 역사적 집계다. 최종 hash 기준 각 항목 재판정이 필요하다. 사용자 직접 QA A48 미실시. 생산 default와 Git 원본 보호 유지.

## P12 공식 설치 및 통로 후속 시험 (2026-12-19 14:05 KST)

- 공식 Godot 4.7.2 `foundation_20261219_135741_425` source에서 실제 V2/V3 schema/behavior/world/combat/16boss/legacy 모두 PASS. 후보 compile 및 설치 PASS, 실제 SHA-256 `729F83585797B186D157D10A4C81CED6E9E347A5F84413CBE5FC951897893D77`, 기존 0736…는 동일 run `previous_candidate.json`에 보존. lane PASS, priority 11/0, 실제 JSON resolver economy 79,536/0 (old 506/new 975, split 12, teach 31), 제품 Headless/Native PASS, 16맵 초기·보스 최초 증원 85/0, S16 600tick probe peak838 cells/p50 34.081/p95 43.099/p99 47.149ms, geometry0. Guide wall 및 S01 실제 record PASS. 그 외 공식 long run은 진행 중. `docs/ARKANOID_CAMPAIGN_V3_CONTENT_MANIFEST.md`를 이 실제 SHA 및 경제 로그에 맞춰 다시 생성, 이전 전개표는 `previous_content_manifest.md` 보존.
- 신규 실제 공 통로 runner `tests/campaign_v3_corridor_runner.gd` 추가/readback: 기존 skill 정의에서 얻은 합법 최대 diameter=63px(2맵 이후), S01 14px; 실제 PlayerBallWorld 800px/s swept collision, 16맵 2개 세로 및 1개 가로 통로를 각각 열린 입구→반대쪽 끝까지, 별도 안전 폭/geometry/kills 검사. 중립 test projectile damage0이며 승리/스킬 변경/자연 플레이 대체 아님. 보조 4.8에서 설치 후보 729F… 98 checks/61 failures (세로 32개 물리 통과, S02~16 세로 30개 여유폭 71px 미달, 15개 가로 최대 공 통과 불가 및 여유폭 미달, S01 1px 미만 수치 여유 부족). **A15를 완전 통과로 볼 수 없음.**
- 보조 compiler trial: 2맵 이후 각 외측 lane 1셀 축소 및 세로 폭96px, 시작 배열 가로 4셀128px gap, S01 가로 2셀64px. 첫 96px 가로 시험은 5개 실제 이동 통과 실패; 128px로 보정 후 98/0 (48 경로 물리 통과 및 폭/geometry), 초기 셀·보스 최초 증원 85/0, economy 76,386/0 (새 편성 원시 예산 변경에 따른 재계산, 975 예약/46MB/12split/31 nonzero teach 유지). S16 aux 600 ticks peak832/p95 18.922ms, 별도 60Hz 목표 미달. 보조 CRLF 출력 SHA `76019D90D599AC46E7559E6B37D0E26E9782490AB1993E69A5F1C1DE5DBE1721`, 아직 실제 Windows 후보에는 반영하지 않음. Opening 경로의 검사이며 전체 시간의 동적 경로 검증을 대체하지 않음.
- 이전 공식/현재 공식/보조 trial 결과를 혼합하지 않는다. Git stage/commit/push/deploy/branch 전환 없음.

### P12 공식 4.7.2 추가 실측

- `stress_metrics.json`: 1,225 기 및 셀을 300틱 유지, 공16, 적탄18, events1806, geometry0, admission 415.423ms, memory101,063,263 bytes, damage61.33. p50 58.749 / p95 67.241 / p99 69.236ms. **A40 FAIL**. 다른 자체 검증 worker 진행 중의 headless 측정; 이전 0736의 p95 65.775ms 대비 개선을 주장하지 않는다.
- `matrix_pilot/state.json`: 최신 729F… 실제 seed1234/none S01 7,590 ticks, 21 coins, defeat, conserved=true. fixture/economy 변경 후에도 승리하지 못했다. 새 240/80 전수 matrix와 16개 Guide/normal observer의 실제 실행 source manifest `14F496CEEFAFC6E9C0AAA589C4B8D18AAB4B3F2A1CB06C2BFF9A07164836E66C`; 자신의 이전 0736… matrix 및 Guide worker를 검증된 identity만 중단하고 partial 보존. 0736… 18개 이상 raw와 4개 이상 Guide 검증 증거 별도.
- **공식 S01 자연 관찰 FAIL**: `normal_observer_full/raw.ndjson` 첫 row (무공격, nonterminal wall sink; 일반전 실제 rules). 10,800+3,600틱 자연 진행; 보스 최초24, 추가12, normal damage170.208, total207.927, geometry0, boss entries1, t* C=50%, window C=50%, retention 34.6667%, 요청600셀/peak208; 첫 learn_0034 입장 tick2040, learn_0071 TTL 만료 tick5461, MB_0108 leader/escort TTL 만료 tick7681, MB 실제 입장0/예정1, missing learn ID3. 성 HP가 0이어도 종료하지 않는 진단이며 사람 플레이/240 정책 아님. A27/A28/A30의 필수 실제 소개·MB 전개는 불합격 evidence. 용량/TTL/성 HP 규칙을 완화하지 않음.
- 최신 Headless/Native Guide S01 실제 full record / reader 및 16 map UI PASS; 공식 local Web template/import/export/PCK V3 hash/제품 실제 브라우저/QA 동일 wasm/16 forced-boundary 실제 화면 PASS. 기존 자산 검사 `PACK_CAMPAIGN_MISMATCH` FAIL의 원인은 inspector가 요구하는 `source.json`을 격리 probe 복제 목록에서 누락한 것; 이전 승인 pack 검사에 사용한 283,407 byte 원본을 같은 probe에 복사, V2 pack 원본 비교 조건을 유지. 아직 해당 invocation 재실행 전이며 a41 production 전환 아님.
- 통로 보정 최종 보조 후보는 좁아진 외측 lane의 nominal 일반 packet/escort 총 셀까지 유지하도록 필요한 일부 행만 추가. 실제 보조 4.8 corridor 98/0, 16맵 opening/boss I 85/0, 독립 economy 79,536/0; exact Windows CRLF 사전 SHA `B1BF949D84CAFDEBAD7C710D3620D0C327B0F752A24CD217184FD84D124F3E25`. 이전 넓은 trial SHA는 별도 증거. 실제 1,225 stress fixture는 이전 19/20/19 좌표와 401/423/401 개체, 동일 적/공/탄/이벤트/기간 고정하도록 별도 arena 복제(후보 통로 변경으로 부하를 낮추지 않음); 보조 4.8 p95 25.091/p99 31.640ms, 60Hz FAIL. 경량 루프 보조 시험은 p95 31.724ms로 개선 미입증이므로 실제 소스 반영하지 않고 원상복구.


### 공식 P12 종료/P13 착수

- P12 `foundation_20261219_135741_425` 실제 종료 `FINISHED_FOUNDATION_ONLY`, Web release 실제 제품 및 16-stage forced-boundary, S01 Guide browser Normal/Replay/Live 모두 PASS. V2 기존 pack 자산 inspector source 복사 누락 FAIL은 수정된 다음 실제 실행으로 확인한다. 최종 48행 판정은 위 표의 729F… 증거 기준으로 갱신했다.
- P13 실제 Windows 4.7.2 동일 승인 launcher PID 25680, `foundation_20261219_141337_541`, 보조 해시 B1BF… 후보 compiler/1,225 fixture generator/검증 wrapper 변경 후 실제 remote readback. 이전 후보 root는 gate 통과 전 유지. 최대 공 corridor / lane / priority / economy 실제 통과 후에만 B1BF… install; 이전 729F… 독립 240/Guide/observer 결과 별도 보존 및 검증된 own process만 교체. 기존 stress fixture 부하와 좌표 고정, worker 정리 후 동일 stress 추가 측정. PCK inspector에 V2 source 파일 복제 추가(비교 조건 동일).
- B1BF… 보조 정상 관찰 S01 10,800+3,600 ticks 마찬가지로 learn_0071/MB_0108 leader/escort 만료, normal damage174.528, t* window 50%, 보스 I24/추가12. 통로 조정으로 학습·밸런스 개선을 주장하지 않는다. 상기 미충족 요구는 별도 해결 필요.


## P13 공식 전체 장시간 검증 종료 — B1BF 후보 (2026-12-19 23:12 KST)

- Godot 4.7.2 실제 `C:\GPT-Workspace\arkanoid\build\campaign_v3\foundation_20261219_141337_541`, source manifest SHA-256 `52F2B8BA308EF0000767FF074B1C213598098E64897E21ABA8A32A302CD175A0`; 후보 SHA-256 `B1BF949D84CAFDEBAD7C710D3620D0C327B0F752A24CD217184FD84D124F3E25`. 공식 run `FINISHED_FOUNDATION_ONLY`, 보호 V2 원본/HEAD unchanged. 실제 98/0 최대 공 통로 시험 통과 후 후보 설치, 85/0 initial+boss I, V2 regression, common schema/behavior/boss/legacy, T1/T2-T10, Native/Headless, Guide wall/replay/ui, Web product+forced boundary+Guide S01 browser, 기존 자산 pack 검사 수정 재실행 **PASS**. 실행별 args/cwd/exit/marker/time은 checks.json 및 실제 stdout/stderr.
- **A39/A32 FAIL**: `matrix_full/{state.json,raw.ndjson,groups.ndjson}` 전수 240·80, 240 valid/conserved, defeat240, win0, censored0, invalid0, 보스 진입0, window 완성0, geometry0. 고정 중앙 조준/수동 캐스트 없음/독립 zero initial budget, 3 seed×5 정책 유지. 이전 F5D7 matrix와 별개이다.
- **A27/A28/A30 FAIL**: `normal_observer_full/{state.json,raw.ndjson}` 실제 16맵 전수, 565,200 normal ticks+57,600 boss ticks, geometry0, 16개 모두 예정 시간에 정상 보스 진입 1회, 각 실제 boss initial I 및 최초 주기 R 입장. 무공격 nonterminal wall sink (성 HP 0에서 종료하지 않는 독립 진단) 정책. 필수 group 누락128, 신규 learn ID 누락16, MB 4/46 실제 입장, 16/16 실패. MB 1기 상한을 지키기 때문에 무공격에서 이전 MB가 남아 후속 MB 예약이 만료될 수 있다. 실제 fixed policy 전투/사람 승패와 혼합하지 않는다.
- **A40 FAIL**: 동일 고정 부하 1225기/1225셀×300ticks, 공16/적탄18/events1806/geometry0. 동시 worker p50/p95/p99 61.476/69.588/74.840ms; 자체 이전 작업 정리 뒤 동일 fixture 독립 측정 45.979/61.116/64.894ms, admission444.322ms, static memory100,827,086 bytes. 16.667ms 목표 미달. 별도 기록 `stress_metrics_isolated.json`, 이전 시험과 부하 동일.
- **A44 FAIL**: `guide_full/state.json` actual verified16/16, 63,178,391 bytes, 26,983.498s(7.495h), 5시간 초과; 850MB 기준 통과. 결과 파일 개별 record/verify SHA 있으며 16 pack Web 전수 검증은 미실시. 정해진 시간 초과를 성공으로 바꾸지 않았다.
- 실제 48항목: PASS 7, FAIL 7, NOT_RUN 34, 14.58%. 아래 수치의 C window는 **무공격 observer**에서의 실측; 기준 240 정책이 window를 끝까지 생존하지 못했기 때문에 기준 정책 합격값 아님.

| 맵 | 매트릭스 건수/패 | tick 최소·최대·평균(반올림) | 코인 평균 | 자연 normal ticks | MB 입장/예약 | 누락 필수 group / learn ID | window C(무공격) | 보스 I/R |
|---|---:|---|---:|---:|---:|---:|---:|---:|
| S01 | 15/15 | 7382 / 7469 / 7411 | 5.0 | 10800 | 0/1 | 3 / 1 | 50.00% | 24/12 |
| S02 | 15/15 | 4077 / 4276 / 4181 | 14.3 | 14400 | 0/2 | 6 / 2 | 53.85% | 28/14 |
| S03 | 15/15 | 2249 / 2374 / 2291 | 14.0 | 18000 | 1/2 | 4 / 1 | 56.01% | 32/16 |
| S04 | 15/15 | 1912 / 1932 / 1919 | 7.0 | 21600 | 0/2 | 4 / 0 | 58.41% | 36/18 |
| S05 | 15/15 | 1836 / 1836 / 1836 | 17.0 | 21600 | 0/2 | 7 / 1 | 65.00% | 50/24 |
| S06 | 15/15 | 2572 / 2572 / 2572 | 11.0 | 28800 | 0/3 | 9 / 1 | 67.65% | 54/28 |
| S07 | 15/15 | 1715 / 1715 / 1715 | 18.0 | 32400 | 1/3 | 9 / 2 | 68.09% | 60/30 |
| S08 | 15/15 | 1919 / 1919 / 1919 | 17.6 | 36000 | 1/3 | 8 / 1 | 64.41% | 64/32 |
| S09 | 15/15 | 1760 / 1826 / 1782 | 15.0 | 36000 | 0/3 | 8 / 0 | 62.60% | 78/36 |
| S10 | 15/15 | 1384 / 1384 / 1384 | 7.0 | 43200 | 0/3 | 10 / 2 | 70.73% | 84/40 |
| S11 | 15/15 | 1266 / 1306 / 1279 | 15.0 | 46800 | 0/3 | 9 / 1 | 62.80% | 90/44 |
| S12 | 15/15 | 1112 / 1112 / 1112 | 5.0 | 54000 | 0/4 | 11 / 1 | 69.74% | 96/48 |
| S13 | 15/15 | 1637 / 1637 / 1637 | 7.0 | 43200 | 0/3 | 10 / 2 | 70.80% | 128/60 |
| S14 | 15/15 | 1484 / 1484 / 1484 | 16.0 | 50400 | 1/4 | 10 / 1 | 69.29% | 140/64 |
| S15 | 15/15 | 1382 / 1382 / 1382 | 9.0 | 54000 | 0/4 | 10 / 0 | 69.77% | 152/68 |
| S16 | 15/15 | 1406 / 1406 / 1406 | 9.0 | 54000 | 0/4 | 10 / 0 | 69.77% | 168/76 |

- 보조 4.8에서 S01의 실제 필수 예약 용량을 120초 범위에서 미리 차지하도록 선언 가능한 JSON 필드/범용 scheduler 수정 실험: 동일 정상 10,800+3,600ticks, learn 누락0/MB 1/1/required groups 0 누락, valid=true, normal damage174.528, window46.2505%, 보스 I24/R12. 기존 HP/피해/예고/TTL/soft cap/정규 시간표 유지. 고정 정책 보조 pilot은 여전히 패배(7469ticks/21coins). 새 구현안은 전체 검증 전 공식 소스에 적용하지 않음.

## 2026-12-19 23:36 KST — Phase 14 개선 반영 및 Godot 4.7.2 재검증 시작 (잠정)

**판정 범위:** 위의 공식 B1BF… 검증판 PASS 7 / FAIL 7 / NOT_RUN 34 (7/48 = 14.58%; 기술 7/47 = 14.89%)는 그대로 보존한다. 신규 소스·데이터에 이전 결과를 합산하지 않는다. 실제 프로젝트의 V2 기본 생산 원본과 사용자의 미추적 문서는 변경하지 않았으며, Git add/commit/push/배포/브랜치 변경을 실행하지 않았다.

- 반영한 실제 파일: `scripts/world/campaign_v3_simulation.gd`, `campaign_v3_timeline.gd`, `campaign_v3_unit.gd`, `campaign_v3_movement.gd`, schema 생성기와 JSON, candidate compiler, 기존 balance/lane runner, 신규 future reservation / tactical timing / program index / fixed growth runner, Guide UI/브라우저/pack worker 및 pack probe, Foundation/replay worker. 모든 기존 파일의 갱신 전 전문을 Phase 13 원격 읽기본과 대조하고 새 내용의 원격 readback 동일 확인. `docs/arkanoid_campaign_v3.example.json`은 그대로 검증용으로 분리했다.
- 필수 사건 예약: 옵션 `density_budget.required_lookahead_s`와 timeline의 미래 필수 셀 예약을 추가. S01 120초만 활성화. 기존 단계 시각·TTL·입장 조건·HP·피해·학습 ID·MB/보스 횟수 유지. 최악 대안 footprint를 미리 보수 계산하며, 임의로 적을 삭제/이동하거나 cap을 넘지 않는다. optional 거절 원인은 `required_capacity`로 기록한다. S02~16에 대해서는 아직 필수 누락 문제를 해결하지 못했다.
- F01 일반 반복 중앙 0.95V/양쪽 1.05V를 명시, F02 전진 3초/정지 2초/0.8V 합류 및 우측 3초 지연, F08 우측 3초 지연과 1.4V. JSON optional `advance.duration_s`, `movement.start_delay_s` 사용. 기존 V2 보스의 ping_pong 위상 동작 보존. F03~F10의 전체 전술 효과·정확한 형상/경로는 미완료이며 A17/A18 PASS로 변경하지 않는다.
- 잠재적 프로그램 보유 개체 인덱스: 실제 가능한 능력/수동 공격 sequence/보스 본체만 고정 순서로 평가. 모든 개체의 충돌·피해·타이머·공격은 유지. Godot 4.8 **보조 환경** 동일 1,225셀/300틱 인덱스 사용 vs scan reference 315 checks/0 실패 (6 program units, 1,776 events). 같은 고밀도 stress 2회씩 순차 비교 (동시 보조 작업 부하 있음): 기존 p95 102.920/63.826ms → index 57.862/41.558ms, p99 229.118/100.136 → 68.103/54.419ms. 각 실제 1,806 events; 여전히 16.667ms 목표 실패. 공식 4.7.2 동일 workload 재실행 예정, 이 수치를 공식 성능으로 대체하지 않는다.
- S01 고정 속도 실험 4.4/3.3/3.0/2.8은 단일 시드 패배, 2.2 및 2.6은 승리. 2.6px/s는 설계 초기 8.8px/s 대비 70.45% 하향한 **고정 튜닝 후보**이며 숨은 적응 보정 없음. 독립 15행/5그룹 (3 seeds × 5 policies, zero coin, 기존 조준·구매 조건) 실제 15승/0패/0무효/0censored, SHA c67d5d9f7a3bcfc5c38ee80b54f3579e1f75a495a56538e2ff333aad90cfa739. 전부 tick 10,800 보스 진입, 11,676 처치, 남은 성 HP 7.072, 코인 28. 단일 맵 성과이며 전체 균형 합격 아님. F01/P1/P6 추가 반영한 최종 후보는 별도 15행 재실행 진행 중.
- 최종 후보 SHA Linux LF `76C92101D6AE926B0DEA8D2B1F598E5407FA3A276C6B471F3BFFB7F32E677F37`, Windows CRLF 예상 `EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9`. 예시와 무관한 생성 데이터 49/16/975/46 MB/12 split/46 learned/9,420초 유지. 설치 gate 전 공식 root 데이터는 B1BF…; 예상 SHA는 actual 설치 SHA가 아니다.
- 최종 후보 Godot 4.8 보조 실행: schema 980/0, behavior 64/0, 16 boss fixture 113/0, legacy 68/0, future reservation 11/0, queue 11/0, lane 12/0, economy 79,536/0, 실제 공 corridor 98/0, 16 opening/boss smoke 85/0, T1 10/0, T2~T10 127/0, motion 453/0, program index 315/0, tactical timing 116/0 (95 F01 squads; S15 left 37.720px/right 0px at 2s and right 56.580px at 6s, S11 left 31.669/right 0/right 32px). 기존 lane 4,200틱에서는 새로운 낮은 속도로 성 도달이 없어서 3개 조건 실패를 재현. 관찰 시간을 실제 정상전 전체 10,799틱으로 연장하고 자연 보스 경계를 실행, 실제 wait 632/peak1, damage 106.272, lifecycle stop/death 모두 검증; 기준을 완화하거나 강제 시각 이동하지 않았다.
- 최종 후보 S01 정상 규칙 실제 무공격 관찰 10,800+3,600틱, required_missing 0, missing_learned_ids 0, MB 1/1, boss I24/R12, geometry0, normal damage106.704, t*=39.423%, window mean42.799%. 중요한 잔여 실패: 일반전 22개 요청 그룹 중 7개 입장/15개 만료 (31.82% 진입); MB escort 지연808틱. 설계 90% 입장 목표에 미달. 실제 승리 pilot도 성 HP 여유가 약 7.072로 작으며 15행의 동일 정책/seed 결과는 성장 및 전략 다양성을 검증하지 않는다. 최종 240행 재실행 필요.
- 고정 성장 fixture: stage reference attack/castle HP를 기존 합법 checkpoint restore로 재현, 성 HP 선행방어 rank 1을 명시, 인공 코인·임시 성장·manual cast 없음. 240 matrix 기본 0코인/0rank/earned-only는 변경하지 않고 16맵 별도 측정으로 수행. 보조 S01 1/1 actual settled. 전체 16행 NOT_RUN(공식 작업 시작 후 집계).
- Guide 전체 pack worker: 16개 record/reader SHA와 source/schema SHA 검증 후 별도 export, 실제 브라우저 16단계 정상 replay + S01 wall-exit replay/live. 기록 시간과 export/browser 시간은 분리, 5시간 초과여도 실제 pack 검사를 생략하지 않는다. JS syntax 및 Guide/pack probe Godot 4.8 parse 확인; 실제 Godot 4.7.2 Web 전체 pack은 아직 NOT_RUN. 이전 Phase 13 7.495h 목표 실패 유지.
- 공식 실행: 승인된 `tools/verify_campaign_v3_foundation.ps1` launcher, PID 22680, `build/campaign_v3/foundation_20261219_233649_033/checks.json`, Godot `4.7.2.stable.official.ed1daf0bf` 실제 시작. P0 hash/version PASS, v2_generate PASS, v2_import 진행 중인 checkpoint 읽음. 기존 240건/80그룹, 16맵 무공격 정상 관찰, 1,225 stress, V2 회귀, Guide 16개 full replay, Native/Web을 유지하며 고정 성장 16행과 full guide pack/browser를 추가한다. 신규 최종 결과가 없으므로 아직 A01~A48 승인 또는 production 활성화를 하지 않는다.

### Phase 14 추가 체크포인트 — S01 전수 및 고정 성장 검사 도구 오류

- 최종 전술·속도 후보 LF SHA 76C921… 보조 S01 15/15 rows, 5/5 groups, 15 settled, 0 defeats/invalid/censored, 모두 보스 진입 10,800/처치 11,676, 남은 성 HP 7.072, 코인 28, kill18, window complete / mean 47.6931%, required_expired0. 이는 S01 단일 맵만 측정한 값이며 낮은 입장률과 목표 밀도 실패는 제거되지 않았다. Godot 4.7.2 실제 full 240 별도 예정.
- 고정 성장 보조 16맵 첫 실행은 S01만 실전 settled, S02~S16 15 invalid. 정확한 원인: GDScript Dictionary dot assignment가 새 key를 StringName(타입21)으로 생성한 반면 기존 승인된 `restore_campaign_growth`는 String(타입4)만 수락. 이것은 신규 검사 도구 결함이며 게임 저장 코드를 완화할 이유가 아니다. bracket 명시 String key로 수정하고 모든 16개 참조 checkpoint 선검사를 추가한 **별도 보조 작업본**에서 수정→재실행 시작. 현재 공식 Phase 14 작업은 원격 소스 해시를 고정하여 실행하므로 원격 runner를 실행 중 변경하지 않는다. 공식 fixed_growth 결과의 도구 오류는 별도 FAIL로 보존하며 후속 보완 검증 필요.
- Phase 14 Godot 4.7.2 checkpoint: V2 contract/combat/drop/생성/시작, schema 재생성 일치, migration, schema, behavior, world, combat, 16 boss fixture, legacy, candidate compile, 자연 정상전 melee lane/queue PASS 확인. 새 후보 설치 gate는 아직 실행 중. Git 쓰기 작업 없음.


### Phase 14 실제 설치/실측 및 후속 검사 (2026-12-19 KST)

- Godot 4.7.2 공식 후보 설치 PASS. **실제 root SHA-256 EBF57975B284DC298B52731ED238EFBB45820AA1A9A0C72DDDB44A393B2E22F9**, 3,015,059 bytes. 변경 전 B1BF…는 run의 previous_candidate.json으로 보존. 복제 source manifest SHA-256 `84B72625A477F34A98D49731FBC3511409EB00F5B289DCE1783A8FB156C1E79B`. V2 회귀, schema/behavior/16 boss/legacy, 자연 melee lane, queue/economy 79,536/0, corridor 98/0, future reservation, tactical timing 116/0, candidate 설치, Native/Headless 제품, 16맵 opening/boss I 85/0, T1 10/0/T2~10 127/0, motion 453/0, program index 315/0 실제 PASS. 정확한 입력·실행 명령은 이 run checks.json.
- **A40 FAIL 실측**: 공식 `v3_stress_1225` 300틱, 1,225셀/기, 공16, 적탄18, 1,806 events, geometry0, damage61.33, sampled static memory101,213,212 bytes. p50 40.106/p95 55.871/p99 59.352ms, admission399.987ms. 별도 `v3_stress_1225_isolated` p50 40.555/p95 56.433/p99 60.716ms, memory101,213,248 bytes, admission439.682ms. B1BF 공식 별도 p95 61.116ms 대비 7.66% 감소하였으나 16.667ms 기준 실패 유지. 측정 부하는 변경하지 않음.
- 공식 S01 normal observer: 10,800+3,600틱 valid, missing required0/learn0, MB1/1, I24/R12, geometry0, normal damage106.704, t*=39.423%, window mean42.7994%. 반복 일반 요청 22그룹 중 7 진입·15 만료(31.82%, 목표90% 미달). 공식 S01 balance pilot 승리, tick11676, HP7.072, 코인28, window47.6931%, required_expired0. 공식 full matrix와 구분.
- **검사 도구 오류 공식 재현**: 원래 fixed_growth_full 16행 중 S01 win1, 15 invalid, 0 defeat/censored (state FAILED). 기존 save restore의 String 키 계약을 위반한 신규 runner의 결함이다. 수정된 명시 String key 및 사전 점검 runner를 보조 Godot 4.8에서 실제 16맵 재실행: 16 valid, **승1/패15/invalid0/censored0**, S01 tick11676/HP7.072; S02~16은 window에 생존하지 못함. 기존 성장·성·피해 규칙과 240 matrix는 그대로이며, QA 보조 결과를 공식 4.7.2 합격으로 사용하지 않는다.
- **Guide 새 속도에서 검사 실패**: 공식 원래 wall runner 3,600틱에서 exit0, Guide UI headless 2,700틱에서 exit0, 두 검사 FAIL. S01 actual replay record/reader PASS, Native UI smoke는 첫 검사 실패로 미실행. 보조 runner는 임의 시간 제한을 실제 정상전 길이로 바꾸고 최초 실제 wall exit까지 수행(6,363틱, 7 exits, 피해1.008, checks7/0). 수정된 Native/Headless Guide smoke는 실제 정상전 전체 자연 보스 경계 및 boss 반복 증원까지 검사하고 기존 성공 조건을 유지. 보조 parse PASS, 공식 재실행 필요.
- 별도 controlled required fixture: 매 4틱 기존 ref attack량으로 실제 hit, MB 최소 10초가 지난 뒤 대상 우선순위 부여, nonterminal wall sink. 강제 시각/삭제/벽 exit/인공 성장 없음. 보조 초기 8맵 실제 required group/learn 누락0, MB 18/18, split 4 부모→8 자식, 각 실제 보스 I/R 입장 및 geometry0. 이는 공 조준·생존·보상 밸런스 정책이 아닌 인과적 입장 검증 fixture이며 밀도 목표와 승률에는 사용하지 않는다. 공식 전수 재실행을 위한 stronger split/initial/R 검사를 추가하고 parse PASS.
- 독립 수치 마이그레이션 검사 추가: V2 보호 원본에서 625개 stage/variant 레코드의 HP, size, speed, barrier, resist, coin, 기본 공격 type/damage/period/windup/range/projectile speed/radius/angle, support no-attack, guard/add no-reward와 split parent/child 기대 수치 직접 계산. 보조 Godot 4.8 **8,733 checks/0 failures**, 원본 보존 및 코드 수정 없는 독립 비교. 고유 행동/조건/페이즈/공격 순서 동등성 전체에 해당하지 않으므로 A04 완전 PASS로 처리하지 않는다.
- 공식 long jobs 동일 source/candidate: 240 matrix, natural observer, full Guide, 원래 fixed growth (도구 오류로 종료) 각각 따로 실행. 공식 Web product/동일 wasm UTF-8 16-stage browser QA 및 isolated pack hash/기존 자산 검사 PASS. Guide S01 browser Normal/Replay PASS; Live 진행 중. **완료 전 상태**로 기존 B1BF A01~A48 표와 신규 실측을 분리한다.


## Phase 14 최신 후보 잠정 A01~A48 — 공식 checkpoint 종료, 장시간 검증은 진행 중

**데이터 SHA EBF57975… 기준 독립 판정**: PASS 5 / FAIL 5 / NOT_RUN 38; 인수 완료율 5/48 = 10.42% (기술 5/47 = 10.64%). 이 수치는 코드 작성량이 아닌 전수 입증 완료 기준이며 historical B1BF 결과와 합산하지 않는다. 미검증 및 이번 후보에서 재검증 중인 이전 결과는 NOT_RUN으로 유지한다. FAIL은 이번 후보에서 재현된 실패이다.

| ID | 단계 | 인수 조건 | 판정 | 최신 후보 근거/미충족 |
|---|---|---|---|---|
| A01 | P0 | 현재 Git/사용자 변경/엔진 버전 확인, V2 원본 및 기준 해시 보호 | PASS | 공식 foundation 최종 원본/HEAD 보호 확인. 8개 후속 검사 파일 원본-복제본 대조 후 갱신. |
| A02 | P1 | 21개 등록부·schema version/profile 및 strict JSON Schema 작성·실행 | PASS | 공식 21개 등록부/schema canonical 재생성 및 980/0. |
| A03 | P1 | UTF-8/중복키/refs/타입/범위/unknown/순환/variant 오류의 실제 거부 및 메뉴·저장 보호 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A04 | P1 | V2→V3 regression fixture 변환, 기존 49종 stage/variant stats 필드 대조 | NOT_RUN | 보완 공식 Godot 4.7.2 실제 625 레코드, 8,733 numeric checks/0 실패. 명세 §4.1 지원 범위·특성의 field별 동등성 전수 및 실제 동작 미검증. |
| A05 | P1 | production 원본→검증된 generated pack SHA 일치, fixture/미승인 리소스 거부 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A06 | P1 | immutable resolved 정의/독립 runtime 상태/override 합성 검증 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A07 | P2 | trigger와 조건 evaluator: interval/HP/피격/공격/guard 등 유한 실행 및 once/cooldown | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A08 | P2 | typed selector 실제 거리·tag·대상 수·stable 정렬·본체 제외 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A09 | P2 | 공격 예고·주기·원자 발사·투사체/요격/분리·탈락 소스·상한 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A10 | P2 | 방패·장막·저항·회복·오라/상태효과·만료·분리와 중첩 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A11 | P2 | typed action/volley sequence, 소환·예산·취소·채널/race, 미지원 op 거부 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A12 | P2 | 독립 movement steps/개인 속도/정지·밀림·차단선의 실제 60Hz 행동 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A13 | P4 | formation 슬롯/row_grid/크기/대칭/참조·역할 구성 및 footprint | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A14 | P4 | 입장 group/전체 시작/구역 독립·FIFO/TTL/과밀 취소 및 폭발 방지 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A15 | P4 | 공 실제 통과 가능한 2세로·가로 경로 및 동적 충돌/안전 경계 0위반 | NOT_RUN | 공식 opening 98/0, stress geometry0, 자연 전수 진행 중. |
| A16 | P4 | squad 상태/붕괴/교대·서로 다른 속도/시간차/독립 역할 작동 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A17 | P4 | F01 F02 F03 F04 F05의 각각 실제 핵심 공략/행동 검증 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A18 | P4 | F06 F07 F08 F09 F10의 각각 실제 핵심 공략/행동 검증 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A19 | P3 | 일반시간→보스 정확 경계, 상태/드롭 보존, 본체 단일 조건·승리/패배 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A20 | P3 | S01~04 기존 특수 보스 행동 재현 테스트 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A21 | P3 | S05~08 기존 특수 보스 행동 재현 테스트 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A22 | P3 | S09~12 기존 특수 보스 행동 재현 테스트 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A23 | P3 | S13~16 기존 특수 보스 행동 재현 테스트 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A24 | P3 | D1~D7 승인 경계 7개 모두 실제 회귀 PASS | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A25 | P3/P5 | 보스 initial/repeat/강화 alternatives 및 phase/용량/TTL/우선순위 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A26 | P3 | 전용 호위와 일반군 독립 이동·지원 범위 및 보스 회복/부활 제한 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A27 | P4 | MB 4유형·단일 활성·대기/만료·호위 상호작용·타이머/승패 미변경 | FAIL | 공식 S02 MB 0/2, S03 1/2; S01 1/1. 16맵 전수 추가 진행 중. |
| A28 | P5 | 49종 일반/변형/해금·46 일반 최초 소개/3 보스 최초 및 복습 학습 게이트 | FAIL | 공식 S02 learn 7·10 누락, S03 learn 11 누락. S01 누락0. |
| A29 | P5 | production 16맵·157분 시간표·명시 이벤트/반복·랜덤/시드 전개 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A30 | P5 | 46 MB 예약, S05~16 12 분열, 정예/학습/혼성 실제 편성 | FAIL | 공식 S02 필수 그룹6 누락, S03 그룹4 누락. Controlled fixture 별도. |
| A31 | P5 | 전체 맵 초기 환산셀 ±2 및 실제 공략 통로·초기 그룹 | PASS | 공식 opening/boss I 16맵 85/0 + physical corridor 98/0. |
| A32 | P5/P6 | S05~16 밀도 t*/window 기준 측정/JSON 조정/목표 통과 또는 승인된 재설계 | NOT_RUN | 공식 full density matrix 및 fixed growth 교정 run 진행 중; 보조 corrected 16맵 1승15패, 기존 B1BF FAIL 보존. |
| A33 | P5 | 16맵 보스 I/R/cap/P·초기/반복/강화 병종 수량/실제 배치 및 무보상 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A34 | P6 | baseline/신규 코인 raw/scale 대조, 실제 드롭/하트/정산/부모·자식·MB/E 보존 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A35 | P6 | 스킬·공·성·전장·진격 선·저항 및 기본 발사/GUI 기존 회귀 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A36 | P6 | 저장/시드/재도전/16맵 진행/최종 보상·동시 파괴 및 정상 저장 보호 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A37 | P6 | 생산 UI 및 Native 실제 화면/입력/보스 HUD/MB/시간·예고 가독성 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A38 | P7 | JSON-only T1~T10 실제 실행, 코드 해시 변경 없이 확장성 입증 | PASS | 공식 137/0 JSON-only T1~T10, 최종 source hash 검증 완료. |
| A39 | P7 | 기준 16×3×5=240 balance raw / 80 groups 완료 및 정량 결과 | NOT_RUN | EBF… 공식 240/80 진행 중. B1BF 및 F5D7 240패는 과거 증거. |
| A40 | P6/P7 | 고밀도 겨울 실제 1,225셀급 성능·메모리·tick p95/p99 및 60Hz 적합성 | FAIL | 공식 1225/300ticks, 16balls/18shots/1806events/geometry0; p95 55.871/56.433ms, 기준16.667ms FAIL. |
| A41 | P7 | production export, isolated PCK/공식 source 검증·fixture/자산 제외 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A42 | P7 | 실제 Web 제품 browser QA, 정상 입력/화면·console 오류/보스 전투 | PASS | 공식 실제 Web 제품, 동일 wasm UTF-8 16-stage forced-boundary QA PASS. |
| A43 | P6/P7 | Monster Guide Live/제품 동일 코드, 벽 exit/보스 증원·속도 확인 | FAIL | 최초 wall/headless + Web Live 120s timeout FAIL. S01 actual replay/normal browser PASS. 보완 재실행 진행. |
| A44 | P7 | Guide 16개 full replay 보스-entry 정확, 버전/cache·브라우저 재생·격리 pack | NOT_RUN | 현 후보 16 full replay 및 full pack 진행 중. 이전 B1BF 7.495h FAIL 보존. |
| A45 | P7 | 기존 및 신규 runner·검증 스크립트·CI fast check 실제 연결, 오류 없는 로컬 실행 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A46 | P7 | production 실제 스테이지/전술 manifest 완성, 해시 기반 재현, 문서/README 갱신 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A47 | P7 | 요구사항별 증거와 실패 수정 재실행·git diff·최종 수치/미검증을 담은 인수 보고서 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |
| A48 | 사용자 QA | 사용자가 실제 사람 플레이에서 학습/전술 의미/난이도/재도전·재미 평가하여 인수 | NOT_RUN | 해당 요구 전체의 최신 공식 합격 검증 미완료. 상기 B1BF 근거와 Phase 14 부분 증거 참조. |

- Phase 14 foundation 종료 상태 `FINISHED_FOUNDATION_ONLY` 확인. 이는 전체 인수 완료가 아니다. Web Guide Live 120초 timeout exit 1(121.316초). S01 Normal 및 Replay는 PASS. 기존 실제 소스/후보 hash 검증 완료 이후 검사 코드 8개를 원격 preimage와 immutable 복제본 비교 및 exact readback을 통해 갱신했다. Runtime/데이터/사용자 원본은 바꾸지 않았다.
- 보완 재실행 PID 7316, `build/campaign_v3/phase14_supplement_20261219_235745_305/checks.json`, 실행 명령은 동일 승인 launcher. 기존 `foundation_20261219_233649_033` source manifest 항목을 검증한 별도 복제본, 6개 test-only 변경 외 runtime source 동일 확인. `migration_numeric_625`, 자연 guide wall/headless/native, 수정 fixed-growth16, controlled-required16, 기존 Web pack Live 진단을 실행한다. Live 진단은 600초 별도 측정이며 기존 120초 검사를 통과한 것으로 처리하지 않는다. original run의 240/normal observer/Guide full pack은 계속 실행 중.
- 검사 전수 완료 및 밸런스/밀도/성능 불합격 해결 전 V3를 production default로 전환하지 않음. Git add/commit/push/배포/브랜치 변경 없음.

## Phase 15 — 구현 우선 범위 종료 (2026-12-20 KST)

사용자 최신 요청: 성능 검증을 제외하고 구현을 진행한다. 신규 고밀도 성능 측정, 장시간 전체 밸런스/리플레이 및 전체 플랫폼 재검증 작업을 추가로 시작하지 않았다. 기존 검사 임계치나 기존 검사 결과를 변경하지 않았으며, 이전 실패는 보존한다. 아래는 실제 구현본과 짧은 기능 실행 결과이며 production 인수 승인 선언이 아니다.

### 실제 적용 및 변경 사항

- 실제 root `docs/arkanoid_campaign_v3.candidate.json`: revision `v3_design_candidate_5`, SHA-256 `95B103639DBF02F5478A730D380EDD25880D55D8210BD45AAE89C7DFF3CBAA77`, 3,057,220 bytes. 이전 EBF 파일을 `build/campaign_v3/implementation_20261220_014822_117/previous_candidate.json`에 보존했다.
- 49종 적, 16맵, 10종 전술 대형, 9,420초 시간표, 975 events, 46 MB 예약, 12 split 예약, 46 일반 적 학습 소개. 각 맵의 단일 보스전 및 일반/강화 증원은 candidate 데이터에 포함한다. 예시 JSON은 실제 캠페인 소스로 사용하지 않는다. 상세 수량과 개별 계획은 갱신한 `docs/ARKANOID_CAMPAIGN_V3_CONTENT_MANIFEST.md` 참조. 수량은 데이터 계획이며 자연 전투 중 모두 입장했다는 실측이 아니다.
- `campaign_v3_data.gd`, `campaign_v3_movement.gd`, `campaign_v3_unit.gd`, `campaign_v3_simulation.gd` 및 schema/compiler를 확장: squad/member speed multiplier, 시작 phase offset, 시간 기반 waypoint 및 축별 이동/종방향 drift, F03 선두 1.2V/후열 0.85V와 0.8초 시작 지연, F05 전열 0.75V/후열 0.95V 및 전열 50% 이하 시 0.6초 후 지정 후열 1.05V 개편, F06 전열/후열/원거리 개별 속도, F07 지원 0.75V, F09 MB 유형별 경로·3전열 호위와 독립 측면 호위, F10 중심 F05/F01과 양익 F08/F02의 tactical tag 구성. MB-A 예고/돌진/회복은 0.9/1.1/1.5초.
- JSON 학습 게이트: 선언된 learn_ids 실제 encounter 참조 검증, 중복 소개와 예정 학습 전 사용 거부(일반/weighted/alternate/보스 본체·호위·증원). 실제 요청의 admitted/expired와 실제 행동 효과의 action_seen 기록을 구분한다. 기존 V2 상태, 피해·성·성장 규칙을 완화하거나 난이도를 적응형 조정하지 않는다.
- V2의 기존 보스 행동 매핑 및 범용 엔진을 유지하며 새 전술 규칙을 적/스테이지 hardcoding 없이 데이터에서 조합한다. 기존 16보스 특수 행동 및 D1~D7의 정확한 동등성 전체가 검증되었다고 주장하지 않는다.
- `tools/build_campaign_v3_candidate.py`, `tools/generate_campaign_v3_schema.py`, `docs/arkanoid_campaign_v3.schema.json`, `tests/campaign_v3_tactical_roles_runner.gd`, `tests/campaign_v3_learning_gate_runner.gd`, 기존 candidate/tactical timing 검사, 구현/학습 short scripts 및 foundation dispatcher 변경. 설치 전 원격 사본과 preimage 대조, 이후 readback 확인. 기존 full runner의 부하/기준은 유지하며 새 `--functional-only` 옵션은 이번 사용자 요청 범위에서 성능 probe만 제외한다.

### 공식 Godot 4.7.2 실제 기능 결과

실행 1: `build/campaign_v3/implementation_20261220_014822_117/checks.json` (PID 11296, IMPLEMENTATION_INSTALLED, 12 short gates PASS).
- schema 재생성/후보 compile/엔진 import: PASS. schema 980 checks/0 failures, behavior 64/0.
- 전체 16맵 초기 및 강제 보스 진입 초기 편성: 84/0. tactical roles 19/0, timing 117/0, economy 79,030/0. 84/0은 16맵 자연 전체 클리어가 아니다.
- root install, Headless 제품 14/0, Native 제품 15/0; 실제 Native 화면 `product_native.png`.
- 실행 2: `build/campaign_v3/learning_implementation_20261220_015348_490/checks.json` (PID 21476, LEARNING_IMPLEMENTED). 학습 검증 및 실제 초기 기록 8/0, 최신 소스 기준 Headless 제품 PASS. 두 실행의 데이터 SHA는 동일하며 실행 2는 학습 게이트 추가 후 소스 해시를 별도 기록했다.
- 이전 EBF 후보의 공식 240 matrix 완료 결과: 240 valid, 80 groups, 15승/225패/invalid0/censored0. 최신 95B 후보 결과로 재사용하지 않는다. 이전 p95 55.871/56.433ms 및 Web Guide Live 실패는 여전히 이전 측정에 관한 사실이다.

### 실행 명령

프로젝트 루트 `C:\GPT-Workspace\arkanoid`에서 Godot 4.7.2 사용:
```powershell
godot --path . -- --campaign-v3-data=res://docs/arkanoid_campaign_v3.candidate.json
godot --path . res://tests/ui/monster_guide.tscn -- --monster-guide-v3-data=res://docs/arkanoid_campaign_v3.candidate.json
```
실제로 실행된 각 명령·인자·실행 파일·stdout/stderr·exit code는 위 두 checks.json에 보존되어 있다. 구현 short runner: `tools/verify_campaign_v3_implementation.ps1`, 학습 short runner: `tools/verify_campaign_v3_learning.ps1`. 공식 launcher로 foundation dispatcher를 실행했다. 이전 데이터를 사용하는 장시간 작업은 분리된 사본에 고정되며 이 구현과 결과를 혼합하지 않는다.

### 최종 후보 A01~A48 (구현 우선 범위)

엄격한 전체 인수 조건 기준 PASS 2 / FAIL 0 / NOT_RUN 46 = 2/48 (4.17%) 확인 완료. 코드 구현율이 아니라 해당 조건의 전수 증거 완료율이다. 성능 항목은 사용자 요청으로 NOT_RUN, 이전 실패 기록은 유지한다. 코드 구현율의 정확한 단일 숫자는 세부 요구별 완전한 구현/검증 대조 없이 산출하지 않는다. 적·맵·대형 수량 구현은 각각 49/49, 16/16, 10/10; 자연 입장 및 모든 행동 동등성 달성률과 구분한다.

| ID | 단계 | 인수 조건 | 판정 | 최신 구현 근거/미확인 |
|---|---|---|---|---|
| A01 | P0 | 현재 Git/사용자 변경/엔진 버전 확인, V2 원본 및 기준 해시 보호 | PASS | 보호 V2 원본, P0 백업 및 HEAD 기존 확인; 변경 파일 preimage 대조 및 exact readback. 4.7.2 실제 실행. |
| A02 | P1 | 21개 등록부·schema version/profile 및 strict JSON Schema 작성·실행 | PASS | 공식 schema 재생성 일치 및 schema fixture 980/0; 학습 게이트 추가 후 보조 schema 980/0, 공식 learning 8/0 및 Headless 실행 PASS. |
| A03 | P1 | UTF-8/중복키/refs/타입/범위/unknown/순환/variant 오류의 실제 거부 및 메뉴·저장 보호 | NOT_RUN | schema/학습 게이트 오류 거부 등 부분 검사; 전체 오류 종류 및 저장 보호 전수 재검증 없음. |
| A04 | P1 | V2→V3 regression fixture 변환, 기존 49종 stage/variant stats 필드 대조 | NOT_RUN | 이전 후보 공식 numeric migration 8,733/0; 최종 후보 전체 동등성과 고유 동작 전수 미확인. |
| A05 | P1 | production 원본→검증된 generated pack SHA 일치, fixture/미승인 리소스 거부 | NOT_RUN | 실제 candidate compile/install 및 SHA 확인; production pack 승인 및 배포 미수행. |
| A06 | P1 | immutable resolved 정의/독립 runtime 상태/override 합성 검증 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A07 | P2 | trigger와 조건 evaluator: interval/HP/피격/공격/guard 등 유한 실행 및 once/cooldown | NOT_RUN | 공식 behavior fixture 64/0; 전체 세부 인수 조건의 최신 실행 증명 미완료. |
| A08 | P2 | typed selector 실제 거리·tag·대상 수·stable 정렬·본체 제외 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A09 | P2 | 공격 예고·주기·원자 발사·투사체/요격/분리·탈락 소스·상한 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A10 | P2 | 방패·장막·저항·회복·오라/상태효과·만료·분리와 중첩 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A11 | P2 | typed action/volley sequence, 소환·예산·취소·채널/race, 미지원 op 거부 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A12 | P2 | 독립 movement steps/개인 속도/정지·밀림·차단선의 실제 60Hz 행동 | NOT_RUN | 개인 speed_mult, phase_offset_s 및 timed waypoint 실제 적용; tactical roles 19/0, timing 117/0. |
| A13 | P4 | formation 슬롯/row_grid/크기/대칭/참조·역할 구성 및 footprint | NOT_RUN | 10종 등록 및 16맵 편성 생성; F10 중심/날개 구성, MB 호위 roles 적용. |
| A14 | P4 | 입장 group/전체 시작/구역 독립·FIFO/TTL/과밀 취소 및 폭발 방지 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A15 | P4 | 공 실제 통과 가능한 2세로·가로 경로 및 동적 충돌/안전 경계 0위반 | NOT_RUN | 최신 opening/forced boss I 확인; 전체 동적 corridor 재검증 제외. |
| A16 | P4 | squad 상태/붕괴/교대·서로 다른 속도/시간차/독립 역할 작동 | NOT_RUN | 독립 squad/개인 배속, F05 전열 손실 후 개편; role 19/0. |
| A17 | P4 | F01 F02 F03 F04 F05의 각각 실제 핵심 공략/행동 검증 | NOT_RUN | F03 선두/후방 및 예고, F04 시간 이동, F05 개편 구현; 해당 전체 공략의 자연 실행 미측정. |
| A18 | P4 | F06 F07 F08 F09 F10의 각각 실제 핵심 공략/행동 검증 | NOT_RUN | F06/F07 역할별 배속, F09 MB 호위, F10 복합 대형 구현; 해당 전체 공략 미측정. |
| A19 | P3 | 일반시간→보스 정확 경계, 상태/드롭 보존, 본체 단일 조건·승리/패배 | NOT_RUN | 16맵 forced boss I 기능 확인; 자연 경계 및 결과 전수 미검증. |
| A20 | P3 | S01~04 기존 특수 보스 행동 재현 테스트 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A21 | P3 | S05~08 기존 특수 보스 행동 재현 테스트 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A22 | P3 | S09~12 기존 특수 보스 행동 재현 테스트 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A23 | P3 | S13~16 기존 특수 보스 행동 재현 테스트 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A24 | P3 | D1~D7 승인 경계 7개 모두 실제 회귀 PASS | NOT_RUN | D1~D7 정확한 고유 행동 및 승인 경계 동등성 전수 검증 미완료. |
| A25 | P3/P5 | 보스 initial/repeat/강화 alternatives 및 phase/용량/TTL/우선순위 | NOT_RUN | 정상/강화 alternatives와 initial/repeat event 데이터 존재; 모든 실제 입장 전수 미확인. |
| A26 | P3 | 전용 호위와 일반군 독립 이동·지원 범위 및 보스 회복/부활 제한 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A27 | P4 | MB 4유형·단일 활성·대기/만료·호위 상호작용·타이머/승패 미변경 | NOT_RUN | 46 MB 예약, 4유형 roles, 호위 독립 배치 및 이동 구현; 자연 입장 전수 미확인. |
| A28 | P5 | 49종 일반/변형/해금·46 일반 최초 소개/3 보스 최초 및 복습 학습 게이트 | NOT_RUN | 46 intro 명시 및 유효성/선행 사용 금지 게이트, 실제 admitted/expired/action 로그. 공식 8/0; 모두 자연 학습 완료 입증 아님. |
| A29 | P5 | production 16맵·157분 시간표·명시 이벤트/반복·랜덤/시드 전개 | NOT_RUN | 최신 생성 데이터 16맵, 9,420초, 975 이벤트; 전체 런타임 자연 전개 미확인. |
| A30 | P5 | 46 MB 예약, S05~16 12 분열, 정예/학습/혼성 실제 편성 | NOT_RUN | 46 MB/12 split/46 learn 예약 및 manifest 생성; 실제 자연 입장 전수 미측정. |
| A31 | P5 | 전체 맵 초기 환산셀 ±2 및 실제 공략 통로·초기 그룹 | NOT_RUN | 최신 16맵 opening/forced boss I 84/0; 전체 공 통과 corridor는 이전 후보 결과만 존재. |
| A32 | P5/P6 | S05~16 밀도 t*/window 기준 측정/JSON 조정/목표 통과 또는 승인된 재설계 | NOT_RUN | 최신 후보 밸런스·밀도 장시간 재측정하지 않음; 이전 후보 실패 보존. |
| A33 | P5 | 16맵 보스 I/R/cap/P·초기/반복/강화 병종 수량/실제 배치 및 무보상 | NOT_RUN | 최신 16맵 boss I 배치 부분 확인; R/P/강화 전부의 자연 실행 및 보상 전수 미확인. |
| A34 | P6 | baseline/신규 코인 raw/scale 대조, 실제 드롭/하트/정산/부모·자식·MB/E 보존 | NOT_RUN | 최신 economy 79,030/0 부분 증거; 실제 전체 자연 정산 재검증 없음. |
| A35 | P6 | 스킬·공·성·전장·진격 선·저항 및 기본 발사/GUI 기존 회귀 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A36 | P6 | 저장/시드/재도전/16맵 진행/최종 보상·동시 파괴 및 정상 저장 보호 | NOT_RUN | 관련 엔진 또는 데이터 구현은 이전 절 참조; 최종 후보 기준 전체 인수 검증은 수행하지 않음. |
| A37 | P6 | 생산 UI 및 Native 실제 화면/입력/보스 HUD/MB/시간·예고 가독성 | NOT_RUN | 최신 Native smoke 15/0, 화면 캡처; 요구 전체 UI 인수 미완료. |
| A38 | P7 | JSON-only T1~T10 실제 실행, 코드 해시 변경 없이 확장성 입증 | NOT_RUN | 이전 후보 공식 T1~T10 137/0; 최종 source에서 전수 재실행하지 않음. |
| A39 | P7 | 기준 16×3×5=240 balance raw / 80 groups 완료 및 정량 결과 | NOT_RUN | 이전 EBF 후보 240/240 valid, 15승225패, invalid/censored 0. 최신 95B 후보 재측정하지 않음. |
| A40 | P6/P7 | 고밀도 겨울 실제 1,225셀급 성능·메모리·tick p95/p99 및 60Hz 적합성 | NOT_RUN | 사용자 성능 검증 제외 요청에 따라 최종 후보 미실행; 이전 55.871/56.433ms FAIL 그대로 보존. |
| A41 | P7 | production export, isolated PCK/공식 source 검증·fixture/자산 제외 | NOT_RUN | 최신 production export 및 배포하지 않음. |
| A42 | P7 | 실제 Web 제품 browser QA, 정상 입력/화면·console 오류/보스 전투 | NOT_RUN | 이전 후보 Web 제품 PASS; 최신 데이터와 소스 Web 전수 미실행. |
| A43 | P6/P7 | Monster Guide Live/제품 동일 코드, 벽 exit/보스 증원·속도 확인 | NOT_RUN | 이전 시험 Native/Headless 보완 PASS, Web Live FAIL 기록 보존; 최신 후보 Guide 전수 미실행. |
| A44 | P7 | Guide 16개 full replay 보스-entry 정확, 버전/cache·브라우저 재생·격리 pack | NOT_RUN | 최신 후보 16개 full replay 미실행. |
| A45 | P7 | 기존 및 신규 runner·검증 스크립트·CI fast check 실제 연결, 오류 없는 로컬 실행 | NOT_RUN | short implementation/learning runner 및 dispatcher 연결, 공식 실행 PASS; 전체 CI 요구 미검증. |
| A46 | P7 | production 실제 스테이지/전술 manifest 완성, 해시 기반 재현, 문서/README 갱신 | NOT_RUN | 최신 content manifest·README·candidate 해시 갱신; production 승인은 별도. |
| A47 | P7 | 요구사항별 증거와 실패 수정 재실행·git diff·최종 수치/미검증을 담은 인수 보고서 | NOT_RUN | 최신 부분 결과·실행 명령·위험 및 전수 상태 기록. 전체 acceptance 합격 또는 완전한 최종 검증을 뜻하지 않음. |
| A48 | 사용자 QA | 사용자가 실제 사람 플레이에서 학습/전술 의미/난이도/재도전·재미 평가하여 인수 | NOT_RUN | 사용자 실제 사람 플레이 인수 미실시. |

### 남은 위험과 보호 상태

- 최신 후보의 자연 전체 전투 밸런스·밀도·성능, 모든 MB 및 학습 이벤트의 자연 입장, 16보스 고유 동작/D1~D7 전체 동등성, 최종 Web/Guide 전체 검증은 확인되지 않았다. 대상과 데이터가 구현되어 있어도 합격으로 바꾸지 않는다.
- 기존 V2 default 및 저장 경로 보존. V3는 위 실행 옵션으로 실제 플레이할 수 있는 후보이며 production 기본값·배포 대상으로 승격하지 않았다.
- 기존 V2 보호 SHA `415DB435AB5E2470D95D5EA11E6FF7B032D9FECEF40DBB61FAC1FDA200370580`, P0 archive SHA `66FDE4E4CC86244A4FE6780F19C2B00773773BC371BF5249786FC11DFE67BBC9`, 기준 HEAD `7ed0922418bcf05d09625dc1c068783ac97329f5`. Git 스테이징/커밋/푸시/배포/브랜치 변경 없음.



## Phase 16 — 사용자 요청에 따른 기본 실행 데이터 전환 (2026-12-20 KST)

- 사용자 지시에 따라 `data/campaign/active_campaign.json`의 `version`을 3으로 설정하고, 기본 게임 실행 경로에서 기존 V3 후보 JSON을 읽도록 연결했다. 새 캠페인 데이터를 다시 작성하거나 V2 원본을 덮어쓰지 않았다. 예시 JSON은 사용하지 않는다.
- `scripts/main.gd`는 기존 엄격한 V3 loader 및 별도 저장 namespace를 유지한다. `--campaign-v2` 또는 selector version 2로 기존 V2 경로를 사용할 수 있다. `--campaign-v3-data=...` override도 유지한다.
- Web export preset 및 기존 `tools/generate_campaign.gd`에서 실제 V3 JSON/schema를 pack 경로에 포함하도록 연결했다. 로컬 pack 경로에 동일 원본을 복사했다. 별도 가이드 뷰어는 기존 V2 기본값과 V3 명시 옵션을 유지한다.
- V3 후보의 콘텐츠와 profile은 그대로 유지했다. 사용자 요청으로 게임 실행·전체 검증·밸런스·성능 재검증 및 추가 배포를 실행하지 않았다. 이전 인수 판정과 측정값을 변경하지 않는다. 이 전환은 production acceptance를 뜻하지 않는다.


### Phase 16 CI 실패 진단 및 수정 (2026-12-20 KST)
- `b37622b9e3282d3b098530461f7cd32b469cbb20` push의 GitHub Actions run `50583405924`, build job `156081652447`: V2 16개 replay 기록 PASS, default V3 초기화 marker 및 V2 runner, V3 schema/behavior/combat/boss/legacy/initial/melee/queue/economy/corridor/motion/T1~T10 PASS, drop economy PASS. Web export/deploy는 이전 단계 중단으로 미실행.
- 기존 `combat_integration_runner.gd`는 S01 초기 적 36, S16 초기 적 50, V2 24개 격파 보상 기준 및 재도전 구매를 검사한다. V3 default 변경 후 V2 전용 fixture가 V3를 로드하여 550 checks / 5 failures (`actual world + automatic player ball`, `S16 real first legion`, `earned retry purchase funds`, `edit growth before retry`, `retry starts fresh with growth`). 기존 `47021ec` run `50568264048`에서는 동일 기준 550/0 및 배포 PASS였다.
- CI에서 V2 통합 runner에 `-- --campaign-v2`를 전달하도록 수정하고, 기존 검사/기대값은 모두 유지한다. 별도로 기존 V3 product runner를 override 없이 실행해 기본 selector, 실제 전투/보스/증원/다음 맵/격리 저장·계속하기를 검사하며 소스 및 export pack의 default V3 marker를 확인한다. 게임 규칙 및 JSON은 변경하지 않는다. 수정 후 새 CI 재실행 결과는 아직 확인하지 않았다.


## Phase 17 — 몬스터 가이드 기본 V3 전환 (2026-12-20 KST)
- 사용자 요청에 따라 기본 몬스터 가이드도 메인 게임과 동일한 `data/campaign/active_campaign.json` 및 V3 후보 JSON/schema를 이용한다. Native는 기본 Live, Web은 기본 V3 Replay이며 Live 전환 가능. 기존 `--monster-guide-v3-data` override와 V2 원본/`--monster-guide-v2`를 보존한다. V3 가이드 계절은 실제 V3 시뮬레이션과 같은 승인된 4맵 단위 규칙을 따른다.
- `.github/workflows/deploy-web.yml`의 16개 병렬 recording job을 기존 MGR2에서 MGR3 recorder 및 실제 전체 frame 검증 runner로 변경했다. candidate/schema/source/reader/recorder/검증기 해시를 캐시에 포함하고, V2와 별도 artifact 이름 및 `res://scenes/debug/replays_v3/`를 사용한다. Web pack에서 16개 모두 실제 V3 boss-entry 및 동일 source hash를 확인하도록 연결했다. 기존 850MB 제한, 자연 boss-entry/프레임 검증 조건, V2 Native 회귀 검사는 유지했다.
- V3 Web Live 120초 성능 검사는 사용자 제외 지시에 따라 현재 배포에서는 기존 600초 diagnostic 기능 경로를 사용한다. 실제 적 입장·벽 exit·render/contact·동일 JSON hash 조건은 유지한다. 이 결과를 기존 120초 성능 합격으로 기록하지 않는다. 16개 full recording 작업은 콘텐츠 생성이며 완료 전 사용자에게 제공되는 가이드 버전은 이전 배포일 수 있다.
- 로컬 보조 Godot 4.8에서 변경 Guide 스크립트 `--check-only` exit 0, workflow YAML parser 및 16개 bash run 블록 구문 확인 PASS. 이는 공식 4.7.2 Native/Web 실행 또는 16개 V3 기록의 완료 증거가 아니다. 공식 Godot 4.7.2/전체 기록/브라우저 결과는 새 Actions run에서 확인 필요. 실제 후보 JSON 또는 기존 게임 규칙은 변경하지 않았다.
