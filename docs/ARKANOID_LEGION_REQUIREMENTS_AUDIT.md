# Arkanoid Legion V2.1 요구사항 감사 — 2026-12-14

기준 main 664541d, 시작 작업트리 clean. 최종 검증 소스 DD0633DC6BE91BADB40C48CC18C99DEC5FF46A3E1DC3090F310B16CEB72641DD / Godot 4.7.2.stable.official.ed1daf0bf. 원본 기획, V1 저장, V5 수치, 49종/80구간 데이터 변경 없음. 밸런스 및 성능 튜닝 제외. 이 문서는 **부분 감사**이며 원본 전체 조항을 원자 요구사항으로 분해한 완전한 전수 대조표가 아니다. 원본 파일들을 읽어 확인한 범위에 한하며 전체 기획 충족률은 산정 불가. 아래 감사 단위만 기준으로 PASS 16/32 (50.0%), PARTIAL 13, FAIL 1, NOT_RUN 2. 검사 통과율과 구분한다.

## 기준과 검증 근거
- 원본: ARKANOID_STAGE_LEGION_DESIGN_V2_1.md, ARKANOID_STAGE_LEGION_DEVELOPMENT_SPEC_V2_1.md, SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md, SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md, architecture.md; 진행/인계/성능 문서 및 build/legion 자료. 전체 조항/코드 1:1 확인은 계속 필요하다.
- 실행: `& .\tools\verify_legion.ps1 -Full -Export -Resume -BudgetSeconds 100` 최종 해시 2회 78.130초 + 97.786초 = 175.916초. 첫 13/14 (Web QA 미실행), 재개 14/14, 실패 0. exit 2는 implementation-only에서 정식 인수 완료를 주장하지 않는 의도된 종료 코드. 근거 build/legion/summary.json 및 동일 해시 *.log.sha256. 원본 데이터 검사 181행, Legion quick 529, lifecycle 94, foundation 91, battlefield 1557, V5 model 1510, Native V5 2210, Native foundation 30, Web QA 65; strict/staged checkpoint parity PASS. 개별 체크 수는 원본 요구사항 수가 아니다.
- Web QA Chrome 158.0.8127.108. 실제 확인 캡처 build/web_qa_1nPpwh/web_battle.png, web_phase6_battle_853x480.png, build/v5_acceptance/product_battle_empty.png, product_battle_853x480.png, local/legion/spritesheet.png. Web의 적은 빨간 대체 사각형. 작은 viewport는 모바일 터치 검증 아님. Native 화면의 49종 실제 렌더 및 연속 궤적 미검증.

