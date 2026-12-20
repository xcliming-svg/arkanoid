# Arkanoid — PixelFX 고밀도 탄막·전투 연출 상세 개발기획서

작성: 2026-12-20 | 상태: 다음 개발 세션 구현 지시용(미구현)
기준 저장소: C:/GPT-Workspace/arkanoid
Git: https://github.com/xcliming-svg/arkanoid · main · 33a48ed3a7a558ee1d3f732e1801f9d72ca88fdd (작성 시 로컬 main은 origin/main과 동기, 작업 전 clean)
활성 캠페인: V3, v3_design_candidate_5 (fixture 프로필이 기본 활성화된 개발 후보). V2 보존.
기준 엔진: Godot 4.7.2 Standard, GDScript, GL Compatibility, 60Hz 전투 틱, 1024×576 논리 SubViewport, nearest 필터, 단일 스레드 Web.

## 0. 다음 세션 실행 지시 (맨 먼저 읽을 것)

사용자 요구: 뱀파이어 서바이버즈급을 넘어서는 화면 전체의 탄막 밀도와 전투 쾌감. 플레이어 공, 적 피격, 적 공격·탄막, 공격량, 실제 넉백 방향, 적의 화상 등 상태, 적 사망과 맵에 남는 가루 잔해까지 모든 전투 그래픽을 하나의 PixelFX 스타일로 구현한다. 특정 기존 게임의 아트/화면을 복제하는 것이 아니라 Arkanoid에 맞는 독자적 스타일과 규모를 만든다. 적은 사망 시 형태가 가루처럼 부서지고 일부 픽셀 파편이 지면에 시체 흔적으로 남다가 사라져야 한다.

- 결과는 실제 기존 BattleScreen에서 동작해야 한다. 갤러리/독립 데모만 만드는 것은 불완전하다.
- 순서: 기준 상태 확인 → 설계대로 핵심 연출을 실제 이벤트에 연결 → 고밀도 탄막 연출과 실제 탄막 후보를 구현 → 필수 최소 확인 → 오류 수정/해당 검사 재실행. 구현을 우선하며 관련 없는 대규모 종합 검증은 실행하지 않는다.
- 실제 투사체, 상태, 피해, 사망과 부수적 장식을 구별한다. FX가 게임 판정을 만들거나 판정이 없는 적탄을 실제 위협처럼 보이게 하지 않는다.
- 이 문서의 수치 중 **현재**는 소스에서 확인한 사실, **제안**은 새로운 그래픽 튜닝 시작값, **탄막 실험안**은 밸런스 변경 후보이다. 사용자가 직접 정한 값은 아니다. 시각 파라미터는 실제 화면 보면서 조정 가능하되 게임 밸런스 수치는 기존 승인 규칙을 보존한다. 실제 탄막 증량은 사용자 요구를 충족할 실험 구현이 필요하지만 구체 피해/공격주기/성장률·캠페인 활성화 변경은 승인 전 확정하지 않는다.
- 이 문서는 구현 기획만 저장한 것이다. 게임 소스/에셋 변경, 픽셀FX 다운로드, Godot 실행, 커밋/push/배포는 작성 세션에 수행하지 않았다. 다음 세션에서 구현한다.

## 1. 근거 문서와 실제 코드의 교차 확인

우선순위: 최신 사용자 요청(넉백 방향과 화면을 가득 채우는 탄막) > 해당 범위의 최신 개정 명세 > 활성 V3 JSON 및 런타임. 충돌은 기록하고 관련 없는 규칙을 변경하지 않는다.

| 자료 | 적용 내용 |
|---|---|
| AGENTS.md, README.md, project.godot, export_presets.cfg | 실행/검증, Git·에셋 제한, 엔진·Web·픽셀 설정 |
| docs/ARKANOID_CAMPAIGN_V3_DEVELOPMENT_SPEC.md, ARKANOID_CAMPAIGN_V3_JSON_SPEC.md, arkanoid_campaign_v3.candidate.json, arkanoid_campaign_v3.schema.json | 활성 16스테이지, 49종 적, 이동/대형/공격/효과/보스/리워드의 데이터 계약 |
| docs/ARKANOID_CAMPAIGN_V3_ACCEPTANCE_REPORT.md | 활성화와 완전 인수는 별개. 기존 성능·자연 전투·균형 검증의 한계를 그대로 유지 |
| docs/SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md §8–10, SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md | 플레이어 공 및 스킬별 발사/충돌/시간/효과 규칙 |
| docs/ARKANOID_ENEMY_FIELD_BLOCKADE_REVISION.md | 최신 적 이동 경계, 64px 여유, 차단선, 가벽 삭제(이전 V5 39노드 문서의 일부 대체: 37노드) |
| docs/ARKANOID_MONSTER_LEGION_COMBAT_REWORK_V1.md, ARKANOID_COMBAT_REWORK_HANDOFF.md | V2/레거시 보존 경로, 전투 순서·적·탄환·충돌 |
| docs/ARKANOID_BATTLEFIELD_DEVELOPMENT_SPEC.md, ARKANOID_BATTLEFIELD_ENVIRONMENT_DEVELOPMENT_SPEC.md | 카메라·월드 좌표·환경/그림자 |
| docs/ARKANOID_DROP_ECONOMY_DEVELOPMENT_SPEC.md | 사망/코인·하트 생성·도착·정산. FX 가루는 보상 객체와 독립 |
| docs/ARKANOID_MONSTER_ASSET_IMPORT_SPEC.md, local/legion/NOTICE.md | 기존 몬스터 아틀라스·픽셀 에셋 권리 제한 |

### 1.1 현재 구현의 주요 차이점과 해결 항목

| 실제 위치(기준 SHA 기준) | 확인한 현재 상태 | 이번 구현 |
|---|---|---|
| scripts/world/combat_view.gd: _draw, _draw_overlay, _draw_effects | 원형 공·원형 적탄 fallback, 단순 변색·선·도형, 드롭 회복 문자. 실제 타격·사망·탄막 FX 없음 | 공/적탄 전용 픽셀 스프라이트, 잔상, 폭발, 상태, 피해 문자, 배치, 잔해 |
| scripts/world/player_ball_world.gd: accept, _add, _advance_one, _on_hit, _on_collision, _periodic, snapshot | 공의 velocity, radius, skill, generation, visual_key 등 존재, _queued/balls/fields/burns 관리. 충돌 직전 궤적과 normal 확보 가능. knock은 Vector2.UP 고정. snapshot에 burns/정지 상태 없음 | 입사 방향 전달, 일회성 이벤트와 상태 조회를 추가. 기존 충돌 우선순위 보존 |
| scripts/world/legion_simulation.gd: hit, _kill, _deliver, _advance_projectiles / campaign_v3_simulation.gd 동일 계열 override | hit는 bool 성공 반환, 실제 hp 감소값은 Runtime.receive_damage 반환. 사망 이벤트는 drop 전용 drain_deaths로 제거됨. V3의 boss는 후보 확정 후 사망. 적탄의 충돌/분열/벽 피해는 내부에서 처리 | 적용 직후 결과 캡처, 별도 FX 이벤트 탭, 접촉 위치·방향·실피해·사망 당시 rect/atlas 기록 |
| scripts/world/campaign_v3_simulation.gd: _make_projectile, _attack_step | V3 탄 사전에는 definition/effects/velocity 등은 있으나 legacy element 키 없음. attack.damage.type은 현재 physical | 동일 draw path에서 안전한 명시적 visual_key를 준비. 존재하지 않는 element 접근 금지 |
| scripts/world/campaign_v3_attack.gd: begin, fire_due | windup 플랜 고정, source/angle/분열 자식 capacity 예약, 용량 부족 시 대기 | 실제 launch 이벤트 + 현재 남은 예고를 표시. 예약/발사 실패 FX 금지 |
| scripts/world/enemy_runtime.gd, campaign_v3_unit.gd, campaign_v3_effects.gd | 저항·보호막·stop/slow/효과 ledger는 이미 존재 | 이 데이터에서 상태를 파생; FX에서 상태를 따로 시작/종료하지 않음 |
| scripts/world/combat_world.gd: clear, step, advance_battle, snapshot | 월드가 session 소유, drop 결제/종료 관리. 규칙 있는 step에서만 sim.drain_deaths 후 drops.spawn | FX 스트림 월드 소유. drain_deaths 추가 호출 금지. 월드 재연결/종료/settlement 기준 정리 |
| scripts/main.gd: _ensure_combat, _wall_damage, _physics_process, _stop_combat / scripts/session/phase6_model.gd: apply_castle_damage | 60Hz 진행; 모델이 실제 성 HP·방어·회복을 결정하고 sink는 bool 반환. 긴급복구는 같은 damage 호출 안에서 가능 | 벽까지 실제 피해 결과를 전달, 적용 직후 HP 차감과 emergency 회복을 분리해서 표시. 반환/정산 계약 유지 |
| scripts/ui/battle_screen.gd: bind_combat, apply_battlefield / scripts/world/battlefield.gd, scenes/world/battlefield.tscn | 기존 카메라/SubViewport, 월드→화면 projection_zoom. CombatView z=1, wall/band z=2, 기존 overlay 상대 z=2 | 카메라/입력/UI 유지, 기존 월드에 FX 레이어 붙이고 그림자와 분리 |

주의: monster guide V3는 MGR3 리플레이/Live 상태를 사용한다. 기존 snapshot 키 의미를 깨지 말고 optional 필드와 명확한 기본값으로 하위 호환. 과거 recording에는 신규 이벤트 스트림이 없으므로 snapshot 기반 몸체·탄환·상태만 안전하게 그리며 가짜 사망을 추정하지 않는다. 필요 시 신규 리플레이 버전은 별도 승인·설계한다. 기존 V2도 신호가 없다고 크래시하면 안 된다.

### 1.2 전장 좌표 및 현행 실제 탄환 상한

