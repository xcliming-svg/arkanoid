# Arkanoid Balance Lab — 재미·밸런스 상세 개발 명세 V1.0
작성일 2026-12-14 | 상태: 사용자 목표 확정 / 평가 세부 가설 미보정 / 구현 착수
대상: arkanoid main, Godot 4.7.2 GDScript. 제품 수치 변경, 배포, 정식 인수는 이번 저장 범위에 포함하지 않는다.

## 1. 목적 및 승인 범위
AFI 0~100 목표 적합도와 ABI 0~100 난이도/경제/성장 적합도, API 인간 선호 예측을 분리한다. RBI는 동일 평가 버전·프로토콜·측정 범위에서 baseline AFI > 0일 때 100×candidate/baseline; 절대 점수 차이도 기록한다. RBI는 인간 재미 증가율이 아니다. AFI 100은 목표 충족이지 보편적 재미 보장이 아니다.
사용자 확정: 반사25, 탄막25, 성장20, 긴장15, 개입10, 다양성5. 성장/재도전 중심, 초반 직접 조준·후반 조작과 탄막 병행, 누적 수량과 체감 밀도 중심, 초반 점진적·후반 폭발적. 기존 39개 노드/53 연결과 49종의 공격 방식 및 16개 제한시간 고정. 적 등장 시각/간격 최적화 허용. 일반 하단 반사 없음, 활성 광역 보호막 및 가벽 반사 유지. 기존 60Hz, strict-row, fixed-time, 기존 cap 250/480/900/1600 유지. 최초 일정 실험은 종류·크기·강화·일회성·총수 및 진형을 보존한다(설계상 보수적 선택, 총수 변경 승인 아님). 경제 보상 정책은 별도 확인.
16 ST 시간(초): 180,240,300,360 / 360,480,540,600 / 600,720,780,900 / 720,840,900,900. 9420초, 최대 565200틱/독립 16전. 전장: 1024×576 / 1280×720 / 1536×866 / 2048×1158. 밀도 분모는 전체 월드가 아니라 front_field_rect() 면적.

## 2. 현행 자산과 설계 변경
기존 balance_lab/run_balance_lab.ps1, run_candidate_batch.ps1, verify_legion_parallel.ps1, fast_sim*.mjs 및 build/legion/balance_lab의 서명/guard/원시 로그를 재사용. 기존 runner는 단일 실제 전투를 실행하고 PowerShell은 case_key, guard, raw log SHA256, 체크포인트, 검증된 캐시를 관리한다. 신규 Python 환경 또는 별도 물리 엔진은 만들지 않는다. Node.js는 현행 도구와 동일한 기술 선택이며 의존성 설치 없음.
기존 fast_sim은 1초 cohort/row-flow 근사 및 과거 patch group 학습. 실제 반사 궤도·공 계보·입장·AI 능력·승리의 증거가 아니다. F0/F1 후보 탐색에만 사용하고 도메인 외 추정과 불확실성 표시. 독립 engine holdout에서 ranking 성능을 확인하기 전 자동 탈락 금지.
대표 report guard 68D77518F71A3B24A46BB4A6A36C66AD62DE63317759AD336825712AA62CCDF1, source signature E9678810F0D966FC947F1A5A3C3C6BAE6C8E284396857C6755BFD506B773A783: 120전 완료, 0승, 0 전량입장, 오류0. 16전 자연 전투 문서의 1승/15패와 별개. 신규 fun/historical_baseline_audit.json은 report 행의 독립 집계/회계 확인만 수행; raw hash 재검증이나 최신 소스 전투를 뜻하지 않는다.

