# Arkanoid Campaign V3 — 통합 개발 상세기획서 및 실행 명세

작성: 2026-12-18  
상태: **개발 실행용 명세 제안 / 구현 시작 전**  
대상: Windows `C:\GPT-Workspace\arkanoid` · Godot 4.7.2 Standard · GDScript · Compatibility · 고정 전투 60Hz  
작성 시 실제 기준점: `main` HEAD `7ed0922`, origin/main과 표시상 일치. 작업 시작 시 다시 확인한다.

## 0. 작업 목표

두 V3 설계를 실제 제품에 연결한다.

1. **재사용 가능한 범용 JSON 콘텐츠 엔진:** 공격, 효과, 능력, 이동, 트리거, 전술 편성, 보스 페이즈와 증원을 한 번 공통 구현. 이후 기존 primitive 조합을 사용하는 새로운 적·대형·중간보스·보스 패턴·맵 시간표는 코드 수정 없이 JSON만 변경.
2. **V3 16개 맵 실제 콘텐츠:** 49종, 초기 높은 밀도, 역할별 군집 및 독립 이동, 10개 전술 대형, 병종 학습, 46회 중간보스 예약, 16개 맵의 단일 보스전과 일반·강화 적 증원까지 전개·실행.
3. **기존 규칙과 제품 보호:** V2의 보스별 고유 행동·D1~D7, 성/공/스킬/저장/드롭/진행, 에셋 및 배포 규칙을 허용된 변경 외에는 보존. 실제 테스트와 결과 증거로 판정한다.

최종 산출물은 실행 가능한 공식 생산 JSON, 그 데이터만으로 동작하는 게임 코드, 검증기/fixture/runner, Native·Web·Monster Guide 재연결 및 검증 보고서다. 예시 JSON이나 정적 배치만 만든 상태를 구현 완료라고 보고하지 않는다.

## 1. 필독 문서·우선순위·작업 범위

### 1.1 시작 시 반드시 읽을 문서

| 경로(프로젝트 루트 기준) | 역할 |
|---|---|
| `AGENTS.md` | 상시 개발·검증·Git 규약 |
| `README.md` | 엔진 버전, 빌드, 현재 실행/검증 명령, 라이선스 |
| `docs/ARKANOID_CAMPAIGN_V3_JSON_SPEC.md` | **JSON 등록부·필드·공통 행동 primitive의 구현 계약** |
| `docs/ARKANOID_ENEMY_FORMATION_REDESIGN_V3.md` | **적 49종, 대형 F01~F10, 경로 P0~P8, 16맵 시간표·밀도·중간보스·보스 증원의 콘텐츠 기획 기준** |
| `docs/arkanoid_campaign_v3.example.json` | S08 축소 검증용 fixture. production 사용 금지 |
| `docs/arkanoid_campaign.json` | 기존 실제 V2 49종·16맵 수치 원본. 변경 전에 정확한 원본 보존 |
| `docs/ARKANOID_CAMPAIGN_V2_SPEC.md` | 기존 보스 전투/승패/경제 판정, 특히 12절 D1~D7 |
| `docs/ARKANOID_CAMPAIGN_V2_IMPLEMENTATION_PLAN.md` | V2 실행 흐름과 영향 범위 |
| `docs/ARKANOID_CAMPAIGN_V2_ACCEPTANCE_REPORT.md` | 기존 검증 경계 및 실제 로그 위치. 과거 결과를 V3 PASS로 재사용하지 않음 |
| `docs/ARKANOID_ENEMY_FIELD_BLOCKADE_REVISION.md`, `docs/ARKANOID_DROP_ECONOMY_DEVELOPMENT_SPEC.md`, `docs/MONSTER_GUIDE_PREVIEW.md` | 진격 차단선, 경제·드롭, Guide 실제 동작 및 회귀 계약 |

추가 접근은 실제 호출자·하위 AGENTS·Scene·export 설정 등 관련 파일에 한정한다. V3 적 설계 §12의 예비 JSON 키와 구체 JSON 명세가 충돌하면 JSON 명세를 데이터 필드 기준으로 우선한다. V3 문서에 명시된 콘텐츠 변경만 현 V2 콘텐츠 수치와 편성을 대체한다. 최신 사용자 명시 지시 및 승인된 V2 승패/보상 경계가 우선이다.

### 1.2 고정 요구와 조정 가능 수치의 구분

| 반드시 유지/구현할 요구 | 설계 시험값(일단 구현·측정 후 조정 가능) |
|---|---|
| S01~S16, 49종, 현재 적 ID 및 최초 소개 순서, 157분(9,420초)의 일반전 | 각 맵 초기 병력·행 밀도, 정점 및 평균 점유 목표 |
| 한 맵에서 최종 보스전 정확히 1회. 일반전은 제한시간 생존, MB/E는 승리 트리거 아님 | 기준 진격속도, 소부대 패킷 간격, 역할 비율, 실제 입장·대기 시간 |
| 성 파괴 우선, 보스 본체 처치만 승리, 보스전 시간 제한 없음, 정산·드롭·저장 | MB HP, 호위·증원·전열 공격 수치, 정예 반복 수 |
| 승패와 기존 D1~D7, 무한 보상·무한 소환·입장 폭발 금지 | 기존 일반전 코인 예산에 맞춘 normal_coin_scale 재계산 및 실제 밸런스 |
| 전장 안전 64px, 차단선, 충돌 및 연결된 공략 통로, 결정적 예약/시드 | 피크 밀도, 예비 슬롯·군집별 방향과 간격을 물리 조건에 맞게 조정 |
| 신규 적/대형/보스 패턴의 기존 primitive 조합은 JSON만 변경 | 제안한 성능 실행 한도·QA 시간 예산(실측으로 판단) |

실행 중 새로 발견한 충돌:
- 통로/물리/승패/기존 승인 규칙과 숫자 목표가 양립하지 않으면 먼저 원인을 재현, 전술 의미를 유지한 배치·간격·속도 후보를 비교한다. 안전 경계 삭제, 강제 순간이동, 개체 삭제, 자동 HP/성장 보정으로 숫자만 맞추지 않는다.
- 승인된 규칙·적 ID·전투 시간·보스 빈도·스킬·저장 계약을 바꾸려면 사용자 결정이 우선. 시험 수치 조정은 원본 대비 변경 이유/실행 증거/전후 값을 로그한다.
- 첫 학습·MB 지정 예약의 실제 입장 실패는 분리 기록. 기준 제어 테스트에서는 필수 사건이 실제 입장해야 PASS, 정상 플레이에서 공간 부족 또는 앞 MB 생존 때문에 만료된 경우 실제 결과를 기록하고 밀도/시간표를 다시 조정한다. 어떤 플레이에서도 무리한 강제 생성 금지.
- 강화 적은 변형 enhanced/E 또는 실제 강화/치유 역할(33·34·39·42·46 등)이며 어느 맵에서도 아직 배우지 않은 신규 지원 적을 미리 해금하지 않는다. 특히 S01 초급 보스전은 01/02 및 학습된 03 일반 둔중병 조합으로 T0를 유지하고, 이후 보스는 해금된 정예/지원 능력으로 확장.
- 보스 상대 소환(S05)·분열 부모 자리 등 기존 V2 명시 예외는 일반 군집 입장과 다른 primitive로 유지. 일반 적을 맵 중하단에 순간 생성하는 근거가 되지 않는다.
- V3 분열 이벤트는 S05~S16 각 1회. 생산 JSON에서 정확한 적 ID와 split_parent/child 변형을 고정. 이미 학습한 적 중 V3 선정 규칙에 맞고 물리적으로 검증된 분열 가능 ID만 등록하며, 37/49 일반형 제한은 유지. 선정 및 변형 변경을 기록하고 자식에게 재분열·의도하지 않은 버프/보상 없음.

### 1.3 금지 범위

