# Arkanoid Campaign V3 — 확장형 JSON 콘텐츠 데이터 계약

작성: 2026-12-18  
상태: **신규 구현 기준 제안. JSON 스키마·코드의 실제 적용 전.**  
대상: 현재 main의 V2 캠페인 및 [적 군집·전술 대형·보스전 재설계 V3](ARKANOID_ENEMY_FORMATION_REDESIGN_V3.md).  
구조 예시: [arkanoid_campaign_v3.example.json](arkanoid_campaign_v3.example.json) — S08의 축소 fixture. 전체 캠페인이나 생산용 데이터가 아니다.

적 설계 V3 본문은 군집·학습·맵별 시간표의 기획 기준으로 삼고, 동 문서는 JSON 구조와 런타임 데이터 계약을 상세화한다. 기존 V3 적 설계 §12의 예비 키/샘플과 이 문서의 구체적인 등록부·필드명이 다르면 구현 데이터 구조는 이 문서를 우선한다. 사용자 승인된 V2 승패·보상 판정은 별도 변경 승인 없이 유지한다.

## 1. 목표와 설계 범위

목표는 JSON 파일의 크기를 늘리는 것이 아니라 **적과 전투 콘텐츠를 추가하거나 재조합할 때 엔진 코드에 특정 적 ID, 맵 번호, 보스 전용 분기가 계속 늘어나지 않도록** 하는 것이다.

일반적인 데이터 중심 게임의 콘텐츠 구성 관점으로 다음을 분리한다.

- **정의:** 적 종류, 능력치, 공격, 투사체, 보호막, 상태효과, 반응 능력, 표시.
- **행동:** 이동 경로, 대기 조건, 타깃 선정, 행동 순서, 발동 조건, 효과, 쿨다운.
- **조합:** 변형, 역할, 대형, 소부대, 전투단, 호위 연결, 보스 단계.
- **연출:** 맵 전장, 입장 위치, 시간표, 이동과 공격의 시차, 신규 적 학습, 중간보스, 증원.
- **규칙:** 승패, 시간, 물리 제약, 밀도/입장/탄/성능 예산, 보상, 시드, 검증.

V3에서 필요한 적·대형 시스템 전체를 한 차례 공통 엔진으로 구현하고, 그 공통 행동을 사용하는 신규 콘텐츠는 이후 JSON만 변경하는 구조로 한다. 구현된 동작 primitive를 재조합하는 콘텐츠와 엔진에 새로운 기능을 추가하는 것은 다른 작업이다. 예를 들어 이미 구현한 돌격·사격·회복·가속·소환을 새 보스에 결합하는 것은 JSON만으로 가능하도록 한다. 미구현 물리 종류나 새 공격 판정, 네비게이션, UI·애니메이션 시스템은 엔진 변경이 필요하다.

### 1.1 유지할 Arkanoid 고유 규칙

- 현재 제품의 적 도감 49종, S01~S16, 4계절, 157분의 일반전, 맵별 보스 1기를 유지한다.
- 일반전은 제한시간 생존전. 중간보스·정예·분열 적이 등장해도 일반전의 종료 시각은 바뀌지 않는다.
- 제한시간이 끝나면 본체 한 기의 보스전으로 진입. 일반·강화 적의 초기 호위와 반복 증원이 있다. 보스 본체 처치만 승리이며 보스전 제한시간은 없다.
- 같은 틱 성 파괴를 우선한다. 이전 V2의 승인 D1~D7(임계값 중복 방지, 전용 호위 쌍, 약점 카운트, 예고 고정, 탄 분리 예약, 보스 보상, 재도전 시드)은 회귀 방지 필수 항목.
- 기존 공·성·스킬·드롭·저장 규칙의 소유권과 기존 적 그래픽은 유지한다.
- 고정 시간표와 공간 제약만으로 적 입장을 제어한다. 숨은 실시간 난이도/스폰/HP 조절은 이번 캠페인에서 금지한다.
- 데이터 기반 확장성 때문에 현 캠페인 규칙을 런타임에서 임의 해제할 수 있게 하지 않는다. 신규 캠페인 규칙 선택은 별도 승인 및 검증 대상이다.

## 2. 실제 V2 코드의 확장 제약

검토 파일: `docs/arkanoid_campaign.json`, `scripts/world/campaign_data.gd`, `enemy_runtime.gd`, `enemy_variant.gd`, `stage_enemy_profile.gd`, `legion_simulation.gd`.

| 확인한 현재 구조 | 변경할 데이터 계약 |
|---|---|
| campaign_data.gd의 BODIES 배열은 16개 보스 ID를 직접 고정 | stage.boss_profile_id → boss_profiles의 body 참조 |
| PARAMS에는 스테이지별 보스 전용 매개변수 목록이 배열로 고정 | 범용 phase, guard link, trigger, condition, action, attack 및 reinforcement 데이터 |
| EFFECTS와 _stats는 효과 이름 및 mode를 코드 분기로 판단 | 효과·공격·능력 템플릿을 분리, 엔진은 검증된 종류별 처리기 보유 |
| V2 적 도감 및 stage.normal/elite는 적별 능력치 반복 | 공통 enemy definition + variant + 스테이지별 명시 override |
| enemy_variant.gd는 변형 코드 및 분열 가능 ID 목록 고정 | variants, allowed_variants/variant_unlocks, spawn/split ability |
| stage의 wave.layout 문자열과 slots → 시즌 shape 좌표 | 형상·역할 슬롯·부대·입장 구역·경로·전술 이벤트 정의를 분리 |
| legion_simulation.gd에 공격 및 보스별 행동 스케줄 분기 | 적 공통 공격 스케줄, 행동 실행기, 보스 phase 관리자, 군집 scheduler로 일반화 |

V2 validator 자체는 UTF-8, 중복 키, 데이터 타입, geometry, 역할, 보스 수 등을 확인한다. 이 검증 능력은 제거하지 않고 V3 참조 그래프 및 행동 계약에 맞춰 확장한다.

## 3. 단일 원본과 데이터 계층

### 3.1 저장 구조

초기 적용에서는 현재와 같은 `docs/arkanoid_campaign.json` **한 개를 공식 편집 원본으로 유지**한다. 내부를 아래 등록부로 분리하여 같은 능력/대형을 참조한다. 맵마다 동일 몬스터 속성과 행동을 다시 적는 구조는 피한다.

향후 데이터가 지나치게 커지면 editor용 등록부 JSON과 stage 파일들을 물리적으로 나누고, 명시적 build step에서 하나의 동일한 검증된 런타임 패키지로 합칠 수 있다. 이때는 둘을 동시에 수동 편집 가능한 원본으로 취급하지 않으며, 기존 source→generated pack 검증과 SHA를 유지한다.

```text
공식 JSON
├─ meta / campaign / rules
├─ arena_profiles
├─ damage_types
├─ projectiles / effects / attacks
├─ movements / abilities
├─ reward_profiles / presentation_profiles / variants
├─ enemies
├─ formations / squads / encounters
├─ boss_profiles / difficulty_profiles
├─ stages
└─ qa (정적 및 플레이 검증 기대값; 실제 출현 명령 아님)
         │
         ▼ 데이터 검증 및 참조 전개 → 불변 실행 정의
         ▼
  60Hz 적/군단/공격/보스/보상 런타임
```

### 3.2 등록부 정의

모든 root key를 명시한다. 등록부는 고유 string key를 가진 객체, stages는 ID를 가진 배열이다. 비어 있는 등록부는 빈 객체로 둔다. 참조가 필요한 경우 해당 등록부의 ID가 실제 존재해야 한다.

| JSON 키 | 관리하는 스펙 | 범위 |
|---|---|---|
| meta | schema_version, content_revision, profile, tick_hz, 설명 | 필수 |
| campaign | stage_order, expected_enemy_ids, boss_per_stage | 필수 |
| rules | 공통 전투·안전거리·시간·시드·전환·실행 한도 | 필수 |
| arena_profiles | 전장 geometry, grid, 좌/중/우 구역, 차단선 | 필수 |
| damage_types | 피해 속성 및 저항 맵의 등록 키 | 필수 |
| projectiles | 탄 이동·반경·속도·요격·생존시간·분열 | 필수 |
| effects | 회복·막·오라·버프·디버프·상태이상의 공통 정의 | 필수 |
| attacks | 피해·타깃·사거리·예고·주기·탄 패턴·명중 효과 | 필수 |
| movements | 이동 타입, 구간, 시간, 앵커, 개체 방향과 대기 | 필수 |
| abilities | 발동 사건·조건·재사용·행동 목록·한도 | 필수 |
| reward_profiles | 기본 코인/배율/하트 정책의 선택, 지급 조건 | 필수 |
| presentation_profiles | 기존 스프라이트, 경고, HP 및 소리 표시 | 필수 |
| variants | 일반·강화·정예·중간보스·보스·호위·분열 | 필수 |
| enemies | 적 고유 ID, 해금, HP, 역할, 참조 정의 | 필수 |
| formations | 대형 좌표/격자·역할 슬롯·공간 제약 | 필수 |
| squads | 대형 + 역할별 구성 + 독립 이동 및 붕괴 | 필수 |
| encounters | 배치 구역별 소부대 인스턴스, 입장 묶음, 전술 태그 | 필수 |
| boss_profiles | 본체, 전용 호위, Phase, 초기 전투단, 지속 증원 | 필수 |
| difficulty_profiles | 고정 난이도 배율; 현재는 standard만 출시 | 필수 |
| stages | 맵별 일반전 시간, 전투단 일정, 스탯 오버라이드, 보스 | 필수 |
| qa | fixture 승인 여부, 검증 기대치·설계 설명 | 필수 (실행 로직에 사용하지 않음) |

