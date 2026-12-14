# Arkanoid Legion V2.1 Balance Lab
작성 상태: 대표 검증 120/120 완료, 0승 120패, 전량 입장 0전, 실행 오류 0건. 후보 24개 생성만 완료. 후보 적용/실행, 수치 튜닝, 정식 738전 인수는 미완료.
원본 제품 코드는 수정하지 않는다. 현재 게임 밸런스 수치, 원본 ID/에셋 매핑, 병력 수량, 진형, 요청 일정, cap, 60Hz, strict-row, fixed-time, 일반 공 하단 이탈을 유지한다. Commit/Push/Export/성능 시험은 이 도구의 범위가 아니다.

## 1. 실행
프로젝트 루트에서 실행한다. 이 디렉터리는 검증 도구의 추적 소스 보관용이다. 실제 실행은 build/legion/balance_lab 아래에서 수행한다. 기존 공식 실행 서명의 입력 경로와 분리하여 기존 로그의 서명을 유지한다.

설치/갱신(기존 파일은 필요한 경우 백업한 뒤 복사):
```powershell
$dst = 'build/legion/balance_lab'
New-Item -ItemType Directory -Force $dst | Out-Null
Copy-Item balance_lab/run_balance_lab.ps1,balance_lab/run_candidate_batch.ps1,balance_lab/run_balance_lab.cmd -Destination $dst
```
다른 PC에서는 GODOT_CONSOLE 환경 변수를 해당 Godot console 실행 파일로 설정한다. 설치 복사 명령은 아직 별도 실행 검증하지 않았다. 기존 PC의 build 경로에 있는 원본 실행 파일은 검증 완료 상태이다.
Windows PowerShell 5.1, Godot 4.7.2.stable.official.ed1daf0bf 사용. 외부 패키지 불필요.
로컬에서 한 번 실행: build\legion\balance_lab\run_balance_lab.cmd
이 파일은 SelfTest → 병렬 동등성 확인 → 기존 대표 120전의 미완료만 실행 → 보고서 → 미승인 후보안 생성 순이다.
동일 명령을 다시 실행하면 완료 결과는 재사용한다.
기본 worker = min(4, max(1, floor(논리 CPU/2))). 명시적 -Workers 1..16 지원. 제품 프레임타임 측정은 하지 않는다.
기본 체크포인트는 180초 단위, 로컬 전체 실행 제한 없음. -BudgetSeconds는 원격 도구에만 필요할 때 사용한다.
실행 중 원본 소스, 데이터, 리소스, 엔진 버전을 수정하지 않는다. 프로젝트별 배타 잠금 및 전후 서명을 확인하지만 순간적인 외부 수정 후 원복까지 증명하는 것은 아니다.

## 2. 기존 자료
기준 공식 서명: E9678810F0D966FC947F1A5A3C3C6BAE6C8E284396857C6755BFD506B773A783
legacy_audit.json은 실제 기존 로그의 독립 JS 검증 결과이다. 새 PowerShell 스크립트 실행 결과가 아니다.
대표 120전 중 초기 89전 재사용, 후속 병렬 실행으로 31전 추가 완료. 총 120전, 0승, 120패, 오류 0, 미완료 0.
모든 기존 89전의 원시 로그, 공식 서명 sidecar, 식별자, 이벤트/강화/HP 회계, 장착 검증 완료.
S16 P0 seed501 lead는 606.35초에 패배, 요청 11544, 실제 입장 2332, 누락 9212, 미도래 2090. 마지막 패킷 190명 실제 입장 0.
기존 로그는 공식 서명에 의해 재사용하고 과거 추가 파일 해시는 없으므로 첫 import 때 새 guard에 앵커링한다.

## 3. 검증 계획
- Representative: S02/S03/S05/S09/S13/S16, seed501/502. 120전(기존 기준선 6 + 신규 114).
- Screen: 위 대표 P0 12전 + 후기 P1 6전 + S01 P0 2전 = 20전. 후보의 영향을 받는 ST만 골라 실행하고 전역 변경은 전체 Screen을 사용한다.
- Holdout: 16 ST x P0/P1 x seed521..524 = 128전. 별도 승인(-AllowHoldout) 전 실행 금지. 튜닝 시드 및 원본 501..520 인수 시드와 분리.
- Custom: 실제 stage/seed/tier/policy/aim_policy/upgrade_policy/element_policy/loadout/group JSON 목록. 일반 공 하단 이탈과 입장/종료 정책 등은 불변. 명시적 입력만 실행.
- 최종 원본 738전 및 정식 Export/수동/경제는 기존 명세와 verify_legion.ps1을 따르며 이 스크립트에서 자동 실행하지 않는다.