기존 에셋·다른 프로젝트·지나간 브랜치의 무단 교체, 사용자 변경 폐기, 불필요한 리팩터링, 스킬 트리/공 피해량/저장 구조를 밀도 맞추기 위해 임의 수정, 외부 의존성 설치, 비밀정보·미승인 애셋 공개, 커밋/스테이징/푸시/배포는 실행 지시에서 별도 승인받지 않은 한 하지 않는다. `main` push가 Pages 배포를 유발함을 특히 주의. 로컬 검증은 실제 요청 범위다.

## 2. P0 — 사전 확인·기준 보호·구현 분할

실행 전 다음을 수행한다.

1. 프로젝트 루트/하위 지침, `git status --short --branch`, `git log -1 --oneline`, staged diff 포함 현재 상태 확인. 기존 V3 두 문서 및 예시는 작성 당시 untracked였으며 사용자 기존 파일이므로 보존. 4개 Guide 관련 미추적 .gd.uid 또한 임의 정리 금지. 재확인 결과를 우선.
2. V2 실제 원본 `docs/arkanoid_campaign.json`의 SHA-256, 원본 바이트, 현재 commit, 검증 대상 소스 해시를 기록. 공식 파일을 덮어쓰기 전에 `tests/fixtures/campaign_v2_legacy.json` 같은 **검사용 전용 백업** 또는 작업용 독립 스냅샷에 정확히 보존. 구현 단계에서 fixture가 제품 export/일반 플레이에 들어가지 않도록 preset 및 pack 검사에 추가.
3. 기존 실행 엔진과 Web no-thread 템플릿, Node/Chrome·Edge 경로, 실제 Windows 권한 확인. `--version`으로 4.7.2 stable 확인. 다른 버전으로 결과를 대체하지 않음.
4. 변경 전 기존 V2 필수 runner 실행(가능한 범위에서 빠른 smoke/계약과 실제 보스 경계). 실패가 있으면 기존 원인과 V3 변경 원인을 구분. 과거 266/266 PASS 보고를 현재 코드의 새 테스트 결과로 인용하지 않음.
5. 승인된 개발 작업 범위에서 P1~P7로 나눠 진행. 각 단계 산출물을 로컬 저장하고 테스트·로그 확보 후 다음 단계. P3의 본체 특성 검증은 우선 V2 이관 fixture에서 실행하고, 보스 초기/반복 일반군의 실제 편성·입장이 P4 군집 스케줄러에 의존하는 부분은 P4 완료 직후 통합 테스트한다. 해당 교차 항목은 실제 연결까지 미완료로 유지한다. 독립 작업은 진행하되, 중요한 규칙 변경/권한/환경 문제가 차단하면 정확한 질문과 비차단 범위를 보고. 외부 명령 도구가 명시적 승인을 요구하면 해당 승인 절차를 준수.

## 3. 구현 아키텍처 및 파일별 개발 책임

아래 새 경로/모듈명은 제안이며 기존 책임을 검토한 후 같은 기능의 불필요한 중복 클래스를 만들지 않는다. 역할 경계와 호출 관계를 유지한다.

```text
docs/arkanoid_campaign.json (공식 단일 생산 원본)
   ↓
CampaignData (UTF-8 / duplicate key / schema / semantic refs / production gate)
   ↓
Resolved campaign (immutable enemy, variant, attack, effect, path, squad, event, boss)
   ↓
StageEnemyProfile → Schedule/Encounter/Squad layout → LegionSimulation(60Hz)
                      ├─ movement, statuses, constraints
                      ├─ ability/event + attack/projectile + target selection
                      ├─ boss phases, links, independent adds, MB
                      └─ immutable snapshot + death events
   ↓                       ↓
CombatWorld → PlayerBallWorld / DropWorld → Model / Session → existing UI
   ↓
production/guide render, regression runners, telemetry
```

### 3.1 데이터·검증·생성

| 대상 경로 | 작업 |
|---|---|
| `docs/arkanoid_campaign.json` | 완성된 V3 production. 동일 source 경로 유지. V2 백업 후 21개 root 등록부 구조 전환 |
| `docs/arkanoid_campaign_v3.schema.json` (신규) | 정식 JSON Schema, 구체 등록부 타입과 oneOf/discriminator, required key, additionalProperties=false, 숫자·enum·단위, 조건/액션·profile 타입 |
| `scripts/world/campaign_data.gd` | 기존 공통 경계 유지. 버전3 및 profile 검사, duplicate key, 검증된 참조 전개·읽기 전용 정의, 명시 오류 경로. 사용 중 dictionary 원형 변경 금지 |
| `scripts/world/enemy_definition.gd`, `enemy_catalog.gd`, `enemy_variant.gd` | 49 ID와 실제 기존 sprite 매핑 보존. 타입/태그/저항/방패/변형/해금·resolved stats. 특정 적 ID의 행동 분기와 SPLIT_IDS 등 규칙 테이블은 데이터로 |
| `tools/generate_campaign.gd` | 현재 공식 source→ignored packed byte copy 및 SHA 검증 계약 유지. V3 schema·semantic validation 후에만 생성. 메타 fixture는 생성/배포 금지 |
| `tools/convert_campaign_v2.*` (신규, 기존 도구 기반) | V2 원본을 기계적으로 V3 호환 regression fixture로 변환하는 재현 가능한 도구. 수치 손실/미지원 행동을 리포트. production V3와 분리 |
| `tools/check_pack.gd`, `export_presets.cfg`, CI | 버전3, 원본/pack 해시, fixture/test/문서/내부 에셋 제외, 정상 출시 데이터만 검사. 공개 에셋 정책 변경 금지 |

스키마 검증은 PC에 없는 외부 패키지를 사용자 승인 없이 도입하지 않는다. JSON Schema 문서와 Godot runtime 의미 검증을 동일 판정표로 대조. 정식 스키마 검증기를 실제 실행하는 방법은 사용 가능한 검증 환경에 맞춰 명시하고, 미실행이면 NOT_RUN. 스키마 파일 존재만으로 테스트 완료가 아니다.

### 3.2 런타임 구성

| 대상 | 작업 |
|---|---|
| `stage_enemy_profile.gd` | stage_order 및 arena geometry 확인, stage resolved records, normal_duration/boss_at_tick, 이벤트 예약 계획, 난이도 및 density budget |
| `legion_layout.gd` | formation 슬롯·row_grid·role recipes·셀 footprint, 여러 소부대와 lane, 대칭, spawn anchor 및 입장 트랜잭션 |
| `enemy_runtime.gd` | 인스턴스 상태(HP, barrier, effects, speed, counters, action queue, role/squad), 이펙트 수명과 source 소유권. 원형 데이터 불변 |
| `legion_simulation.gd` | 전체 세계 tick/충돌/정리 소유권. 입장 예약·구역 큐, 개별/부대 이동, 타깃·공격·지원, 보스 phase 및 호위·증원, 성 피해·사망 이벤트 |
| 새 작은 모듈(필요 시 `campaign_condition.gd`, `enemy_ability_scheduler.gd`, `encounter_schedule.gd` 등) | 복잡한 조건/이벤트/배치 검증을 테스트 가능한 유한 primitive 처리기로 분리. 별도 SceneTree·Autoload·전역 매니저 금지 |
| `player_ball_world.gd` | 기존 swept collision, 공과 적탄 요격, 스킬 상태이상/밀림 계약 보존. 새 hit effect 연결은 승인된 기본 발사 지연 등 범위 내 |
| `combat_world.gd`, `drop_rules.gd`, `drop_world.gd` | 정당한 death cause와 reward_profile 연결, 일반/증원/보스 본체 분리, 실제 드롭 수집/정산 보존 |
| `scripts/main.gd`, `scripts/session/game_session.gd`, `phase6_model.gd`, `scripts/ui/battle_screen.gd` | 현재 전투 시계, 보스 상태·결과·재도전·진행 연결 확인 및 필요한 변경만. 저장 스키마와 스킬 수치 변경 금지 |
| `combat_view.gd`, 기존 번역/표시 | 실제 snapshot의 소부대·역할·예고·막·지원 효과·MB/보스 정보; Game/Guide 공통 렌더. 학습 표시와 공·적탄 가독성 |
| `tests/ui/monster_guide*.gd`, `tools/ui/monster_guide_record.gd`, `tests/monster_guide_replay_runner.gd` | 일반전 60Hz 전체부터 보스 최초 진입까지 실제 record, 새 phase/adds의 live, replay/cache 버전 및 빌드 키, 기존 관찰 전용 exit 예외 및 제품 격리 |

