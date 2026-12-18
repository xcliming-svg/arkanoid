# 코인·하트 드롭과 공 시각화 V1 개발상세기획서

작성일 2026-12-15 · 기준 main 926a457 · Godot 4.7.2 Standard / GDScript / Compatibility · 1024×576, 60 Hz

[원 설계](ARKANOID_DROP_ECONOMY_IMPLEMENTATION_PLAN.md)의 §3–8을 실제 코드에 연결하는 실행 명세다. 원문 작성 당시의 문서 전용 상태와 과거 로그는 이 작업의 구현·검증 결과에 포함하지 않는다. 현재 이 문서의 구현 및 검사 상태는 모두 NOT_RUN이다.

## 1. AI 작업 범위와 순서

사용자가 구현을 지시하면 아래 D1–D6을 같은 작업에서 순서대로 구현하고 검증한다. 설계 요약이나 계획만 작성하고 끝내지 않는다. 각 단계에서 수정 파일, 호출자, 테스트 증거를 연결한다. 원문의 초기값을 V1 기본값으로 구현하고 측정 결과에 따른 수치 변경은 별도 제안으로 남긴다.

- 시작 시 프로젝트 루트 및 하위 AGENTS.md, README, 원문, 현재 브랜치·HEAD·staged/unstaged/untracked와 관련 호출자를 묶어서 확인한다. 기준과 달라졌으면 실제 코드에 맞게 조정하고 차이를 기록한다. 현재 원문은 미추적 파일이다. 두 기획서와 사용자 변경을 보존한다.
- 변경은 이 프로젝트의 관련 소스·최소 게임 리소스·테스트·검증 도구·설명에 한정한다. 실제 사용자 저장 데이터와 원본 팩은 건드리지 않는다. 브랜치 변경, git add/commit/push, 배포, 외부 업로드, 의존성 설치는 이번 범위 밖이다. 테스트는 격리 저장소에서 실행한다.
- 시작 300코인, 가격 20 + 5 × (노드 계층 − 1) + 15 × 현재 레벨, 환불 이력 복원, 임시 강화, campaign_version=1 및 retry 호환성을 보존한다. 새 경험치·해금·자동 수집 입력·전투 시간·적 능력치·피해 공식·전면 UI 교체는 추가하지 않는다.
- 모든 PowerShell 조회는 의존성별로 모은다. 최종 검증은 §5의 단일 스크립트 호출에 모으고 사용자에게 단계별 명령을 넘기지 않는다. 실패 원인을 고친 뒤 필요한 재검증도 한 번에 묶는다.

## 2. 구현 항목과 인터페이스

### D1. 원본과 공 판정

1. 프로젝트 옆 pixel-cursors-icons-r4/LICENSE.txt 및 x1/{orb,coin,heart}.png를 읽기 전용으로 확인한다. Willosuna 라이선스는 게임 사용과 변형을 허용하며 원본·가공 이미지를 팩, 라이브러리, 컬렉션으로 재배포하는 것을 금한다. 공개 소스 포함 권리를 단정하지 않는다. 공개 가능 범위가 불명확하면 무시되는 local/ 하위에서 필요한 게임용 파일만 생성하고 재생성 방법과 로컬 Export 포함 여부를 기록한다. 게임에는 res:// 상대 경로만 사용한다. 원본 팩이 없는 환경에서도 시작이 깨지지 않게 하고 누락을 검사 실패로 보고한다.
2. 공개 포함 범위가 확인된 경우 assets/world/balls, assets/world/drops를 사용한다. SOURCE.md에 출처·라이선스·원본 해시·변환표·생성 경로를 적는다. 코인 9×9, 하트 9×8은 그대로 쓴다. 7×7 orb의 알파와 #181420 외곽선을 보존하고 본체·강조 픽셀만 치환한다. 일반은 #F0EEF5, 화염과 폭발은 #F59632 / #FAD246, 냉기는 #468CE6 / #5ADCF0. 런타임 이미지 생성과 전체 modulate 재착색을 피한다. Nearest, mipmap 없음, UID와 .import 보존.
3. scripts/session/phase6_model.gd의 tick() 기본공 10→14, aux_0..3 10→7, skill_request() 일반 액티브 16→14. size는 기존 scalar, frag/firefrag 자식 6, split 부모 반경 상속, icicle 자식 8을 유지한다. scripts/world/player_ball_world.gd의 accept → _add 및 _radial·고드름 생성 경로 전체에 source, render_role(main/aux/child), visual_key를 전달한다. generation=0인 자식도 있으므로 생성 경로에서 역할을 지정한다. bomb/chainbomb의 색을 바꾸어도 전투 element는 보존한다. 원문 §3의 skill 매핑을 따른다.
4. combat_view.gd에서 공 중심과 2×radius로 그린다. 물리 좌표를 반올림하지 않는다. 스프라이트는 미리 로드하고 적 탄환과 장판은 현행 유지. 기본·보조 반경 7/3.5, 스킬별 sweep·경계·반사·피해 회귀를 검사한다.