## 4. 결과 저장 및 판정
runs/<guard>/
  fingerprint.json: 공식 소스 서명, 추가 리소스 guard, 파일별 해시, 엔진 버전
  manifest-*.json: 모든 입력 조건, 케이스 키, 실행 스크립트 해시, worker 수
  state-*.json: RUNNING / VERIFIED / INVALID_SOURCE_CHANGED
  attempts/<case-attempt>/input.json, stdout.log, stderr.log, godot.log
  records/<case-key>.json: 원시 로그 SHA256, 결과·이벤트·메트릭·파생지표·출처
  progress/<case-key>.json: 저장 tick, 시도 횟수, 체크포인트 위치
  errors/<case-key>.json: 실행 실패 원인, 재실행 대상
  representative.report.json / .csv, screen.report.*, custom-<case-set>.report.*
  parallel-parity.json: 두 기존 기준 사례의 실제 병렬 재실행 동등성(시간계측만 제외)
  comparison-*.json: 다른 버전 동일 케이스 비교
  impact.json: 변경 파일 및 우선 재실행 ST
  proposed/: 미승인 후보 수치 JSON과 인덱스

원시 로그에는 10초 구간 HP와 피해, 적/강화 병력, 이벤트 ID와 진형, 시전/파생공/처치, 피해/회복, 요청/입장/누락, 방어·저항·지원 지표를 유지한다. record JSON에는 이벤트 및 metric totals를 정규화하여 저장한다. 시간창 원문은 raw log에서 재구성한다.
'COMPLETED'는 정상적으로 측정된 사례라는 뜻이며 패배도 포함한다. 'ERROR' 및 'PENDING'은 승패 집계에서 제외한다.
승패, 생존율(종료시간/설계시간), 예정 전체 대비 실제 입장률, 미도래 병력, 실제 요청 대비 누락, 최저/종료 HP 비율, DPS, 처치 수, S16 마지막 190/강화64 및 전체 13634/강화2450을 구분한다.
입장 회계, 강화 회계, 중복 키, 종료 규칙, cap, 일반 공 하단 반사 금지, 장착 조건, 성벽 HP 회계를 검증한다.
단일 속성은 액티브만 제한하며 기본공은 물리다. max 추가 강화 및 T0..T7 fixture 구매 비용은 실제 경제 달성 근거가 아니다.
실제 공별 최초 명중률, 일부 제어 지속시간, 수동 플레이·실제 보상 흐름은 추가 계측/테스트가 필요하다. 기존 로그로 계산할 수 없는 지표를 만들어내지 않는다.

## 5. 캐시 및 변경 영향
case_key = 정규화된 실제 전투 입력의 SHA256(그룹명 제외).
guard = 공식 소스+엔진 서명 + 추가 리소스 파일 해시.
동일 guard, 동일 case_key, 원시 로그 SHA256 일치, 결과 재검증 성공 조건에서만 현재 결과 재사용.
기존 공식 서명 자료는 별도 출처 표시. 완료·미완료·오류를 구분하며 오류는 -RetryErrors로만 다시 시도한다.
실행 중단 후 VERIFIED 상태를 받지 못한 native 결과는 원시 로그를 보존하되 자동 신뢰하지 않는다.
- seed/조준/성장/장착 변경: 변경된 case_key만 실행.
- 분석/보고서 변경: 원시 로그 재분석. 새로운 계측이 필요한 지표는 해당 사례만 재실행.
- ST 행 변경: 해당 ST 우선 검증.
- 몬스터 스탯 변경: 해당 ID를 포함하는 모든 ST 우선 검증.
- 스킬, 런타임, 공통 규칙, 엔진, 기타 리소스 변경: 영향 범위를 보수적으로 넓힌다. 엔진 변경은 호환성 게이트 별도.
서로 다른 서명 결과는 비교 및 탐색에 재사용하되 현재 버전의 인수 PASS에 합산하지 않는다. 영향이 없는 ST는 후보 탐색에서 생략 가능하나 최종 인수는 현재 서명으로 시행한다.

## 6. 후보 탐색
1. 기준선의 동일 seed 비교로 원인을 분리한다. 조준과 정책은 제품 능력치를 바꾸지 않는 진단이다.
2. 양 시드 모두 패배한 ST에 대해 Suggest는 hp_scale, damage_scale 각각 0.85/0.70 배율을 탐색 후보로만 생성한다. 해당 값은 실측 개선값 또는 승인값이 아니다.
3. 초기 탐색은 한 인자만 변경한다. 전투량, 생존시간, 입장 누락, 성벽 피해, 스킬 기여를 비교한다. 증거가 없는 극단적 일괄 조정 및 승리 강제 금지.
4. 조준/성장/추가 강화에도 광범위하게 실패하는 경우 공통 기본 공격, 공 수명/속도/발사 주기, 액티브 계수, 방어 수치를 별도 가설로 평가한다. 특정 병종이 피해를 집중시키는 경우 해당 병종 hp/damage/speed/period를 개별 비교한다.
5. 유력 후보만 정밀 탐색. 동일 시드와 동일 케이스로 paired 비교하고 다른 ST 및 S01 회귀를 검증한다. 521..524 holdout에서 과적합을 확인한 다음 정식 인수로 이동.
6. 승인된 후보만 격리 프로젝트에 적용한다. 원본에는 자동 적용하지 않는다.