| ST | 전장 W | 성 천장 Y | 적 최대 하단 Y | 차단 Y | 현재 V3 bullet_limit (스테이지 순서) |
|---|---:|---:|---:|---:|---|
| 01–04 봄 | 1024 | 480 | 416 | 192 | 2 / 2 / 4 / 4 |
| 05–08 여름 | 1280 | 608 | 544 | 256 | 6 / 6 / 8 / 8 |
| 09–12 가을 | 1536 | 736 | 672 | 320 | 10 / 10 / 12 / 12 |
| 13–16 겨울 | 2048 | 992 | 928 | 448 | 14 / 14 / 16 / 18 |

그리드 32px. WorldViewport 크기 1024×576, 맵마다 카메라 투영 비율이 다르다. 적탄 상한은 단순 활성 탄 수가 아닌 분열 예정 자식 포함 예약 비용이다. 현 V3 candidate에 projectile 34정의, attack 290정의(근접·발사체), effect 15정의가 있으며 projectile radius 5 또는 9, 모든 후보가 공 요격 가능, 1개 분열 정의; attack.damage.type은 physical이다. 발사체 ID는 해시형이므로 이름으로 fire/ice를 추측하지 않는다. 현재 최대 각도 배열 5발, 기존 적탄 상한이 특히 낮아 단순 FX 개선만으로 진짜 적 탄막 목표에 도달할 수 없다.

## 2. 목표 화면과 밀도 — 고밀도 탄막 설계

### 2.1 방향

- 화면의 시작점은 자동 기본포·보조포대. 화면 위까지 이어지는 반사 궤적, 각 방향 분열·파편, 거대공, 폭발·화염/서리 장판을 동시에 연출. 후반은 화면 전체에 여러 발원점과 교차하는 궤적을 갖는다.
- 적 탄막은 실제로 날아오는 다수의 위협(집중 사격, 부채꼴, 교차, 연속 발사, 보스 분열). v3에 정의된 공격 스케줄의 실제 발사에 맞춘다. 날아가는 픽셀의 외곽·꼬리·색·속도를 통해 구별한다.
- 가벼운 일반 타격은 작고 지속적으로, 치명·폭탄·보스/다중 처치는 크고 여러 단계. 전투가 계속될 때 전장의 다수 위치에서 상시 FX가 보이는 방향. 적은 맞은 방향으로 밀리고 부서진 잔해가 전투가 진행됐음을 보여 준다.
- 실제 타격이 발생하지 않는 화면을 무조건 흰색 플래시로 덮어 밀도를 속이지 않는다. 과다 광량으로 적과 공격을 지워버리지 않는다. FX 임시 비활성 옵션에서도 동일하게 판정 가능한 핵심 공/적탄은 남는다.
- 기존 게임의 화면/이미지를 그대로 옮기지 말고 현 Arkanoid의 픽셀 몬스터, 배경, 공, 포대와 일관된 자체 아트 방향 사용.

### 2.2 실제 탄막 증량 트랙과 그래픽 트랙

A. **그래픽/기본 전투 구현**: 기존 공격/스킬 수치 및 정의를 그대로 쓰고 모든 실제 사건을 FX로 풍성하게 표시한다. 발사체 1개에 코어 1개, 2~8개 잔상 또는 연결된 짧은 픽셀 띠, 1~4개의 작은 입자(저품질에서는 통합). 다수 분열·탄환의 궤적과 폭발을 화면 전체에 살린다. 장식 잔상은 부모 코어 방향 뒤에만 붙이며 독립된 위험탄 모양 금지.

B. **실제 탄막 고밀도 실험 구현(요구 핵심)**: 활성 원본 JSON을 덮어쓰지 않고 candidate 복사/생성기를 통해 별도 fixture(예: docs/arkanoid_campaign_v3.fx_density.candidate.json 또는 tests에서 생성한 파일)와 기존 --campaign-v3-data 명시적 실행 경로에서 시험한다. 이후 승인 시 정식 콘텐츠로 반영. 아래 값은 개발 목표용 초기 후보로, 실측이나 확정 밸런스가 아니다.

| 진행 구간 | 기존 적 예약 cap | 실험 적 예약 cap 시작점 | 실제 동시 움직이는 적탄 목표 범위* | 실제 플레이어 공 목표 범위* |
|---|---|---:|---:|---:|
| ST01–04 | 2~4 | 64~128 | 30~80 | 25~70 |
| ST05–08 | 6~8 | 128~256 | 80~180 | 60~140 |
| ST09–12 | 10~12 | 256~384 | 160~300 | 120~250 |
| ST13–16/후반 보스 | 14~18 | 384~768 | 250~500 | 200~400 |

*순간 동시 활성 실탄 목표(기존 게임 수치 아님); 실제 활성 탄과 capacity 예약을 따로 센다. 발사 지연, 공 수명, 궤적, 분열, 적 수 및 성 도달 시간을 측정하여 조정. 기존 active skill 수식만으로 가능한 수량을 먼저 확인; 부족하면 별도 성장/발사 수량 후보를 설계하고 승인 없이는 기본값을 변경하지 않는다. 현 물리 엔진에서 이 수가 가능한지는 미확인이다.

실험 절차(구현 우선):
1. 원본 데이터 및 스키마를 유지하며 실험용 stage bullet_limit만 차례로 높여 실제 발생량을 먼저 본다. 한 투사체의 예약(부모+전체 자식), volley 전체 원자 예약 및 순서, 보스 우선은 보존. 기존 상한보다 많이 쏜다는 사실만으로 탄수가 목표치에 도달하지 않을 수 있다.
2. 수량이 부족할 경우 실험 데이터에서 실제 공격 각도/발사 origin/간격을 확장: 좁은 부채꼴 → 교차 부채꼴 → 시간차 다중 volley → 보스 분열. 각도·속도·사전 경고는 실제 정의와 일치. 예: 5/9/13/21방향은 실험 단위(데이터/스키마가 허용하는지 확인). 한 틱 예고 없이 탄을 복제하는 방식 금지. 기존 34개 projectile, 290개 attack 및 abilities를 직접 편집 덮어쓰지 말고 generator 기반 신규 정의/참조를 만든다. 방향은 전방/합법 궤적; 화면 밖 시작 금지.
3. 진짜 실탄 증가에 따라 피해가 폭증할 수 있다. 원본의 각 공격/웨이브 당 실제 도달 피해, 요격률 및 기존 성 HP를 기록하고 실험 후보의 탄별 피해 및 연사 주기/패턴을 비교한다. 예: 총 투사체 명목 피해 예산을 유지하는 damage_per_shot=기존 volley 총 명목 피해/신규 실탄 수에서 출발할 수 있으나 도달률이 달라 별도 조정 필요. 데이터 변경의 구체 수치는 승인 전 확정하지 않는다. 게임플레이 최종 cap/수량/피해/주기는 사용자 확인 후 적용.
4. 플레이어 공은 _add/_queued, 실제 분열/파편 스킬에서 발생시키고 판정 공은 모두 코어를 유지. 별도 고밀도 fixture에서 정상 World request(기존 구조와 validation)로 여러 공·다중 스킬을 생성하여 상시 밀도 구현을 검증. 기본 생산 성장 계수와 cap은 승인 없이 조정하지 않는다.
5. 활성 V3에서 프로필 활성화는 별도 단계. 실제 탄막 후보를 플레이 가능하게 연결까지 구현하되, 기존 규칙/사용자 진행 파일을 유지하고 승인 없이 active_campaign.json, 원본 candidate 및 V2를 대체하지 않는다. V3는 JSON SHA에 따라 save namespace가 바뀌므로 실험 프로필의 세이브를 원본과 섞지 않는다.

### 2.3 화면 정량 목표(제안)와 연출 우선순위

- 일반 초반부터 효과가 풍부해야 하며, 후반 고밀도 fixture에서 5~10초 구간에 12×6 정규화 그리드 중 85% 이상의 셀을 rolling 1초 동안 공/적탄 코어·실제 공격 범위/실제 이벤트의 추적선이 방문하는 화면 목표. 셀은 W×wall_top 내부만, 단색 배경/정지 잔해로 커버리지 뻥튀기 금지. 실제 순간 화면 3개 및 짧은 플레이에서 교차하는 양측 공격을 확인. %는 설계 목표이지 타 게임과 객관 비교한 결과가 아님.
- 최우선 P0: 실제 적탄 코어, 실제 플레이어 공 코어, 중요한 예고·성 피해/보스 HP, 활성 위험 상태. 코어를 절대로 LOD로 삭제하지 않음.
- P1: 타격 스파크, 주요 폭발·상태 지속 표시, 보스 및 치명 숫자, 드롭. P2: 잔상, 가루, 배경/보조 입자, 유휴 연출. 부족하면 P2부터 수명/횟수/입자 수 감축.
- 고밀도에서도 적탄과 아군탄은 모양 및 색으로 동시에 구별. 아군의 밝은 코어·둥근 형상·후행 잔상 vs 적의 어두운 외곽선·뾰족한 마름모/캡슐·적대적 속도선. 화염 아군/적군 모두 주황을 쓰더라도 외곽과 코어 색 역전으로 구분. 폭발은 해당 반경이 보이는 명도 낮은 내부 + 밝은 경계. 경고가 FX 아래로 묻히지 않음.
- 전체 화면 블룸, 흐린 그라디언트, 과도한 screen shake, 두드러진 반투명 원판 남발 금지. 자연스러운 픽셀 스텝, 1 px 외곽선, 제한 팔레트, 짧은 충격/긴 꼬리. 장식 자료가 부족하면 자체 픽셀 FX를 만든다.

## 3. PixelFX 에셋 도입 계획