## 4. P1 — 데이터 계약, 스키마, V2 수치 이관

### 4.1 공식 JSON 생산 구조

상세 필드, enum, 대상 선택자 및 action은 `ARKANOID_CAMPAIGN_V3_JSON_SPEC.md` §§3~9를 원문 그대로 읽고 구현한다.

등록부 21개: meta, campaign, rules, arena_profiles, damage_types, projectiles, effects, attacks, movements, abilities, reward_profiles, presentation_profiles, variants, enemies, formations, squads, encounters, boss_profiles, difficulty_profiles, stages, qa.

- 단일 공식 편집 원본: `docs/arkanoid_campaign.json`; generated pack/data는 자동 생성. 수동 편집 두 원본 금지.
- `meta.schema_version=3, profile=production, tick_hz=60`; fixture와 구별. 현재 campaign manifest에는 49종·16맵·boss_per_stage=1.
- 정규 계산: enemy base → variant → 해당 stage override → 고정 difficulty → runtime effects. 개체의 HP/재사용 대기 상태는 정의와 분리. 숫자 단위와 모든 ref를 엄격 검증.
- 필수 validator: JSON pointer가 포함된 에러, 형식/type/enum/range, 누락/미등록 key, 참조 ID 및 순환, stage 해금·variant 사용권, role/좌표·footprint·통로, action op/condition context, timer/phase/소환 generation/resource cap, fixture 생산 로드 금지.
- 저장된 원본 숫자를 구조 변경으로 무의미하게 재조정하지 않는다. 먼저 V2 원본 49종의 stage normal/elite/boss의 HP·막·저항·속도·피해·사거리·예고·주기·지원 범위·특성·코인을 resolved record로 1:1 비교. 차이는 `migration_diff.json`에 field 단위 기록.
- V2의 506/120/12 편성 및 기존 특수 패턴은 새 production V3 이전의 regression fixture로 유지해 원래 규칙을 회귀 검증. V3의 실제 수량과 타이밍이 변경되는 것은 별개 콘텐츠 수정이다. 이전 웨이브 수 506이나 정예 120을 V3 완료 기준으로 강제하지 않는다.
- V3 구조 예시는 S08 5종 축소 fixture. fixture 테스트의 16/6/16/12기 등 표본 수를 실제 stage에 복사하면 불합격.

### 4.2 작성할 등록부·런타임 입력 계약(핵심)

- profile loader는 생산 JSON 전체 검증 성공 전 원자적 교체. 실패 시 기존 메뉴/저장/진행에 영향 없음. 테스트는 별도 fixture loader로 구분하며 production path를 도구 편의상 바꾸지 않는다.
- 정적 정의는 사전 전개/캐시, 매 tick JSON parsing 금지. 변형별 resolved stats 및 ability references 형식화. 구조체/Resource/RefCounted 선택은 기존 Godot 관례와 측정에 따라 최소화.
- 전개 데이터에는 source_hash, content_revision, schema_version, per-stage event list, venue/slot constraints를 기록. 테스트·입장 시 동일 해시를 확인.
- test fixture는 등록부 추가/변경만으로 조건과 동작을 검증. 신규 테스트를 위해 production 적 카탈로그를 변형하지 않는다.

## 5. P2 — 공통 적 행동·공격·상태효과·이동 (primitive 구현)

### 5.1 공통 이벤트와 선택자

JSON 명세 §5 및 §8.4에 정의된 이벤트/조건/target selector/action 전체를 P0 범위로 지원한다. 특정 보스 전용 함수에 행동을 묶지 않는다.

| 처리기 | 최소 연결 |
|---|---|
| trigger | interval, on_enter, hp_cross_down, every_n_hits/attacks, on_attack_due/end, on_move_end, on_barrier_break, on_death, guard_member_death/link/return, squad_break 등 명세 |
| condition | all/any/not, HP, range/front, phase, link, alive_count, effect, occurrence_mod, attack_count_mod 등 |
| selector | self/own_squad/same_encounter/team/dedicated_guards/boss_body, tag/variant/radius, HP·거리·ID 정렬, max_targets |
| effects | heal, barrier, stat_modifier, status, damage 및 기존 성 기본발사 지연 bridge |
| actions | apply/remove effect, set/clear_modifier, attack, volley_sequence, dash/return, move_override, hold, spawn_encounter, spawn_boss_relative, spawn_children, wait, registry signal |
| movement | advance, hold, waypoint, ping_pong, follow_allies, charge + 단계/반복 및 개별 경로 |

typed primitive 및 허용된 속성만 사용. JSON에 임의 소스 스크립트, eval, 외부 URL/명령, 임의 재화 지급 함수를 넣지 않는다. 미지원 enum이면 명확히 오류. `move_speed/attack_damage/incoming_damage/attack_period/front_protection_mult` 같은 명시된 modifier 및 기존 명세의 상태효과 처리.

### 5.2 틱 순서 및 안전 의미

현재 `LegionSimulation.step`/CombatWorld의 관측 가능한 결과와 V2 D1~D7 보존을 우선으로 실행 구현한다. 아래는 스케줄러에서 처리해야 할 순서 계약이며, 내부 메서드 분할은 기존 코드에 맞춰 수행한다.

1. 해당 tick 예약 생성·전투 상태 확인 → 원자 입장/정리 → 만료 상태 처리.
2. pre_move 기존 스킬 요청·차단선을 반영, 이동 전 지원 효과 평가; anchor/개별 이동 및 제한, 이동 후 지원 범위 재계산.
3. 기존 공의 60Hz sweep/hit/요격 및 직접 테스트 hit, 실제 피해/방패/상태 판정. HP 임계값과 정확한 사망·붕괴 이벤트 생성.
4. 처리 가능한 공격 due/예고/발사/특수 ability 예약; 사망·정지·만료·역할 자격 판정. 동일 source/channel 중복 예약 금지.
5. 지원 effect/탄 이동/성 피해/분열·소환 공간 검사. 본체 HP 0과 같은 틱 성 파괴 후보 처리 우선순위는 현재 규칙 그대로. 경계 도중 새 사망·탄 처리는 기존 계약에 따라 테스트한다.
6. 정리/샘플/시간 증가/정확한 보스 진입 또는 본체 승리/정산 전환.
7. 일시정지는 전부 멈추며 real clock을 전투 action timer에 혼용하지 않는다.

텍스트에 표현된 순서보다 실제 승인 판정이 우선. 기존 특수 경계를 캡처한 fixture와 새 엔진의 observables를 비교해서 차이를 수정한다. 이미 예고한 공격은 phase가 바뀌어도 방향/수량/순서를 보존(D4). 탄 분리 시 부모와 자식 용량 예약 및 반환(D5). 능력 요청 초과 시 명확한 fault/expired telemetry, silent drop 금지.

### 5.3 이동과 물리

- role별 squad 속도 + 선택된 movement base/step multiplier를 단 한 번 적용, resolved 개인속도 상한 및 감속/가속/정지/밀림 처리.
- B/붕괴 개인 이동은 개인 속도 기준. 보스 follow-body 전용 호위는 정상 군집의 독립 이동과 분리.
- collision grid와 sweep 기반 실제 경계, 안전한 lane/row gap, 차단선·이미 선 통과 적 규칙 유지.
- 소부대가 멈춰도 사격/지원의 해당 규칙은 실행. 막혔을 때 불필요한 반복 탐색·순간이동 금지.
- 사망·전투 종료·취소에서 source effect/windup/reservation clear, 소환 세대 및 scheduled event budget 제한.