### D2. 사망 이벤트와 순수 보상 계산

scripts/world/legion_simulation.gd의 _kill()에서 emitted 가드 안쪽, _units.erase 이전에 기존 payload에 center = u.center(), hp_hits = u.stats.hp_hits, death_tick = now_tick을 값으로 복사한다. instance_id는 해당 전투 내에서만 유일하다. 분열 부모와 실제로 죽은 각 자식은 개별 사건이다. 페이즈 전환, 생성 실패, 만료, 해제, 생존 종료에는 사건을 만들지 않는다.

scripts/world/drop_rules.gd를 추가한다. roll(death, economy_rules, seed)는 상태를 변경하지 않고 정수 코인 배열과 하트 개수를 산출한다. 기존 economy_rules()의 coin_multiplier, fountain_chance, fountain_extra, heart_count를 사망 틱에 읽는다. 현재 HP나 실제 피해량을 가치로 사용하지 않는다.

| 대상 | 기본 가치 V | 기본 코인 수 N | 하트 확률 | 성공 개수 |
|---|---:|---:|---:|---:|
| 일반 N | hp_hits 1–5 | 1 | 5% | heart_count |
| 정예 E ST04–07 / 08–12 / 13–16 | 10 / 14 / 20 | 1 | 10% | heart_count |
| 분열 S / C | 2 / 1 | 1 | 5% / 3% | heart_count |
| 보스 B ST08 / 12 / 16 | 60 / 112 / 180 | 12 / 16 / 20 | 100% | heart_count + 2 |

- 전투 seed, stage, instance_id와 고정된 서로 다른 salt로 heart, fountain, rounding, visual 난수를 분리한다. 전역 난수·적 스폰 RNG를 소비하지 않는다. 테스트용 경계값 주입은 순수 계산 함수에서 처리한다.
- 분수 판정은 처치당 한 번, 랭크당 6%다. 성공 시 k=fountain_extra=2, 실패 시 k=0. n=N+k, m=roundi(coin_multiplier×10), scaled=(V+k×(V div N))×m. T=(scaled div 10)+[0..9 균등 정수 < scaled mod 10]. 정수 나눗셈으로 계산하며 사망당 한 번만 반올림한다. 앞 T mod n개는 (T div n)+1, 나머지는 T div n이다. 각 값 ≥1, 합은 T여야 한다.
- 하트는 풀 HP에서도 독립 생성한다. heart_count는 이미 1+랭크다. 각 하트 +2 HP, 상한 초과분 소멸. 낙하 중 구매나 환불로 확정 수량·가치가 변하지 않는다.
- 고정 예제는 ST04 E 코인 5랭크 분수 성공 3개 합 45, ST08 B 같은 조건 14개 합 105(8짜리 7개, 7짜리 7개), N 가치 1 코인 1랭크 분수 실패 시 10%만 2다.

### D3. 낙하와 렌더링