## 요구사항 대조 (부분)
| ID | 근거 | 항목 | 코드 | 판정 | 실측/검증 근거 | 잔여/수정 |
|---|---|---|---|---|---|---|
| 01 | 설계 §5; 개발 §2 L1 | 49종 병종 기본 수치·명칭·행동 문구 | data/legion/enemies.json; verify_legion_design.mjs | PASS | 49/49 원본 행 대조, 오류 0 | 세부 실행 행동은 08 별도 |
| 02 | 설계 §6; 개발 §2 L1 | 16 스테이지 시간·보정계수·수량 | data/legion/stages.json | PASS | 16/16 원본 행 대조 | 수치 불변 |
| 03 | 설계 §7.1~7.4; 개발 §2 L1 | 80구간 시간/진형/반복/ID/크기/일회성/강화 | data/legion/stages.json; spawn_schedule.gd | PASS | 80/80 행 대조 및 schedule quick | 실제 입장 누락은 14 별도 |
| 04 | 설계 §8; V5 | T0~T7 36개 노드 시험 랭크 | tests/legion_tiers.json | PASS | 36/36 원본 행 대조 | 제품 기본값 변경 없음 |
| 05 | 설계 §3.1 | 발사 안전 구역 64px, 몬스터 경계 | battlefield; enemy_field.gd | PASS | 4계절 launch geometry 및 경계 quick | 물리 경계 검사 범위 |
| 06 | 개발 §3 L2 | 49개 로컬 원본 셀 픽셀·크기 | monster_atlas.gd; local/legion/spritesheet.png | PASS | 224×224, 49 alpha cells, 원본/개별 파일 픽셀 대조 | 그래픽 파일 유효성 범위 |
| 07 | 설계 §5; 개발 §3 L2 | 49종 이름-원본 셀 의미 대응, 실제 개별 렌더 | monster_atlas.gd; battle_renderer.gd | PARTIAL | 아틀라스 직접 확인; 49셀 픽셀 검사 | 권위 있는 이름-셀 매핑 및 49종 런타임 캡처 미완 |
| 08 | 설계 §5; 개발 §6 L5 | 49종 고유 행동·공격/지원/강화 실제 전투 | enemy_state.gd; enemy_field.gd | PARTIAL | quick 행동·오라·공격 일부 검사 | 49종 개별 시나리오 전수 실측 미완 |
| 09 | 설계 §4 | 9 진형 초기 행 계획·전열/측면/후열 | spawn_director.gd; legion_runner.gd | PASS | 9종 배치 검사 및 Z 실제 190 패킷 회귀 | Z 강화 48 측면, 방패 45 16+16 |
| 10 | 설계 §4 | 9 진형 이동 중 유지/붕괴/재편 | enemy_field.gd; spawn_director.gd | PARTIAL | 기존 재편/행 계약 검사 | 시간 연속 캡처와 전 진형 실제 이동 검증 미완 |
| 11 | 설계 §4 X | 교차 진격 및 공격 | enemy_field.gd | PARTIAL | 측면 이동·파형 구현 확인 | 완전 교차 경로 및 공격 연속 증거 부족 |
| 12 | 설계 §4 Z | 독립 강화군·실제 공성 전술 | spawn_director.gd | PARTIAL | 초기 행·일회성 분리 검사 | S16 이동/공성 전체 미실행 |
| 13 | 설계 §7; 개발 §5 L4 | 일회성 생성 중복 방지 및 예약 수량 | spawn_schedule.gd; spawn_director.gd | PASS | schedule 검사, 80구간 원본 대조 | 실제 전 구간 완주는 별도 |
| 14 | 설계 §7; 개발 §5 L4/§9 L8 | 예정 시각 안에 병력 실제 입장 | spawn_director.gd; legion_campaign_runner.gd | PARTIAL | S01 214/214 자연 시뮬레이션; 이전 S16 누락 | 현재 S16 및 모든 단계 전수 재실행 NOT_RUN; 기존 실패 보존 |
| 15 | 설계 §3.1; V5 | 공 발사·반사·충돌·소멸 수치 | battle_runtime.gd; collision_math.gd | PASS | quick 경계/동시 요격/반사/수명 계약 | 연속 화면 확인은 16 별도 |
| 16 | 요청 실제 화면 | 공과 적의 충돌 전후 연속 궤적 | battle_runtime.gd; battle_renderer.gd | PARTIAL | Web 853×480 정지 캡처에 공과 적 표시 | 충돌 전후 프레임/실기 조작 미확인 |
| 17 | V5; 개발 전투 | 기본포와 보조포 및 시각 표현 | battle_runtime.gd; battle_renderer.gd; V5 model | PARTIAL | V5 모델 및 quick 발사 검사 | 기본포·보조포의 실제 화면 전수 확인 미완 |
| 18 | V5 개발 명세 | V5 모델 계약/스킬 트리 UI | scripts/ui; tests/ui/phase6_model_runner.gd | PASS | 1510 model, Native V5 2210, Web QA | 계약/검사 범위, 전투 물리 별도 |
| 19 | V5; 설계 전투 | 공격/방어 스킬의 개별 실제 효과 | battle_runtime.gd; enemy_field.gd | PARTIAL | quick 효과 및 V5 계약 검사 | 모든 스킬 레벨별 실제 화면/물리 전수 미완 |
| 20 | 설계 §1; V5 | 성벽 피해/보호막/회복/적탄/요격 | battle_runtime.gd; enemy_field.gd | PARTIAL | quick 피해·요격·동시 충돌 계약 | 전 병종 및 조합 실전 증거 부족 |
| 21 | 설계 §1; architecture | 계절별 전장·정지선 | scripts/world; battlefield runner | PASS | 1557 battlefield 및 quick 4계절 | 화면 전수 플레이 별도 |
| 22 | 설계 §1; lifecycle | 시간 승리/HP0 패배/종료 후 중단/16단계 전환 | legion_lifecycle_runner.gd; battle_runtime.gd | PASS | 94 lifecycle 및 quick 종료 검사 | 종료 직전 fixture, 자연 전수 완주 아님 |
| 23 | V1/V5; architecture | 저장 및 재개/일시정지/스킬 트리 | scripts/persistence; scripts/session; UI | PASS | foundation 91; checkpoint parity 2종; Native/Web QA | 기존 저장 구조 불변 |
| 24 | V5; 요청 | PC Native/Web UI 및 입력 | native QA; tools/web_qa.mjs | PASS | Native 2210+30, Web 65; 실제 캡처 | 테스트 범위의 PC 화면/입력 |
| 25 | 요청 모바일 | 모바일 Web 터치·화면·조작 | tools/web_qa.mjs | PARTIAL | 853×480 캡처/작은 viewport QA | mobile:false; 실제 터치 미검증 |
| 26 | 요청 에셋/배포 | 공개 Web 원본 몬스터 그래픽 | export_presets.cfg; battle_renderer.gd | FAIL | 최종 Web 실제 빨간 대체 사각형 | 라이선스 명확화 후 변경; 공개 배포 미수행 |
| 27 | 요청 검증 및 인수 | Native/Web 빌드 및 부팅 | verify_legion.ps1; web-qa.log | PASS | 로컬 Web export, PCK isolation, QA 및 Native 실행 | 공개 서버 배포·별도 Windows 패키지 인수 아님 |
| 28 | 요청 밸런스 계측 | 예정/요청/입장/누락/구간/피해/정책 통계 | legion_campaign_runner.gd; legion_tiers.json | PARTIAL | S01 현재 결과 및 이전 캠페인 로그 보존 | 병종별 생존·상세 공격·스킬 접촉·총 HP 증감 계측 추가 필요 |
| 29 | 요청 성능 계측 | 500/750/1000/1500 부하, FPS/P95/P99/CPU/GPU/메모리 | legion_load_runner.gd; performance analysis | PARTIAL | 기존 runner·raw profile 유지 | 현재 신규 부하·Web 부하·혼합 전투 계측 미실행 |
| 30 | 요청 보존 | 소스별 로그/실패 자료 보존 | tools/verify_legion.ps1; build/legion/archive | PASS | 새 실행 전 JSON 및 재시도 로그/스탬프 백업 실제 확인 | 일부 이전 이미지 파일 별도 버전 보존 미구현 |
| 31 | 요청 정식 인수 | 738 사례 정식 인수 실행 | tools/verify_legion.ps1 -Acceptance | NOT_RUN | 기존 실행 경로·기준 유지 | 이번 밸런스 튜닝 미수행, 정식 인수 미실행 |
| 32 | 요청 실제 플레이 | 16개 스테이지 자연 플레이 및 전 장면 시각 확인 | Native/Web 실제 플레이 | NOT_RUN | S01 자동 시뮬레이션만 완료 | 전 스테이지 사람 플레이/연속 캡처 미완 |