## 3. 평가 및 데이터 계약
기계 판독 기준: balance_lab/fun/design_targets.json (schema 1, AFI-1.0-draft). 27개 세부 항목의 배점은 이전 제안; 상위 배점만 사용자 확정. 가설 범위는 정규화 단위로 기록. 모든 목표 함수 targets=null, calibration=UNAPPROVED: A,L,U,B 및 미정 지표를 데이터 없이 확정하지 않는다. 완전한 측정·목표가 없으면 AFI=null. 기존 report의 AFI/ABI/API는 NOT_MEASURED.
q_band(x): A<x<L에서 100(x-A)/(L-A), L<=x<=U 100, U<x<B에서 100(B-x)/(B-U), 그 밖 0. A<L<=U<B. higher/lower는 bad에서 0, good에서 100, 사이 선형, 외부 포화. 지표마다 선택. AFI=sum(points_i×q_i/100). stage scope는 각 ST에서 사전 정의된 cohort와 관측 기간으로 측정하고, q를 16 ST 동일 가중 평균. campaign scope는 실제 비교군 전체의 값으로 별도 계산(중복 평균 금지). 기본 소스/동일 프로토콜/평가 버전/동일 대상 cohort와 seed를 사용한다.
측정값: schema=1, design_version, protocol_id, source_signature, source_kind=ENGINE_MEASURED, gates, metrics. stage 지표 metrics[id].stages["1".."16"] = {status:"MEASURED",coverage:"FULL",value:number,evidence_id:string}; campaign 지표는 metrics[id] 자체에 동일 필드. 데이터 없는 경우 null 또는 status=MISSING; 분모0과 미관측을 0점으로 위장 금지. 실제 실행된 정상 패배는 유효한 balance 결과. 미도달 후반부는 별도 coverage 및 진행률로 기록. 최종 스코어는 완전 관측 cohort에서만 계산하고 승리 조건으로 선택된 표본이라는 사실을 명시한다. 전체 도전 성공률은 별도 ABI로 보고, 중도 탈락 후보가 높은 부분 AFI로 선발되지 않도록 한다.
게이트: contract, accounting, observation, entry, performance, balance 각 PASS/FAIL/NOT_RUN. 최종 제품 적격은 모두 PASS + 보정 승인 + 완전 관측; 승격 자동화 금지. afi_contract.mjs는 점수 산출/입력 구조 검사만 하며 evidence_id의 실제 파일 존재나 원시 해시를 인증하지 않는다. 그런 증명은 기존 검증 실행기 및 후속 어댑터가 담당. test_fixture은 실제 합격으로 처리 금지.