- scripts/world/combat_world.gd가 전투별 seed와 새 RefCounted인 scripts/world/drop_world.gd를 소유한다. start/clear에서 토큰·미승인 배치·효과·ID·통계를 초기화한다. step(shield_width, rules) 호출자를 모두 검토한다. 프로덕션과 전체 전투 테스트에서는 규칙을 반드시 전달하고 단독 물리 fixture의 기존 호출은 호환한다.
- sim.step() 반환 직후 CombatWorld만 drain_deaths()를 한 번 호출한다. 마지막 틱에도 수행한다. 종료 후 now_tick이 더 이상 증가하지 않으므로 별도 드롭 시계를 쓴다. 기존 토큰만 1틱 전진한 뒤 신규 토큰을 경과 0으로 등록한다. 토큰은 전투 내 순번, 사망 ID, 종류, 값, 생성·지연·기간 틱, 시작·현재·목표 위치를 가진다.
- 목표 y = wall_top − 이미지 높이/2, x는 중심에서 일반 ±12, 보스 ±32 이내로 분산한 뒤 이미지 반폭만큼 필드 안쪽으로 제한한다. 시작점은 처치 중심이다. 거리 d=max(0, 목표 y−시작 y), 기간 ceil(60×clamp(0.35+d/900, 0.45, 1.25))틱. 최초 약 6틱 최대 8px 상승 후 가속 낙하, 상단 제한, 마지막 틱에 목표로 고정한다. 보스는 2–3그룹, 지연 최대 15틱. 총 90틱 이내다. 물리 충돌·Tween 콜백에 지급 권한을 주지 않는다.
- snapshot()은 표시 데이터만 제공한다. combat_view.gd의 sim.ended 조기 반환을 분리해 정산 중 전장·성벽·드롭·HUD가 보이게 한다. 장판 → 적 → 드롭 → 플레이어 공·적 탄 → HUD 순으로 그린다. 착지 효과 9–15틱, 실제 회복량만 표시하고 +0은 생략한다. 고액·보스 팝업을 넣으면 6틱 단위로 합산해 30틱 표시한다. 효과가 결과 전환을 지연시키지 않는다. 256개 동시 표시, 512개 부하를 측정하고 토큰을 임의 삭제하지 않는다.

### D4. 도착 지급과 전투 종료

1. DropWorld는 같은 틱 도착분을 하나의 배치로 보관한다. 배치 ID와 합계 조회 → 모델 반영 → 성공한 동일 ID만 승인·제거한다. 처리 중 재진입과 중복 승인을 막고 성공한 배치를 다시 적용하지 않는다. 모델 반영과 승인 사이에는 await나 추가 화면 전환을 두지 않는다. 계산·검증 실패 시 부분 지급, 무한 재시도, 정상 결과 처리를 금한다.
2. Phase6Model.apply_drop_rewards(coins: int, heal: float) → Dictionary를 추가한다. _battle_active, !_ended, battle 모드, 일시정지 여부, _interactive, !_publishing, !_requesting, HP>0을 검사한다. 음수·비유한 값·coins > 2147483647 − 현재 잔액을 변경 전 거부한다. 실제 회복량=min(heal, max_hp−hp). 잔액과 HP를 함께 반영한 뒤 변동 시 한 번만 _publish()한다. 풀 HP 하트만 도착해도 소비 성공이다. 기존 credit_coins/set_health를 연속 호출하지 않는다.
3. scripts/main.gd의 _physics_process()에서 유효한 60Hz 틱마다 아래 순서를 지킨다. 전투 진행 및 정산 처리는 전체 전투 runner에서도 같은 코드를 호출할 수 있도록 분리한다. 모델은 잔액과 HP, 월드는 토큰과 시계, main은 화면과 저장을 소유한다.

| 상태/사건 | 처리와 다음 상태 |
|---|---|
| 전투 중 | model.tick → 규칙 스냅샷 → combat.step → 사망 수집·낙하 → 오류·치명 피해 우선 판정 → 생존 시 배치 반영 → 시간·킬·결과 갱신 |
| 일시정지, 스킬트리, 다른 계절 미리보기 | 해당 월드와 잔여 틱을 보존한다. 누적 시간을 추가하지 않고 복귀 후 이어간다. |
| 승리, HP>0 | 해당 틱 도착분을 먼저 반영한다. 대기분이 있으면 SETTLING, 없으면 바로 결과로 간다. |
| SETTLING | sim.step과 model.tick을 호출하지 않는다. 드롭만 60Hz로 진행·지급한다. 일시정지는 정산도 멈춘다. 90번째 틱의 도착분까지 승인하고 대기분이 남으면 오류로 보고한다. |
| 승리 정산 완료 | 최종 통계 확보 → set_combat_status(..., true) → _stop_combat() → _show_stage_result() → 기존 결과 신호 1회. 결과 내부의 체크포인트와 ST16 최종 승리 예외를 유지한다. |
| 패배 또는 같은 틱 HP=0 | apply_castle_damage()가 이미 end_battle()을 호출할 수 있다. 같은 틱 도착분과 미도착분을 폐기하고 이전 지급분은 보존한다. 패배 결과와 retry 저장을 한 번만 수행한다. |
| 오류·중단·새 게임·메뉴 종료 | 잔여 보상 자동 지급 금지. 오류는 명시적으로 노출하고 정상 승리·진행 저장을 금한다. 실제 월드 해제 시 관련 상태를 모두 정리한다. |