Candidate 모드는 patch JSON의 baseline_signature, baseline_guard, changes[{table,id,field,before,after}]를 검증하고 새 lab/candidates 하위 폴더에만 복제한다. stages의 hp_scale/damage_scale, enemies의 hp/damage/speed/period, skills의 base/growth/cd 및 허용된 숫자 effect scalar만 변경 가능. 비수치 효과·몹 ID·수량·진형·일정·cap·승리조건·하단 반사 정책 변경은 거부한다.
run_candidate_batch.ps1은 명시적으로 승인된 experiment manifest를 받아 후보별 격리 복제/Import/동일 입력 재실행/paired 비교/순위 JSON을 한 번에 관리한다. 후보 간에는 순차, 후보 내부 케이스는 병렬이다. 동일 사례 집합끼리만 비교한다.
선별 우선순위는 기존 승리/전량 입장 회귀 없음 → 후보 승리 수 → 전량 입장 수 → 진행률 개선이다. 이는 탐색용이며 자동 출시 판정이 아니다. 특정 조건의 승리율 기준이나 잔여 HP 목표는 승인된 명세를 따른다.

## 7. 명령 예시 (실제 후보/holdout 실행은 별도 승인)
powershell.exe -NoProfile -File build\legion\balance_lab\run_balance_lab.ps1 -Mode SelfTest
powershell.exe -NoProfile -File build\legion\balance_lab\run_balance_lab.ps1 -Mode Plan -Suite Representative
powershell.exe -NoProfile -File build\legion\balance_lab\run_balance_lab.ps1 -Mode Run -Suite Representative -VerifyParallel -Propose
powershell.exe -NoProfile -File build\legion\balance_lab\run_balance_lab.ps1 -Mode Report -Suite Representative
powershell.exe -NoProfile -File build\legion\balance_lab\run_balance_lab.ps1 -Mode Suggest -Suite Representative -Stages 2,3
powershell.exe -NoProfile -File build\legion\balance_lab\run_balance_lab.ps1 -Mode Impact -BaselineReport <previous-report>
powershell.exe -NoProfile -File build\legion\balance_lab\run_balance_lab.ps1 -Mode Compare -Suite Screen -BaselineReport <previous-report>

후보 실험 manifest schema 예시(값은 실제 생성된 승인 대상 파일/케이스 키로 대체; 이 예시는 실행하지 않음):
{
  "schema": 1,
  "baseline_report": "runs/<guard>/representative.report.json",
  "baseline_signature": "<signature>",
  "baseline_guard": "<guard>",
  "candidates": [
    {"name":"S02-hp85","patch_file":"runs/<guard>/proposed/S02-hp_scale-85.json","case_keys":["<completed-case-key-501>","<completed-case-key-502>"]}
  ]
}

후보 배치 Plan:
powershell.exe -NoProfile -File build\legion\balance_lab\run_candidate_batch.ps1 -Mode Plan -ExperimentManifest <approved-manifest-path>
후보 배치 Run은 위 manifest와 함께 -Mode Run -ApproveCandidateBatch를 정확히 승인한 후 실행한다.
실행 전에 baseline 현재 guard 및 필요한 cache를 확인하고, 복제/Import 후 의도한 파일 외 변경을 거부한다. 후보 결과는 experiments/<manifest-hash>/ 아래 저장하고 자동 적용하지 않는다.

## 8. 후속 별도 검증
기존 legion_entry_probe_runner.gd는 입장만 분리하는 실제 movement/director fixture이며 후단 통과 개체 제거를 사용한다. 원인 분리용으로만 사용하며 전투 승리·실제 전량 입장 증거가 아니다. 현재 자연 전투 S16의 마지막 190/64와 전체 13634/2450 실제 입장은 반드시 제품 자연 전투에서 재확인한다.
경제·수동 플레이 및 추가 unique-ball telemetry는 본 배치 코드에 아직 구현하지 않았다. 제품 또는 tracked tests 변경 전 별도 승인 및 명세 정의.
추적 소스는 루트 balance_lab/에 보관하며 원시 로그, 체크포인트, 실행 레코드, 후보 복제본은 build/ 아래에만 보관한다. baseline_summary.json은 최종 verified 보고서의 경로를 제거한 요약이며 원시 증거의 대체물이 아니다.
SelfTest, 병렬 parity, 대표 120전, 자동화 저장 오류 수정 후 재검증은 완료했다. 후보 배치 스크립트는 구문 검사만 완료했고 실제 후보 복제/Import/실행은 NOT_RUN이다. 밸런스 개선과 정식 인수는 미완료이다.