### 3.1 세부 지표 정의 (실험 가설; 표본/밴드 보정 후 고정)
| ID | 배점 | 집계/정의 |
|---|---:|---|
| reflected_damage_share | 7 | 이미 반사된 공 또는 반사 사건 유래 효과의 실제 HP+방패+배리어 감소 / 전체 유효 공격 피해. 직접/파생 별도 보고. 첫 접촉의 직격 피해는 해당 반사 이전. |
| productive_reflection_rate | 5 | 반사 후 다른 유효 타격 또는 요격에 기여한 물리 공 / 실제 반사 물리 공. 원인 이벤트 선후 관계 필수. |
| unique_targets_per_root | 5 | 최초 공 계보당 서로 다른 피해 입은 적 uid 수 평균(미명중 root 포함); 물리 공당 값도 보조. |
| reflection_aim_gain | 5 | 동일 빌드/전투/seed/인지 범위/행동 주기의 반사탐색 vs 직접조준 쌍대 효용 상대 변화. |
| reflection_path_diversity | 3 | 고정 각도 bin×위치 bin의 유효 반사 분포 정규화 entropy, 충분한 표본 필요. |
| effective_ball_density | 5 | 기여한 물리 공의 전장 내 활성 time integral/관측시간/전장 면적×1e6. 시간창 귀속/지연효과 보존. 전체 밀도 별도. |
| enemy_occupancy | 4 | 전장에 clip한 적 점유 영역 union/전장 면적, 시간가중 평균. 근사 격자 사용 시 오차 검증. |
| effective_contacts_per_second | 5 | 실제 유효 접촉/관측초; 무효 접촉, DOT, 폭발 다중 피해를 별도 기록. |
| chain_burst | 5 | 고정 1초 창의 같은 root 또는 동일 원인 계보 유효 이벤트 수 P90; 중복 없는 타격/처치 지표 별도. |
| spatial_coverage | 3 | 고정 전장 정규화 격자에서 실제 공격 궤적/접촉이 방문한 셀 비율. 초반/후반 공간크기 보정. |
| density_duration_share | 3 | 사전 보정된 목표 유효 밀도 구간 내 시간/계획된 평가 구간. |
| upgrade_gain | 5 | 동일 상황·seed에서 합법적 다음 rank 전후 효용 변화 분포. |
| growth_acceleration | 5 | 동일 표준 상황 T0..T7의 비용 정규화 성장 기울기, 후기/초기 비율. 초기 0이면 미정의. |
| skill_synergy | 5 | 동일 비용/조건의 2×2 교차효과 M_AB-M_A-M_B+M_0, 기준 효용 정규화. 해금 제약 위반 조합 제외. |
| investment_efficiency | 3 | 합법적 구매/코인 지출당 성과 개선. 실제 경제 미연결 시 미측정. |
| non_stagnant_upgrade_share | 2 | 사전 보정된 최소 의미 개선폭을 넘는 합법적 구매 비율. |
| threat_exposure | 4 | 예상 유입 피해/유효 방어 여력을 조합한 위험 구간 시간비. |
| threat_recovery | 4 | 위험 진입 사건 중 정해진 회복 창 내 안전 복귀 비율; 위험 사건 없는 경우 별도 상태. |
| pressure_relief_alternation | 3 | 위험/휴식 hysteresis crossing 횟수/분; 같은 사건 반복 계수 금지. |
| response_opportunity | 2 | 위협 인지 가능 시점부터 실제 피해까지의 대응 가능 시간 분포(중앙값 등 protocol 고정). |
| late_climax | 2 | 마지막 20%의 전투 위협 또는 유효 충돌 강도/중간 40%의 강도. |
| active_aim_gain | 4 | 능동 조준 vs 고정 조준, 동일 스킬 사용/빌드 쌍대 상대 효용. |
| timing_gain | 3 | 상황적 스킬 발동 vs 즉시 발동, 동일 조준/장착 쌍대 효용. |
| target_selection_gain | 2 | 위험 기반 표적 vs 제약된 랜덤 표적, 동일 조준 갱신/스킬/빌드. |
| defensive_intervention_gain | 1 | 동일 조건, 상황 대응 방어 vs 사전 정의 기준 정책의 효용 차이. |
| viable_build_share | 3 | 동일 예산/합법 빌드 중 목표 ABI·핵심 지표를 만족하는 비율. |
| build_specialization | 2 | 여러 빌드의 상황별 비교 우위 및 비지배 특성 보유 비율; 전 구간 지배 빌드 감점. |
효용 U의 분모 및 구성(진행률, 유효 피해, 생존 HP 등)은 먼저 정적 fixture와 실제 결과를 보고 고정; 다른 지표에 중복 계산되는 가중치 효과 점검. 위기의 예측 horizon, entropy bin, 최소 관측량 및 상대 분모 하한도 protocol 버전에서 확정. targets.json의 선호 범위는 실험 가설, 제품 값이 아니다.