### 3.3 버전·ID·단위

- `meta.schema_version` 정수 3. `content_revision`은 수치 변경을 구별하는 문자열, `profile`은 `production` 또는 `fixture`. fixture는 일반 캠페인/배포에서 거부한다.
- `campaign.stage_order` 정수 ID 배열, `expected_enemy_ids` 문자열 적 ID 배열, `boss_per_stage=1`. production에서 현재 49종·16개 맵을 확인한다. 나중에 맵 수 확장 시 UI·저장·진행 관리도 이 manifest 계약과 호환되어야 한다. 단지 17번 맵을 넣었다고 기존 진행 시스템까지 자동 확장되었다고 간주하지 않는다.
- 기존 49종 적 ID 문자열 "1"~"49"를 보존한다. 등록부의 나머지 키는 의미 있는 영문 snake_case ID, 표시명·번역 키와 분리. 이름 변경으로 참조 ID를 바꾸지 않는다. ID 재사용/삭제 시 저장 및 재생 데이터 마이그레이션을 별도 검사한다.
- 시간은 `_s` 초 또는 명시 `_ticks` 정수, 런타임은 60Hz 틱으로 변환. 거리와 크기 `_px`, 셀 `_cell`/`_cells`, 속도 `_px_s`, 각도 `_deg`. 셀 기본 32px, y 아래쪽이 전진 방향.
- `_pct`는 0~100, `_ratio`는 0~1, `_mult`는 곱하기 배율. 예: 15% 감소=15pct 또는 명시된 mult=0.85. 문자열 단위 및 숫자 수식은 허용하지 않는다.
- `null`은 해당 필드 명세에서 허용하는 경우만 “제한 없음/사용 안 함”이다. 0, 누락, null을 동일시하지 않는다. 반복 간격 0 금지. 소수 시간은 기존 ticks 변환과 동일한 올림 규칙으로 한번 변환한다.
- 숫자는 유한, 음수는 명시적으로 허용된 좌표/각도/속성값만 가능. JSON 중복 key 및 알 수 없는 필드는 명확한 에러로 처리. 자유 텍스트 설명은 실행 명령으로 해석하지 않는다.

## 4. 필수 필드와 합성 규칙

### 4.1 적 캐릭터 정의 — enemies

| 필드 | 형식과 의미 |
|---|---|
| name | 표시명(문자열), 향후 번역 연결 가능 |
| first_stage | 최초 등장 가능한 스테이지 ID(해당 맵의 소개 이벤트 순서는 별도 검증) |
| tags | string 배열; light, tank, shield, fast, ranged, support, healer, frontline, boss 등. 태그만으로 동작하지 않고 타깃·역할 가중치에 사용 |
| allowed_variants | 등록된 변형 ID 배열, 해당 변형으로 스폰 가능한지 |
| variant_unlocks (선택) | variant_id → min_stage 및 allowed_phase(normal/boss 배열). 예: 24의 일반형은 S09부터, 37/49 일반형 금지 |
| stats | hp>0, size_px>0, move_speed_px_s≥0, barrier{kind,hp}, resist_pct{damage_type:pct} |
| attack_ids | 공격 정의 ID 배열. 지원 전용 적은 빈 배열 |
| movement_id | 개인 또는 역할 기본 이동 정의 참조 |
| ability_ids | 발동 능력 정의 ID 배열(회복, 돌격, 회피 반응, 분열 등) |
| reward | profile_id + coin_base. 실제 지급 정책은 profile 참조 |
| presentation_id | 기존 에셋 및 경고/HP 표시 프로필 참조 |

`stats.barrier.kind`: none/front/all. none은 hp=0. front는 실제 충돌 방향을 기반으로 기존 방향성 방패 처리. all은 방향 무관 보호막. 갑옷/저항은 별개이며 보호막에 내구 수치를 두 번 적용하지 않는다.

`stats.resist_pct`의 key는 damage_types에 반드시 존재. production V3에서는 V2 physical/fire/ice 실동작 보존, 새로운 속성은 해당 피해/시각 처리기가 준비된 경우만 활성화. fixture의 magic 등록은 예시이며 실제 사용되지 않는다.

### 4.2 변형(variants) — 같은 적의 다른 쓰임

| variant 예 | role | 특성 |
|---|---|---|
| normal | regular | 기본 일반병 |
| enhanced | regular | 재사용 가능한 강화형; 스탯 패치/지원 능력 추가 |
| elite | elite | 이전 보스의 정예, 현 스테이지 전용 능력/보상 |
| miniboss | miniboss | 독립 중간보스 전투단, 일반전 상태/시계 유지 |
| boss | boss_body | 단일 맵 보스 본체, 별도 공격·특수 능력·승리 보상 |
| boss_guard | dedicated_guard | 본체와 전용 연결, 일반 증원과 구분 |
| boss_add | reinforcement | 독립 군집에 포함, 보스 보상 파밍 불가 |
| split_parent / split_child | regular | 분열 부모/자식, 자식 재분열 방지 |

각 variant는 `role, stats_patch, inherit_attacks, inherit_abilities, reward_profile_id, presentation_id`가 필수. 선택 `replace_attack_ids`, `replace_ability_ids`, `movement_id` 및 `reward_patch.coin_base`로 정확한 교체를 선언한다. inherit=false이면 base 배열을 빈 배열로 초기화. 명시 replace가 있으면 배열 전체 교체. 특수 변형의 부모/자식 관련 조건과 횟수는 abilities와 runtime generation limit에 둔다.

- '강화 적'은 하나의 커다란 보스와 동일하지 않다. 일반형의 스탯·능력만 변경하는 강화 변형도 가능하며, 목록과 보상 조건은 데이터 정의로 구분한다.
- V3 초기 구현은 현재 필요한 변형들부터 추가한다. effect와 variant가 실제 런타임 역할을 구성하며 임의 문자열 태그만 붙여서는 B 승리 조건이 바뀌지 않는다.
- stage의 `stat_overrides[]`는 `enemy_id, variant_id, stats_patch` 및 선택 `replace_attack_ids, replace_ability_ids, movement_id, reward_patch`를 가진다. 동일 stage에서 같은 쌍 중복 금지.
- `stats_patch`는 허용된 기존 stats 속성만 개별 교체. hp나 공격 피해를 베이스에서 몇 배인지 모호하게 적지 않는다. 곱셈은 difficulty 또는 명시적인 modifier에서만 사용한다.

### 4.3 참조 전개 및 우선순위

`enemy 기본값 → variant 패치 → 해당 stage override → 선택 difficulty 고정 배율 → runtime temporary effect`.

각 인스턴스는 독립 가변 HP, barrier, cooldown, position, action queue를 생성하며 원본 definition은 불변(공유). stage override 이후 참조·스탯·변형 권한을 다시 검사한다. 배열은 명시 교체 또는 variant 상속; 암묵적인 deep merge, 무제한 extends 체인 및 순환 상속 금지. JSON에 저장된 상태값(live HP 등)을 설정 원본에 기록하지 않는다.

difficulty_profiles 항목은 `mode:"fixed", hp_mult, damage_mult, speed_mult, reward_mult`. 생산 V3 standard는 모두 1. 맵당 프로필은 전투 시작 시 확정. 유저 성장/실시간 밀도·체력에 따라 은밀히 변경할 수 없다.

### 4.4 일반 게임에서 자주 필요한 추가 스탯 — 초기에 다 구현할 필요는 없음

| 추가 스펙 | 용도 | 선언 방식 |
|---|---|---|
| 배리어/저항/피해 배율/약점 위치 | 방패·장갑·부위 공략의 의미 | 현재 V2 방향 방패·저항 먼저 구현; 실제 부위 충돌체는 차후 primitive 추가 |
| 정지·감속·속도 강화·밀림 수용 | 공과 스킬에 대한 개체 반응 | 기존 상태이상과 물리 계약 그대로, 효과 정책으로 조합 |
| 약점 노출·반격 조건 | 보스 공격 직후/피격 N회 후 등 | abilities 조건과 effects |
| 소환·분열·부활 | 처치 후 추가 병력·공간 관리 | 소환/분열 먼저, 부활은 별도 검증 후 가능(현재 캠페인 호위 부활 금지) |
| 그룹 사기/지휘 붕괴 | 대장 사망 후 이동, 강화 종료 | break_rule/guard_links 및 on_event |
| 회피·추적·경로 선택 | 독립적 적 행동 | 제한된 movement step, 임의 AI 스크립트 금지 |

P0를 넘어 새 속성/물리 기능이 실제로 필요하면 스키마 버전/primitive/테스트를 함께 확장한다. 존재만 하는 미구현 필드를 production에서 조용히 무시하지 않는다.

## 5. 행동·공격·효과를 분리하는 공통 실행 모델

### 5.1 attacks — 공격의 데이터