정산 플래그는 한 곳에서 소유하고 다른 계층은 이를 조회한다. 정산 중 발사·수리·쿨다운·타이머·공격·구매·스킬·조준·화면 전환·스테이지 시작·수동 저장을 차단한다. HUD 표시와 모달 일시정지·복귀는 유지한다. _interactive=false만으로 정산을 표현하면 main의 조기 반환으로 지급까지 멎는다. pause 해제 시 set_interactive(true)가 정산 잠금을 풀지 않도록 모델 명령과 UI 양쪽을 검사한다. 결과 저장 실패 시 기존 안내와 재저장 경로를 유지하며 보상을 재적용하지 않는다. 저장에는 반영된 코인과 기존 영구 상태만 담는다.

## 3. D5 자동 검증과 회귀 기준

| 검사 대상 | 필수 증거 |
|---|---|
| tests/drop_economy_runner.gd 신설 | 모든 표 경계, 랭크 0/5, 분수 양쪽, 나머지 0–9, 코인 합·최솟값, 하트 1–6/보스 3–8, 동일 seed 재현과 시각 RNG 독립성. 각 확률 조건별 고정 seed 10만 표본, 절대 오차 0.5%p 이내. 실패 건수 0일 때만 ARKANOID_DROP_ECONOMY_OK 및 종료 코드 0 |
| 사망·시간 | 직접·화상·장판·광역·파편·관통·분열·보스 최종타, 중복 hit, 같은 틱 다중 사망, 만료·페이즈 전환 제외. 최초 위치, 지연, 27/75/90틱 경계, 화면 왕복, 환불 후 가치 고정 |
| 모델·정산 | NaN/INF·음수·잔액 한도·부분 실패·재진입·동일 ID 재승인·풀 HP·초과 회복·치명 피해 동시 도착. 마지막 틱 처치, 빈 큐, 90틱, 중간 pause, 저장 실패와 재시도, 다음 전투·신규 세션 초기화 |
| tests/ui/phase6_model_runner.gd | basic shot 직경 기대 10→14의 근거는 원문 §3.1. aux shot 7과 일반 액티브 14, size와 자식 예외를 추가한다. 기존 발사 수·피해 계수·스킬 효과 검사는 유지한다. |
| tests/combat_integration_runner.gd | _single()의 직접 drain은 fixture 준비로 격리한다. _full_s01()은 sim.ended 뒤 정산까지 실행한다. 무강화 조건을 유지하고 300 + 실제 지급 − 지출 + 환불 = 최종 잔액을 독립 집계로 검증한다. 처치가 있어도 지급 경로가 끊긴 경우를 잡는 확정 착지 fixture를 추가한다. _app()의 즉시 종료 가정은 빈 큐와 유한 정산으로 분리한다. 기존 요청·면적·시간·승패·체크포인트 검사를 유지한다. |
| UI·리소스 | Native 및 실제 Web에서 봄/겨울, 메인·보조·자식 크기와 색, 보스+분수, 하트 최대 수량, 겹침, 착지 HUD, 정산 상태를 캡처·검토한다. 기존 HUD 불변 비교가 정당한 수입으로 바뀌는 구간만 분리하고 pause 불변 검사는 그대로 둔다. 물리와 화면 테스트 결과를 분리한다. |

## 4. D6 경제 측정과 문서

tests/combat_balance_runner.gd의 fixed_center_no_manual_casts_no_drops 표기를 실제 정책과 일치시킨다. 무드롭 비교는 명시적인 테스트 fixture에만 남긴다. 종료 후 정산을 포함하되 전투 시간과 정산 시간을 분리한다. 원문의 과거 49킬·잔여 HP를 새 결과의 기대값으로 고정하지 않는다.

- ST01–16 × 고정 seed 1234, 2345, 3456 × 무강화·합법 성장·공격·방어·경제 특화 정책을 비교한다. 임시강화 사용 여부, 구매 우선순위, 조준·발사 정책 및 실제 구매 내역을 기록한다. 선행 조건과 예산을 만족시켜 공개 구매 API로 fixture를 만들고 기존 --growth 경로·크기·스테이지 검사를 유지한다. 시작 자금이 다른 비교군은 따로 표시한다.
- 원시 JSON과 단계·정책별 표본 수, 중앙값/p10/p90, 입장·처치·승패·재도전, 지급/미도착/소멸 수량과 가치, 시간당 코인, 보스 비중, 구매 수·지출·잔액, 생성/실효/초과 회복량을 기록한다. 프레임 시간과 FPS는 실제 렌더링에서 측정한다. 세 표본의 분포는 탐색 자료로만 사용한다.
- 각 시점에 생성 가치 = 지급 + 낙하 중 + 미승인 + 소멸을 검사한다. 승리 직후에는 낙하 중·미승인·소멸이 모두 0이어야 한다. 하트는 생성 회복 잠재량을 실효·초과·대기·소멸로 분리한다. 재시작한 측정은 동일 소스·파라미터의 완결된 행만 재사용한다.
- README와 필요한 경제 노드 설명·한국어 번역을 실제 동작과 맞춘다. 가격과 저장 형식은 유지한다. 변경 제안은 실제 수입 분포와 함께 별도로 보고한다.