## 4. 함수 단위 계측 및 상태 전달 (후속 구현)
| 파일 / 함수 | 계측/변경 내용 |
|---|---|
| battle_runtime.gd configure/start/detach_model | 선택적 telemetry collector 주입, 기본 null, 전투 수명·격리. 기존 combat_metric 연결 유지. |
| _new_ball / _children / _accept_world_request | uid 유지, root_uid, parent_uid, source_skill/launcher, spawn_tick, source_event, generation. 파생 계보 연속성. |
| _next_event / _claim_event | 기존 (ball.uid,event_index) identity 재사용. subevent ordinal 추가. 중복 계측 금지. |
| _hit / _move_ball_motion | 실제 적 접촉 및 반사 여부 분리. pierce 남은 경우 반사로 세지 않는다. 직격 damage는 bounce 이전이다. 반사 동시 효과는 event cause를 별도 표시. |
| _collision / _resolve_boundary | 현재 kind=wall은 측면/상단/가벽/보호막을 합친다. 선택된 후보에 surface_kind와 surface_id만 전달, tie/corner 판정·물리 순서 변경 금지. |
| _collision_effect / _move_chainbomb / _aoe / _damage | 폭발, 시간 효과, 파편 및 직접/파생 피해에 source context 전달. 기존 skill별 actual 집계와 대조. |
| _burn / enemy_field.settle_burn / _step_areas | DOT/장판에 원인 스냅샷 저장; refresh 전 due tick은 이전 원인 귀속. 겹치는 area 및 비중첩 burn 계약 유지. |
| enemy_state.receive_damage / enemy_field.damage | 실제 HP, shield, barrier 감소 및 overkill 구분. 적 사망 제거 이전 스냅샷 확보. 회복 및 오라 별도. |
| _move_ball / _finish / step | 하단 이탈/수명/종료 사유. cleanup 전에 모든 활성/대기 공 terminal event. fatal tick에도 누적 이벤트 유지. |
| enemy_field.step / _attack / _support | 실제 입장 시점, 공격 예고, 적탄, 공격·지원 이벤트, 위험 시간창 측정. |
| spawn_director.request_until/_reserve/_spawn_slot/admit/finish | request/queue/admitted/entered/expired/not_due/사망 회계. 강화와 normal 별도. |
| phase6_model.buy_rank/refund_rank/buy_upgrade/cast/tick/apply_castle_damage/credit_coins | 합법적 비용/강화/발동/쿨타임/실패/회복/방어 회계. 현재 combat_metric 활용. |
| tests/legion_campaign_runner.gd / tests/legion_skill_aim.gd | 동일 빌드에서 aim, timing, targeting, growth 정책 직교 비교; 기존 정책은 그대로 유지. |
| tests/legion_checkpoint.gd | collector 상태, pending root, effect provenance, 시간창, 마지막 기록 event cursor 및 새 RNG stream이 있을 경우 전부 보존. 현재 RUNTIME/FIELD/DIRECTOR/UNIT 필드 리스트에 필요한 상태만 추가. 동일 checkpoint 버전·signature·patch·agent·metric protocol 확인. 이전 형식 자동 혼합 금지. |
현재 runtime._damage는 skill만 받아 root 정보 없음. 단순히 기존 reflected count와 skill damage를 곱해 반사 후 피해를 추정하지 않는다. phase6_model.apply_castle_damage는 gross/absorb/overkill/recovery report가 이미 존재. 공 uid와 event_index도 기존 구현 존재. 신규 물리 규칙 없이 정보 전파 및 계측만 확장.

### 4.1 이벤트 스키마 및 비용
run_header: schema_version, run_id, source_signature, guard, engine, patch_hash, case_key, stage, seed, tier, build_id, agent_id, protocol_id, metric_version, clock_hz.
event: tick(int), sub_time(0<=sub_time<=DT), entity_id, root_id, parent_id, event_index, subevent_index, type, skill_id, surface_kind, target_id, target_species, enhanced, applied_hp/shield/barrier, cause_id, position/velocity_before/after(optional).
event types: BALL_CREATED, CONTACT, REFLECTION, DAMAGE, DERIVED_CREATED, DOT_APPLIED, DOT_TICK, AOE_CREATED, INTERCEPT, BALL_ENDED, SPAWN_REQUEST/ADMITTED/ENTERED/EXPIRED, CAST, PURCHASE, HP_CHANGE, END. 서로 다른 entity namespace 또는 type 사용. 시간 동일한 사건은 실제 handler 순서를 event ordinal로 보존한다. 기록 순서를 정렬해 물리 실행 순서를 변경하지 않는다.
기본 search mode는 온라인 카운터·root 집계와 고정 1초 window; p50/p90/p95/최대 및 time integral. audit mode는 선택된 소수 사례의 전체 이벤트, 대량 파일 I/O는 틱 바깥 flush. 좌표 샘플 0.1~1초 후보, 격자 비용 비교. 공수/대기수 피크 측정은 실제 tick 상태. window 통계의 missing/partial 마킹과 terminal cleanup 회계를 포함. 메모리, CPU P95, 이벤트 유실을 계측 OFF/ON 및 실제 high-load fixture에서 검증. 구체적 허용 overhead는 최초 측정 후 설정.