| 필드 | 계약 |
|---|---|
| kind | melee 또는 projectile(P0). 범위형/지속빔/접촉체 등은 구현 후 타입 추가 |
| damage | {amount≥0, type: damage_type ID} |
| target | {kind:"castle"} 기본. 필요 시 typed target selector를 별도로 적용 |
| range_px | 실제 공격 거리(기존 성 상단−적 하단), melee 기존 64px |
| windup_s / period_s | 예고 시간 / 실제 발사·타격 후 다음 공격까지 주기 |
| projectile_id | projectile이면 등록 ID, melee이면 null |
| angles_deg | projectile 일제 발사각 배열, 0° 성 향함. melee이면 빈 배열 |
| on_hit_effect_ids | 명중 시 대상에 적용할 효과 ID 및 적합 target 검증 |
| cancel_on | death, stop 등 허용 사건으로 구성된 배열 |
| priority / channel | scheduler 우선순위 / attack 채널(동시 예고 충돌 범위) |

공격 프로필 재사용 예: 동일한 산탄 공격의 발사체와 각도를 재사용하고 새 적의 피해/주기는 별도 profile로 작성한다. 예고 동안 선택한 공격·방향·탄 수를 고정. HP Phase 전환, 오라 변화 및 대기로 예고를 다른 공격으로 재작성하지 않는다. 발사 실패 시 같은 묶음 다시 예약 금지. projectile 없음/공격 없는 지원 타입을 적 ID로 분기하지 않는다.

추가 확장: (추후) 공격 profile에 burst, cone AoE, beam, line sweep 등 primitive가 구현되면 공격 패턴을 다른 적에게 그대로 참조. V3 P0에서 반드시 필요한 16 보스의 특수 발사·분리·반격은 attacks/projectiles/abilities 조합으로 먼저 지원한다.

### 5.2 projectiles — 탄의 독립 정의

필수: `speed_px_s, radius_px, trajectory, lifetime_s, interceptable_by_ball, pierce_count, split`.

- trajectory.kind P0는 straight. 이동·예고 일치, 공 요격, 실제 벽 명중, 탄의 소멸을 엔진 물리로 처리.
- split=null 또는 {at_fraction:0<값<1, child_projectile_id, child_angles_deg, child_damage_mult}. 기존 S06처럼 성까지 거리의 비율에서 분리. 발사 전에 부모+자식에 필요한 동시 탄 예산을 예약. 분리·요격·소멸 시 정확히 반환. child split 순환 및 세대 상한 초과 금지.
- 발사체의 피해는 발행한 attack에서 받은 snapshot. 살아 있는 지원 능력의 범위가 바뀌어도 이미 날아가는 탄의 명세를 임의 변경하지 않는다.
- 후속 타입(추적탄, 가속탄, 곡선탄, 낙하탄)은 새로운 trait만 추가한다고 작동하는 것이 아니다. 해당 궤적 구현·예고·요격·경계 테스트가 있을 때 enum을 확장한다.

### 5.3 effects — 효과의 종류와 stacking

공통 필수 `kind, amount{basis,value}, duration_s, stacking{group,policy,max_stacks}, allow_boss_body`. 종류별 추가 필드를 엄격히 검사.

| kind | amount 기준 / 추가 필드 | 용도 |
|---|---|---|
| heal | target_max_hp_pct 또는 flat | 몸체 HP 회복; 기존 V2는 고유 방패 회복 없음 |
| barrier | target_max_hp_pct 또는 flat; barrier_kind=temporary/all | 39와 같이 제한 시간 임시 보호막. 효과 만료/파괴 명세 필요 |
| stat_modifier | multiplier 또는 flat; attribute | 공격 피해, 받는 피해, 이동 속도, 공격 주기 등 허용 attribute만 |
| status | flat; status_id (기존 slow, stop 등 지원 목록) | 기존 스킬/적 효과와 공통 만료·해제 계약 |
| damage | flat 또는 target_max_hp_pct; damage_type | 일반 적에게 적용하는 확정 피해. 성 공격 route는 공통 벽 damage 이벤트만 |

duration_s=0은 1회 순간 효과(heal 등), null은 명시된 지속 오라 또는 전투 생존 중 지속 modifier에만 허용. 그 밖에는 양수. stacking.policy는 `independent`(순간 효과만), `no_stack`, `refresh`, `replace_stronger`, `stack_capped` 중 선택. group은 같은 효과의 충돌 키; no_stack/refresh/replace_stronger의 max_stacks=1. V2의 동일 종류 비중첩은 명시적으로 유지하고 우선순위가 같은 공급자는 거리·안정 ID 순으로 결정한다.

오라의 적용 대상이 범위를 벗어나거나 공급자가 정지/사망하면 해당 공급자 modifier를 즉시 제거. 이미 생성된 임시막은 V2 원래 만료/소모 규칙 적용. 본체는 allow_boss_body=false 기본 및 보스 전용 link 검증으로 보호. 일반 치유/막이 본체에 적용되는 것을 금지.

P0에서 스탯 modifier 허용 속성: `move_speed_mult, attack_damage_mult, incoming_damage_mult, attack_period_mult`. flat modifier를 생산 캠페인에 임의 사용하지 않는다. effect가 최대 HP·코인을 변조하거나 전장 경계를 변경할 수 없다.

### 5.4 abilities — 트리거·조건·액션

이 등록부가 확장성의 핵심이다. 같은 JSON 구조로 일반 적의 스킬, 중간보스, 보스 단계를 구성한다.

```json
{
  "trigger": {"event":"interval","interval_s":3,"start_delay_s":3},
  "condition": {"op":"always"},
  "channel":"support",
  "priority":25,
  "cooldown_s":0,
  "max_uses":null,
  "cancel_on":["death","stop"],
  "actions":[
    {
      "op":"apply_effect",
      "effect_id":"heal_5",
      "target":{
        "scope":"same_encounter",
        "tags_all":["frontline"],
        "radius_px":95,
        "max_targets":6,
        "sort":"lowest_hp_ratio",
        "exclude_self":true,
        "include_boss_body":false
      }
    }
  ]
}
```

이는 구조 예시 파일의 27 치유 패턴이다. heal_5는 별도 효과 정의에서 대상 최대 HP 5%이고, 전투단 범위 내 실제 다친 방어병 최대 6기에게 적용한다. 자신·본체를 제외한다.

#### 이벤트 목록(초기 구현 대상)

| trigger.event | 추가 필드 / 발동 시점 |
|---|---|
| manual | 명시적 phase/event/다른 action에 의해 한 번 호출 |
| on_enter | 유닛 입장 완료 후 |
| interval | interval_s>0, start_delay_s≥0; 실제 입장 후 전투 틱 |
| hp_cross_down | threshold_pct; 피해 전 HP 비율>기준≥피해 후 HP 비율일 때 1회 |
| on_hit | 피해/타격 판정 완료 후, 자체 원인 이벤트 포함 |
| every_n_hits | count>0, reset_on_phase_change bool, ignore_while_effect_ids; V2 정예37 노출 중 피격 제외 지원 |
| on_death | 정상 사망 이벤트. 전환 정리/만료/Guide exit와 구분 |
| on_attack_due | 일반 공격 스케줄이 사거리/주기를 충족해 예고를 시작하기 직전. 연결된 sequence가 보통 발사를 대체할 수 있음 |
| on_attack_end | 실제 공격이 발사/타격으로 완료되었을 때 |
| every_n_attacks | count>0, count 실제 완료 공격 기준. boss phase별 간격은 profile/override로 전환 |
| on_move_end | 이동/돌격 완료 시 |
| on_guard_link_broken | link_id; 해당 보스 전용 링크 조건이 true→false |
| on_guard_member_death | link_id; 연결의 전용 호위가 정상 사망할 때마다, D2 마지막 호위 사망 반응용 |
| on_guard_return | link_id; 전용 호위가 상대 movement의 복귀 지점에 도달했을 때 |
| on_squad_break | 해당 군집 붕괴 transition 1회 |

trigger에 설정하지 않은 이벤트가 일어났다고 자동 발동하지 않는다. HP 임계값은 cross-down으로 한 번 발동하고 회복 후 다시 통과해도 기본 재발동 금지. 반복 발동이 의도된 다른 콘텐츠는 interval/카운트 이벤트로 정의. max_uses는 양의 정수 또는 null, cooldown_s≥0. interval 이벤트의 대기 중 재예약 누적 금지.

#### 조건 표현 (유한한 선언형 트리)

`condition` 및 아래 movement.until/encounter.alternatives에서 동일 조건 타입 사용. 지원 문맥에서만 사용할 수 있다.

| op | 필드 / 의미 |
|---|---|
| always | 항상 true |
| all / any | conditions[] (비지 않음), 논리곱/논리합 |
| not | condition 하나 |
| hp_pct_lte / hp_pct_gt | value, 자기 HP 비율 비교 |
| at_attack_range | 현재 활성 공격의 사거리 도달 |
| at_front_limit | 성 앞 또는 차단선에 의해 허용된 하단 한계 도달 |
| phase_is | phase_id, 보스 활성 phase |
| guard_link_active | link_id, 전용 호위 연결 상태 |
| alive_count_gte / alive_count_lte | selector, value |
| has_effect / lacks_effect | effect_id |
| occurrence_mod | modulus>0, remainder 0~modulus−1, 해당 예약의 1부터 세는 발생 번호(실제 입장횟수 아님) |
| attack_count_mod | modulus>0, remainder 0~modulus−1, phase_only bool; 다음 실제 주공격의 카운트(예고 반복은 미포함) |
| guard_alive_count_lte | link_id, value 정수; 실제 생존한 전용 호위 수 |