## 변경 내역 및 결정 사항
- spawn_director.gd: Z 강화 비방패/비보호막 근접병을 측면으로 분류; 실제 방패 roster의 크기와 간격을 합산한 2행 배치. 190 반복 패킷의 45번 32마리 16+16, 48번 강화 32마리 양 측면. 신규 소환·수치 수정 및 시험 플래그 제품 적용 없음. 실제 이동 전수 검증은 미완.
- legion_runner.gd: 제품 기본값에서 위 실제 roster 3개 계약 추가, 529 checks PASS.
- verify_legion_design.mjs: 원본 Markdown 직접 파싱, 데이터/성장표 독립 검증. verify_legion.ps1에 design-source 그룹 추가. Node 실행 파일 필요(기존 Web QA 도구 체인 사용). 이전 로그와 결과 자동 아카이브. 일반 실행 경로와 정식 인수 기준 불변.
- 라이선스: 원본 LICENSE.txt는 프로젝트 안 사용 및 변경을 허용하나, 원본/변형 standalone 배포 및 구매 없이 원본을 얻을 수 있는 다운로드/추출/재사용 제공을 금지. 무료 공개 Web PCK에서 추출 가능성 및 허용 범위가 명확하지 않아 원본 공개 패키징 하지 않음. 권리자 명시적 허가 또는 사용자가 승인한 별도 적법 원본 필요. 이름-셀 의미 대응도 권위 있는 매핑 자료 확인 필요. 사용자가 승인하기 전 임의 대체 그래픽을 완료로 판정하지 않음.
- 이전 실제 실패: 31B0FFD4 결과의 S03/S09 패배, S16 입장 누락. 원인·현 소스 재시험은 별도, 밸런스 목표 및 FPS 기준 변경 없음. 기능상 입장 누락 역시 잔여로 추적.
- 남은 우선순위: 49종 이름 매핑/동작 검증, 9 진형 동적 전술(특히 X/H/Z), 실제 공 궤적/스킬/포대, 모바일 터치 및 전체 캠페인 시각, 병종·스킬 상세 계측/부하 Web, 전체 조항 감사. Git commit/push/deploy 하지 않음.