확인한 GitHub 원본: https://github.com/patch-gg/pixelfx (Patch 배포본).
README, LICENSE, NOTICE 근거: https://github.com/patch-gg/pixelfx/blob/main/README.md ; https://github.com/patch-gg/pixelfx/blob/main/LICENSE ; https://github.com/patch-gg/pixelfx/blob/main/NOTICE.md ; gallery https://patch-gg.github.io/pixelfx/
2026-12-20 조회: 픽셀 효과 라이브러리(244개, 20 카테고리), 개별 JS 효과를 애니메이션 PNG 시트 및 프레임/duration/pivot JSON으로 내보내는 경로가 공식 README에 있다. MIT 코드/효과, Hugo Duprez 및 Hollow Crown 유래 MIT 부분의 표시 유지. gallery/fonts의 Patch Pixel 폰트는 MIT 대상 아님 → 다운로드/사용/재배포 대상에서 제외하고 기존 Fusion Pixel Font 사용. 상용 및 공개 소스의 실제 재배포 가능 여부는 사용한 파일별 LICENSE/NOTICE/출처를 확인하고 기록한다. 기존 몬스터 atlas/드롭팩의 권리는 별개.

### 3.1 다음 개발 세션에서 다운로드·선별·변환

- 먼저 원본 GitHub 저장소 URL/실제 HEAD SHA, LICENSE, NOTICE, 필요한 파일 전수 확인. 기존 repo에 하위 git을 만들거나 npm 런타임 의존을 넣지 않는다. 원본은 승인된 외부 작업 폴더(예: C:/GPT-Workspace/arkanoid-pixelfx-src) 또는 ignored reference/pixelfx에 clone. 다운로드 전에 명령 실행 승인 정책 준수. 작업 중 원본 repo main 변경이 있더라도 선정 SHA를 pin한다.
- 예시(문서화된 exporter, 실제 실행 전 pinned repo의 package.json, lockfile 및 스크립트를 읽고 안전/호환 확인):
    git clone https://github.com/patch-gg/pixelfx.git <local-reference-path>
    git -C <local-reference-path> rev-parse HEAD
    # 해당 repo에서 패키지 설치가 필요할 때만 lockfile 기반 설치 및 필요한 스크립트 승인
    node tools/render.mjs ice/frost-nova --sheet
    node tools/render.mjs <verified-effect-id> --sheet
    node tools/check.mjs <verified-effect-id>
  README에는 전체 시트 내보내기 node tools/sheets.mjs도 있지만 필요한 효과만 선택해 설치/패키징 시간을 절약한다.