다른 조건이 필요하면 공통 handler와 검증기를 확장. JS/GDScript 문자열, eval, 사용자 정의 함수 호출, 외부 명령, 임의 표현식 금지.

#### 타깃 selector

`scope`: self / own_squad / same_encounter / team / dedicated_guards / boss_body. 성 피해는 attack.target.kind="castle"과 전용 벽 공격 route만 사용.

선택 필드: `tags_all[], tags_any[], exclude_tags[], variant_ids[], radius_px, max_targets, sort, exclude_self, include_boss_body, include_full_hp`. 기본 exclude_self=true(자기 자신 효과는 scope=self), include_boss_body=false, 회복용 include_full_hp=false. `sort`: nearest / lowest_hp_ratio / highest_hp_ratio / frontmost / stable_id. 필터 후 정렬, 동일 순위는 stable instance ID. radius_px가 있는 경우 중심 간 실제 거리, 없음은 해당 scope 내 전체이나 max_targets 필요(단일 self/본체 제외). 새 지원 적의 selector 대상은 동일 팀만, 아군 effect가 공이나 성/적탄에 무단 적용되지 않는다.

기존 27의 다친 대상 우선과 39의 막 부여 사례를 보존하기 위해 effect kind 및 selector가 실제 대상 HP/막을 반영하도록 한다. heal과 달리 막/공격 강화는 full HP도 기본 포함하도록 action별 기본값을 명세 및 테스트에서 확정한다.

#### 액션 primitive(P0)

다음 action op들로 V2 16보스와 V3 군집 요구를 먼저 충족하는 것이 목표. 각 종류의 parameter를 등록하고 알 수 없는 op를 오류 처리한다.

| op | 필수 필드(조건부 포함) | 동작 |
|---|---|---|
| apply_effect | effect_id, target | selector 결과에 효과 부여 |
| remove_effect | effect_id, target | 허용된 효과 제거; player-skill 효과를 강제 제거할 권한은 없음 |
| set_modifier | key, attribute, value, duration_s | 소스별 한정 stat modifier. null은 해당 소스 생존 중 유지 |
| clear_modifier | key | 동일 소스/키의 modifier만 제거 |
| attack | attack_id | 지정 공격 예고와 예약; 일반 공격 채널 제약 사용 |
| volley_sequence | volleys[], cycle_anchor | 복수 공격원의 탄 및 파생 발사 예약(§8.4); 동일 발사 묶음·예고·우선권의 원자적 관리 |
| dash | direction[dx,dy], distance_px, warning_s, duration_s | 예고 후 물리적 돌격. 벽·차단선·충돌 준수 |
| move_override | movement_id, duration_s | 제한 시간 이동 경로 변경; 만료 후 기존 path 재개 |
| hold | duration_s | 이동만 일정 시간 정지, 공격/효과 상태이상과 분리 |
| spawn_encounter | encounter_id | 현재 전투 phase의 정규 공간/세대/TTL/보상 규칙을 통한 예약 |
| spawn_boss_relative | enemy_id, variant_id, offsets_px[], ttl_s | 명시된 기존 본체 특수 소환처럼 본체 상대 슬롯의 원자 입장. 충돌/차단선/세대/보상 상한 검증(§8.4) |
| spawn_children | enemy_id, variant_id, count, placement:"parent_slots" | 사망 후 분열 등. 실제 공간, 부모 세대, child 최대 수 검사 |
| wait | duration_s | 해당 ability의 다음 action 실행 예약을 늦춤; 전체 세계 정지 아님 |
| emit_signal | signal_id | 등록된 내부 이벤트 신호(텔레메트리/소부대 상태). 임의 호출 불가 |

별도 signature가 필요한 공격의 예고/연속탄은 attack primitive를 순서대로 호출하고 wait를 사이에 삽입한다. 틱 처리 순서의 제약으로 이미 예고된 공격 재작성은 금지. S04/S06/S15의 N회 공격 카운트와 S16 추가탄은 every_n_attacks 또는 phase manual ability로 표현한다.

- action list는 작성 순서로 같은 틱에 dispatch, wait만 뒤의 action 실행을 지연한다. dash/attack 시작은 완료가 아니므로 그 이후에 필요한 반응은 on_move_end/on_attack_end 트리거에서 연결. 순서가 의미 있는 연속 공격은 explicit wait+채널/예고 예약 규칙 적용.
- 상태이상, 사망·전환·정산은 모든 대기와 예약을 소유 ID 기준으로 취소한다. on_death 분열은 정상 사망일 때만, death 취소 예외를 명시적으로 처리.
- 채널: attack / movement / support / phase. 같은 채널에서 동시 활성 예약 제한, phase 등 우선순위는 이미 lock된 windup을 덮어쓰지 않는다. 동일 source의 동일 ability 1개의 대기 예약만. 새로운 요청이 같은 틱에 경쟁하면 높은 priority → 예정 tick → source ID → ability ID. 액션, 이벤트 연쇄, 소환 세대 상한과 초당 로그를 둔다.
- 특정 보스 ID/맵 번호로 분기하는 코드 대신 phase 및 ability ID를 기록해 실행. 범용 op 내부는 타입별 처리기를 가진다. 새로운 op는 런타임 구현 후에만 사용 가능하다.

## 6. 이동·대형·소부대 — 기하학과 행동 분리

### 6.1 arena_profiles와 rules

arena 프로필: width_px, wall_top_px, stop_y_px, blockade_y_px, lanes{lane_id:{x_cell,width_cells}}. 현재 봄/여름/가을/겨울 좌·중·우 geometry는 V3 2절 값. 실제 전장 리소스와 일치 검증. lane 면적은 서로 겹치지 않고 외곽·세로 주 통로를 보장한다.

rules: `grid_px, field_safe_zone_px, primary_lane_min_px, cross_lane_min_px, clock, transition, limits, seed_policy`.
- grid_px=32, field_safe_zone_px=64, 주 세로 64px 이상/가로 32px 이상을 초기 최소치로 한다. 실제 각 맵 공 지름+여유와 비교해 넓어져야 할 수 있으며, 이때 밀도 목표를 고집해 안전공간을 삭제하지 않는다.
- clock: normal=countdown, boss=elapsed, boss_time_limit_s=null, normal_end=enter_boss, boss_end=body_defeated, castle_death_priority=true. 이 조합은 V3 production에서 고정 검증.
- transition: clear_normal_units/pending/projectiles, preserve_player_state/earned_drops, clear_boss_adds_on_victory, settlement_max_ticks=90. fixture처럼 이름을 전개하고 기존 승패·보상 계약을 확인.
- limits: max_pending_per_admission_group, max_actions_per_unit_tick, max_event_chain_depth, max_events_per_tick, max_projectile_generation, max_spawn_generation. 예시 실행 상한은 부하 시험용으로 재검증해야 한다. 한도를 초과하면 진단 오류 또는 해당 명시 예약 만료로 처리하고 조용히 생산 전투 동작을 생략하지 않는다.
- seed_policy: mode=campaign_seed, persist_on_retry=true. 시드 기반 배치, randomness, 실제 입장 지연의 분리.

### 6.2 movements — 독립 이동 경로

movement profile: `base_mult, loop, steps[]`. 각 step의 op(실행기)와 종료 조건을 명시한다. 일반 소부대 안에서 멤버별 movement_id override를 지원. 같은 모양이라도 경로가 다르면 전술이 달라진다.

| step.op | 필드 | 의미 |
|---|---|---|
| advance | speed_mult, until condition | 하향 진격; at_front_limit이나 at_attack_range 등에서 다음 step |
| hold | duration_s>0 또는 null (마지막 무기한 대기) | 이동만 멈춤, 공격/지원 계속 |
| waypoint | offset_cells[dx,dy], speed_mult, hold_s | 초기 자기 영역 anchor 상대 목표, 물리적으로 접근 |
| ping_pong | axis=x/y, amplitude_px, period_s, speed_mult, cycles | 반복 좌우/전후 움직임, 양측 mirrored 좌표/위상차 |
| follow_allies | selector, desired_offset_px[dx,dy], max_speed_mult | 선택한 아군 집합 중심에 따라 이동, 범위/충돌 검증 |
| charge | distance_px, warning_s, duration_s, recover_s | 일반 돌격 경로. ability dash와 중복 활성 금지 |

지그재그·곡선 비슷한 길은 waypoint의 순서와 체류 시간으로 구현; 곡선 primitive는 필요 시 추가. 회피 개체의 고유 메인 경로와 소부대 상대 이동은 충돌/영역 제한을 먼저 만족. 탈출 경로가 없는 공간은 대기/다음 허용 waypoint로 해결, 실제 물리 이동 없이 좌표 이동 금지.

**속도 계산(초기 계약):**

