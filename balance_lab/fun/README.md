# AFI contract — 초기 구현
기존 Balance Lab에 추가한 독립 offline 도구. 제품 물리, 기존 후보 실행기, 데이터를 수정하지 않는다.
- design_targets.json: 사용자 가중치 및 고정 stage, 초기 가설. 세부 targets 미보정(null).
- afi_contract.mjs: score band 함수, design/measurement validation, 16-stage equal aggregation, missing-data 방어, historical report accounting, 36-case plan.
- pilot_existing_aim_cases.json: 기존 Custom runner 호환 입력. P0, legacy/lead/skill-aware, 4 ST×3 seed×3 aim. 실행 안 됨. Passive/Reflection 신규 AI가 아니다.
- historical_baseline_audit.json: 기존 representative report 요약 검사. 실제 새로운 전투 결과가 아니다.
- 상세 명세: ../../docs/ARKANOID_BALANCE_LAB_FUN_SPEC_V1.md.

프로젝트 루트에서 (실행 명령 예시, Windows CLI 미실행):
```powershell
node .\balance_lab\fun\afi_contract.mjs selftest
node .\balance_lab\fun\afi_contract.mjs plan
node .\balance_lab\fun\afi_contract.mjs audit .\build\legion\balance_lab\runs\68D77518F71A3B24A46BB4A6A36C66AD62DE63317759AD336825712AA62CCDF1\representative.report.json
node .\balance_lab\fun\afi_contract.mjs score <measurements.json>
```
score는 실제 엔진 측정 bundle(명세 참조)만 수용한다. targets를 보정하지 않은 경우 AFI=null. 기존 report를 score에 입력하지 않는다. evidence_id 문자열 형식만 검사하며 검증된 실제 증거로의 연결은 후속 adapter 책임이다. 모든 결과의 promotion_allowed=false.

기존 runner로 실행하려면 설치된 runner와 추적 소스 해시, guard, Godot 버전부터 확인한 후 Custom suite -CaseFile에 pilot JSON을 전달한다. PowerShell 실행·후보 적용·holdout은 각각 승인 범위에서만 실행. 현재 스크립트는 이를 실행하지 않는다.

## 고속 탐색 및 진척도 (2026-12-14)
`fast_fun_screen.mjs`와 `fast_stage_screen.mjs`는 기존 cohort/mechanism 모델 및 저장된 보정 계수를 이용해 수치·일정을 탐색한다. 실제 Godot 실행이나 제품 변경은 하지 않는다. 결과는 각각 `fast_fun_screen_result.json`, `fast_stage_screen_result.json`에 보존했다. `fast_screen_verification.json`은 저장 함수 재실행 결과이며 Windows CLI 실행 결과가 아니다. `PROGRESS.md` / `progress.json`의 고정 15항목을 기준으로 진행률을 보고한다. PARTIAL/BLOCKED는 완료에 포함하지 않는다. 최종 적용값은 별도 검증 전 미확정이다.

## 국소 공 물리 및 강화 수치 탐색
`node .\balance_lab\fun\local_physics_screen.mjs` (정적 fixture, stdout JSON). `node .\balance_lab\fun\rank_scalar_audit.mjs` (39개 스킬의 rank/extra 스칼라, 비용, 명목 DPS 검사). 결과와 재실행 검증은 `local_physics_result.json`, `local_physics_verification.json`, `rank_scalar_audit_result.json`. 실제 Godot/Windows CLI는 미검증. 모델 결과를 AFI에 직접 입력하거나 제품에 자동 적용하지 않는다.