## 6. P3 — V2 16 보스·특수 행동을 범용화 후 V3 전투단 추가

보스 엔진을 새로 구성하면서 기존의 stage/ID 분기 제거 여부는 실제 호출자 검색 및 fixture로 확인. JSON에 기존 특성 숫자와 조건이 모두 들어가야 한다. `boss_profiles`가 본체 한 기, phases, links, initial/reinforcement events를 선언. role=boss_body만 캠페인 승리 후보.

### 6.1 보스 엔진 필수 매핑

아래 수치는 기존 V2 인수 보고의 검증 경계를 확인한 것이며, 상세 값은 V2 원본 JSON에서 전개한다. 특성 변경은 V3 추가 호위·증원·밸런스 범위 외에는 하지 않는다.

| 맵 / 보스 ID | 재현해야 하는 V2 특성 | 범용 primitive 검증 |
|---|---|---|
| S01 / 03 | 후반 고정 출처 57틱 추가타 | phase + freeze_origin + volley sequence |
| S02 / 10 | 64px 돌격/복귀, 후반 연속 | dash/return/repeat_count, 공격 연계 |
| S03 / 14 | 정면 60% 감소, 측후방, 후반 120틱 노출 | 방향 판정, modifier, attack end |
| S04 / 12 | 3→2회 추가 ±16°, 108틱 1.5배 노출 | attack_count_mod, sequence, effect |
| S05 / 17 | 75/50% 각각 좌우 17 한 쌍 | threshold queue, boss-relative atomic spawn, D1 |
| S06 / 23 | 2→1 회차 중앙탄 반거리 분리, ±12°·60% | split projectile, D5 |
| S07 / 21 | 장막 8%, 절반 재생, 2번째 파괴 후 120틱×1.35 | barrier/phase/on_barrier_break |
| S08 / 24 | 전용 20/절반 96px 66틱/주기0.82 | guard link, phase enter dash |
| S09 / 29 | 출처 ±64px, 14° 교차/후반 교대로 외향 | offset + phase attack condition |
| S10 / 31 | 전용 33 쌍 +15%, 후반 마지막 호위 사망 90틱 정지 | link activation, on_guard_member_death |
| S11 / 36 | 전용 36 왕복 360틱, 실제 복귀 후 5% 막 1회 | follow_body path/return event |
| S12 / 37 | 전용 39 쌍, 180틱마다 2% 장막, 노출 120틱×1.4 | interval/link/barrier break |
| S13 / 43 | 2회마다 80px 60틱/66틱 복귀, 후반 ±18° | every_n_attacks/dash/volley |
| S14 / 45 | 전용 44 동시, 정면45%, 후반144틱 개방 | volley sequence with cap |
| S15 / 22 | 짝수→매회 중앙탄 실제 명중 시 18틱 기본발사만 지연 | hit effect bridge/phase attack count |
| S16 / 49 | 41 호위 6→3→0, 순서 역전·96틱, 25% 독립 72틱 추가 | phases/volley owners/threshold |

### 6.2 승인 판정 D1~D7(별도 테스트)

| ID | 통과 기준 |
|---|---|
| D1 | S05 한 타격으로 75%·50% 모두 통과 시 둘 다 1회 순서 예약, 두 슬롯 동시, 본체 사망 취소 |
| D2 | S10/11/12 전용 쌍 둘 다 활성일 때만 지원; 한 기 사망/상태에 따른 효과 종료·기존 막 소모/만료·S10 마지막 사망 정지 |
| D3 | 정예37 약점 노출 기간 피격 카운트 미포함, 종료 후 3회 새 카운트 |
| D4 | 예고 중 HP 임계/탄 상한 대기로 기존 묶음/방향 변경·중복 없음 |
| D5 | S06 분리 예정 부모+자식 슬롯 예약, 요격·분리·소멸 반환 정확 |
| D6 | 보스 승리 본체만 기존 하트 보상 1회, 호위/소환/동시파괴 0 |
| D7 | 동일 캠페인 같은 맵 재도전/저장·이어하기 동일 시드, 새 캠페인만 새 시드 |

### 6.3 보스 일반·강화 전투단

- 이전 일반전 생존 적, MB, 큐, 예약/적탄 제거. 성 HP·공·스킬·정당 드롭 유지. 해당 축적 상태 그대로 보스 본체와 전용 호위, 초기 일반군 생성.
- 일반군은 자기 path/attack/effect 및 독립 squad 상태. 본체가 사거리에 멈췄다고 정지하지 않는다. 보스 본체를 일반 지원병이 임의 회복/막 부여하지 않는다.
- V3 설계 §9.3의 I/R/cap/P 16맵 수량 및 병종 레시피를 JSON의 초기/반복/강화 encounter로 전개. 본체/전용 호위/일반군/특수 소환을 별도 집계. 임계값 50% 이후 격회 강화는 event alternatives에 phase+occurrence 조건.
- cap은 실제 생존 개체/환산셀·가용 슬롯과 예약한 특수 소환 예산. 만료 5초, 중복 누적 금지. 기존 특수 소환의 우선 순위/승인 D1 규칙 유지.
- 일반 병력·정예·키 역할의 예고·사격 우선순위, 본체 우선 실제 탄 슬롯, 본체 약점 접근 가능성을 동시 확인. 본체 사망 시 모든 예약/증원/적탄 정리 및 지급 1회.
- S01/02 적탄 제한, 강화 지원 학습 등 기존 단계적 요구를 준수. 처음부터 미해금 적을 강제 넣지 않는다.

## 7. P4 — 의미 있는 군집/소부대/경로 및 정규 시간전

### 7.1 기하·입장·밀도

V3 적 설계 §§2~4에 따른 정확한 geometry(성 앞 64px 제외):

| 계절 | 적 전장 | 환산셀 A | 좌/중/우 유효 폭 | 주 통로 |
|---|---|---:|---|---|
| 봄 | 1024×416 | 416 | 8/10/8 | 2개 × 64px 이상 |
| 여름 | 1280×544 | 680 | 11/12/11 | 동일 |
| 가을 | 1536×672 | 1008 | 14/14/14 | 동일 |
| 겨울 | 2048×928 | 1856 | 19/20/19 | 동일 |

32px 기본 적을 사용하며 큰 적은 실제 footprint 4/9/16/25 등 별도 셀 계산. 명목 슬롯 예산과 실제 충돌체·시각 점유율을 분리한다.

- 각 전투단은 독립 소부대 여러 개. 초기 배치 한 번에 원자 입장. 일반 증원 패킷은 입장 구역/lane이 비면 지정 그룹만 전부 입장; 막힌 중앙으로 인해 독립 측면 전체가 대기하지 않도록 구현.
- 소부대별 영역 및 가로 연결, 시작 대칭(의미상 시간차 움직임 가능), 뒤에서 앞으로 밴드 배치. 사망 이후 반대편 자동 복제 금지.
- valid cell/footprint, 적 진입 상한, 64px 발사 여유, 차단선, 이동 경로의 swept occupancy. 세로 주 통로 2개 및 가로 연결은 실제 공 최대 지름+여유 기준을 검토.
- queue TTL, 우선순위, admission group 당 중복 제한, 시작/필수 소개/MB의 우선·일반 반복 만료 정책. 실제 지연에도 다음 예약 시계 불변.
- 실제 살아 있는 충돌체 합집합/적 전장 면적 C(t), visual fill, squad density, 전열 위치, peak, t*=2T/3 및 ±15초 평균. 대기·탄·빈 밴드 계산 제외. 위치 겹침 검출은 별도 실패.
- 표의 초기 목표 및 개별 상태 통계를 로깅. 밀도 낮은 정상 강한 플레이를 강제 스폰으로 보정하지 않는다.

### 7.2 전술 대형 구현 기준(모양이 아닌 행동)