- 소부대 구성원의 평상 목표 y 속도 = stage.movement_base_px_s × squad.speed_mult × 선택 movement.base_mult × active_step.speed_mult. active_step에 speed_mult가 없는 종류는 1 또는 (follow_allies에서 지정한) max_speed_mult 이내 상한으로 적용. squad/개인 중 선택 한 개 movement profile만 사용하므로 같은 배율을 중복 적용하지 않는다.
- 평상 개인 허용 속도 상한은 resolve된 stats.move_speed_px_s. 개체의 허용 오프셋 보정과 횡이동을 포함한 속도 벡터를 개인 상한으로 제한. 이후 기존 감속·가속·정지·밀림 등 효과와 물리 충돌 적용.
- 단독 보스 본체 및 BROKEN 상태에는 stage V 대신 해당 개인 resolve speed를 기초로 한다. 보스의 전용 이동/돌격은 ability의 확정 거리 및 시간 사용. 전용 호위는 boss link/offset 및 개별 능력 계약을 유지.
- 정지·차단선·물리 경계는 모든 경로와 돌격에 적용. 이미 통과한 개체에 대한 기존 차단선 예외 유지.
- `loop=true` 경로는 유한한 시간 또는 실제 구간 진행을 포함해야 한다. 0초에 단계만 순환하는 경로, 영구 막힌 상태에서 무제한 탐색/이벤트 발생 금지. step 도달 실패는 현재 위치에서 멈추고 비용 제한 내 재시도; 상태/실패 이유를 로그.

### 6.3 formations — 형상 및 역할 슬롯

formation에 몬스터 ID/공격/HP를 넣지 않는다.

- mode="explicit_slots": slots 배열 {x_cell,y_cell,role}. `mirror` bool은 좌표가 중심 기준인지(좌우 쌍 자동 전개) 표시; false는 해당 로컬 좌표 그대로. 여러 크기 적의 footprint는 resolved size_px로 검사, large unit footprint 범위에 중복 슬롯 금지.
- mode="row_grid": columns 양수 정수 또는 "lane_fit", row_roles는 각 행의 role 문자열 배열. lane_fit은 지정 lane 폭에 맞춰 열 수를 계산. 기본은 32px 적만; 큰 적은 explicit_slots로 명시. 원형·고리·계단·복잡한 구멍은 explicit slots. 선택 `mirror`는 row_grid에서 false, 좌우 대칭은 encounter 레벨.
- 슬롯의 기준점은 formation 로컬 위쪽 경계. explicit_slots 및 grid를 확장한 뒤 전투단 anchor로 이동. 공략 경로를 예약된 empty slot/실제 빈 행으로 나타낸다. 외곽 bounding box가 아니라 충돌체 합집합과 연결통로 검사.
- 일부가 삭제되더라도 주 통로 예약은 보존. 죽은 적을 대칭 복구하기 위해 새로 생성하지 않는다. 랜덤 수정은 같은 의미/병종·규모 제약을 만족하는 대체 formation/encounter를 준비하는 방식.

### 6.4 squads — 대형 + 편성 + 독립적 움직임

필수: `formation_id, movement_id, speed_mult, members_by_role, break_rule`.

`members_by_role` 예:
```json
{
  "front":[{"enemy_id":"20","variant_id":"normal","count":5,"movement_id":"shield_march"}],
  "support":[{"enemy_id":"27","variant_id":"normal","count":1,"movement_id":"support_follow"}]
}
```

역할 key는 formation의 실제 role 슬롯과 대응한다. 배열 요소의 count는 양의 정수 또는 마지막 요소 하나에만 "fill"(남는 동일 role 전부). role별 지정 수량은 실제 슬롯 수와 일치. 큰 적은 점유 전체를 검증. 선택 movement_id는 해당 역할 멤버의 경로 override; 없으면 squad profile을 사용, squad 붕괴 후 개체 movement_id를 사용한다.

break_rule: `survivor_ratio_lte, frontline_lost, mode:"individual"`. 선택 `link_id, on_break_ability_ids`는 실제 등록/호위 관계가 있을 때만. AND가 아니라 `survivor_ratio_lte` 또는 frontline_lost의 적용 가능한 트리거 중 하나로 붕괴. 지정 front role가 없는 부대는 frontline_lost=false. RESET/RECREATE로 죽은 개체를 살리지 않는다.

### 6.5 encounters — 여러 소부대를 묶는 하나의 전투 상황

`squad_instances[]`: id, squad_id, lane_id, anchor(top_center/top_left/top_right), offset_cells, admission_group. 선택 phase_offset_s, mirror_of(명시적 기준 instance ID를 오른쪽/왼쪽에 거울 배치), path_override_id. `tactical_tags[]`: F01~F10 등의 검증용 전술 태그.

같은 admission_group에 속한 소부대는 공간 검증 후 전체 입장. 서로 다른 그룹은 독립 입장할 수 있으므로 중앙이 막혀도 예약된 양측 중대가 움직인다. 각 그룹 대기 상한 적용. 개별 스쿼드는 독자 움직임·붕괴·지원 범위. 앵커가 상단 이외로 이동하는 것은 정상 입장 후 path로만, 현재 V3는 정규 전투단의 화면 중하단 순간 생성 금지. 기존 보스 전용 소환과 분열 부모 자리의 생성은 명시된 별도 예외 primitive만 허용(§8.4).

## 7. 스테이지·전투 시간표·학습·랜덤

### 7.1 stages 필드

| 키 | 의미 |
|---|---|
| id / arena_profile_id | 스테이지 고유 ID 및 전장 |
| normal_duration_s / boss_profile_id | 시간 생존전 종료와 단일 최종 보스 |
| difficulty_profile_id | 고정 난이도 profile |
| reference{attack,castle_hp} | 밸런스 비교용 값. 실제 플레이어 스킬 성능의 강제 설정 아님 |
| movement_base_px_s | 해당 맵 소부대 기준 진행 속도 |
| bullet_limit / normal_coin_scale | 적탄 동시 상한 / 일반전 코인 배율 |
| density_budget | initial_cells, window_target_pct, peak_target_pct, soft_cap_pct. 정량 목표 및 입장 공간 한도 |
| stat_overrides[] | 4절 적·변형 스테이지별 적용 |
| normal_events[] | 일반전 진입/반복/특수/학습 이벤트 |
| (metadata) qa | 집계와 기대 결과는 root qa로 유지, 게임 규칙 중복 저장 금지 |

normal/boss는 world의 단일 전투 상태. 일반 events에 boss_body 변형을 배치하지 않고 보스전 add로도 boss_body를 소환하지 않는다.

### 7.2 이벤트 공통 레코드

```json
{
  "id":"teach_heal",
  "clock":"normal_elapsed",
  "at_s":170,
  "repeat_every_s":null,
  "until_s":null,
  "max_runs":1,
  "encounter_id":"intro_heal",
  "priority":80,
  "ttl_s":20,
  "overflow":"required_report",
  "tags":["learn"],
  "learn_ids":["27"]
}
```

- clock은 normal_elapsed 또는 boss_elapsed. 일반전 남은 UI 시간과 구별. at_s≥0. repeat_every_s null이면 단발 max_runs=1, 양수면 max_runs 양수 또는 null. until_s는 inclusive 마지막 예약 시각(또는 null). 반복 일반전은 T 미만, V3 마지막 12초 신규 일반 예약 금지. 보스전 반복 null 종료는 본체 사망/성 파괴 시 즉시 종료.
- priority 높은 이벤트 우선. ttl_s은 실제 입장 대기 만료(0이면 당해 틱만). overflow=wait_then_expire 또는 required_report. required_report는 학습/MB처럼 누락 검증이 필요한 이벤트로 지정; 무한 대기 및 SLOT 강제 생성은 하지 않으며 해당 실패를 로그 및 acceptance 실패로 표시.
- tags/learn_ids는 정적 학습 게이트와 플레이 진단용, 자체 공격 효과가 아니다. 첫 등장→복습→응용을 별도 명시 이벤트로 전개하고 필수 소개가 실제 등장 전 취소된 경우 실패. 지정된 최초 게이트 전 일반형/변형/증원 등장 여부 검사.
- 선택 `condition`: 예약 시 스냅샷에서 판단. 거짓이면 해당 회차 스킵 후 발생 번호 증가. 스킵했음을 기록.
- 선택 `alternatives[]`: [{condition,encounter_id},…] 순서대로 첫 true를 선택; 선택 없음은 encounter_id. 예: 보스 half 아래이고 짝수 발생 번호일 때 강화 지원 군집으로 교체.
- 선택 `weighted_choices[]`: [{encounter_id,weight>0}]의 정규화된 가중 선택. alternatives를 사용한 동일 event에는 동시 사용 금지. introduction, boss 본체, MB 필수 이벤트, 전용 호위는 랜덤하지 않게 고정. 랜덤이 전술 의미/승패 계약을 바꾸지 않도록 모든 후보 검사.
- 시드 키는 campaign_seed + stage_id + phase + event_id + scheduled_tick + occurrence. 동일 입력은 동일 결과. 선택 시기를 실제 입장이나 성 HP/적 생존 수에 따라 바꾸지 않는다. 기존 V2 재도전 동일 시드 계약을 유지.
- 물리 공간 상한, 밀도/부대 상한, cooldown 등의 사유로 이벤트 입장이 지연되더라도 다음 예약은 원래 절대 시각. 캐치업 폭발 생성 금지. 조건부 입장 평가와 컨텐츠 선택/확률을 분리한다.

### 7.3 일반 게임에서 유용하지만 현재 금지 또는 차후인 스펙