## 2026-12-14 추가 원본 우선 감사 — 확정 규칙 / 미확정 후보 분리

사용자 지시: 원본 기획과의 일치가 주된 목표. 일반 하단 반사는 원문 확정 기능인지 먼저 대조한다. 기존 구현이나 회귀 검사 PASS를 원문 승인으로 해석하지 않는다. 원본 V2.1 설계 §3~8, 개발 명세 L1~L8, V5 계획 §4/8~12/22, V5 개발 명세 §4~7 및 architecture.md의 실제 계약을 대조했다. 아래는 이번에 확인한 상세 부분 감사이며 모든 문서의 모든 요구사항을 원자화한 완전한 전수 감사는 아직 아니다.

### A. 미확정 제품 동작/시험값 (사용자 결정 전 제품 정책 추가 변경 금지)
| ID | 원본 근거 | 현재 코드 및 값 | 판정 |
|---|---|---|---|
| U01 | Legion 개발 §7 L6-2; V5 §9.16/8.4; architecture 107행 | battle_runtime.gd: DEFAULT_LOWER_POLICY=LOWER_SINGLE_REBOUND; main._make_battle 기본 인자 사용 | 일반 1회 반사는 미확정 시험 후보가 제품 기본값에 적용된 상태. 광역 보호막 반사만 확정. 승인 필요 |
| U02 | V5 §12.2/12.5/22; Legion §7 L6-2 | battle_runtime._origin: main 중앙, wall_top-32; aux ±(80+48*floor(index/2)) | 구체 좌표/크기/조준 미확정 |
| U03 | V5 §12.2/22; Legion §7 L6-2 | configure aim=(W/2,wall_top*.25); accept 최소 상향32, 다중 각도0.10rad, 최소 y성분-.15 | 초기 조준/부채꼴 상세 미확정 |
| U04 | Legion 설계 §5.2; 개발 §6 L5 | enemy_field SHOT_SPEED=180, DEFAULT_WARNING=.35, MELEE_WARNING=.20, 다발탄 x간격40 | 44/47/49 명시 예고와 41 발수·총 피해는 확정. 기타 속도/경고/분산 상세는 시험값 |
| U05 | Legion 설계 §3.1/4/5.2 | enemy_state SHIELD_DEPTH_RATIO=.125, cooldown=period*(.85+.15*offset) | 방패 실제 돌출/공격 시차 범위 미확정 |
| U06 | Legion 설계 §4.1; 개발 §5 L4 | spawn_director GAP=4, W/L/Z .95, 기본 .8, H/X/Z 폭/측면 간격 및 V y오프셋48/X 파상16 | M .48/G .65/간격12는 원문 수치; 나머지 시험 기하를 원문 확정 수치로 오인 금지 |
| U07 | Legion 설계 §5.2; 개발 §6 L5 | enemy_field._lateral: ID15 ±12,17 ±20,29 ±40,35 ±48, 주기별 함수 | 회피 종류는 확정; 구체 진폭/시간은 미확정 |
| U08 | Legion 설계 §4.1 X | enemy_field._advance: world_width*.18, cos(age*.7) | 교차 경로 완성 증거 아님; 진폭/주기 미확정 |
| U09 | V5 §11/22; Legion 개발 §7 L6-5 | battle_runtime.accept: 가벽 폭16, 조준 x, stop_y 기준, 복수 walls 배열; 예약 전체 영역을 차단 | 폭/개수/실패/재시전/성장 중 진입은 미확정. 성장3초와 수명, 비겹침은 확정 |
| U10 | V5 §9.18/22; Legion 개발 §7 L6-5 | blockade line=enemy_stop_y*.5 | 위치 미확정, 월드 정의에서 제공하는 계약 필요 |
| U11 | Legion 설계 §5.2, 개발 §4 L3 | enemy_field.range_of sqrt(season), cap=world_size.y*.65 | 65%는 권장 상한, 높이 정의 명시 필요 |
| U12 | Legion 설계 §5.1, 개발 §6 L5 | enemy_state.receive_damage: 저항 .7, 오라 (1-reduction), 방패/보호막 흡수 | 추가 경감18%, 총상한50%는 시험/검토값; 임의 도입 금지 |
| U13 | Legion 개발 §3 L2 | enemies.json sprite_row/col 행 우선; 로컬 원본 49셀 | 이름-이미지 권위 매핑 미확정; 공개 배포 라이선스 차단 |
| U14 | Legion 설계 §5.2 | ID13/23/43에 ID10의 charge_period6/0.8/1.1/1.6 공통 설정 | 명시된 개별 값은 유지; 주기/지속 등 원문 없는 부분 후보 |
| U15 | V5 개발 §4-5 | skill_definitions: castleHP stage2, blockade4, frontstop5 (첫 가격25/35/40) | 원문 상세 명세가 명시한 통합 시험 가격. 사용자 최종 승인과 구별 |
| U16 | V5 §9.15 | battle_runtime._children: 고드름 간격14px, 상단96px | 연출 상세 구현 단계 결정 사항; 속도510/수명1.15/지름8/피해60%/관통1은 확정 |
| U17 | V5 §22; Legion 개발 §1/L6-6 | 경제 기본수급/드롭/재도전 횟수; V1 growth 미연결 | 신규 경제 및 저장 정책 범위 외/미확정. T0 무료 주입 금지 |
| U18 | Legion 설계 §3 및 §10, 개발 L7 | 활성+입장 대기 인스턴스 cap250/480/900/1600, compact 예약 별도 | 시험 상한. 원본 수량/입장/종료는 완화 금지; 성능 튜닝 제외 |