## 5. 파라미터 주입과 보호 계약
기존 Candidate 모드의 격리 복제, baseline_signature+guard, before/after 검증을 우선 사용한다. 원본 직접 수정 금지. 기존 후보 허용 리스트는 enemies hp/damage/speed/period, stages hp_scale/damage_scale, skills base/growth/cd와 지정 effect scalar. 실제 candidate 생성기와 reconcile_balance_spec.mjs는 schedule, max, extra를 거부하므로 기존 계약을 우회하지 않는다. 변경 범위 확장 시 manifest schema 2, validator, 독립 승인 명세 및 oracle 수정 경로를 동시에 개발한다.
enemy values: legion_catalog.configure(raw_enemies,raw_stages)에서 데이터 검증. stats()에서 stage HP/damage 및 size/enhancement 배율이 이미 적용됨. 글로벌·계절·그룹·개별 배율은 정확히 한 번씩, 우선순위/순서·원본값 명시. 동일 변경 중복 거부. enemy_state._init은 stats의 사본을 사용. enemy_field._lateral/charge 등 수치는 기존 고유 방식 안에서 조정.
skill values: Definitions.NODES에서 base/growth/max/extra/cd, effect. phase6_model._init은 현재 const Dictionary 참조를 _defs에 저장하므로 실험용 in-memory 주입 시 deep copy 후 첫 구매 이전 검증. 기존 value()의 A/P/D 차이, rate=base/(1+growth*r), speed=base*(1+growth*r), crit cooldown 특례 유지. 스킬 고정 그래프 req/owners/type/id/targets/해금 계약, max 변경 시 기존 T0..7 fixture의 합법성 확인. fixture 재정의 필요 시 새 protocol. 기본 count 실제 허용 1..4, aux_0..3 등 runtime request 계약 전 rank+extra 검사. 과거 fast_sim_README에 count.base=2+rank3×1=5로 발사 거부된 사례 존재. defense는 0<=ratio<=1, positive lifetime/rate/cooldown 등 필드별 한계. 잘못된 후보는 즉시 INVALID_PARAMETER.
일정: 5 contiguous segments/ST, start/end 정수, request_end<=end, repeat 및 실제 schedule expansion 일치, event ID 구성(stage:segment:repeat:troop index), once는 첫 요청 한 번. 병종×size×enhanced×once 총량 및 진형 보존. 실제 request 횟수·예정수는 독립 오라클로 검증. S16 기존 runner Validate-Result가 at=743으로 190/64를 고정 검사한다. 일정 최적화 시 이 고정 timestamp를 없애는 것이 아니라 승인된 candidate schedule manifest에서 마지막 packet identity/총량을 계산하는 별도 검증 경로를 만들고, 기존 원본 인수의 743 oracle은 유지한다. 변경 전 896초/변경 후 743초 이력 혼용 금지. fixed-time 900초는 고정. full_entry는 실제 입장만 인정, offscreen/admitted/pending을 포함하지 않는다. entry 불량으로 유리한 후보 제외.
실험 후보는 immutable JSON, canonical 해시, 변경명/범위, 생성 알고리즘+seed, 승인 상태, baseline. 새 schema와 원본 기존 runner를 섞지 않는다.