- 난이도별 명시적 고정 시간표·route 선택·challenge mode: 별도 difficulty/data profile로 확장 가능. 이번 standard 캠페인에는 넣지 않음.
- 플레이어 여유/실력에 따른 AI 디렉터, 고무줄 난이도: 일반적인 선택적 기능이나 본 프로젝트 현재 요구와 충돌. P0에서 넣지 않는다.
- 맵 조건부 분기·일반전 목표(특정 수 처치, 지역 보호, 아이템 수집)·환경 위험·상호작용 장치: 현재 시간 생존전과 단일 보스 규칙에 맞지 않으므로 활성화하지 않는다. 새 게임 모드가 승인되면 새 victory/state/hazard primitive 및 테스트를 추가한다.

## 8. 보스 프로필·단계 전환·호위·중간보스

기존 맵 번호 중심 보스 전용 분기를 없애고 아래 데이터를 사용한다.

| 필드 | 계약 |
|---|---|
| body | {enemy_id,variant_id:"boss",anchor:"top_center"}, 1기 |
| initial_guards | [{id,enemy_id,variant_id:"boss_guard",offset_px,link_id}], 전용 호위의 위치 |
| guard_links | [{id,member_ids[],active_when:"all_alive"/"any_alive",respawn:false}], 전용 관계 |
| phases | [{id,hp_pct_lte,on_enter_ability_ids, …}], 100부터 엄격 내림차순, 최초 한 단계만 활성 |
| initial_encounter_ids | 본체 진입 틱에 함께 예약/입장하는 일반·강화 군집 |
| reinforcement_events | 7.2 공통 이벤트; clock=boss_elapsed |
| reinforcement_limits | max_alive_units,max_alive_cells,max_pending_groups,include_dedicated_guards |
| victory | body_defeated |

phase 선택 추가 필드: `replace_attack_ids, replace_ability_ids, movement_id, on_exit_ability_ids`. stage/variant base에서 resolved된 정의를 바탕으로 phase override를 적용, 이전 phase의 override가 암묵적으로 누적되지 않는다. 지속 modifier는 각 ability의 정책대로 만료/해제.

### 8.1 임계값 및 공격 예약

피해 전후 HP를 확인하여 통과한 phase threshold를 높은 순→낮은 순으로 한 번씩 처리한다(예: 75→50→25). phase의 manual enter ability를 고유 이벤트 ID로 한 번 예약한다. 같은 피해로 여러 단계 통과해도 모든 필수 이벤트는 순서를 보존하지만 본체 사망 시 실행되지 않는다. 이미 발사 예정 공격은 기존 V2 D4대로 유지하고 다음 공격부터 phase별 정의를 적용한다. phase에서 동일 조건의 hp_cross_down ability를 두 번째로 정의하여 중복 발동시키지 않는다.

guard link의 active_when 평가, active→inactive 이벤트, 실제 적용 effect는 별도 ability와 selector로 연결. all_alive는 현재 V2 _pair_active와 같이 두 기가 모두 살아 있고 정지되어 있지 않아 지원을 제공할 수 있을 때 활성, any_alive는 해당 조건을 한 기 이상 만족할 때 활성이다. 실제 생존 수와 링크 활성 여부는 별개 통계로 유지한다. 현재 D2의 all_alive 조건 및 전용 호위 재생성 금지. 호위 특수 사격·호위의 움직임은 동일 action/movement 조합으로 구현한다. 일반군 support selector는 본체 제외. 본체 전용 허용 지원은 guard_link_active 조건 및 effect.allow_boss_body=true가 모두 필요하며 별도 허용 목록에서 검증한다.

### 8.2 일반/강화 증원이 본체와 독립적인 이유

- 초기에 일반군·전용 호위·본체가 함께 입장. 본체 고유 구역과 좌우 입구/공략 통로는 보존한다.
- reinforcement 이벤트는 계속 발생하되 살아 있는 적 수 + 환산셀 + 대기 상한을 적용. 일반 추가 병력의 movement는 own squad를 따라가며 본체 사거리 정지와 무관.
- 본체 HP 50% 이후 매 두 번째 예약에 강화/지원 군집을 선택하는 것은 event.alternatives의 phase_is + occurrence_mod 조건으로 데이터화.
- 일반군 보상 없음. 본체가 죽으면 추가 병력·예약·탄 취소, 본체 보상 1회. 동시 성 파괴 우선.
- 예외적 특수 소환도 spawn_encounter(또는 자식 분열)로 진입하며 전용 우선순위·공간·세대 한도를 사용. stage ID로 별도 평가하지 않는다.

### 8.3 중간보스

중간보스는 `variant=miniboss`(role=miniboss)와 별도 encounter, 개인 abilities의 조합이다. clock/승패에 관한 boss_profiles.body를 참조할 수 없다. 정해진 시간에 일반 events로 등장. 본체 1기와 방어/기동/포격/지원 부대를 encounter ID로 조합. 중간보스가 죽으면 on_squad_break/on_death 능력으로 지휘 효과 종료, 남은 호위는 일반전 계속. 동시 중간보스 한 기, 최종 보스 30초 전 신규 MB 없음은 production stage/event 검증 규칙. 이전 보스와 같은 적 ID여도 변형과 role이 다르므로 보스전이 아니다.

### 8.4 V2 특수 패턴까지 표현할 수 있는 확장 필드 (필수)

단순 hp phase와 단일 attack만 제공하면 일부 기존 보스 조합을 재현하지 못한다. 아래 P0 조합을 반드시 포함한다. 새 보스별 전용 분기를 만드는 것으로 대체하지 않는다.

- attack profile 선택 필드 `origin_offsets_px[]`는 angles_deg와 동일 길이의 [dx,dy] 배열, 지정하지 않으면 모두 [0,0]. 보스 양쪽 발사점 및 탄 출처를 나타냄. `sequence_ability_id`는 일반 공격 예고를 시작할 때 기본 발사 대신 호출하는 manual ability(이 둘 중 하나만 실행). 자기 자신 공격을 다시 호출하는 참조 순환은 금지.
- 공격 후보가 여럿일 때 선택 필드 `condition`을 검사하고 사거리에 있는 프로필 중 priority 높은 순, 동률은 attack_id 순. 단일 attack 채널에 이미 예약이 있으면 새 공격 선택 금지. V2 보스 공격 주기는 주 공격 완료 시점에서 계산.
- volley_sequence의 `volleys[]` 항목은 `id, source_selector, attack_id, delay_after_previous_s, range_policy, freeze_origin, cancel_on_missing_source`, 선택 `condition, angle_override_deg, origin_offsets_px[], on_hit_effect_ids`. source_selector는 self/dedicated_guards에서 source ID 순으로 선택하며 attack_id는 지정 공격 또는 "active_attack"으로 선택된 공격을 사용. range_policy는 own 또는 boss_body. freeze_origin은 예고에 기록된 발사점 유지 여부. `cycle_anchor`는 주 공격으로 세어 attack period/count를 갱신할 volley ID.
- 시퀀스 전체가 같은 공격 예고에서 방향/탄 수/순서를 확정한다. 각 volley는 필요한 탄 상한을 원자 예약, 예정 지연은 실제 이전 volley 발사 이후 계산. 죽거나 정지한 발사원의 발사 전 탄을 취소하되 이미 발사한 탄은 유지. 첫 guard volley의 모든 발사원이 사라졌으면 이미 예고된 다음 body volley를 즉시 시도. 이미 예고된 순서/각도는 phase가 변해도 유지. S14 동시 사격은 delay 0과 탄 예산, S16 연계는 양의 delay. 비어 있는 volley를 새로운 공격으로 카운트하지 않는다.
- 공격/탄의 선택 hit-effect에는 `apply_to:"impacted_enemy"/"castle_player_bridge"`를 추가할 수 있다. castle_player_bridge는 기존 S15처럼 성에 실제 명중한 지정 중앙탄이 다음 기본 발사를 0.3초 지연시키는 **허용된 전투 효과만** 호출할 수 있다. 임의 플레이어 스킬·인벤토리 조작은 금지. on_hit_effect_ids가 단순히 적 자체 HP를 바꾸는 방식으로 구현되어서는 안 된다. 탄이 요격되면 hit-effect 미적용.
- 전용 guard의 선택 `movement_id, follow_body:true, side_sign:-1/1`으로 본체 상대 오프셋을 유지하고 ping_pong/waypoint의 x offset을 결합한다. 일반 squad의 독립 경로와 구분. 회귀/복귀 시 `on_guard_return` 이벤트는 실제 물리 위치가 기준 오프셋에 도달한 경우만 발동.
- boss-relative 소환의 offsets_px[]는 본체 현재 중심에 상대적인 자리. S05처럼 좌우 두 자리 모두 비었을 때만 한 묶음 입장, 한쪽만 생성 금지. 기존 특수 소환의 필수 HP 임계값 예약을 별도 우선 큐에 둔다. ttl_s=null을 이 legacy 특수 예약에만 허용하고 본체 사망/패배 시 취소(기존 D1 보존). 정규 반복 증원 TTL/cap은 그대로. 필수 소환용 셀/개체 예산을 별도 예약하여 일반 증원이 가로막지 않도록 한다.
- dash 또는 charge의 선택 return_s≥0은 예고 시점 출발 위치로 물리 복귀. repeat_count>0은 실제 충돌 경계 내 연속 돌격 횟수. phase의 1회 돌격은 return_s=0. 공격 후 약점 노출은 일반 incoming_damage_mult와 방향성 방패를 여닫는 `set_modifier.attribute:"front_protection_mult"`를 사용(후자 처리기를 명시 추가하고 허용 attribute 목록에서 검사). 피격 count 중 노출된 타격 제외.
- 임의 emit_signal ID는 허용하지 않는다. P0에서 엔진 내부 지원 이벤트 목록(on_squad_break 및 위 이벤트)을 검증하여 typed 신호로 사용하고, 새 signal 타입은 처리기/스키마 확장 없이는 실행 불가.