### B. 확정 기획과의 차이 및 검증 공백
| ID | 원본 근거 | 실제 코드/관측 | 상태/수정 우선순위 |
|---|---|---|---|
| D01 | 설계 §4.2 Z/전열 붕괴 | spawn_director.on_death/_spawn_slot는 원래 첫 행만 추적 | 이번 사용자 중간 지시 전 수정: Z 전체 방어 전열 및 대기 전열 front_pending 추적. 실제 Z 첫 행 사망 후 REFORM, 두 행 사망 후 BROKEN 확인 |
| D02 | 설계 §7.4 S15 구간3 X 고속 거미와 이동 강화·포격 교차 | _role_priority(X)는 돌격/회피만 flank, ID48 일반이라 S15 반복 46마리 모두 holding, 해당 실제 패킷에 flank 대상 0 | 코드상 확정 불일치. ID48의 일반 분류나 능력치는 보존하고 X의 전술 역할만 수정해야 함; 아직 미수정 |
| D03 | 설계 §4.1 X, 개발 §5 L4 | _advance의 제한 진폭 좌우 기동은 완전 교차 경로를 보장하지 않음. 720틱 S05 실측에서 이동·경계는 통과 | PARTIAL; 원문 제작 목표를 기준으로 충돌 없는 교차/중앙 유지 검증 필요. 수치 후보 승인과 분리 |
| D04 | 설계 §4 H 및 ST별 전술 | S08 H 실제 76명 전원 lane0; _role_priority가 일반 HP>=45를 front로 배정하여 25번 탱커도 앞. S08 §7.2는 방패/포식자 앞이라고 별도 명시 | 전열 탱커를 임의 측면 이동 금지. H 일반 목표와 스테이지별 배치 요구를 병종별 정리; 측면군이 있는 실제 roster와 중앙 지원/후열 유지 검증 필요 |
| D05 | 설계 §4.2, 개발 §5 | _reform은 막힌 개체마다 인접 열 탐색; REFORM→ADVANCE/ENGAGE 복귀나 방패-지원 쌍의 유지 전술은 별도 확인되지 않음 | PARTIAL; 재편 완료와 지원 보호를 실제 상태/좌표로 검증 |
| D06 | 설계 §4 V/W/M/G | row planner 수치와 단순 전진은 있음; 720틱 이동에서 비겹침/경계만 입증 | PARTIAL; V 중앙 선두 유지, W 1~3행, M 동종 블록, G 12px 간격 실제 이동·공격 검증 |
| D07 | 설계 §1/7.4; 개발 L4/L8 | S16 마지막 요청 896초, 종료900초; 과거 28/190, 이번 736초 isolated 12초 후 104/190 | 예정 전체 입장 미입증, 이전 실패 보존. 이번 isolated 실험은 마지막 4초 시험 아님. 시간표/종료/수량 임의 변경 금지 |
| D08 | V5 §12.5, 개발 L6 | Phase6Model.tick aux 발사 요청 있음, renderer 마지막 부분은 main origin만 draw | 보조포대의 독립적 화면 표현 미구현 확인(정확한 포대 외형/좌표는 미확정). 실제 발사량/주기와 발사 위치별 표시 검증 필요 |
| D09 | V5 §9.16, §8.4 | battle_runtime._collision는 활성 shield+HP>0+half_ratio>0에서 반사. renderer에는 실제 성 보호막 반사폭 표시가 없음 | 물리 구현 있음, 화면 표현/실측 미완. 일반 하단 반사는 별도 후보 U01 |
| D10 | V5 §9.20, 개발 L6-4 | _collision_effect는 물리 사건별 호출과 ball uid/generation/split/contacts로 제어. 명시적 event_id 중복 방지 계약 전체 확인 필요 | PARTIAL; 기존 collision clock/dense/corner 테스트 보존; 원문 event_id, ball_id, generation 중복 규칙 전수 추적 |
| D11 | 설계 §5.2, 개발 L5 | 49종 행동값을 각 action에서 수동 대조, 기존 _species는 사거리 강제 배치/직접 함수 호출 | 일부 행동/수치 일치 확인; 실제 경고→이동→공격→충돌→지원 전수 검증 별도 |
| D12 | 개발 L1 | legion_catalog action은 양수/attack_kind/range 검사; action별 필수 키·상한은 전수 확인 미완 | 검증 공백. 개별 행동 필수 값 및 누락/오타 거부 계약 보완 |
| D13 | 개발 L2 및 사용자 요구 | 공개 Web 대체 사각형 | FAIL; 권리 및 이름 매핑 확정 필요 |
| D14 | 개발 L3, 사용자 모바일 | battle_screen._unhandled_input은 ScreenTouch 지원; 기존 QA는 작은 viewport+마우스 | 실제 모바일 터치 이벤트 및 UI 전수 실측 미완 |
| D15 | 개발 L7/요청 | diagnostic_enabled에 기존 병종/스킬/성벽 raw/net 계측 일부 있음 | 생존시간/normal-enhanced 별 상세 및 Web 부하 등 전수 검증 미완 |
| D16 | 개발 L6-1/7.1 | runtime.accept는 ended 및 request_id 확인. 모델의 실제 adapter 경로 외에서 호출 가능한 시작 전 요청 검증, 악성/누락 요청 계약 전수 미확인 | PARTIAL; 원문에 있는 거절 무소비 및 현재 전투 확인을 테스트 |