## 5. PowerShell 일괄 검증 계약

구현 AI는 **tools/verify_drop_economy.ps1**을 만들고 루트에서 한 번 호출한다. 아래는 스크립트 내부 순서다. 사용자에게 명령을 나눠 실행하도록 요청하지 않는다. tools/combat_remaining_verify.ps1은 feature/combat-rework 브랜치를 강제하므로 main에서 그대로 호출하거나 그 가드를 제거하지 않는다.

1. -Godot 인자, PATH의 godot/godot_console, 기존 검증 도구의 로컬 콘솔 후보 순으로 실제 4.7.2.stable을 확인한다. 웹 템플릿, Node의 내장 WebSocket, Chrome/Edge를 확인한다. 경로와 공백은 인자 배열로 처리한다. 실행별 build/combat_rework/yyyyMMdd_HHmmss_fff/에 로그·지표·캡처를 분리한다. 이는 기존 growth와 캡처 도구에서 허용되는 경로다.
2. tools/verify.ps1 -Godot <확인한 콘솔> -Export를 호출한다. Import, 기동, Web Export, index.html/wasm/pck, PCK 기동과 ARKANOID_VERIFY_OK를 확인한다. Export가 막혀도 독립적인 헤드리스 검사를 계속한다. tools/check_pack.gd를 확장해 새 테스트 제외 및 필요한 텍스처 포함을 격리 프로젝트에서 확인한다.
3. 콘솔의 --headless --path . --script 옵션으로 tests/ 아래 foundation_runner, ui/phase6_model_runner, battlefield_runner, enemy_catalog_runner, legion_runtime_runner, drop_economy_runner, combat_integration_runner의 .gd 파일을 실행한다. balance는 같은 형식에 -- --stage=번호 --seed=값 및 필요 시 --growth=경로를 붙여 §4 전체를 순회한다. 각 실행의 성공 마커와 실제 표본 수를 대조한다.
4. Native는 별도 GUI 실행으로 tests/native_ui_runner.gd, tests/ui/phase6_native_runner.gd, tests/combat_integration_runner.gd -- --capture를 검사한다. 기존 combat 캡처 규약에 맞춰 ARKANOID_UI_QA_LOOP=combat, ARKANOID_COMBAT_RUN_DIR=res://build/combat_rework/<실행ID>를 공백 없이 설정한다. 이번 실행의 통과한 ui_regression/assertions.json 경로를 ARKANOID_UI_GEOMETRY에 넣고 verify.ps1 기본 출력에 맞춰 ARKANOID_UI_WEB_BUILD=web으로 node tools/web_qa.mjs를 실행한다. ARKANOID_WEB_QA_OK, 콘솔, 실제 캡처를 확인한다. 기존 QA에 없는 드롭 장면은 테스트를 확장한다. 출시본에 테스트 입력·치트를 넣지 않는다.
5. 단계마다 시간 제한, 종료 코드, 성공 마커, 실패 수, SCRIPT ERROR, ERROR, Parse Error, 누수, 경고, 산출물 유효성을 기록한다. 이전 실행의 캡처나 빌드로 통과시키지 않는다. 실패에 의존하는 검사만 건너뛰고 원인을 기록한다. finally에서 환경 변수와 작업 위치를 복원한다. 필수 실패·미실행이 있으면 전체 성공 마커를 출력하지 않고 비정상 종료한다.
6. git diff --check, 변경·신규 파일과 호출자, UID, .import, 사용자 파일 보존 및 빌드·원본 팩 누출 여부를 검토한다. 결함을 수정하고 영향받은 검사를 묶어서 재실행한다. 최종적으로 D1–D6별 변경 파일, 실제 실행 명령, PASS/FAIL/NOT_RUN(사유)/N/A, 증거 경로, 남은 위험을 한국어로 보고한다. 구현, 자동 검사, 시각 검토, 실제 플레이, 배포 여부를 구분한다. 실행되지 않은 단계는 완료로 세지 않는다.