기존 보스별 재현 매핑(식별 ID들은 데이터 항목에만 기입하고 code switch의 기준으로 사용하지 않는다):

| 맵 | 유지해야 하는 특수 행동 | V3 공통 조합 |
|---|---|---|
| 01 | 후반 동일 위치 추가탄 | 후반 phase, volley_sequence, freeze_origin, 0.95초 간격 |
| 02 | 돌격 후 복귀, 후반 두 번 돌격 | dash return/repeat_count, 공격 완료 연계 |
| 03 | 정면 방패와 발사 뒤 노출 | phase/attack end, front_protection_mult 제한시간 |
| 04 | N회마다 추가탄·약점 | attack_count_mod, extra volley, on_attack_end 한정 피해배율 |
| 05 | 75/50% 좌우 17 소환 | phase thresholds, spawn_boss_relative, 두 자리 동시 |
| 06 | 중앙탄 분리, 단계별 횟수 | projectile.split, attack_count_mod, 예약 탄 용량 |
| 07 | 첫/두번째 장막, 노출 | phase, barrier 효과, 보호막 파괴 이벤트 + 노출 modifier |
| 08 | 전용 호위 20과 절반 후 돌격/주기 | guard links, phase enter dash와 주기 modifier |
| 09 | 좌우 발사점/교차·외향 교대 | origin_offsets_px, phase별 attack_count_mod, 두 공격 정의 |
| 10 | 전용 33 쌍 공격 강화, 마지막 사망 정지 | link_active, stat modifier, on_guard_member_death + 조건 |
| 11 | 전용 36 왕복 복귀·장막 1회 | guard follow_body 경로, on_guard_return+link, max_uses=1 |
| 12 | 전용 39 장막, 파괴 후 노출 | 링크 조건의 interval barrier, barrier 파괴 이벤트 |
| 13 | 일정 공격마다 돌파/복귀와 추가탄 | attack_count_mod, dash return, on_move_end/volley |
| 14 | 전용 44 연계 사격·정면 방패 개방 | volley_sequence(delay=0), front_protection_mult |
| 15 | 가운데 탄의 기본 발사 지연 | 단계/공격 횟수 조건, castle_player_bridge hit effect |
| 16 | 전용 41→본체/후반 본체→41, 25% 추가탄 | volley_sequence, phase 교체, threshold manual ability |

보호막 파괴에 반응하는 능력용 trigger.event `on_barrier_break`(자연 만료와 구분, barrier_kind 지정)을 공통 이벤트 목록에 추가한다. guard/phase/탄/분열 primitive의 요구사항은 이 매핑으로 누락 여부를 확인하고, V2 실제 기능 회귀 검증에 포함한다.

## 9. 보상·가독성·디버그까지 데이터화

### 9.1 reward_profiles

`coin_mode`: stage_scaled / fixed / none. `heart_policy`: existing_normal / existing_boss / none. `eligible_causes`: damage / boss_victory 등의 명시 cause 배열, `grant_once` true.
- 베이스 coin_base는 적·변형·stage의 reward patch에서 조절. coin_mode=stage_scaled는 stage.normal_coin_scale과 기존 소수 누적 규칙. boss fixed는 본체 승리 시에만 계산.
- 보스 증원과 전용 호위는 no_reward; normal 제거/전환/Guide wall_exit은 지급 원인에서 제외. MB·E 일반전 보상은 기존 경제 수입 예산으로 검증.
- 기존 드롭 수집/하트 회복/승리 정산/실패 시 드롭 처리 자체는 소유 모듈에 유지. JSON이 임의 재화 지급 이벤트를 호출할 수 없다.

### 9.2 presentation_profiles

필수 `sprite_source, telegraph_id, sound_id, show_local_hp`. sprite_source는 기존 카탈로그 매핑 또는 승인된 에셋 등록 ID. 실제 파일 사용권과 경로 유효성 검증. 임의 실행 파일 경로·네트워크 주소 금지. show_local_hp=on_hit / boss_hud / never 등 허용 표시 정책.

추가 key를 구현할 때: animation_set_id, hit_fx_id, status_marker_ids, sound cues, local_name_key. 텔레그래프는 실제 공격의 각도·지속·타이밍을 따라가야 한다. 단순 그래픽이나 소리 설정이 실제 능력을 변화시키면 안 된다. 적의 스프라이트를 교체해도 ID/판정/보상이 바뀌지 않는다.

### 9.3 qa 및 운영 기록

qa.allow_production: fixture는 false. notes 및 expected_events 같은 계획 값은 실행 조건으로 읽지 않는다. 생산 데이터는 각 stage의 실제 일반전 시간/ID/입장 수/시간표/학습/통로/최대 탄과 사격 묶음을 검증한다.

런타임에는 다음 진단용 로그를 별도 결과에 기록: content_revision/source hash, seed, stage, event_id, squad_id, formation/variant, 실제 예정/입장/만료 tick, 주요 행동 발동, 뚫린 경로, support 연결 및 끊김, 보스 phase/호위 생존, 밀도/셀/성 피해, 능력 cooldown, 보상. Guide는 같은 게임 런타임을 사용하지만 wall exit/무플레이어의 관찰 모드를 실제 캠페인 사망·보상과 구분한다.

## 10. JSON만으로 변경할 수 있어야 하는 기능과 범위 한계

| 작업 시나리오 | V3 구현 후 기대 경계 | 적용 우선순위 |
|---|---|---|
| 새 일반 몬스터, 지원병, 강화 변형 조합 | 기존 sprite/공격/이동/effect 조합이면 JSON | P0 |
| 49종 적 능력치·저항·보호막·HP·보상 | JSON | P0 |
| 새 대형 모양, 군단 내부 여러 소부대, 속도차·정지·경로 | 기존 geometry와 movement step 조합이면 JSON | P0 |
| 새로운 적 행동(예고→돌격, 회복, 막, hp 단계, 피격 카운트) | 지원 primitive 조합이면 JSON | P0 |
| 소환·분열, 이전 보스 정예·중간보스, 조건부 호위 | JSON | P0 |
| 새 보스의 페이즈/특수탄/호위연결/증원·위상 | 구현된 phase/attack/action 조합이면 JSON | P0 |
| 반복 웨이브, 지정 시각, 조건·확률·기간·수량·입장 대기 | JSON | P0 |
| 기존 맵의 전술 변경 및 고정 밸런스/난이도 | JSON | P0 |
| 승인 에셋 교체 및 표시 이름/예고 색/HP 표시 | 기존 presentation 타입·등록 에셋 내 JSON | P1 |
| 이미 구현된 해금·스테이지 순서의 변형 캠페인 | UI/저장/진행 manifest 호환을 한 번 마련한 이후 JSON | P1 |
| 추적탄/빔/객체 관통·부위 파괴·새 지형 충돌, 별도 전투 목표 | 새 primitive와 시각/물리/판정 테스트 필요 | P2 |
| 환경 위험, 분기형 캠페인, AI 디렉터, 온라인/런타임 스크립트 | 범위 외, 별도 기획/구현 | P2 |

P0는 V2 회귀를 포함한 V3 적용에 꼭 필요. P1은 실제 기존 시스템이 수용 가능한 만큼만 활성화하고 새로운 시스템은 후속. P2는 구현하지 않는 한 JSON 필드만 넣어도 작동한다고 약속하지 않는다. 일반 게임 기능이라고 무조건 적용하지 않고 현재 Arkanoid의 인력/성능·검증 비용에 맞춘다.

## 11. V2 → V3 데이터 이관과 구현 작업 계획

### 11.1 이관 매핑

| V2 | V3 |
|---|---|
| version=2 | meta.schema_version=3 |
| fixed catalog ID/name/resist/barrier | enemies.id/name/tags/stats + damage_types |
| normal / elite / boss 수치 | enemy base + variants + stages.stat_overrides + boss_profiles |
| 효과 한 문자열과 부가 파라미터 | attacks / abilities / effects / projectiles / movements |
| shapes[season][M0 등], waves.layout, slots | formations, squads, encounters, normal_events |
| boss_at_s / boss.params | stage.normal_duration_s + boss_profiles.phases/abilities/guards |
| 고정 50% 보스 조건 및 추가탄 등 ID 분기 | phase enter, every_n_attacks, attack, wait, guard_link |
| normal_coin_scale, coin, guard_coin | reward_profiles와 stage.normal_coin_scale |
| scores/search/learn metadata | qa 및 learning event tag; 데이터 처리와 분리 |

V2 스테이지마다 HP, 보호막, 속도, 저항, 공격 모드·주기·사거리, 적탄, 정예 특성 등 값이 다를 수 있다. 단일 기본값으로 합치며 일부 시기의 수치/행동을 잃지 않도록 49종×실제 스테이지×변형의 resolved records 비교를 먼저 시행한다. V3 문서에 명시된 변경(밀도/진격속도/새 MB/보스 증원 등)은 별도 변경 목록으로 기록.