### C. 독립 정적 대조 결과
- 이번 실제 읽은 V5 정의에서 원본 §4.2의 39개 ID/유형/AND/OR 목록 39/39 일치. AND42, OR11. 원본 §8.2~8.4 기본값/성장/영구최대/추가최대/CD 39/39 일치. skill_map.gd 상대 좌표 39/39 일치(격자96). 직접 파일 비교(JS; Node 제품 검사에 아직 영구 연결하지 않음). 수치 불일치 0은 UI나 물리 효과 전수 검증을 뜻하지 않음.
- 이전 181행 대조는 기본 병종 정의/시간표/성장표 검증. action 세부 수치, 18개 스킬 실제 효과 및 현재 시험 정책은 별도 추적.
- 원문 기획 및 데이터 원본 변경 금지. 불명확한 하단 규칙·배치·조준·기타 정책의 확정 또는 제거는 일괄 사용자 결정 대상으로 유지. 밸런스/FPS 실험은 시작하지 않음.

### D. 이번 추가 코드 및 실제 검증 이력 (사용자 중간 지시 전)
- 소스 07AE4A488F165E59F8CF04D980A808C44C769AF346E6B22D1F34554960898A1D, Godot4.7.2. spawn_director.gd front_pending 및 Z 양 전열 추적, tests/legion_runner.gd 9종 실제 원본 packet isolated 720tick, Z REFORM/BROKEN, 부분 입장 전열, 공 궤적 검사. Quick 547/547, 이전 529 대비18개 증가. 원본 수치/정책 기본값 변경 없음.
- 9종 실측 12초 요청/입장 M8/8 W24/24 V22/22 L26/26 R18/18 H76/76 G52/52 X64/64 Z190/104. LEGION_FORMATION_TRACE 2초 간격+마지막, LEGION_FORMATION_STATE. 움직임·비겹침·경계 증거이지 전술 완전 충족/정상 캠페인 증거 아님.
- LEGION_BALL_TRACE의 기존 일반 반사 1회 fixture: 5틱 적 충돌,14틱 하단 반사,23틱 적 충돌,32틱 소멸. 일반 하단 반사 규칙은 원문 미확정이므로 이 결과는 기존 시험 후보 회귀 증거일 뿐 원문 PASS에 포함하지 않는다. 향후 확정 wideShield 실제 시전/반사를 독립 검증.
- 지정 명령 3회: 85.116초(12/14, native-v5 FAIL45, web-qa 미실행), 29.018초(13/14 native-v5 2210/2210 재실행 PASS), 1.608초(13/14; web-qa 이전 소요97초 대비 100초 예산 내 여유 부족). 현 summary 13/14, failed0, web-qa NOT_RUN. 이전 Web 성공 stamp DD0633DC는 현재 해시 아님. Native 간헐 실패 원인 미확정. 실패 archive/20261213T153307311Z-07AE4A48-62ebed018a49489aa74a003f593ca978/native-v5-b6b62597d37e4f0c9f70ed5d7b917f5b/. 실패 삭제 금지.
- 기존 32개 부분 감사 단위의 전체 상태를 이번 일부 추가 검사로 PASS 상향하지 않음. 특히 원문 미확정 제품 기본 설정 U01은 신규 잔여. 최신 전체 기획 충족률 산정 불가.