V3 명세의 F01~F10, 경로 P0~P8, 각 역할 speed/charge/hold/교대/붕괴를 JSON에 작성하여 실제 지원 조건과 공격 효과를 보장한다.

| 템플릿 | 핵심 검증 |
|---|---|
| F01 밀집 방진 | 여러 행의 밀집 약병, 두 군집의 진격 차이 및 관통/후방 반사 가능 |
| F02 파상 압박 | 느린 중앙·빠른 날개, 도달 시간 차이. 사망한 날개 재생성 없음 |
| F03 충격 쐐기 | 선봉 예고/돌격, 후속 0.8초 지연, 선봉 제거 결과 |
| F04 개폐 협공 | 실제 벌어짐과 복귀, 진입 각도 변화, 통로 유지 |
| F05 방패 교대벽 | 정면/측면 피해 분리, 지정 후속만 빈 전열로 물리 이동 |
| F06 포대 호송 | 사수 사거리 정지, 전열 독립 전진, 사수 사망 시 예고 취소 |
| F07 지원 요새 | 27/40/33/34/39/42/46의 실제 거리·대상·지원 중단, 본체 제외 |
| F08 기동 무리 | 고속 양 날개/개별 회피 및 군집 밀도, 시간차 경로 |
| F09 중간보스 | 본체와 호위의 독립 패턴, MB 사망으로 연결 효과만 종료 |
| F10 다중 복합전선 | 서로 다른 두 전술의 동시 압박/정지/공략 우선순위 |

각 템플릿별 독립 fixture로 최소 2개 역할의 이동 speed/position/time trace, 핵심 적 제거 전후의 기능 변화, 차단선·정지·밀림·공 진입을 검사한다. 단순 좌표 배열만으로 대형 PASS 금지.

## 8. P5 — 49종·16맵 전체 V3 production 데이터 제작

### 8.1 콘텐츠 제작 순서

1. S01/F01/F02의 시작 104셀과 학습 01→02→03, 초기 밀집/공 통로/MB01:48 검증.
2. S02~04 초급 방패·돌격·사수·고피해/저항. 스킬 수치 변경 없이 실제 기본공 공략 기회 확인.
3. S05~08 회피·분열·회복·장막·중반 밀집. S08 02:50 27 치유 요새, 06:40(t*) 기준 밀도, 본체24 및 전용20+새 군집.
4. S09~12 고속 박쥐·다중 지원·공격/방어 오라 및 중장, S12 보스 지원의 전용/일반군 분리.
5. S13~16 고속 중장, 가속·산탄·장거리 사격, 최종 49 공성과 전용41 포대. WINTER 1,225환산셀 이상 실제 부하 테스트.
6. 전체 production manifest 및 모든 stage의 resolved schedule을 자동 전개하며 신규/복습/응용/MB/보스 호위 실제 병종 수·슬롯·시간을 생성. 고정 해금 순서, 이전 보스 정예만 쓰는 정책, S05~16 분열 각 1회, 46 MB 예약을 대조.

### 8.2 기준 밀집도 표(설계 초기값; 실제 측정 전)

이 표는 V3 적 설계 §2.2을 옮긴 값이다. 시뮬레이션 성과가 아니다. 각 맵에 대해 production 시작 슬롯 수는 기본 목표±2셀(대칭 보정), 정점 및 평균은 실행 후 보고. S05+ 기준 플레이 t*=2T/3 C 62~68%, t*±15초 평균 목표±5%p 초기 판정.

| 맵 | 일반전 T(s) | 초기 셀 | t*±15s 평균 목표 % | 피크 셀 | V px/s |
|---|---:|---:|---:|---:|---:|
| S01 | 180 | 104 | 36 | 187 | 8.8 |
| S02 | 240 | 116 | 40 | 204 | 9.4 |
| S03 | 300 | 125 | 43 | 216 | 9.8 |
| S04 | 360 | 133 | 46 | 229 | 10.4 |
| S05 | 360 | 218 | 55 | 449 | 10.8 |
| S06 | 480 | 224 | 56 | 449 | 11.4 |
| S07 | 540 | 231 | 57 | 449 | 12.0 |
| S08 | 600 | 238 | 58 | 449 | 12.6 |
| S09 | 600 | 343 | 58 | 665 | 13.0 |
| S10 | 720 | 353 | 59 | 665 | 13.6 |
| S11 | 780 | 363 | 60 | 665 | 14.2 |
| S12 | 900 | 373 | 61 | 665 | 14.8 |
| S13 | 720 | 668 | 60 | 1225 | 15.2 |
| S14 | 840 | 687 | 61 | 1225 | 15.8 |
| S15 | 900 | 705 | 62 | 1225 | 16.4 |
| S16 | 900 | 724 | 63 | 1225 | 17.0 |

### 8.3 반드시 저장할 실제 전개 표

`build/campaign_v3/<run>/resolved_stage_manifest.json` 및 가독성 있는 `docs/ARKANOID_CAMPAIGN_V3_CONTENT_MANIFEST.md` (자동 생성 또는 검증된 결과):
- stage ID/arena/time/seed/해금 시각, 정상/정예/분열/MB 예약, 본체 ID/HP, 전용 호위, 일반+강화 시작·반복 편성 및 cap.
- 시간표는 기존 V3 §8.1/8.2의 명시 이벤트 + 정규 반복 규칙을 실제 JSON으로 구체화. 동일 이벤트 충돌 우선순위·첫 소개 2개 안의 반복·마지막 12초 금지·MB 마지막 30초 제한을 전개하고 기록.
- 각 슬롯별 variant/role/size/HP/attack/movement, 실제 부대/패킷 수, 정적 총 환산 내구 및 코인 raw/paid budget. 템플릿 비율을 임의의 대표 적 1종으로 축소하지 않는다.
- 각 phase/시드/대체 후보의 교대 수량, actual admitted/expired count와 예정 count를 구별. 결정적 ID 및 seed 검증.
- MB 유형 4종은 역할별 전용 능력이 실제 발생. 한 번에 MB 한 기, 대기 및 만료 정책, MB 죽여도 타이머 계속.
- V3 §9.3 보스 I/R/cap/P와 수량 합 일치. 필요 변형 ID는 스테이지에 실제 등록. 보스 공격 자체는 V2 기존 특성 재사용.
- 넓은 맵을 단순 반복 확대하는 것이 아니라 같은 역할을 배운 다음 혼성에서 응용하게 만든다.

## 9. P6 — 경제·제품 UX·Monster Guide·성능 연결

### 9.1 경제·밸런스

- V2 raw normal coin budget와 V3 전원처치 raw coin budget을 실제 데이터 전개 후 산출. 제안 `scale_new = scale_old × V2_raw/V3_raw` 또는 V2 paid/V3 raw로 초기 보정, 1/10000 고정소수점 기존 계약 보존. 소수 누적/부모 자식/정예/MB/보스 본체 및 무보상 증원 cause 분리.
- 보상 값이나 성 스킬을 변경해서 밀도 문제를 감추지 않는다. 기존 합법적 구매 정책·수집/회복·기존 성 HP를 재사용. population 증가와 총 내구·성 피해 증가를 별도 평가.
- 예산/시계/입장 실패/밀도/생존율/보스 kill time/실제 취득 코인·하트 기록. 자동 중앙조준 시뮬레이션을 사람 플레이로 취급하지 않는다.

### 9.2 UI 및 화면

- 생산 Game과 Guide는 공통 CombatWorld/renderer snapshot을 사용. 적 스프라이트 크기, 공·적탄 대비, 전열/지원/회피 및 예고 방향, 차단선, MB와 B의 명확한 구별. 사용자 승인하지 않은 UI 리디자인 금지.
- 일반 시계 countdown→경과 보스 시계, 정산 시 동결, 보스 HP, 결과/일시정지/재도전/저장 실패 유지.
- guide sensor: 무플레이어 및 무적 성, ordinary wall exit=1회 공격 후 무보상 제거; 제품에서는 반복 공격. 보스전 Live에는 증원 포함 실제 동작(가이드의 일반 제거 규칙은 보스에 적용하지 않음).
- guide recording은 전체 normal duration부터 정확한 boss-entry snapshot까지. 16개 완전 파일, cache key source/config hash 및 replay format version 갱신, partial 기록을 성공으로 위장 금지. Live는 보스 이후도 재생. 기존 배포 5시간/850MB 제약 확인, 밀도 증가로 실제 기록량·시간을 측정. 압축/델타/스냅샷 방식 개선은 동일 계약 증명 후 적용; 기록률/내용을 임의로 줄여 통과시키지 않는다.