### 11.2 구현 순서

1. **스키마 및 validator:** JSON Schema 형태 검사 + 의미 validator(참조·순환·입장·타입·조건 문맥) 작성. production과 fixture 분리. 원본→전개 정의→패키지 해시 재현.
2. **데이터 변환 및 V2 재현 테스트:** 16 보스의 기존 전용 특성을 phase/ability primitive로 매핑. 기존 승인 D1~D7, 성/공/적탄/정지/드롭/저장/시드 회귀 확인.
3. **공통 행동 런타임:** attacks/projectiles/effects/abilities 처리기와 유한한 이벤트 스케줄, 이동 경로 및 상태 분리. 기존 핵심 물리 사용. 비표준 적 ID나 보스별 stage 번호 분기 제거 대상 확인, 플랫폼 차이 회피.
4. **군집과 geometry:** formation/squads/encounters, 구역별 입장, 충돌·통로 예약 및 독립 속도, 밀도 측정. V3 적 설계 S01·S08 우선 프로토타입 시연.
5. **중간보스/보스전 군집:** 한 맵 한 본체 규칙, normal/boss clock, 전용 호위 링크, 일반/강화 반복 증원, 자식의 생명주기와 보상 검증.
6. **16맵 생산 데이터 전개:** V3 §8 일정·적 49종·F01~F10·46개 중간보스·16개 보스 증원. 등록부 JSON만으로 모든 콘텐츠가 설정되도록 구현. 예시 수량을 production으로 덮어쓰지 않는다.
7. **실행·튜닝·검수:** 고정 시드·성장 정책별 실제 수치, S05 이후 약 66% 정점, 공 통로·발사·성능·경제. Native/Web 그리고 Monster Guide. 데이터 수정 후 테스트를 재실행하여 코드/데이터 문제를 구분.

### 11.3 확장성 수용 테스트 (가장 중요)

공통 엔진 구현 후에는 다음 항목을 **GDScript 변경 없이 JSON만 변형한 독립 fixture**로 테스트. 신규 파일/fixture의 적 ID는 production 해금·도감에 끼워넣지 않는다.

| 테스트 | JSON 변형 | 기대 |
|---|---|---|
| T1 새 적 | 이미 구현한 sprite와 attack, movement, effect를 조합하는 적 ID 추가 | 코드에 ID 분기 추가 없이 해당 기능 실행 |
| T2 새 대형 | slots/row_grid를 바꾸고 역할 및 sub-squad speed 변경 | 같은 적으로 다른 경로와 도달 차이 발생 |
| T3 새 지원 능력 | 기존 효과에 radius/selector/priority 변경 | 대상·제한·사망 시 종료가 실제로 달라짐 |
| T4 새 중간보스 | 기존 적 variant+HP+전술 능력+전투단을 일반전 이벤트에 추가 | 맵 보스 상태로 전환하지 않음 |
| T5 새 phase | 기존 공격/이동/막/소환 action으로 단계 하나 추가 | threshold crossing 1회, 기존 예고 보존 |
| T6 새 증원 조합 | 보스 event의 at/period/alternatives 변경 | 정해진 경과 시각, cap/TTL/보상 0 적용 |
| T7 전술 링크 | 전용 호위 링크 조건을 fixture에서 변경 | 정의대로 효과의 시작·종료, 본체 단계와 무관한 지원 |
| T8 새 반복 규칙 | stage normal event에 고정 반복 또는 가중 후보 | 동일 시드/시간 동일 선택, 밀린 입장의 폭발 생성 방지 |
| T9 새 변형 | stats_patch 및 replace_ability_ids 설정 | 기존 enemy 정의 손상/인스턴스 간 공유 HP 없음 |
| T10 오류 방어 | 미지원 op/누락 참조/범위 초과/순환 소환/잘못된 boss role | 로딩 단계 실패 및 상세 JSON 경로 출력 |

수정 전/후 게임 플레이 결과 증거와 Git diff를 확인. T1~T9에는 코드 수정이 없어야 한다. 미지원 특수 기능을 단지 parser가 수락한다는 이유로 PASS 처리하지 않는다.

## 12. 필수 검증·성능·오류 정책

- **형식:** JSON 구문, UTF-8, duplicate key, schema_version, meta profile, 허용 key·type·range·unit. 에러에 파일 및 JSON 포인터, 값, 예상 타입을 표시.
- **참조:** 모든 ID, variant allowed 및 stage 해금, role에 맞는 슬롯과 능력, guard link, phase, attack/projectile/effect, movement/ability/event. 잘못된 참조를 기본 몬스터/빈 템플릿으로 자동 대체하지 않는다.
- **시간 및 상태:** normal 60Hz, 보스 단일 진입, MB 승리 금지, phase threshold 횟수, 예약 우선순위, 정지/일시정지/종료/late callback 취소. 무한 loop·빈 wait·중복 카운터 제외.
- **기하:** 입장 위치·격자·실제 크기, 동적 경로, 주 통로, 사거리와 지원 반경, 최종 막힘 사유. 밀도 nominal/actual/visual 분리. 기본공 및 해당 스킬의 큰 공이 통과 가능한지 실제 충돌 테스트.
- **무한 스폰·반응 방지:** parent-child 세대, 모든 action/trigger 예산, 대기 TTL, 탄 상한 예약, 근접 예고 경쟁, 보스 증원 cap, 소환 보상 0. 일반 능력이 최종 본체를 두 기 이상 생성할 수 없다.
- **시드:** 동일 seed, stage, event, config hash로 재현. 실제 물리의 모든 플랫폼 간 결정성을 보장한다고 단정하지 않고 각 플랫폼 동작을 검사한다.
- **성능:** 전체 49종/16맵, 겨울 정점 1,225환산셀 규모에서 실제 개체수와 공격·효과·공·탄을 포함하여 60Hz 실제 소비 시간을 수집. 매 tick 전체 JSON 순회·반복 JSON 파싱·임시 객체 과다 생성 방지. 분류/공간 질의는 기존 broadphase/그리드를 활용한 효율 검증. 평균뿐 아니라 tick p95/p99, 메모리, 최대 입장 스파이크, Web 부하 기록. 한도 숫자는 측정 후 확정.
- **경제 및 재미:** 단순 데이터 정적 점수는 유저 재미의 근거가 아님. 실제 성 체력, 받은 피해 원인, 보스 처치 시간, 코인/하트, 입장 실패, 경로·속도·공격원 우선순위를 검증. V3 적 밀도/배율은 시험값.
- **계약 회귀:** 기존 V2 16 보스와 7개 확정 판정, 스킬, 성·공 충돌, guide wall exit, 보상, 내보내기/팩/이어서하기. JSON이 정상이어도 전투가 정상임을 별도로 확인한다.

## 13. 동봉 예시 JSON과 한계

`arkanoid_campaign_v3.example.json`에는 21개 root 등록부, S08 일부 적 5종(02/20/24/25/27), 실제 V2 스탯을 출발점으로 한 일반 공격과 27 치유 능력, explicit-slot 요새/row_grid 일반 군집, 전용 20 호위, 두 phase의 24, 반복 보스 증원 및 50% 이후 격회 치유 군집을 작성했다.

의도적으로 규모를 줄인 fixture여서 238셀 시작·정점 449셀·S08 보스의 V3 64/32기 초기·증원·46개 MB 전체 등 production 콘텐츠를 담지 않는다. meta.profile=fixture 및 qa.allow_production=false, campaign manifest도 S08만. 이 JSON은 V2 런타임에 넣으면 정상 적용되지 않는다. 개발 단계에서 별도 fixture loader의 schema/의미 검사에 활용할 구조 샘플이다.

예시에서 현재 V3 문서와 동일한 수치로 표현되지 않은 모든 요소(예: 초기 16기, 일반군 16기, 강화군 12기)는 구조 검사를 위한 작은 값이며 밸런스 확정값이 아니다. 예시의 본체 phase ability는 실제 16보스 전체 행동을 전개한 파일이 아니다.

이번 작업에서 저장한 것은 설계용 문서와 fixture JSON이다. 정식 JSON Schema 파일/검증기, 완전한 campaign V3 데이터, 경로 생성기, 엔진 코드를 개발한 것은 아니다. 적용 요청 시 위 계약을 기준으로 형식·의미 검증과 구현, 실제 실행 루프를 완료해야 한다.

### 문서·구조 샘플 작성 단계 검사

- PASS(정적): 예시 JSON 구문 파싱, fixture/manifest 구분, 등록부 참조, 변형 권한, 공격 시간, 역할별 편성 수량, 맵/전장/보스 본체/호위 링크/phase 정렬, 보스 증원 반경 내 구역 기하·개체 상한 및 무보상 변형. 자동 점검 165개 통과. 예시 전투단은 intro_heal 6기, normal_wings 16기, boss_wings 16기, boss_support 12기.
- PASS(문서 확인): 기존 코드에서 고정 boss ID/효과/분열 ID 목록과 별도 보스 행동 분기를 확인하여 신규 등록부 및 §8.4 특수 패턴 매핑에 반영.
- NOT_RUN: 정식 JSON Schema validator와 V3 내용 전개, Godot 런타임 파싱·동작·충돌·통로, 49종/16맵 완성 데이터, 밸런스·성능·경제·사용자 플레이·배포. 문서/예시 작성만 수행했음.