## 2026-12-14 — 원본 우선 후속 구현: S15 X, 보조포대, 광역 보호막, V5 원문 검증

- 기준: 이전 부분 감사 D02/D08/D09 및 U01. 원본 설계 §4.1, §7.4 S15 구간3, V5 §8.4/§9.16/§12.5, 개발 L6. 일반 하단 정책은 미확정이므로 제품 DEFAULT_LOWER_POLICY 및 기존 후보 검사는 변경하지 않았다. 원본 수치/시간표/병종 분류/저장 구조 변경 없음.
- scripts/legion/spawn_director.gd: ID48 고속 거미를 X 진형의 좌우 기동군으로 분류(카탈로그 일반 역할은 보존). 실제 S15 구간3 360초 첫 패킷 seed501, 720틱 격리 실행, LEGION_S15_X: 137 요청/137 입장, 거미 좌23/우23, 중앙 유지군91(지원13/원거리78), 전진 및 역할 계약 PASS. D02 분류 결함 수정; D03 완전한 교차 경로와 전술 검증은 PARTIAL. 이 fixture는 원본 패킷을 독립 실행하며 이전/후속 군단을 제외; 정상 캠페인 결과가 아님.
- scripts/legion/battle_runtime.gd + battle_renderer.gd: 실제 발사 _origin을 사용하는 cannon_origins()로 보조포대 표시 연결. 모델의 aux/auxexpand 값 그대로 사용. shield_reflection_span()을 충돌과 표시에서 공유, 활성 상태+양의 흡수량+양의 반폭인 경우에만 반사 표시. 기존 포대 마커 스타일 재사용, 보호막 파란 3px 표시선은 시각화 선택이며 물리/배치/강화 수치 변경 아님. 구체적 포대 위치·외형, 일반 하단 규칙은 승인 필요.
- tests/legion_runner.gd: 기본포1/보조0·2·4개의 실제 발사 요청 수와 독립 위치·피해0.55B 검증. 광역 보호막 1랭크 전장 W*0.16 전체 폭 및 흡수량 소진 제거. 기존 신규 궤적 fixture는 일반 하단 1회 반사 대신 실제 wideShield 시전으로 변경: LOWER_EXIT는 격리 시험에서 일반 반사 영향을 없애기 위한 후보일 뿐 제품 채택 아님. 5틱 적 충돌 y424.0096(+360), 14틱 보호막 반사 y471.9807(-360), 23틱 재충돌 y424.0289(+360); 적 HP47.25→46.25→45.25, 일반 반사 카운터0. 실제 물리 함수, 정지 표적과 시험 피해1, 시계/전체 전투의 자연 플레이 증거 아님. 기존 하단 후보 검사는 삭제/완화하지 않았다.
- tests/ui/phase6_native_runner.gd: 격리 Gallery에서 실제 모델 성장/시전 및 실제 전투 renderer 연결, seed501 S01 180틱, 1024x576 캡처. build/v5_acceptance/legion_aux_shield_active.png 직접 육안 확인(포대5, 파란 보호막 반사선, 원본 몬스터와 공), archive/20261213T154628395Z-D16E9F1C-847c79eae99942d08cb78371e3844c28/legion_aux_shield_active.png 별도 복사. QA 전용 성장/재화 fixture이며 제품 초기 성장 변경 아님. D08/D09 시각 구현과 Native 증거 확보, 현재 Web 및 실제 사용자 조작 검증 잔여.
- tools/verify_legion_design.mjs: V5 원본 §4.2 및 §8.2~8.4 직접 파싱, 실제 skill_definitions.gd/skill_map.gd의 ID/type/AND/OR/좌표 39행, 기본/성장/최대/추가/CD 39행 비교; 관계 53개. 기존 V2.1 181행 유지. 최종 design-source.log: enemy49 stage16 segment80 tier36 v5Node39 v5Numeric39 v5Edges53 errors[] (원본 표 259행, 관계 별도). 계산 공식·최종 효과·화면은 별도 테스트. verify_legion.ps1 signature에 V5 원본 두 문서 추가; 변경 시 -Resume 기존 PASS 재사용 방지.
- 실행 이력: Godot 4.7.2.stable.official.ed1daf0bf, 기존 명령 -Full -Export -Resume -BudgetSeconds 100 실제 4회. AD17DEFA 15.740초: 신규 테스트 ready 타입 추론 오류 2건, core 6/14 실패1, 수정 후 9BD3259D 89.042초: quick563, Native2210, 13/14. 최종 D16E9F1C0A3EDA96355E0500741EAEC42CEF2A56E13F2B5BE1F372AA9B67105C 89.520초 + 재개1.611초: design-source PASS, Legion563/563, lifecycle94, Foundation91, Battlefield1557, V5 model1510, Native V5 2216/2216, Native Foundation30, Web export/PCK isolation 및 strict/staged checkpoint parity PASS. 구현 13/14 실패0; Web QA NOT_RUN: 이전 Web 실측97초 + 2초 여유에 대비해 100초 명령의 초기 소요 후 부족. 이전 Web 로그 stamp DD0633DC는 현 해시가 아니다. 더 긴 예산 명령은 별도 승인 필요. 실패/이전 결과 archive 보존. 기존 정식/성능 기준 변경 없음.
- 미완: 원문 전체 조항의 완전 전수 감사, X 완전 교차/H/V/M/W/G 및 군단 동적 전술, 49종 개별 행동/이름-외형 매핑, 공개 Web 라이선스, 최신 Web QA/모바일, S16 전량 입장, 스킬 전체 실제 효과, 상세 계측. 기존 32개 부분 감사 분모를 임의 변경하거나 자동 검사를 기획 완료율로 환산하지 않는다. 밸런스/성능 튜닝/커밋/푸시/공개 배포 없음.