### 9.3 성능 검증

- 최고 밀도 1,225 환산셀, 실제 활성 적 수, 탄/공/지원 효과 포함한 60Hz physics 부하. 실제 CPU·메모리, tick p50/p95/p99, render FPS, allocator/입장 spike, Web과 Windows 비교. 기기/빌드/시드/정책 기록.
- 기존 renderer 및 broadphase를 사용하며, 전체 적 O(N²) 검사나 매 tick JSON 파싱을 추가하기 전에 측정. 공간 해시/라운드 처리 최적화는 같은 효과와 결과를 유지할 때만.
- 목표 60Hz tick 16.67ms 예산과 실제 렌더 비용을 구분. 측정된 기기에서 처리 못하면 PASS라고 단정하지 말고 원인 및 변경 후보 작성. V3 밀도 감소는 물리/성능 한계와 전술 영향 명시.
- Guide의 32x가 하드웨어로 느려지는 것은 실제 속도 표시/잔여 tick 보존. 정상 플레이 데이터를 스킵해서 속도를 맞추지 않는다.

## 10. P7 — 실행 검증 및 인수 판정

### 10.1 공식 명령과 제안 검증 러너

현재 확인한 실제 Windows 명령(프로젝트 루트, Godot console 실행 경로가 PATH에 없으면 실제 경로 사용):

```powershell
Set-Location C:\GPT-Workspace\arkanoid
git status --short --branch
git log -1 --oneline
godot --version
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\verify.ps1
godot --headless --path . --script res://tests/combat_integration_runner.gd
godot --headless --path . --script res://tests/campaign_v2_runner.gd
godot --headless --path . --script res://tests/drop_economy_runner.gd
godot --headless --path . --script res://tests/combat_integration_runner.gd -- --full-campaign
godot --headless --path . res://tests/ui/monster_guide.tscn -- --monster-guide-smoke
```

위 V2 runner는 변경 전 또는 별도 V2 이관 fixture를 사용한 회귀에 이용. V2 전용 assertion(506 웨이브/120 정예/정확한 V2 시각·레이아웃)을 V3 생산 데이터에 의미 없이 적용하거나 삭제하지 않는다. V3 변경으로 바뀐 기대값은 최초 근거/설계 ID와 연결하고 유지할 행동 테스트는 기존 또는 새 동등 테스트에서 반드시 수행. 현재 `verify.ps1`은 생성→import→startup, 선택 Export. `verify_campaign_v2.ps1`은 기존 전체/재시도 실행 래퍼이며 파일 이름만 바꾸어 새 검증으로 보고하지 않는다.

**새로 만들어야 할 제안 러너 및 마커(현재 파일 존재하지 않음):**

| 제안 경로 | 완료 마커/기능 |
|---|---|
| `tests/campaign_v3_schema_runner.gd` | ARKANOID_CAMPAIGN_V3_SCHEMA_OK; 공식/fixture/invalid inputs, resolved refs |
| `tests/campaign_v3_behavior_runner.gd` | ARKANOID_CAMPAIGN_V3_BEHAVIOR_OK; action/condition/selector/effect/attack/movement |
| `tests/campaign_v3_encounter_runner.gd` | ARKANOID_CAMPAIGN_V3_ENCOUNTER_OK; 배치/TTL/대칭/통로/속도/학습/MB |
| `tests/campaign_v3_boss_runner.gd` | ARKANOID_CAMPAIGN_V3_BOSS_OK; 16본체 특성, D1~D7, 증원 |
| `tests/campaign_v3_data_only_runner.gd` | ARKANOID_CAMPAIGN_V3_DATA_ONLY_OK; JSON만으로 T1~T10 신규 콘텐츠/오류 |
| `tools/verify_campaign_v3.ps1` | ARKANOID_CAMPAIGN_V3_VERIFY_OK; staged/contract/full 모드, 실행 및 마커·로그·해시, 기존 회귀와 신규 러너, balance/native/web/guide |

구현 시 검증기 일괄 실행에 사용자 작업 중인 다른 프로세스나 실제 user:// 저장을 건드리지 않도록 한다. 버전·마커·exit code·실제 결과를 함께 확인하고 실행 시간 제한을 둔다. 이미 진행 중인 검증은 PID/시작시각/로그 확인 후 안전하게 이어서 읽기. 도구 timeout이라고 무조건 새 프로세스를 중복 실행하지 않는다. 승인·환경 차단 시 명령 및 원인을 보고하고 해당 검사는 NOT_RUN.

### 10.2 JSON만 수정하여 새 콘텐츠가 동작하는 수용 테스트 (필수)

JSON 상세 명세 §11.3의 T1~T10 적용:
- T1 새 적 ID(승인된 기존 sprite/attack/path/effect 조합)
- T2 새 형상·역할/부대별 경로·속도
- T3 새 지원 범위·대상·priority
- T4 새 MB variant+encounter, 타이머 유지
- T5 새 HP phase/조건/행동
- T6 보스 증원 조합·반복/강화 대체
- T7 전용 호위 링크 및 지원 종료
- T8 반복·가중 선택/동일 시드 및 대기
- T9 변형 patch·상속·인스턴스 분리
- T10 잘못된 op/refs/해금/순환/role/형식 실패

테스트 fixture만 바꾸고 전/후 런타임 GDScript 소스 해시 동일 확인. 단순 파서 승인만 하지 말고 실제 World.tick의 이동·예고·공격·효과·사망 결과를 검사. 새 물리 기능까지 JSON만으로 가능하다고 주장하지 않는다.

### 10.3 데이터, 전투, 렌더 및 패키지