- 확인한 공개 카테고리: projectiles, impacts, fire, ice, explosions, spawn & death, status, melee, arcane, holy, pickups, ui, sci-fi 등. 아래 §4 표의 영문 효과 이름은 원본 카탈로그 검색 후보이다. 정확한 파일 ID는 pinned HEAD에서 확정; frost-nova의 export 예시만 문서에서 직접 확인. 외부 원본의 dummy 캐릭터를 게임에 사용하지 않는다. 몸을 덮는 burning/frozen은 효과만 재생 또는 기존 몬스터 아틀라스에 맞는 마스크로 새로 생성.
- Node/JS는 **오프라인 에셋 제작 도구**로만 사용. Godot 게임에서 JS 연동, 웹 호출, 자동 다운로드, 플러그인 설치, 외부 플랫폼 퍼블리싱을 요구하지 않는다. 시트 PNG+단순 metadata를 Godot에서 재생. 픽셀 시트 색/광원 분리 필요 시 같은 palette ramp에 맞춰 합성, additive는 한정 사용.
- 소스 16×16/24×24/32×32/48×48/64×64 제안; 효과 밀도에 따라 프레임을 자르고 원본 pivot 보존. 넓은 폭발은 작은 시트를 가까운 정수 배율 확대 및 world radius에 맞춘 pixel ring 조합. 원본과 최종 스프라이트 프레임을 실제 미리보기에서 보고 수정.
- runtime 파일 제안: assets/fx/pixelfx/atlases/*.png 및 *.import, assets/fx/pixelfx/fx_catalog.tres 또는 스크립트 기반 상수/리소스(단일 정의), assets/fx/pixelfx/NOTICE.txt, SOURCE.md, LICENSES/. 생성 절차 및 SHA256·effect_id·색 조정·프레임 치수·피벗·duration·블렌드·원본 크레딧 기록. 팀 규약대로 .uid 및 .import 보존. runtime atlas만 포함; 원본 repo, 샘플 캐릭터, 미사용 전체 라이브러리/갤러리, 폰트, Node 패키지, 녹화/빌드는 제외.
- 기존 공개 Git 경로에 새 에셋을 추가할 때 라이선스 체크. 기존 local/legion/NOTICE.md는 atlas 공개 push를 하지 말라고 명시: 이번 FX가 새 atlas의 색/부분조각을 쓰더라도 기존 monster sprite를 추출한 별도 PNG나 원본 팩을 신규 공개 파일로 복사하지 않는다. 적 가루는 runtime에서 현재 사용 가능한 atlas 픽셀을 샘플/마스킹하거나 자체 팔레트 fallback. 권한 확인 전 기존 atlas 공개 배포를 확대하지 않는다.
- 드롭 economy의 6개 승인 texture는 이미 제한된 복구/빌드 정책이 있음. FX 신규 공 스프라이트는 별도 허용된 PixelFX 에셋으로 구현, 기존 보상/secret 흐름은 건드리지 않는다. 승인 에셋이 누락된 경우 게임 크래시하지 않는 동일 실루엣의 원본 제작 픽셀 fallback 포함; QA에서 누락을 감추지 않는다.

## 4. FX 카탈로그 — 전투의 모든 실제 이벤트

공통 제안 팔레트(튜닝 가능): 플레이어 physical #EDEFF7 / #91D8EF / #355C87, 적대 core #FFD1A0 / #F14868 / #561E46, 화염 #FFF0A6 / #FFB84E / #E85D3D / #8A293D, 빙결 #F1FCFF / #8EEAFF / #4A9ACB / #31517D, 치유 #E7FFB8 / #72D98B / #2E715E, 보호 #CAE5FF / #69A3EA / #455578, 약화 #EED0FF / #B57BF2, 잔해는 해당 몬스터 원래 색에서 어두운 2단계. 색만으로 의미를 구분하지 않는다.

### 4.1 아군 탄/스킬

| 실제 스킬·이벤트 | 시각 형태/효과 | 시간·강도 초기값(시각 전용) |
|---|---|---|
| 기본공 main / 보조포 aux | 7~11px 픽셀 구체 또는 실제 지름에 맞는 스프라이트, 흰 코어/청록 가장자리; 보조포는 작은 청색 테두리. 발사 포구 flash + 뒤로 점점 작아지는 직선 잔상 | 발사 4~6프레임/0.15초, 잔상 0.10~0.22초, 속도에 따라 길이 |
| crit | 금백색 예리한 코어, 4방향 십자/별 타격, 숫자 확대, 작은 크리트 링 | 0.18~0.36초. 실제 crit 스킬만; 임의 확률 크리트 없음 |
| size | actual radius 그대로 커지는 중형/거대 구체, 진한 외곽, 충돌시 넓은 픽셀 충격과 먼지 | 0.20~0.35초, 스프라이트 scale과 collision 일치 |
| knock | 둥근 강한 코어·짧은 쐐기형 방향 꼬리, 입사 방향 압력선, 실제 밀린 방향으로 먼지/스텝 이동 | 0.12~0.24초. §5 규칙 |
| frag | 부모 충돌 burst로 실물 파편이 사방으로 확산. 실제 _radial child 코어는 작고 뚜렷 | 0.10~0.20초 파편 발사; child 생존은 ball.expires |
| split/resplit | 분리되는 픽셀 ring, 부모→자식 실선 순간 연결 + 각 자식 꼬리 | 0.12~0.20초; 기존 generation과 split 제한 |
| pierce | 바늘형 흰/청록 코어와 길게 찢긴 스파크, 통과 방향 잔상 | hit 0.10~0.18초; 관통 소진 시 실제 bounce와 표현 동기화 |
| bomb | 짧은 밝은 코어, 계단형 원형 충격파, 주황 먼지/연기, 충돌(벽/적/보호막) 실제 위치 | 0.35~0.65초, e.radius 기반. damage 이벤트와 cosmetic 폭발 분리 |
| chainbomb | 이동 공에 지속 경고 링, 실제 next_pulse 시 Center 폭발과 연쇄 펄스. 이동 잔상에 이전 폭발 표시 | 각 pulse 0.25~0.50초; 임의 추가 폭발 없음 |
| fire / fire_child | 주황 코어, 뒤로 불꽃과 작은 embers, 맞은 몬스터에 화상 상태 부착 | 공 trail 0.18~0.35초; 화상은 실제 burns 종료 틱 |
| firefrag | fire 코어 + 방사형 실제 불 파편, 착탄시 소형 스파크 | 부모 burst 0.22초; 자식 공 및 화상 원본 duration |
| field | actual radius 장판: 픽셀 지면 테두리, 안쪽 낮은 명도 불씨 파동, DoT pulse 가시화 | fields.end·period와 동기화, 겹친 장판 내부 밝기 합산 상한 |
| ice | 푸른 각진 코어, 뒤로 작은 얼음조각, 둔화 상태에 차가운 테두리 | 스파크 0.18~0.28초, slow_expiry 사용 |
| frost | 실제 radius 안에 눈/서리 타일 및 가장자리 결정, 갱신 타이밍에 바닥 파동 | field duration 그대로, 희미한 장판 내부 |
| icicle / icicle_child | 실제 생성 위치와 하향 velocity에 맞춘 뾰족한 고드름, 짧은 생성 flash, 실제 piercing | 0.12~0.24초, 부러질 때만 ice spark |
| wall/top/side bounce | 벽 표면 정확한 접점의 작은 실선/스파크, 반사 후 잔상은 새 방향. 위/좌/우 차이 | 0.08~0.15초 |
| bottom 소멸 / shield 반사 | 보호막 미적용이면 짧은 코어 붕괴; 보호막 범위 안 반사일 때만 보호 cyan ripple | 0.10~0.22초; 실제 반사/소멸 구분 |
| lifetime expire | 실제 코어가 소멸하는 작은 2~4픽셀 분산. 충돌/데미지 연출 금지 | 0.10~0.16초 |

기본공/보조포/전용 공 모두 radius/damage/speed/lifetime/pierce 원래 값 유지. 위 표의 픽셀 크기는 표현 리소스 기준이며 실제 core 외곽은 collision radius에 맞춰야 한다. 시전이 reject되면 발사 FX 금지. cooldown/피해/파생 스킬 효과는 V5 원래 코드 소유. 실제 ball id·render_role·source·skill의 조합으로 key를 판정한다.

### 4.2 적 공격/상태

| 분류 | 표현 선택 및 실제 이벤트 |
|---|---|
| 근접 적 | 실제 windup 동안 몸체 앞/발밑 픽셀 경고, 공격 due 후 성 천장에 slash/impact; 공격 사거리/범위 없는 고리 만들지 않음. melee reservation이 취소되면 경고 제거 |
| 원거리 적 일반 | 발사 준비 점등 → 실제 fired에서 muzzle flash → 어두운 적 외곽·밝은 색 코어, velocity 방향 뾰족한 꼬리. 공격의 damage/속도/반경과 일치 |
| 적 엘리트/보스 | 보스/정예 구분된 코어/외곽, 위험도·사거리·분열 원본 패턴 예고, volley 묶음 pulse. 보스 HP·페이즈는 기존 UI 보존 |
| 적 공격 방향 예고 | V3 _telegraphs 고정/이동 origin을 실제 계획과 정합화. _plan.ready_tick/volley index 및 발사한 volley, 취소된 source/stop 처리; 이전 스냅샷의 windup_end 고정값을 전체 이후 발사에 오해하지 않음. 각 실제 사선이 벽까지 도달하는 구간/경계 안에 표시. 다중 패턴은 얇은 점선과 묶음 경계 사용, 충돌 유효 시간이 가까워질수록 밝게 |
| 적탄 종류/분열 | V2 fire/ice/magic/siege 키가 있을 때만 해당 팔레트. V3는 공격 damage.type 및 projectile definition/split/role에 기반; physical 기본 색. 현재 정의에 없는 독/전기/화염 공격을 임의 생성하지 않음. 부모 폭주/분열은 split_t 위치, 실제 자식 방향과 개수만 표시 |
| 공의 적탄 요격 | swept_collision 확정 접점에서 두 계열 색의 파편 + 적탄 코어 즉시 제거. 공 자체의 소멸을 가정하지 않음. 적탄 벽 피해/점수는 새로 만들지 않음 |
| 적탄 벽 타격 | wall_t에서 계산한 x, wall_top 근처 픽셀 충격파, 실제 성 적용 피해와 보호막 흡수 표시. 성 HP 0이면 화면 과장보다 실제 결과 우선 |
| 공격 준비/돌격·회복 | _telegraphs / charge_warning / motion과 실제 상태 분리. 실제 dash 이동 delta 뒤에 먼지 선, 먼지는 비충돌. 대기/stop에서 가짜 이동 없음 |
| 보호·전면방패·절대 저항 | 실제 front_active/innate_barrier/effects barrier 잔량에 맞춘 청/금 픽셀 테두리; 전면 shield는 하단(승인 정면 규칙), 스파크는 실제 접촉 위치. 흡수량이 실제 0인 경우 방패 피해 문자 없음; break는 실제 이전 잔량>0 → 0 시점(즉시 재생성과 구분) |
| 화상 burn | Player.burns의 id 매칭으로 붉은 ember/짧은 불꽃 머리와 몸 아래 짙은 silhouette. DoT 실제 발생 틱마다 작은 피해 숫자, 지속 불꽃 pulse. 화상 자동 갱신/만료/사망에 즉시 일치. 몬스터 sprite 자체를 전부 덮지 않음 |
| 둔화 slow | slow_strength, slow_expiry 또는 실제 효과 ledger에 맞춰 차가운 발밑 결정/프레임 모서리; 강도에 비례한 결정 수. 불+얼음 동시 상태도 서로 독립 |
| 정지 stop / frontstop | apply_stop 성공/실제로 now<stop_expiry 때만 발밑 픽셀 빙결/끊긴 이동선/짧은 별. 별도의 시간이 멈추는 연출로 공/시계 멈추지 않게 |
| 피해 감소/노출/버프 | defense_aura, exposed, attack_aura, speed_aura 및 V3 effects/temporary modifiers에 대응하는 방패·갈라짐·화살·속도선의 작은 상태 기호; 버프의 실제 적용 대상과 시간만 표시. 단순 u.stats.effect 문자열만 보고 효과 발생으로 판단 금지 |
| 적 회복 | actual hp gain만 녹색 숫자 및 짧은 십자/링, cap 0이면 회복 숫자 없음. 감지된 active heal flash와 구분 |
| 소환/분열 자식/대형 개편 | 실제 입장 승인 후 poof/spark, 이동/재편 시 방향 먼지. 부모 죽음→자식 출현 및 별도 ID 생명 주기 준수 |
| 보스 페이즈/전환 | 실제 페이즈 변화시에만 보스 중심 짧은 파동 및 색 변화. 덤으로 공격/소환/데미지 발생 금지. 이전 normal 단위/탄환 일괄 제거는 사망 보상·사체 FX 아님 |
| shield, wideShield / blockade / frontstop | 기존 적용 폭 및 실제 남은 시간. 보호막 효과는 성 벽 위치, 반사 가능한 범위만 밝게. blockade는 실제 전장 너비 수평선; 불투명 벽이 아닌 가는 픽셀 광선, 공/적탄 차단 표현 금지. 가벽은 삭제됐으므로 부활시키지 않음 |
| 코인/하트 보상 | 기존 DropWorld 위치/토큰 유형 그대로 코인 금색 회전 및 하트 붉은 실루엣, 실제 승인 도착 후 작은 flash 및 실제 heal_text. 시체 가루와 색/모양이 섞이지 않게 하고 지급 시점 바꾸지 않음 |

PixelFX 후보 검색어: projectiles의 energy disc, arrow, tracer, cannon; impacts의 blunt hit, bullet impact, critical hit, hit flash; fire의 ring/embers; ice의 frost nova, ice crystal, ice lance; explosions의 dirt/big explosion; melee의 claw swipe; status의 burning/frozen; spawn & death의 disintegrate/dissolve/poof; holy의 divine shield/healing ring; pickups/UI의 collect burst/crit number. 원본 effect id 및 시트가 실제로 해당 연출에 적합한지 화면 확인 후 확정. 캐릭터 포함 시트는 금지; UI 숫자는 기존 폰트 사용.

## 5. 넉백 — 공의 실제 입사 방향 (사용자 신규 요구)

### 5.1 기존 명세와 차이

V5 원본 §9.4의 기존 문구는 진격 반대 방향, 현재 Player._on_hit의 knock은 무조건 Vector2.UP이다. 새 사용자 지시대로 공의 충돌 직전 진행 방향을 기준으로 실제 적 이동과 FX를 일치시킨다. 이 부분만 기존 방향 규칙을 대체하는 명시적 요구로 취급한다. 모든 기본공에 새 물리 넉백을 추가하지 않는다. knock 효과의 원래 damage B×65%, distance, 저항 stats.knock_mult, 스킬 쿨다운/성장 그대로.

### 5.2 정확한 방향·접촉 계약

Player._advance_one에서 swept circle로 구해진 end(공 중심), normal(적 표면 바깥 법선), ball.velocity를 충돌 직전 캡처한다. 공의 contact = end - normal * radius (충돌 표면). finite 및 zero 검증. **입사 벡터 v_in은 반사 전 velocity**, d = v_in.normalized(). 벡터 내적 v_in.dot(normal)<0인 실제 진입 충돌에서 d 방향을 쓴다. normal은 효과의 벽/표면 방향과 함께 보존하며 -normal만 또는 Vector2.UP으로 일률 대체하지 않는다. bounce한 이후 velocity 또는 적의 진행 방향 또는 aim을 사용하지 않는다.

예시(GDScript 의사코드, 실제 함수에 맞춰 변경):
    var incoming: Vector2 = ball.velocity
    var contact: Vector2 = end - normal * radius
    var hit_result = sim.hit(... 기존 계약 ..., fx_context)
    if hit_result and sim.unit(best_id) != null:
        if ball.skill == "knock" and incoming.is_finite() and not incoming.is_zero_approx():
            sim.knockback(best_id, incoming.normalized(), float(ball.effect.distance))
    # 원래 _on_hit, _on_collision, pierce, bounce 순서 및 규칙 유지
    ball.velocity = incoming.bounce(normal)  # 기존 반사 규칙의 해당 분기에서만

위 의사코드는 API를 지시하는 것이 아니라 방향 흐름 설명이다. 기존 _on_hit에 velocity 전달 또는 ball.velocity의 반사 전 값 캡처. 다른 스킬의 _on_collision은 벽/적/반사 이벤트에서도 반드시 현 계약 유지. hit() 거절 케이스에서 새로운 FX나 넉백은 만들지 않는다. 관통 접촉에서는 입사 방향 그대로; 동일 contact가 분리되기 전 중복 타격/넉백 없음.

| 입사 방향(월드 Y 아래가 +) | 요구 결과 |
|---|---|
| (0,-1) 아래에서 위로 | 위쪽으로 밀림 |
| (1,0) 왼쪽에서 오른쪽 | 오른쪽으로 밀림 |
| (-1,0) 오른쪽에서 왼쪽 | 왼쪽 |
| (0,1) 리바운드 후 위에서 아래로 | 아래쪽(적 최대 Y/차단/장애물 cap 내에서만) |
| (1,-1) 대각 위오른쪽 | 정규화 방향으로 우상향, 각 축 clip에 따라 결과가 달라질 수 있음 |
| 0 또는 비정상 벡터, 이미 사망, dead target | 물리 넉백 없음 |

### 5.3 실제 이동과 표현

EnemyRuntime.apply_knockback은 정규화 방향×distance×knock_mult를 knock_remaining에 저장(기존 replace 규칙). 이는 다음 이동 틱에 V2 _advance 또는 V3 _v3_velocity → _move_axis에 들어간다. 기존 이동 속도 제한, 월드 경계, V2 strip/대형/다른 적, V3 lane/world grid, 앞선 적/차단선/성의 stop_y-px, stop 상태, 보스 내성 유지. 새 개별 Tween에서 rect를 직접 이동하거나 판정과 sprite 위치를 분리해 보이는 실제 밀림을 만들지 않는다.

- V3 vertical fast path는 knock_remaining이 있는 몸을 자동으로 제외하므로 유지. 단 knock_remaining 감소는 기존 요청량 기준이므로 막혀 실제 이동하지 못한 잔여 이동을 다시 쌓지 말고 본래 소모 정책 유지(변경 승인 없음). 이동이 막힌 뒤 튀어 나가지 않음.
- 적의 실제 위치 차이 u.motion 또는 prior/new rect를 읽어 이번 틱의 applied_delta를 수집. knock_start는 이벤트 방향으로 스파크; 이동 중 dust trail은 applied_delta 반대 방향에서 생성. 벽/다른 적으로 0 이동이면 충격 스파크만. 이동량과 sprite/collision/그림자가 일치. 반대로 밀리는 척하는 sprite tween 및 강제 순간이동 금지.
- 평소 히트는 0~2 논리 px의 아주 짧은 셀내(sprite-only) squash/flash만 선택적으로 적용; collision center, atlas source, 환경 그림자와 괴리 금지. 실제 knock을 모든 적에 자동 적용하지 않는다.
- 동일 틱 다수 넉백: 기존 마지막 유효 요청 replace 규칙을 보존. 방향 벡터 합산이나 새로운 거리 상한은 밸런스 변경으로 별도 승인. 사망한 적은 실제 이동 없이 §6 사망 파편의 초기 방향에 입사 벡터를 사용할 수 있다.

## 6. 사망 — 몬스터가 가루로 부서지는 연출 + 잔류 시체

### 6.1 사망 이벤트 하나당 한 번

sim._kill에 FX tap을 추가하고 **u.emitted 중복 검사 직후, 실제 _units.erase 이전**에 사망 당시 rect, atlas rect, enemy/variant, instance_id, tick, palette hint, 마지막 유효 hit 방향/원소, 원인을 복사한다. V3 boss는 _candidate 지정 시 사망 FX/보상 금지, 최종 boss_defeated 확정 때 한 번. V2 동일하게 최종 _kill 기준으로 연결. 사망 상태를 snapshot에서 개체가 없어졌다는 사실로 추측하지 않는다(보스 전환, guide의 wall exit, clear/abort, 패배, 정상 철수 등은 별도). drop 자격 eligible은 보상만 판단; 보상 없는 guards/adds도 실제 사망이면 분해 FX 표시. 죽은 적의 실제 collision/grid/상태/AI/HP는 원래 코드처럼 즉시 제거.

### 6.2 시간단계와 초기 시각 파라미터(제안, 60Hz)

| 시점/단계 | 일반 | 정예·대형 | 보스 | 구현 |
|---|---:|---:|---:|---|
| 마지막 순간 flash | 0~3틱 | 0~4틱 | 0~5틱 | 한두 프레임 밝은 외곽, 최종 sprite를 실제 살아있는 적으로 유지하지 않음 |
| 분해 dust burst | 3~15틱 | 4~21틱 | 5~30틱 | 원본 atlas 불투명 픽셀 영역 기반 1×1~3×3 가루, 동시 dispersal. 단색 pop이 아니라 몸 형태가 픽셀별로 흩어짐 |
| 낙하/정착 | 10~35틱 | 14~45틱 | 20~60틱 | 처음 속도는 마지막 타격 방향을 약하게 가미한 방사형. 캔버스 위쪽으로 일부 튀고 원래 중심 주변 지면에 감속/정착. 실제 월드 경계 내 착지 |
| 시체 흔적(정착 이후) | 4~6초 | 6~8초 | 8~10초(화면 유지 시) | 파편 일부 약 20~30% 잔류, 원래 색에 어두운 톤, 정적인 불규칙 분포. 주위 바닥과 구분되되 생존 적보다 어두움 |
| 제거 | 마지막 0.8초 | 마지막 1.0초 | 마지막 1.2초 | 알파/디더 단계 감소, 혹은 점차 픽셀 삭제. clear 시 즉시 제거 |

일반 12~24개, 정예 24~48개, 보스 64~120개 initial voxel 제안. 몬스터가 큰 경우 atlas의 불투명 pixel block을 mesh/particle seed로 샘플링; 각 조각의 tint는 원본 texel 색(알파 0 제외) 또는 동일 계열 palette. 표준 아틀라스 샘플은 초기 1회 준비(cache)하며 매 죽음마다 get_image()/복사/파일 I/O 금지. 적의 직사각형 크기와 아틀라스 픽셀 scale을 맞춘다. 전체 이미지 복사 및 별도 저작물 생성/공개 금지. 상기 가루 개수는 시각 밀도 cap 내에서 동적으로 조절; 형체가 가루로 무너지는 대표 초기 burst 및 최소 잔해는 남긴다.

### 6.3 잔해 시스템

- 데이터 단위 corpse cluster: death_event_key, stage/battle_generation, rect_center, settle_tick, expiry_tick, seed; 내부 정착한 작은 pixel offsets/색. object/RigidBody2D 금지. 충돌/타게팅/보상/점유/길막/그림자 제출 대상 아님.
- 날아가는 dust는 별도 cosmetic particle. 일정 시간 후 일부가 월드의 고정 위치에 자취로 정착. 이동하는 적·카메라 확대/축소 변환이 잔해 좌표를 바꾸지 않는다. 전장 아래 wall_top, 좌우 및 상단 밖으로 깔리지 않게 clamp/clip. 바닥 색과 실제 몬스터 색을 이용해 시체로 보이도록 하되 코인·하트/위험탄과 구별.
- 원소 파생: 화염으로 실제 사망이면 초기 주황 불씨 + 탄화된 검붉은 잔해; ice 원소면 작은 차가운 조각; 폭탄이면 밝은 가루 + 그을림. 시체에 독립 공격·화염 장판·지속 데미지를 부여하지 않는다.
- 렌더 순서: 배경/ground·기존 shadow 위, 생존 적 아래. 정착 잔해는 기존 동적 그림자에 다시 제출하지 않는다.
- 잔해 유지 시간은 battle FX clock 기준. 스킬 트리/ESC/모달에서 정지. 정상→보스 전환 시 이전 적 사체를 실제 사망으로 새롭게 만들지 않는다. 정상 구간에 이미 만들어진 지면 잔해만 기존 전장과 동일 세션이면 원래 expiry까지 유지, 기존 정책의 live normal units/탄 제거는 별도.
- 보스 승리 결과가 즉시 화면을 제거할 수 있다: 현재 _stop_combat로 씬 종료 및 drops settlement가 끝나면 즉시 결과 화면. **보상/정산/승패/전투 시간을 지연시키지 않는다.** settlement가 있는 동안 마지막 가루/잔해를 정상 재생. 필요한 경우 후속 별도 시각 전환(결과 화면 진입을 가로막지 않는 캡처/오버레이) 제안, 승인 없이는 결과 지연 금지. 보스 8~10초 잔해는 남아 있는 전장에 한해서만.
- 동시 사망 폭주: 예산 내에서 보스/정예 우선, 적마다 최소 4개 dust와 최소 2~4픽셀 잔해 목표, 중복 지역의 어두운 가루를 동일 cluster/tile로 병합. 오래된 작은 cluster부터 제거; 새 진짜 사망이 모두 표시되게 한다(최소 거친 패턴도 가능). ID 중복·메모리 무제한 누적 방지.

## 7. 피해량/공격량 표시 — 실제 적용값만, 많은 숫자를 정리

### 7.1 적에게 가한 실제 피해

- LegionSimulation.hit 및 V3 override에서 Runtime.receive_damage(amount, element, frontal, now_tick)의 float 반환값을 즉시 사용: 저항/방어/전면/보호막, 남은 HP clamp 후의 실제 HP 손실. hit() bool 계약 유지. 요청값, ball.damage를 그대로 표시하지 않는다. V3 on_hit 프로그램, barrier 재생성, 회복, 죽음 등 추가 명령 호출 전 실제 결과와 초기 위치 snapshot 캡처. V2 receive_damage 내부에도 barrier 재생성/특수 로직이 있으므로 barrier 소모량은 처리 중 실제 absorbed를 캡처해야 함(단순 before-after가 부정확할 수 있음).
- 흡수량 표시: 임시·선천 barrier consume에서 실제 차감량을 기록. 실제 흡수>0이면 작은 cyan 숫자/방패 아이콘, HP 손실>0이면 별도 실제 피해. 보호막 파손 시 1회 중간 크기 spark, 단순 영구 barrier 소멸/갱신은 파괴와 구분. 전체 면역으로 HP·흡수=0이면 작게 BLOCK/면역/0 중 프로젝트 승인 언어 스타일로 하나만, 기존 receive_damage의 부작용·hit count는 유지.
- DoT/장판/폭발은 방향성 없는 피해이므로 기존 호출대로 frontal=false(전면 보호를 임의로 적용하지 않는다). area damage는 radius 내 대상 각각 실제 hp loss. damage origin = 실제 contact는 direct; burn은 대상 중심; bomb/field는 효과 중심/대상 위치. crit는 실제 skill=="crit" 컨텍스트만 특수 표기. 숫자로 적의 체력 감소를 직관적으로 보여준다.
- 숫자 크기 제안: 논리 viewport에서 일반 9~11px, crit 14~16px, 보스/성 피해 12~15px, 픽셀 글꼴 Fusion Pixel Font 및 1px 어두운 외곽/그림자. 맵 zoom과 무관하게 읽히는 viewport 기준의 크기(월드 캔버스면 projection_zoom 역비례), 위치는 월드 hit point를 정확히 기존 Battlefield.field_to_view 변환. HUD 밖으로 나가거나 적 경고 위를 덮지 않도록 clamp.
- 소수 표현: 기존 피해가 0.144 등 fractional이므로 무조건 정수 반올림 금지. 일반 값 소수 최대 2자리, 작으면 3자리(0보다 크지만 소수 3자리로도 0이 되면 0.001 미만 표기), 정수는 .0 생략. UI rounding은 실제 데이터/HP에 반영하지 않음. 0 피해와 적중 거부를 구분.
- 0.55~0.85초 위로 떠올라 4~8px 분산; 생성 후 약 0.08초 강한 frame, 이동 후 fade. 색 physical 백/청, fire 주황, ice 청색, crit 금색, 흡수 파랑, 회복 녹색; 적이 성에 가한 피해는 붉은 숫자/마이너스 부호.
- 고밀도: 동일 target_id + same element + damage kind(HP/shield/crit/DoT)별 3~6틱 window 동안 실제 수치 합산. 키 및 합산값/건수 유지, 다른 적과 다른 피해 타입 혼합 금지. 최대 표시 수를 넘으면 일반 숫자만 32~64px 영역의 집계로 대체(+건수 표시)하거나 오래된 일반 숫자를 축소. 중요한 crit/boss/castle 숫자를 보존. 디버그 로그 또는 fixture에서 실제 피해합 vs 렌더 집계 합을 확인. 숫자가 큰 효과처럼 보이게 가짜 피해를 더하지 않음.

### 7.2 적 공격량(성)

기존 _deliver(amount,source) → _wall_sink.call(amount) → main._wall_damage → Phase6Model.apply_castle_damage(). bool 계약을 깨지 않고 적용 결과를 FX stream에 전달한다. Phase6Model이 직접 damage 후 hp_before - hp_after_before_emergency 및 absorbed를 기록하는 작은 결과 필드 또는 동기식 결과 전용 observer를 제공하는 방향. 기존 bool 성공/실패, end_battle, _publish 및 긴급복구/방어력 순서를 보존한다. 외부에서 damage 전후 snapshot만 빼면 같은 호출의 emergency heal 때문에 피해를 낮게 또는 0으로 잘못 표시할 수 있으므로 금지.

- 원거리: 실제 wall_t 접점 x, projectile velocity, owner id/attack id 및 damage source(보스/일반)를 전달. 근접: source u.center().x를 성 천장으로 투영. 현 _deliver 호출의 위치 정보 없는 부분은 optional 컨텍스트를 추가, 기존 테스트의 Callable(amount) 그대로. 암기한 요청 피해는 디버그에만 사용, 실 HP 및 shield 손실 따로 표시.
- 성 HP 0 확정 직후도 이벤트를 capture 하고 씬 종료/queue_free 전에 소유권 정리. 무효/종료되어 sink가 적용하지 않은 공격에서 새 성 피해 숫자 생성 금지. 요격 event에는 0 damage, wall 피해 숫자가 없음. shield ripple은 실제 보호 막/흡수 때만.
- 수리/긴급복구/드롭 회복은 모델의 actual HP gain, 최대 HP 상한 준수. DropWorld.approve의 기존 heal_text는 보존/스타일 통합하되 같은 지급 for each token으로 중복 표시하지 않는다.

## 8. 기술 설계 — 사건 수집, 상태, 렌더 분리

### 8.1 추천 구조(기존 프로젝트 관례 우선)

| 파일/위치(신규 이름 제안) | 책임 |
|---|---|
| scripts/world/combat_world.gd | 전투 세션 수명 소유. FX 기록기/상태 clock, sim/player/model에 optional sink 연결, 시각 효과 활성/정지/종료, 장기 잔해. 실제 피해/보상 계산을 재정의하지 않음 |
| scripts/world/fx/combat_fx_events.gd | battle_generation+tick+sequence의 단조 event id, 필요 minimal payload, bounded journal. 순수 RefCounted, 테스트에서 observer off 가능 |
| scripts/world/fx/combat_fx_state.gd | event 소비, 풀/재생 시간/트레일/파편/잔해/피해 집계의 프레젠테이션 상태. battle tick 기준. view 또는 UI 수명과 독립 |
| scripts/world/fx/pixel_fx_catalog.gd 또는 .tres | FX 이름/atlas frame rect/피벗/duration/loop/palette/priority/blend, fallback 매핑. 프레임 파편의 시각 seed |
| scripts/world/fx/combat_fx_renderer.gd 혹은 최소 분리 노드 | CanvasItem batch/필요시 MultiMesh 기반 atlas sprite, 원형 픽셀 마스크, 텍스트; core sprite와 장식을 분리 |
| scripts/world/combat_view.gd | 기존 snapshot & 환경 submit 유지. FX 자식 레이어 생성, camera transform, actual core 읽기, 이벤트 상태의 렌더. UI에서 별도 판정 금지 |
| scripts/world/player_ball_world.gd | 실제 spawn/bounce/hit/area/pulse/burn/collision/despawn 시점에서 event 노출, incoming vector, burn 상태 snapshot 또는 view 전용 getter |
| scripts/world/{legion_simulation,campaign_v3_simulation,campaign_v3_attack,enemy_runtime,campaign_v3_unit,campaign_v3_effects}.gd | hit/kill/attack launch/windup/split/intercept/wall impact/status의 실제 결과 및 컨텍스트 제공. V3 우선, V2 공통 경계 정상 동작 |
| scripts/session/phase6_model.gd, scripts/main.gd | 실제 성 피해/보호막/수리/회복 결과를 필요한 범위에서 연결. 기존 model/world adapter/Callable 계약 유지 |
| assets/fx/pixelfx/, tools/ | 허가된 atlas, metadata, provenance, 오프라인 생성기 |
| tests/pixel_fx_runner.gd, tests/ui/ 또는 기존 관련 runner 확장 | 핵심 회귀 및 실제 전투 fixture (개발 전용) |

과한 추상화를 금지: 초기에는 좁은 event sink + 단일 FX state/renderer면 충분하다. 기존 util/Resource 재사용. Autoload·전역 이벤트 버스·탄별 Node2D/Timer/AnimationPlayer 수백~수천 개 금지. 기존 scene/loadout/session/save schema에서 FX 데이터를 영속 저장하지 않는다.

### 8.2 Event 계약 제안

표준 키: battle_generation(동일 world clear 때 증가), event_seq(배틀 내 unique), tick, kind, side("player"/"enemy"/"neutral"), source_id, target_id, projectile_id, skill_id, attack_id, element, position: Vector2(world), velocity_in/out, surface_normal, rect(optional), atlas_rect(optional), radius(optional), generation, render_role, hp_loss, absorbed, actual_heal, cause 등이 해당 사건에서 필요할 때만 존재. target 삭제 이후에도 필요한 값은 **값 복사**로 보관(actual Runtime/Node 참조 금지). 일회성 자료는 queue에, 지속자료는 authoritative snapshot에. 모든 이벤트를 deep-copy 큰 dictionary/전체 유닛 배열 형태로 만들지 않는다.

| kind | 단일 발행 지점 |
|---|---|
| player_spawn | 실제 _queued 공이 tick에서 활성화될 때 한 번. 실제 발사 origin·source·radius/velocity 포함 |
| player_hit | 성공한 sim.hit 수신 시 실제 hp_loss/absorption, contact, v_in; 요청 실패 시 생성 안 함 |
| player_bounce / expire | _advance_one 확정 분기 및 lifetime 제거; 반사 직전/후 벡터; pierce는 bounce하지 않으면 bounce event 없음 |
| skill_burst / field_start / field_pulse | 실제 _on_collision, chainbomb/field periodic의 결정적 발동 지점, radius/child_count |
| enemy_hit / status_start/end | hit 결과, 실제 active ledger / player burn diff. 타격·화상틱·aura를 중복되지 않게 분류; player_hit과 enemy_hit 중 하나를 피해 숫자의 소스로 선택 |
| knock_start / knock_motion | sim.knockback 성공 및 실제 _advance 이동 구간(충격원 유일 key) |
| enemy_launch / enemy_split | _fire 또는 _make_projectile을 실제 등록한 시점, 부모 분열 확정 분기. 발사 예정 단계는 별도 상태 |
| enemy_intercept / wall_impact / melee_impact | 실제 swept collision t / _deliver 경로, 성 피해 결과와 같은 id 연결 |
| death | _kill 중복 가드 통과 및 final death 확정 시 |
| unit_spawn / phase_change | 실제 _spawn_batch 성공, _update_phase 확정, 정상→보스 전환 |
| heal / barrier_break / reward_collect | 실제 모델/ledger/DropWorld 결과 (중복 없는 경로) |

예고 및 active status는 snapshot에서 그려서 event 유실 시에도 실제 상태가 표시됨. V3 get("element", safe_fallback)처럼 반드시 legacy/new optional 조회를 안전하게. 신규 프레젠테이션 구조가 sim.snapshot()에 영향을 주면 기존 테스트·guide 소비자 확인. 정지 효과가 실제 공격 취소하는 타이밍에 경고가 즉시 해제되어야 한다.

발행 위치 주의:
- player_ball_world._advance_one의 paths는 이미 t0/t1으로 swept 계산 사용. FX가 새 충돌 solver를 만들지 않으며 정확한 end와 toi로 event 위치만 복사한다. V3 _advance_projectiles는 동일 t에서 요격→분열→벽 판정 우선순위를 유지. 보스 사망과 castle defeat의 우선순위도 변경하지 않는다.
- SimV3._attack_step에서 fire_due가 예약 성공 후 반환한 실제 shot만 launch 이벤트. _telegraphs의 모든 미래 volley를 현재 발사처럼 복제하지 않는다.
- state consumption은 같은 프레임 복수 physics ticks가 처리되어도 event_seq 순대로 한 번. draw() 함수 안에서 drain/상태 변경/입자 신규 생성 금지. 렌더러가 UI 갱신 때 여러 번 _prepare_frame을 호출해도 중복 없음.
- journal 오버플로우 시 핵심 결과는 authoritative 상태/숫자 집계가 이미 반영되도록 설계. P2 장식 발행을 고정 cap에서 축소하며 죽음/실제 core/성 피해의 의미를 버리지 않는다. headless/guide에서 필요 없는 cosmetic state 생성과 atlas load를 끌 수 있어야 한다. 게임 RNG, reward RNG, save, simulation tick, attack schedule을 FX 랜덤과 분리: visual seed = hash(battle seed, generation, event_seq, fx_key), 통계용 RNG와 공유 금지.

### 8.3 수명

- clear/start/start_v3/retry/new stage/defeat/abort: persistent FX/이벤트/트레일/잔해/숫자/observer 모두 초기화, 새 generation; 기존 unit id/ball id 재사용에서 이전 FX 부착 금지.
- normal→boss: 살아있는 적의 상태/경고/탄을 정리하고 원래 player balls/fields 및 drops 유지 규칙 지킴. player.clear_target_marks()로 burn/contact가 제거되므로 화염 부착도 제거. 사망 잔해는 §6.
- UI 왕복/field preview mismatch/모달/일시정지: model.can_advance_battle 및 main._physics_process의 실제 진행 여부와 동일한 FX clock. phase6 tree→전투 복귀 시 월드 수명 유지, 읽기 전용 프레임으로 잔해/트레일/상태 정상 복원. 벽시계 차이로 갑자기 나이 들지 않음.
- 정산: CombatWorld.advance_battle에서 sim.now_tick은 더 이상 진행하지 않고 drops.advance()는 최대 90틱 진행할 수 있다. 표시 clock은 world의 승인된 combat/settlement tick 증가를 따라 별도 tick 누적(실제 model 진행 시만), 마지막 사망/도착 FX는 가능한 재생. 결과로 넘어갈 때 FX 때문에 정산 연장하지 않음.
- clear_dynamic 및 _exit_tree 기존 환경 연동 보존. UI renderer의 child가 없어져도 월드 객체에 프레임 임시 상태가 남아 있을 수 있고 다음 stage 새 generation에서 반드시 지워짐.

## 9. 픽셀 렌더링, 배치, 고밀도 성능

### 9.1 레이어(기존 camera 사용)

현 z: environment ground -2, shadows -1, CombatView z=1, wall/band z=2, overlay ≈3. 초기 구현: 기존 몬스터/몹 그림자 경계는 유지, FX 레이어는 부모 상대 z만 계산하지 말고 실제 world draw order 확인. 예시:
1) 지면 및 기존 shadow 뒤/위 (기존 유지)
2) 잔류 corpse/ground scorch, 지속 장판(low alpha) — 생존 적 아래, 벽/Band 아래
3) 살아있는 몬스터, 보호막/상태 외곽 및 주요 피격
4) world wall/castle와 관련 wall impact, 코인·하트
5) projectile trails(각 core 뒤) 및 실제 아군/적군 core, 공격 예고를 잔상 위로 일부 분리
6) 중요 실제 danger/적탄 outlines, 휘발성 spark/ring (코어를 덮지 않는 범위), damage labels, HUD/기존 boss bar(항상 최상위)

시각 상태는 nearest, 투명 png, antialias/glow 강제 적용 없음. 입자 좌표는 float 세계좌표로 계산하되 draw 시 camera projection의 logical viewport pixel grid에서 필요한 좌표만 반올림(고속 공의 실제 물리 좌표를 반올림 금지). 맵 크기별 world_size/zoom 때문에 화면 조각이 1px 미만으로 희미해지지 않게 작은 입자 및 core outline은 최소 화면 1px 정도 유지. 큰 world radius는 실제 hitbox 범위 그대로. 전장 경계(0..field_width, 0..wall_top) clip; wall 효과는 의도한 성 위치에 한정. UI 확대에 따라 게임 물리 폭이나 속도 변경 금지.

### 9.2 성능 설계 초기 예산(미측정, 구현 시 실제 값으로 캘리브레이션)

| 항목 | High 제안 | Medium | Low | 정책 |
|---|---:|---:|---:|---|
| 실제 공 및 적탄 core | 전부 | 전부 | 전부 | 판정이 있는 것 숨기지 않음 |
| 궤적 샘플(공/탄별) | 6~8 | 3~5 | 1~2 | ring buffer, 공간/시간 기준, 오래된 점부터 |
| 활성 단발 FX sprite 인스턴스 | 2,048 | 1,024 | 512 | atlas 묶음/레이어, 중요 event 우선 |
| 날리는 cosmetic particle | 12,000 | 6,000 | 2,500 | packed arrays, spark/dust 통합, 필요 시 tile batch |
| 정착 corpse 픽셀/블록 | 12,000 | 6,000 | 3,000 | chunk/cluster 병합, 먼저 오래된 것 |
| 동시에 렌더하는 피해 숫자 | 180 | 100 | 60 | §7 실제 피해 집계, 새 적/성/보스 보호 |
| 연출 갱신 | 핵심 60Hz, 장식 30~60Hz | 핵심60, 장식30 | 핵심60, 장식20~30 | 판정 60Hz 독립 |
| 표시 texture | 1~4 atlas page, 1024~2048px/page 시작 | 동일 | 동일 | palette/material/blend 최소화 |

정책: 반드시 High에서 화면이 풍성하게 보이게 디자인하고, 성능에 문제가 생기면 장식 수명/잔상 수/고정 pixel cluster부터 동적 조절. 코어·위험 예고·상태 의미는 생략 금지. 최대 수가 도달하면 새 이벤트용 우선순위/예산을 지정, 오래된 P2 eviction, 온라인 adaptive quality는 평균 프레임 1~2초 추세와 히스테리시스 적용. CPU Web 미지원 API/실시간 image texture 업데이트에 의존 금지. 저사양에서 실제 게임플레이 탄수 줄이는 LOD 금지. 본문 성능 수치들은 목표 및 starting budget이며 실측 PASS라고 주장하지 않는다.

권장 구현 우선순위:
- 기존 CanvasItem _draw로 atlas draw_texture_rect_region + PackedVector 배열(경량 trail/dust), 같은 atlas/material 연속 제출로 renderer batching 활용. _draw 루프에서 리소스 로드/새 노드/새 대형 객체 생성 금지.
- 동일 texture 반복이 병목이면 sprite atlas frame별 batch 또는 Compatibility 지원 MultiMeshInstance2D(quad + frame UV를 atlas shader/custom_data로 설정)로 측정 후 전환. 한 animation/explosion당 Node2D·GPU 파티클 노드 금지. 정착 조각은 tile/chunk별 캐시된 canvas item 또는 경량 packed arrays. 매 프레임 새 Texture2D 생성 금지.
- 다중 물리 ticks/프레임 누락에도 이벤트 소실 없고 한 프레임당 전체 combat.snapshot 반복 deep copy를 최소화. 일반 ui가 이미 조회하는 데이터 재사용. 적 수백 마리의 부착 화상은 id→현재 상태 및 시간으로 phase offset된 공용 atlas 프레임 1개; 개별 타이머 금지.
- 고밀도 실제 탄막의 물리 비용: V3 _advance_projectiles는 각 적탄에 대해 모든 player sweeps를 현재 순회, cap 증량 시 O(enemy_projectile×player_paths). 프로파일에서 실제 병목이면 player의 swept AABB들을 고정 32~64px uniform spatial grid(경계 EPS 포함)에 틱마다 1회 넣고 적탄 swept AABB로 후보만 조회. t0/t1의 동일 수식/최소 t/우선순위/정확 tie를 유지하고 stable id 순서. 필요 시 V3 _projectile_cost의 예약 비용 누적 관리(분열/취소/만료/clear에 맞게), 기존 whole-volley reservation 보존. 무조건 알고리즘 변경하지 말고 실제 부하에서 막힐 때만. FX는 headless 밸런스 러너에 불필요하면 기록 off.
- 낮은 숫자를 목표치에 맞추기 위해 생존 적을 제거하거나 attack admission을 우회하거나 물리 dt/tick speed를 바꾸지 않는다. Native/Web에서 프레임과 핵심 sim execution 분리.

## 10. 개발 단계(코드 변경 순서) — 구현 위주

### D1: 기준선 및 에셋(필수 준비)
- 현재 Git 및 AGENTS, 최신 명세/활성 selector 점검. 실물 전투 진입 확인. PixelFX pinned clone 및 필요한 대표 효과 8~12개부터 투명 시트 제작(적·아군탄, 타격, explosion, fire, freeze, knock, death dust, shield/heal 등). source manifest + runtime asset import, catalog와 renderer에 연결. 샘플 시트 보면서 palette/dummy 제거.
- 완료: 실제 CombatView에서 플레이어 기본/보조/전용 공 및 적탄의 픽셀 core와 trail 출력(원본 시각 fallback로 몰래 통과하지 않음), legacy keys 안전.

### D2: 사건 및 피해
- 최소 FX journal/state와 optional observer 연결. actual hit, bounce, launch, split/intercept, wall/melee, HP/shield, heal 이벤트 생성. 숫자 aggregation, 실제 위치. 공·적 탄막 및 스킬별 FX 순차 연결(§4.1 전부).
- 완료: 기존 제품 경로에서 플레이어가 실제 공격할 때 대량 spark와 실제 수치 표시. 적의 실제 wall damage와 표시 일치.

### D3: 넉백·사망·시체
- _on_hit의 고정 UP 제거 및 §5. 기존 knock 이동 함수 이용. Fx movement trail과 실제 결과 매핑.
- V2/V3 _kill tap + atlas sample 준비 + §6 dust/settling/잔해. drop 독립, boss/guard 포함. 화면 왕복/모달/전투 clear.
- 완료: 위/옆/대각/반사 방향에 맞춰 적이 실제로 밀리고 막힐 때 clip; 적이 픽셀 가루로 부서져 맵에 잔류, 후속 적이 통과. 사망 이벤트 한 번.

### D4: 상태와 전투 전체 표현
- 실제 burn/slow/stop, front/temporary barrier, buff/debuff/heal, fields/fire/ice, 적 telegraph/dash/phase, blockade/shield/reflection, 보상에 표현 적용. 모든 실제 타입과 기본 fallback 포함.
- 완료: 상태 적용·갱신·종료와 표시 일치. 가벽/새 status 규칙 재도입 없음.

### D5: 화면 전체 실제 탄막 후보 및 고밀도 연출
- §2.2 독립 profile/fixture에서 bullet limit 증가, 신규 data-driven pattern 실험 및 플레이어 공 density 테스트. 실제 공격/코어와 장식 각각 계측. 고밀도 fixture를 실제 BattleScreen과 --campaign-v3-data 경로에서 플레이할 수 있게 연결; 만약 test 전용 API가 필요하면 출시 경로에서 사용 금지.
- 기존 정의로 가능한 양부터 올리고, 이후 approved candidate에서 보스/일반 다중 발사/연사 때문에 요구되는 피해 예산과 횟수 차이를 표로 기록. 고밀도 화면이 안 나오면 장식만 과장하는 것으로 완료하지 않는다. 예산, batch, trail, 상태 집계 및 그에 맞는 탄막 구성을 조정. 코어 누락/위협 구별 불능 금지.
- 완료: 실제 다수 core + 이벤트 이펙트가 화면 여러 영역에서 동시 발생, 고밀도 후반 후보가 사용자에게 확인 가능한 실행 경로로 준비. 구체 밸런스와 기본 활성화가 필요한 경우 요청만 남기고 기존 default 이외는 건드리지 않음.

### D6: 필수 최소 실행 및 수정
- §11의 FX에 직접 필요한 검사로 구현 결과 확인. 실패면 원인 수정 후 변경된 부분만 재실행. 문서 중심 또는 많은 기존 회귀를 끝없이 돌리는 방식은 금지. 사용자 요청은 실행되는 결과 우선.
- README에 FX 실행/실험 candidate 경로(approval 상태)를 1개 섹션 추가할지 검토. 기존 사용자 파일 유지, 관련 소스/에셋만 변경. 별도 commit/push/deploy 승인 없이 하지 않음.

## 11. 필요 최소 검증 계획 (사용자 최우선: 구현)

문서 작성 세션은 실행하지 않음. 구현 세션에서 변경된 기능에 꼭 필요한 검사를 묶어 짧게 진행. 실제 엔진 경로와 version 확인, AGENTS 규약에 따라 종료 코드+오류/마커 확인. 검증만 하는 별도 대규모 장기 balance/전수 replay는 이번 기본 scope가 아님. 기존 러너 실행을 명령보다 먼저 조사하고 연관성이 높은 것만 선택한다.

| 최소 검증 | 사례/통과 기준 |
|---|---|
| M1: import/기동 | Godot 4.7.2 --version, --headless --path . --import, --headless --path . --quit-after 10. 에셋·스크립트·리소스 오류 0 |
| M2: 좁은 FX 통합 러너 | 동일 target direct hit 실제 HP 감소와 label 일치(저항/보호막/overkill 포함), burn tick/만료, 실제 death exactly once, coin/heal 지급 전후 동일, corpse expire/clear, side hit·대각·뒤쪽/차단·관통·반사 방향과 실제 rect 이동, 적탄 intercept vs wall damage. FX on/off 동일 입력·seed에서 simulation/HP/reward 동일(의도적 신규 넉백 방향은 별도 승인 테스트) |
| M3: 실제 한 판/대표 스킬 확인 | 기본공/보조포+burst/화염/얼음+knock 방향+사망 가루와 4~6초 정착을 눈으로 확인. 피격 숫자/보호막/상태/적 예고, 성 피해, 무한 갱신/중복 없음. pause/스킬트리 왕복 및 retry 한 번 |
| M4: 고밀도 실제 전투 | Stage 16 또는 실제 최대 맵의 격리 high density fixture로 고밀도 5~10초 관찰, core 양측 수/peak particle/corpse counts, frame ms/physics tick 비용, 화면 3장 정도 캡처. 1회 결과가 심하게 끊기거나 보이지 않는 경우 수정 후 짧게 재실행. 별도 장기 성능 검증 대신 실행 가능성 및 목표 밀도 근거를 남김 |
| M5: Web(변경 결과가 Web 배포되는 경우만) | 기존 generate_campaign.gd 및 Web preset으로 import/export, 브라우저 1회 실제 실행/콘솔/텍스처/탄막 화면 확인. 배포하지 않는 구현 사전 단계는 NOT_RUN으로 남기되 Web 영향 위험 기록 |
| M6: 탄막 실험의 게이트(실제 게임 수치 바꾼 경우만) | 원본과 동일 seed의 대표 일반/후반 보스 짧은 비교로 실제 발사/요격/피해/성 생존 차이 기록. default 밸런스 승인 전 full campaign acceptance를 주장하지 않음. 원본 데이터/기존 V2·save 영향 여부 점검 |

예시 명령(다음 세션에 실제 도구와 엔진 경로 확인 후 실행, 여기에 적힌 신규 파일 이름은 생성한 경우만 사용):
    godot --version
    godot --headless --path . --import
    godot --headless --path . --quit-after 10
    godot --headless --path . --script res://tests/pixel_fx_runner.gd
    godot --path . -- --campaign-v3-data=res://docs/arkanoid_campaign_v3.fx_density.candidate.json
    # 기존 관련 러너(좁게 필요한 경우) - res://tests/combat_integration_runner.gd,
    # res://tests/drop_economy_runner.gd, res://tests/campaign_v3_combat_fixture_runner.gd.
    # 인자/필요 fixture는 해당 소스 및 도구에서 확인 후 사용.

기존 tools/verify_campaign_v3_implementation.ps1 등은 종합 흐름이므로, 이번 FX 구현만을 위해 전체 16스테이지·480전·자연 플레이·밸런스 matrix 및 전체 guide record 재생성을 무조건 실행하지 않는다. 기존 V3 performance acceptance가 보류/waiver였다는 사실을 새 PASS로 바꾸지 않는다. 변경된 save/data/guide/export가 실제 대상일 때에만 관련 검사를 실행. 단, 실제 판정·피해·넉백 변경에는 좁은 회귀 검사가 반드시 필요하다. 실패 시 기능을 빼거나 기대값을 임의로 완화하지 않고 원인 수정 및 해당 검사 재실행.

## 12. 완료 기준 및 최종 전달

다음 세션 보고에는 각 P0/P1/P2 요구의 구현 여부와 실제 연결 위치(파일/함수)를 요약. 개발 중 우선순위는 P0→P1→P2이나 전체 FX 카탈로그 항목 누락 시 명시. 화면에 얼마나 채워지는지 실제 캡처 중심으로 확인.

- [ ] 플레이어 기본·보조·14종 전용 공·파생탄·잔상·충돌·반사·소멸 전부 PixelFX 톤으로 읽힌다.
- [ ] 적 근접·원거리·보스·요격·분열·예고와 실제 성 타격, 실제 공격량·보호막 수치가 보인다.
- [ ] 실제 공 입사 방향 넉백, 벽/대형/차단/stop/내성 및 실제 motion 동기화가 맞는다.
- [ ] 일반/정예/가드/보스 사망은 먼지 분해로 보이고 잔류 시체 흔적이 맵에서 일정 시간 유지된다. drops/사망/분열 중복 0.
- [ ] 화상·둔화·정지·방어·노출·가속·치유·장판·blockade·shield·phase effect가 실제 상태와 일치한다.
- [ ] 고밀도 탄막 실험에서 실제 core가 양쪽으로 다수 발생하고 화면 전역으로 퍼진다. 장식이 위험 core를 가리지 않고 성능 예산을 지킨다. 실제 탄막 수와 장식 수는 별도 보고.
- [ ] 게임 규칙 변경은 넉백 방향 외에 승인된 데이터만. 원본 candidate/저장/보상 기존 동작 유지. 별도 candidate는 미승인 수치와 활성화 상태를 명확히 표기.
- [ ] PixelFX source SHA/license/NOTICE/atlas provenance와 import metadata 확인, 외부 원본/미승인 font/자산 추가 배포 없음.
- [ ] 최소 검사 PASS/FAIL/NOT_RUN 및 발견/수정/재확인 결과를 실제 근거로 기록; 실패에 대한 남은 문제가 있으면 명시.

결과물: 구현 파일 목록과 실제 연결, PixelFX 에셋 목록/source SHA/license, high density 실행 경로 및 캡처, 적탄/아군 공/잔해 동시 수와 프레임 관찰, 최소 검증 로그 및 실패 수정, 남은 구체 밸런스 승인 항목. Git 커밋/푸시/배포는 승인한 경우만 별도 진행하며 정확한 SHA와 상태 보고.

## 13. 다음 세션에 붙여넣을 실행 요청

C:/GPT-Workspace/arkanoid/docs/ARKANOID_PIXEL_FX_DEVELOPMENT_SPEC.md 를 읽고 현재 main 소스/활성 V3와 비교해 D1~D6을 구현해. 화면을 꽉 채우는 실제 탄막과 PixelFX 시각 효과가 핵심이야. 공 입사방향 그대로 넉백을 처리하고 사망한 적은 픽셀 가루처럼 부서지고 일부가 지면에 일정 시간 남게 해. 모든 스킬·적 공격·피해 숫자·상태효과를 실제 이벤트에 연결하고 기존 피해/정산/맵/저장 규칙을 보호해. 기존 원본을 덮어쓰지 않는 고밀도 탄막 후보도 실제 플레이할 수 있게 구현하고, 정식 밸런스 수치 및 활성화 전에는 차이와 필요한 결정을 명시해. 검증은 꼭 필요한 M1~M4(해당 시 M5~M6)만 실행하고 실패한 부분을 수정해 재실행한 후 결과, 실제 게임 화면 및 남은 문제를 보고해. 문서만 추가하고 끝내지 말고 실제 게임에서 동작하도록 구현해.