## 6. 에이전트·성장·경제
A0 고정 조준/무액티브, A1 랜덤, A2 전열, A3 위협, A4 반사, A5 통합 고급. 기존 P0~P3는 숙련도의 순서가 아니다(장착 우선순위도 변함). 첫 저장한 pilot_existing_aim_cases.json은 P0 및 동일 빌드에서 legacy/lead/skill-aware를 비교하는 36개 기존 runner 호환 사례만 포함. A0/A4 등 신규 구현은 별도. 에이전트 조준 주기/지연/오차/계획 horizon은 실험 변수, 실제 화면 밖 적·미래 스폰 금지, 사람 제약은 실제 플레이 기록으로 보정. 현재 기존 _aim은 position.y<0 제외 정도이며 모든 인간 인지 제한과 동일하다고 가정하지 않는다.
성장은 combat fixture vs 경제 campaign을 분리. 기존 _build_tier의 credit_coins(100000)는 합법 rank 재현용 테스트 자원; 실제 성장 경로 아님. 제품 _coins 초기 300; price=20+5*(stage-1)+15*level. 전투 중 bonus 초기화 현행, 실제 코인 획득/보존/패배 후 정책은 문서 U17 및 실제 호출 흐름 재확인 필요. 정식 ABI 캠페인 구성: 난이도30, 재도전25, 스테이지 연속15, 경제15, 상성15(제안). 실제 경제 연결 전 ABI 전체 null, 전투 진행률 등 관측값은 별도 보고. 첫 도전/5회 누적 성공 범위는 config 가설. 재도전 seed 정책(현행 main에서 session hash+stage)과 변경 후보를 분리 검토. 강제 주입/무적/가짜 보상 금지.

## 7. 실험 순서 및 예산
E0 기존 과거 보고서 독립 검사 → E1 기존 36-case aim pilot, S01 재현성 추가(캐시 서명 일치 시 재사용) → E2 telemetry parity/의도적 반례 9×2 ST×2 seed=36 → E3 8그룹 Morris r=4, 36 후보×2 상황×2 seed=144 → E4 동일 16후보×3 알고리즘(Random/Sobol/BO)×2 상황×2 seed=192 → E5 MAP-Elites 반사/밀도 2축 품질·다양성 → E6 전체 16 ST 독립 seed 및 실제 캠페인.
초기 그룹: 공격력 .5..2, 공 속도 .75..1.75, 발사 빈도 .75..2, 수명 .75..2, 파편/분열 .5..2, 생존력 .75..2, 적 HP .5..1.5, 적 공격 .5..1.5(모두 배율, 후보 범위 가설). 생존력은 HP/방어/회복의 공동 가설; 정확한 필드별 변화 제한. 개수/최대 단계는 이산 및 중복 조합 제거. 이후 적 이동/공격 주기/스킬 cd/radius/등장 일정은 별도 영향 단계.
Morris mu*와 sigma는 스크리닝이지 pair interaction 증명 아님; 순위 안정성 부족 시 경로 추가, 상위 2×2 교차 및 seed 반복. BO vs Sobol vs Random 동일 시작점, 평가 예산과 CPU 시간 비교; optimizer seed 반복, 선택되지 않은 탐색용 seed 및 holdout 분리. MAP-Elites는 archive coverage/QD-score/최고 AFI 및 독립 검증 통과 셀 수로 비교. 단일 최적화 방법을 승률만으로 결정하지 않는다.
F0 static, F1 30~90초 실제 국소 fixture 또는 기존 근사 모델(F1a/F1b 분리), F2 대표 full stage, F3 16 ST, F4 실제 성장/재도전. late fixture 결과는 정상 도달 데이터로 인정하지 않는다. short/full rank correlation(예: Spearman), top-K recall 및 거짓 탈락을 비교하고 검증 전 자동 탈락 금지. 예산은 상한 제안이며 실제 ticks/s 및 병렬 메모리 비용으로 재계산. 동일 seed도 RNG 소비가 달라질 수 있으므로 사건별 stream은 별도 검증 후 도입. 60Hz 유지.
Holdout: 기존 521..524의 128전 gate 유지; 추가 통계 검증은 탐색과 분리한 seed 최소 20부터 시작, 불확실성 크면 추가. 기존 738 정식 검증, manual/economy/Web/성능 게이트는 별도, 대체 금지.
순위: 우선 무결성/필수 제약 → ABI 또는 측정 가능 balance 조건 → AFI core minima → AFI, CPU 시간, 신뢰구간, 다양성. 최초 AFI80/ABI80 및 반사·탄막·성장 각 60/100은 검증 전 가설. 인간 쌍대 비교로 AFI 보정과 API 학습(Bradley–Terry/logistic, 플레이 순서 무작위, 동일 연출; 개인 선호와 일반화 구분). 새 게임 요소 시 version bridge로 과거 버전 재측정, 신규 항목이 기존 raw log에 없으면 재실행.