- 모든 16 stage의 46 일반 신규 소개 + 3 보스 전용 최초 ID, 46 MB 예약, 12 split 예약, 실제 boss I/R/cap, timeline/manifest hash/해금, 모든 랜덤 대체 검증.
- 해금/대칭/role/footprint/통로/지원 반경 검증을 정적+실제 60Hz로 모두 수행. selector 우선순위·오라 중첩·경계·타이머·성 파괴/승리·정산·무보상·계측.
- 생산 UI/native 및 실제 실행 브라우저를 확인. 기존 `tests/native_ui_runner.gd`, `tests/ui/phase6_native_runner.gd`, `tools/web_qa.mjs`, `tests/campaign_web_qa.gd`와 영향 경로 조정·재실행.
- 실제 Web no-threads template, Web export, isolated pack 검증. 예:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\verify.ps1 -Export
node .\tools\web_qa.mjs
```
기존 검증 도구에 필요한 환경변수·경로는 호출자를 읽어 맞추고, 테스트 전용 scene/fixture/기밀·원본 에셋이 제품 PCK에 들어가지 않는지 검사한다.
- CI `.github/workflows/deploy-web.yml`의 V3 fast check, 생성본·pack 검증 및 Guide replay 캐시 키 업데이트. 로컬에서 가능한 workflow 경로 검증. CI 원격 실행·Pages 배포는 별도 지시 전까지 N/A/NOT_RUN 구별.
- Guide 정확한 정상 시간부터 보스 시작 snapshot, 모든 stage replay 파일의 완결성, Live 중 보스 일반/강화 증원, 버전/시드/새 데이터 및 제품 격리. Native와 실제 Browser smoke.

### 10.4 밸런스 매트릭스·통계

이미 있는 `tests/combat_balance_runner.gd`와 `tools/verify_drop_economy.ps1`의 실제 baseline: 16맵 × seed 1234/2345/3456 × policy none/legal/attack/defense/economy = **240 raw rows / 80 stage-policy groups**. V3 데이터로 새 실행하되 같은 정책·중앙 고정 조준·zero-coin 독립 스테이지 조건 유지. 10분 보스 관찰 상한은 테스트 관측 상한일 뿐 게임 승리/패배 제한시간이 아님. 시간 상한 도달은 명시 running/censored로 보고하고 승리로 세지 않는다.

- 개발 초기에 S01/S08/S16 대표 stage baseline trace; 이후 full matrix를 가능한 실제 승인 환경에서 실행.
- 각 행에 source hash, stage/seed/policy, 실제 플레이 체력·시각·입장/만료, C(t*) 및 window mean(기준 구간까지 살아 있을 때), 승/패/관측중, 본체 처치 시간, 코인/하트 보존식, CPU/메모리 합계. 기준 성장 fixture와 무공격 관찰은 다른 이름/집계로 분리.
- 기존 전원처치 코인 예산은 계산 비교값; 실제 획득·성장·승률은 새 결과. 낮은 밀도는 강한 플레이인 경우 정상일 수 있음. 기준 통과 여부는 항상 고정 reference 정책에서 비교, 조절은 수동 JSON 수정→재실행 로그.
- 이전 실행이 길면 검증된 동일 source/config hash에만 checkpoint resume, worker 수는 실제 cores/RAM 기준. 변경된 게임 데이터나 스크립트에서 과거 행 재사용 금지. 자동 테스트 실행 결과가 사람 재미를 입증하지 않음.

성능 및 테스트가 느리다는 이유로 production 코드 대신 축소 테스트 세계나 강제 승리, 시간을 빨리 넘기는 로직을 제품에 넣지 않는다. 개발용 강제 경계 fixture는 실제 visual QA와 정상 플레이를 구분한다.

## 11. 최초 완료 요구사항 48개 — 고정 분모 및 인수표

아래 A01~A48은 **구현+연결+해당 검사 PASS**가 모두 충족되어야 완료로 계산한다. 하나의 항목에 여러 조건이 있으면 전체 통과해야 1개 완료. 테스트 내부 단언 수, 문서·파일 수, 성능 probe 횟수는 완료율 분모에 더하지 않는다. 현 문서 작성 시 전부 개발 전/NOT_RUN.

| ID | 작업/인수 조건 | 단계 |
|---|---|---|
| A01 | 현재 Git/사용자 변경/엔진 버전 확인, V2 원본 및 기준 해시 보호 | P0 |
| A02 | 21개 등록부·schema version/profile 및 strict JSON Schema 작성·실행 | P1 |
| A03 | UTF-8/중복키/refs/타입/범위/unknown/순환/variant 오류의 실제 거부 및 메뉴·저장 보호 | P1 |
| A04 | V2→V3 regression fixture 변환, 기존 49종 stage/variant stats 필드 대조 | P1 |
| A05 | production 원본→검증된 generated pack SHA 일치, fixture/미승인 리소스 거부 | P1 |
| A06 | immutable resolved 정의/독립 runtime 상태/override 합성 검증 | P1 |
| A07 | trigger와 조건 evaluator: interval/HP/피격/공격/guard 등 유한 실행 및 once/cooldown | P2 |
| A08 | typed selector 실제 거리·tag·대상 수·stable 정렬·본체 제외 | P2 |
| A09 | 공격 예고·주기·원자 발사·투사체/요격/분리·탈락 소스·상한 | P2 |
| A10 | 방패·장막·저항·회복·오라/상태효과·만료·분리와 중첩 | P2 |
| A11 | typed action/volley sequence, 소환·예산·취소·채널/race, 미지원 op 거부 | P2 |
| A12 | 독립 movement steps/개인 속도/정지·밀림·차단선의 실제 60Hz 행동 | P2 |
| A13 | formation 슬롯/row_grid/크기/대칭/참조·역할 구성 및 footprint | P4 |
| A14 | 입장 group/전체 시작/구역 독립·FIFO/TTL/과밀 취소 및 폭발 방지 | P4 |
| A15 | 공 실제 통과 가능한 2세로·가로 경로 및 동적 충돌/안전 경계 0위반 | P4 |
| A16 | squad 상태/붕괴/교대·서로 다른 속도/시간차/독립 역할 작동 | P4 |
| A17 | F01 F02 F03 F04 F05의 각각 실제 핵심 공략/행동 검증 | P4 |
| A18 | F06 F07 F08 F09 F10의 각각 실제 핵심 공략/행동 검증 | P4 |
| A19 | 일반시간→보스 정확 경계, 상태/드롭 보존, 본체 단일 조건·승리/패배 | P3 |
| A20 | S01~04 기존 특수 보스 행동 재현 테스트 | P3 |
| A21 | S05~08 기존 특수 보스 행동 재현 테스트 | P3 |
| A22 | S09~12 기존 특수 보스 행동 재현 테스트 | P3 |
| A23 | S13~16 기존 특수 보스 행동 재현 테스트 | P3 |
| A24 | D1~D7 승인 경계 7개 모두 실제 회귀 PASS | P3 |
| A25 | 보스 initial/repeat/강화 alternatives 및 phase/용량/TTL/우선순위 | P3/P5 |
| A26 | 전용 호위와 일반군 독립 이동·지원 범위 및 보스 회복/부활 제한 | P3 |
| A27 | MB 4유형·단일 활성·대기/만료·호위 상호작용·타이머/승패 미변경 | P4 |
| A28 | 49종 일반/변형/해금·46 일반 최초 소개/3 보스 최초 및 복습 학습 게이트 | P5 |
| A29 | production 16맵·157분 시간표·명시 이벤트/반복·랜덤/시드 전개 | P5 |
| A30 | 46 MB 예약, S05~16 12 분열, 정예/학습/혼성 실제 편성 | P5 |
| A31 | 전체 맵 초기 환산셀 ±2 및 실제 공략 통로·초기 그룹 | P5 |
| A32 | S05~16 밀도 t*/window 기준 측정/JSON 조정/목표 통과 또는 승인된 재설계 | P5/P6 |
| A33 | 16맵 보스 I/R/cap/P·초기/반복/강화 병종 수량/실제 배치 및 무보상 | P5 |
| A34 | baseline/신규 코인 raw/scale 대조, 실제 드롭/하트/정산/부모·자식·MB/E 보존 | P6 |
| A35 | 스킬·공·성·전장·진격 선·저항 및 기본 발사/GUI 기존 회귀 | P6 |
| A36 | 저장/시드/재도전/16맵 진행/최종 보상·동시 파괴 및 정상 저장 보호 | P6 |
| A37 | 생산 UI 및 Native 실제 화면/입력/보스 HUD/MB/시간·예고 가독성 | P6 |
| A38 | JSON-only T1~T10 실제 실행, 코드 해시 변경 없이 확장성 입증 | P7 |
| A39 | 기준 16×3×5=240 balance raw / 80 groups 완료 및 정량 결과 | P7 |
| A40 | 고밀도 겨울 실제 1,225셀급 성능·메모리·tick p95/p99 및 60Hz 적합성 | P6/P7 |
| A41 | production export, isolated PCK/공식 source 검증·fixture/자산 제외 | P7 |
| A42 | 실제 Web 제품 browser QA, 정상 입력/화면·console 오류/보스 전투 | P7 |
| A43 | Monster Guide Live/제품 동일 코드, 벽 exit/보스 증원·속도 확인 | P6/P7 |
| A44 | Guide 16개 full replay 보스-entry 정확, 버전/cache·브라우저 재생·격리 pack | P7 |
| A45 | 기존 및 신규 runner·검증 스크립트·CI fast check 실제 연결, 오류 없는 로컬 실행 | P7 |
| A46 | production 실제 스테이지/전술 manifest 완성, 해시 기반 재현, 문서/README 갱신 | P7 |
| A47 | 요구사항별 증거와 실패 수정 재실행·git diff·최종 수치/미검증을 담은 인수 보고서 | P7 |
| A48 | 사용자가 실제 사람 플레이에서 학습/전술 의미/난이도/재도전·재미 평가하여 인수 | 사용자 QA |

- A48을 자동 실행으로 PASS 처리하지 않는다. 사용자가 실제 플레이하지 않았다면 명확히 NOT_RUN. 나머지 기술 항목도 실측 없이는 PASS 금지.
- 완료율 = PASS 충족 A 항목 수 / 48. 미완료·FAIL·NOT_RUN 및 조건부 위험 별도 표. 별도 요청 없는 원격 commit/push/deploy는 본 48개 요구사항과 구분.
- 기술 기능 완료(A01~A47)와 사람 플레이 인수(A48)는 따로 보고하되 자동 검사 수/과거 V2 결과를 더하지 않는다. 입력 승인으로 기준이 변경됐다면 변경 내역과 기존 분모를 설명한다.

## 12. 실행 및 수정 루프 / 인수 보고서 생성물

각 단계에서 **계획 → 변경 → 요구사항 대조 → diff/상태 흐름/회귀 → 실제 실행 → 원인 분석 → 수정 → 같은 검사 재실행**. 다음 단계와 연결 검증도 수행한다. 실제 로그가 없는 검사를 통과로 보고하지 않는다.

### 12.1 실행 디렉터리와 로그

`build/campaign_v3/<run_id>/` (run ID·시간·source hash):
- `baseline.json`, `migration_diff.json`, `resolved_stage_manifest.json`, `checks.json`, `requirement_status.json`
- 모든 runner stdout/stderr, exit, marker, warnings, timeout, command/working_dir/engine version
- `tactics_trace` / `coverage_timeseries` / `boss_phase_events` / `admission_expiry` / `balance_rows.json` 및 `balance_summary.json` / `perf.json`
- Native/Web/Guide 캡처 및 실제 QA 기록, export hash/pack report/replay headers
- `complete.json`: run, source hash, required checks, PASS/FAIL/NOT_RUN, balance rows, A01~A48 집계. 모든 필수 실행 조건 충족 전 success=true로 쓰지 않는다. 사람 QA 미완료 상태는 별도 필드.

실패 원인별 실제 변경 및 새 run ID/로그를 남기고 source/data 수정 후 관련 검증 재실행. 장기 실행은 현 상태를 정확히 체크포인트로 저장하고 사용자가 재개할 수 있도록 다음 명령·실제 경로를 남긴다. 동일 hash에서만 이어서 실행.

### 12.2 최종 납품

다음 파일들은 개발 완료 후 생성/갱신할 대상이다(현재 상세기획서만 작성하는 단계에서는 없음).
1. `docs/arkanoid_campaign.json` V3 production + `docs/arkanoid_campaign_v3.schema.json`, 기존 검증용 example 및 이관 fixture 유지.
2. `docs/ARKANOID_CAMPAIGN_V3_CONTENT_MANIFEST.md` (실제 생성된 16맵 표).
3. `docs/ARKANOID_CAMPAIGN_V3_ACCEPTANCE_REPORT.md` (48항목 판정, 파일 변경, 숫자·결과·실제 명령·로그, 수정/재검증·미완료·미검증·위험).
4. 로컬 game Web export / Monster Guide pack 및 smoke 결과(검증 아티팩트는 ignored 경로). 사용자 승인 없는 공개 링크/배포 생성 금지.
5. README에 공식 편집 원본, schema 검증 및 현 엔진 실행 명령, QA 방식, V3 docs, fixture 구분을 추가. 사용자 변경은 보존.

최종 보고에서 구현된 기능, JSON-only 증명, 각 스테이지 실측 밀도 및 입장/재미/생존/보상·성능 결과, 실패 및 수정, 판정되지 않은 위험, 원격 반영 여부를 구별. 설계 숫자나 모델 예시를 실제 측정 결과로 보고하지 않는다.

## 13. 새 채팅창 붙여넣기용 실행 지시문

아래 텍스트는 새 채팅에서 `se` 앱을 선택한 뒤 사용한다. 이 작업의 목적은 문서를 요약하는 것이 아니라 실제 개발을 계속 진행하는 것이다.

```text
[$se] C:\GPT-Workspace\arkanoid 로컬 프로젝트에서 Arkanoid Campaign V3를 실제 구현해.