## 8. 회귀 테스트 및 완료 게이트
| ID | 검증 | 판정 |
|---|---|---|
| T01 | 원본/오버라이드 없음, 계측 OFF/ON 동일 seed | 상태 hash/승패/틱/HP/스폰/공/이벤트 순서 동일(계측 필드와 경과시간 제외) |
| T02 | 직격 → 벽 반사 → 다른 적, pierce/적 반사 | 원인 분류, 중복/과대 피해 0, 첫 직격 후 반사 구분 |
| T03 | 가벽/활성 보호막/상단/측면/corner/tied shot | 물리 동등, surface 분류 정확, 일반 하단 이탈 |
| T04 | 분열/재분열/파편/고드름/폭발/장판 | root/parent 및 실제 event ID 연계, 중복 사망/피해 없음 |
| T05 | burn refresh 및 deadline 직전 tick | old provenance, D 이후 이벤트 없음 |
| T06 | fatal tick, 수명 만료, 정상 종료 | 생성=종료+활성 회계, final flush, 손실 없음 |
| T07 | stage request/entry/enhanced, S16 | 예정=요청+미도래, 요청=입장+미입장; 기존 및 candidate oracle 분리 |
| T08 | 계측 OFF/ON/중단 재개 | deterministic event and window parity, resume duplicate 0 |
| T09 | 파라미터/스킬 graph/type/NaN/count>4/negative/timing invalid | fail closed; 원본 바이트 미변경 |
| T10 | score missing/denominator0/NaN/band/weights/coverage | null 또는 명시 오류, partial AFI 금지 |
| T11 | 무의미 탄막/공격 과다/자동승리/성장 제거 | 해당 세부 점수의 기대 방향 검증, 전체 승리 강제 금지 |
| T12 | 동일 합법 빌드 조준/전략 독립 비교 | 다른 조건 동일, 인간 제약 및 실제 요청 검증 |
| T13 | 고밀도/메모리/CPU/렌더링 | target device budget 별도 확인; 기존 performance gate 유지 |
| T14 | 기존 foundation/legion/738/Web/native | 제품 반영 전 원래 요구사항 재검증 |
| T15 | calibration/version bridge/holdout | 동일 기준 재평가, 미사용 seed에서 CI 및 효과 확인 |
T01~15는 향후 개발 인수 목록. 현재 새 파일의 순수함수 synthetic 14개는 T10 일부에 해당할 뿐 위 15개 제품 인수 완료가 아니다. 작업마다 구현→실행→수정→재실행, 실행 차단은 NOT_RUN.

## 9. 현재 저장·구현 상태와 실행
신규 파일: fun/design_targets.json, fun/afi_contract.mjs, fun/pilot_existing_aim_cases.json, fun/historical_baseline_audit.json, fun/README.md, 본 명세. 기존 제품 코드, 기존 후보 runner 및 원본 수치는 변경하지 않았다. V8 순수함수 selfTest 14/14 및 실제 historical report 120행 검증 완료. Windows Node CLI 및 Godot 실행은 별도 정확한 명령 승인 전 NOT_RUN. 현재 AFI/ABI/API null. Node CLI는 stdout에만 쓰며 실험 실행이나 데이터 변경을 수행하지 않는다. raw evidence provenance 검증·telemetry adapter·새 schedule/강화단계 후보·신규 agents·Morris/BO/QD·campaign은 후속 구현.
공식 연구 참고: Talakat https://arxiv.org/abs/1806.04718 ; PXI https://playerexperienceinventory.org/instrument ; Morris https://salib.readthedocs.io/ . 연구 기법을 게임 전용 점수로 그대로 인증할 수는 없다.