먼저 프로젝트 AGENTS.md, README.md, Git 상태와 아래 문서를 모두 읽고 현재 코드/설계/데이터/테스트를 대조해.
- docs/ARKANOID_CAMPAIGN_V3_DEVELOPMENT_SPEC.md
- docs/ARKANOID_CAMPAIGN_V3_JSON_SPEC.md
- docs/ARKANOID_ENEMY_FORMATION_REDESIGN_V3.md
- docs/arkanoid_campaign_v3.example.json (구조 검증용 fixture, 실제 데이터로 사용 금지)
- docs/ARKANOID_CAMPAIGN_V2_SPEC.md
- docs/ARKANOID_CAMPAIGN_V2_ACCEPTANCE_REPORT.md

개발 상세기획서 P0~P7 및 A01~A48을 기준으로 구현 계획을 세운 후 실행해. 현재 V2 원본과 사용자 변경을 보호하고, V2 정상 동작/승패·D1~D7·기존 스킬/저장/드롭 계약의 회귀 기준을 확보해.
JSON 공통 엔진부터 구현, 기존 16개 보스 행동을 범용 트리거·조건·액션·페이즈로 재현한 다음, 49종/16맵의 V3 실제 콘텐츠 전체(고밀도 군집, 전술 대형 10종, 독립 경로/속도, 학습, 중간보스, 보스전 일반·강화 증원)를 정식 production JSON에 적용해.
기존 primitive 조합의 신규 적·대형·보스는 이후 JSON만 바꾸어 적용될 수 있어야 한다. 문서나 예시만 만들고 구현 완료로 보고하지 말고 JSON-only T1~T10도 실제 동작으로 검증해.

Godot 4.7.2 실제 환경에서 단계별 구현→실행 검사→실패 원인 수정→재실행 반복. V3 schema/정식 JSON/데이터 전개 검증, 전체 16맵 전투, V2 회귀, Native/Web, Monster Guide, 고밀도 성능 및 240건 balance matrix를 검증하고 근거 로그를 저장해.
실제 전투 결과가 없는 목표 수치와 실측을 구별하며, 논리/물리/성능 충돌이 있으면 내용을 임의 삭제하거나 테스트를 완화하지 말고 원인을 밝히고 조정해. 중요 규칙 변경이나 도구 승인이 필요한 경우 질문하고 가능한 독립 작업은 계속해.

완료 시 docs/ARKANOID_CAMPAIGN_V3_ACCEPTANCE_REPORT.md에 A01~A48별 PASS/FAIL/NOT_RUN, 최초 요구사항 대비 완료율, 실제 실행 명령/로그, 검증된 수치·변경분·남은 위험과 사용자 플레이 검증 여부를 기록하고 결과를 알려줘.
로컬 검증까지 진행하고 별도 지시 없이 Git 스테이징/커밋/푸시/배포/브랜치 전환이나 사용자 변경 삭제를 하지 마.
```

## 14. 본 문서 작성 단계 상태

- 확인한 실제 기준: main 7ed0922, 기존 두 V3 문서와 fixture, V2 내용·검증보고서, 실제 코드 경계, 테스트/도구 파일명, Godot 검증 명령, Guide replay 및 240행 policy·seed 입력.
- 현재 세션에서는 문서 저장만 수행한다. P0~P7의 구현, 엔진 실행, 파일 이관, production 데이터 변경, 테스트, export, commit/push/배포는 **NOT_RUN**(새 채팅에서 실행 지시 시 수행할 작업).
- A01~A48 완전 구현은 아직 시작하지 않았다. 단계별 검증과 실제 게임 결과를 근거로 사용자가 인수한다.
