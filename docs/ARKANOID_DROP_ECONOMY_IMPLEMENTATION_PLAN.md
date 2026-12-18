# Arkanoid — 코인·하트 드롭 및 공 에셋 적용 구현 설계서 V1

- 작성일: 2026-12-15
- 기준: main / origin/main, HEAD `926a457` (Merge combat rework as canonical main), 분석 시작 시 clean.
- 상태: 구현 전 설계안. 수치와 경계 정책은 초기 제안이며 실제 플레이로 조정한다. 게임 코드, 원본 에셋, 저장 데이터, Git 커밋/배포는 이번 작업에서 변경하지 않는다.
- 엔진: Godot 4.7.2 Standard / GDScript / Compatibility, 60Hz 전투, 1024×576 논리 뷰포트. 기존 카메라/전장/스킬 노드 및 저장 계약 유지.

## 1. 목표와 비목표

1. 적을 처치한 실제 월드 좌표에서 코인과 확률적 하트가 생성되어 성벽 상단까지 떨어진다. 생성 시 잔액·HP를 지급하지 않고 도착 시 반영한다. 별도 줍기 입력이나 공 충돌 요구 없음.
2. 일반·강한 적은 기본적으로 코인 스프라이트 1개. 시각 개수와 실제 가치 분리. 보스와 코인 분수는 여러 개, 하트 강화는 실제 하트 개수를 보여준다.
3. Willosuna x1의 orb/coin/heart를 활용. 스킬 노드 색과 일치시키고 메인 공 2배, 보조포대 공 1배. 렌더러와 충돌 형상의 차이를 최소화한다.
4. 적 보상·하트 빈도·스킬 가격의 조정 가능한 기준값과 측정 절차 제공. 새로운 레벨/경험치/자동 해금 규칙, 스테이지 시간 변경, 전체 UI 아이콘 교체, 전체 전투 리밸런스는 범위 밖.

## 2. 소스 분석 및 연결 지점

| 현행 경로 | 확인된 동작 | 설계 변경 |
|---|---|---|
| scripts/world/legion_simulation.gd | _kill()이 emitted로 중복 방지 후 _deaths에 instance_id, parent_id, id, variant, size, stage, phase, cause 기록. drain_deaths() 제공. 좌표와 hp_hits 없음. 종료 시 적 제거 | 제거 직전에 center(), hp_hits, death_tick을 함께 복사. 단일 소비자에서 drain |
| scripts/world/combat_world.gd | Sim/Player 보유, step()에 플레이어 이동 연결, snapshot() 제공 | 전투 수명의 DropWorld 보유, step 후 이벤트 수집 및 낙하, 도착 배치 제공 |
| scripts/world/player_ball_world.gd | _add()가 radius/element/skill/generation을 보유하나 source는 보존하지 않음 | render_role/visual_key 명시, source 및 child 역할 전달, 기존 스킬별 피해/수명 유지 |
| scripts/session/phase6_model.gd | _coins=300, _hp=100. economy_rules()에서 coin_multiplier/fountain_chance/fountain_extra/heart_count 제공. credit_coins(), set_health()는 있으나 드롭 전용 회복 계약 없음 | 도착 배치에 대해 guarded apply_drop_rewards() 추가. HP/코인 소유권 유지. 기본공 직경 10, 보조공 10인 현행 요청 수정 |
| scripts/world/combat_view.gd | 적과 공을 월드 카메라에 그리며 플레이어 공은 draw_circle(), 종료 시 렌더 중단 | 텍스처 렌더, 낙하/도착 피드백, 승리 정산 중 드롭만 표시 |
| scripts/main.gd | model.tick → combat.step → 결과/월드 제거/체크포인트. pause 및 skill_tree에서 tick 정지 | 드롭 규칙 전달, 배치 지급, 승리 후 짧은 정산 단계, 결과·저장 순서 보장 |
| assets/ui/data/skill_definitions.gd, assets/i18n/ko.po | coin/heart/coinfountain 세 경제 노드의 효과 및 설명 | 기존 수치 유지, 필요 시 세부 설명에 하트 회복량·분수 가치 추가 |
| scripts/session/game_session.gd, scripts/persistence/schemas.gd | campaign_version=1; 코인 및 랭크 저장, 구매 가격 이력은 가격표에서 복원 | V1 가격 유지로 저장 스키마 변경 없음. 드롭 객체는 저장하지 않음 |
| tests/combat_balance_runner.gd, tests/combat_integration_runner.gd | no_drops 정책, S01 300코인 유지 assertion | 테스트를 새 요구사항으로 명시적으로 갱신. 기존 무드롭 비교 정책은 분석 fixture로만 보존 |

현행 노드 정의를 직접 집계하면 37개, 영구 강화 총 139랭크. README 및 과거 문서의 노드 수와 다르므로 현행 코드 우선. economy 대상은 coin, heart, coinfountain뿐이다. repair/emergency는 성 자체의 회복이며 하트 드롭 증가와 별도. 적 투사체, 적 회복, 방벽/방어력은 변경하지 않는다.

## 3. 에셋 검사 및 색상 결정

원본 경로: `C:/GPT-Workspace/pixel-cursors-icons-r4/x1/`. 실제 PNG 헤더, RGBA 픽셀 및 이미지 확인 완료. `docs/ui-design-system/SKILL_ICON_ART_DIRECTION.md` §3/5와 비교.

| 파일 | 원본 | 불투명 RGB | 처리 |
|---|---|---|---|
| orb.png | 7×7 | #181420(16px), #A064E6(20px), #F0EEF5(1px) | 보라 본체 재착색 필요. 외곽선 보존 |
| coin.png | 9×9 | #181420(20), #BE8C1E(12), #FAD246(25) | 변경 불필요. 금색 노드 및 COIN 토큰 일치 |
| heart.png | 9×8 | #181420(18), #DC3C46(26), #F0EEF5(1) | 변경 불필요. 하트 노드 팔레트 부분집합 일치 |

투명 픽셀/알파 유지. 전체 modulate로 외곽선을 같이 바꾸지 말고 RGB 매핑으로 변환한 소형 PNG 4종을 생성. 새 색 추가 금지. 하이라이트는 기존 한 픽셀 유지. 명암 및 픽셀 모티프는 노드 아트 디렉션 참조.

| 공 종류 | 본체 | 강조 | 원본 적용 크기 |
|---|---|---|---|
| 일반 메인/공통/물리/치명타/관통 | #F0EEF5 | #F0EEF5 (필요 시 노드 음영 #9997A2로 본체 조정) | x2 = 14×14 |
| 보조포대(aux_0..3) | #F0EEF5 | #F0EEF5 | x1 = 7×7 |
| 화염(fire, firefrag, fire_child, field) | #F59632 | #FAD246 | 메인 x2, 파편은 기존 직경 기준 |
| 냉기(ice, frost, icicle, icicle_child) | #468CE6 | #5ADCF0 | 메인 x2, 고드름 자식 기존 8px |
| 폭발(bomb, chainbomb) | #F59632 | #FAD246 | 메인 x2, 충돌 영역은 기존 효과 |

물리/공통은 흰 공을 기준으로 하고 폭발만 노드의 주황을 사용한다. 화염과 폭발은 같은 팔레트라도 기존 화상·폭발 효과로 구분한다. 별도 밝은 효과 추가는 QA 후 결정. 적 투사체의 draw_circle 및 색은 이번 범위 밖.

### 3.1 크기 및 판정

- 요청된 '약 16/8px'는 x1 실제 7px이므로 정수 배율 14/7 월드 px를 우선한다. 원하면 16/8 정사각 투명 캔버스에 중심 배치하되 비율 확대/보간 금지. 기본공 collision diameter=14, 보조포대 diameter=7로 맞춘다(현행 둘 다 10). 일반 메인 액티브 기존 16→14. 크기 스킬(size)은 기존 scalar(28+5 성장) 유지, collision diameter대로 가장 가까운 표시 크기 사용. 기존 frag/firefrag 직경6, split 자식 부모 반경, icicle 자식8은 기존 효과/판정을 유지하며 orb 표현만 적용. aux와 스킬 자식은 다른 역할이다.
- 코인/하트는 x1 9×9/9×8 월드 px, 고밀도·후반 카메라에서도 식별이 어려우면 드롭만 x2로 조정 후보. 보스는 크기가 아닌 개수로 강조.
- 카메라 실제 배율은 spring≈1, summer≈0.8, autumn≈0.665, winter≈0.5. 따라서 메인공 화면 표시 약 14/11/9/7px, 보조공 약 7/6/5/3.5px. 이번 기본은 월드 크기 기준이며 모든 계절에서 화면 16/8 고정이 아니다. 충돌과 시각이 어긋나는 화면 고정 크기는 미채택. winter 식별성은 native/web QA에서 필수 확인하고 필요하면 물리/표시 동기 재검토.
- Nearest, mipmap/linear/AA/blur 금지. draw_texture_rect 중심 배치, 위치만 픽셀 정렬할 수 있으나 물리 좌표를 반올림하지 않는다. 렌더러에서 매 프레임 이미지 생성/로드 금지.
- 도입 위치 제안: `assets/world/drops/` (coin/heart PNG), `assets/world/balls/` (가공 orb PNG), SOURCE.md(원본 경로, 작성자 Willosuna, 라이선스, 변환 매핑 및 기록). 원본 팩/x4/rpgmaker 전체 반입 금지. LICENSE.txt는 게임 사용·변형 허용, 이미지 파일 자체를 에셋 팩/라이브러리/컬렉션으로 재배포 금지. 공개 repo에 필요한 최소 리소스만 포함 가능한지 라이선스 검토 후 반영하고, 불확실하면 기존 local/ 관례 및 export 전용 패키징 검토. 절대경로 런타임 의존 금지.

## 4. 드롭 경제 V1 초기값

### 4.1 코인 기본 가치

적별 49개 수동 가격표를 만들지 않고 EnemyVariant.calculate()의 기존 hp_hits(기준 타격 횟수)를 사용. 실제 HP/현재 HP/버프나 피해 원인으로 가격이 바뀌지 않도록 한다.

| variant | 기본 가치 | 기본 시각 수량 |
|---|---:|---:|
| N 일반 | hp_hits(1~5) | 1 |
| E 정예 | ST04~07=10, ST08~12=14, ST13~16=20 | 1 |
| S 분열 부모 | 2 | 1 |
| C 분열 자식 | 1 | 1 |
| B ST08 | 60 | 12 |
| B ST12 | 112 | 16 |
| B ST16 | 180 | 20 |

분열 부모와 각 자식의 실제 사망마다 보상(총 기본 4코인). 생성 실패/시간 종료로 사라진 자식은 보상 없음. 살아 있는 적의 despawn, 대기열 만료, 전장 전환, 오류 제거는 죽음이 아니므로 드롭 없음. 보스 페이즈 전환도 사망이 아님. 기존 보스 등장 스테이지/승리 조건은 변경하지 않는다.

### 4.2 코인 강화 및 분수

현행 coin 랭크 0~5 → 가치 배율 1.0/1.1/1.2/1.3/1.4/1.5. 시각 개수 변화 없이 가치에만 적용.
coinfountain 랭크 0~5 → 처치당 발동 확률 0/6/12/18/24/30%, 발동 시 기본 시각 코인 +2개. 패시브 랭크만 적용. 분수 소유 자체가 매번 3개를 의미하지 않고 발동한 처치에서 실제 3개를 보인다. 보스는 14/18/22개.

수식(초기안):
- 기본 가치 V, 기본 시각 수량 N, fountain 성공 F∈{0,1}, 추가 개수 E=2.
- 추가 코인 1개 가치 U=V/N. 일반은 V, 보스는 5/7/9(보스의 기본 스프라이트 1개 평균 가치).
- 총 시각 수량 n=N+E×F.
- 총 실수 가치 x=(V+E×F×U)×(1+0.1×coin_rank).
- 실제 정수 지급액 T=floor(x)+Bernoulli(frac(x)); 고정소수점 10분율로 계산해 부동소수점 오차 방지. 사망당 한 번만 확률적 반올림, 정수 잔액 저장 유지.
- T를 n개 스프라이트에 q=T div n, r=T mod n으로 배분(q+1을 r개, 나머지 q). 모든 토큰 가치≥1, 합계 T 정확. 각 토큰 도착 시 배정 가치만 지급.
- 각 RNG는 전투 seed/stage/instance_id 및 stream salt(heart/fountain/rounding/visual)를 사용하고 독립적으로 샘플링. 게임 룰 RNG가 적 스폰이나 시각 RNG의 호출 횟수에 영향을 받지 않게 한다. 테스트에서는 roll 주입 또는 고정 seed.

| 예시 | coin rank | 분수 | 눈에 보이는 수량 | 실제 코인 |
|---|---:|---|---:|---:|
| 약한 N, V=1 | 0 | 미발동 | 1 | 1 |
| 중장 N, V=5 | 0 | 미발동 | 1 | 5 |
| ST04 정예, V=10 | 0 | 미발동 | 1 | 10 |
| ST04 정예 | 5 | 발동 | 3 | 45 |
| ST08 보스 | 0 | 미발동 | 12 | 60 |
| ST08 보스 | 5 | 발동 | 14 | 105 |
| 약한 N | 1 | 미발동 | 1 | 1(90%) 또는 2(10%) |

일반/정예의 최대 기대 배율은 1.5×(1+2×0.30)=2.4. 보스 분수는 보스 전체 가치가 3배가 되지 않도록 2개분만 추가.

### 4.3 하트

하트는 코인과 독립 확률로 같은 처치에서 동시 생성 가능. 항상 성의 현재 HP와 무관하게 발동(풀 HP여도 시각 피드백 유지).

| 적 종류 | 하트 드롭 확률 | 성공 시 개수 |
|---|---:|---:|
| N 일반 / S 부모 | 5% | 1+heart_rank |
| E 정예 | 10% | 1+heart_rank |
| C 분열 자식 | 3% | 1+heart_rank |
| B 보스 | 100% | 3+heart_rank |

각 하트는 성 HP +2(고정). heart 랭크 0~5는 일반 성공 시 1~6개를 실제로 보여준다. 보스는 3~8개. 확률·회복량에는 영향을 주지 않는다. max_hp 이상은 버림, 초과 회복을 방어막/코인으로 전환하지 않음. 성 파괴 후 회복/부활 없음. 하트 성공 시 그룹 전체를 적 위치에서 분산 낙하. 풀 HP에서는 도착 소멸만 표시하고 +0 팝업 생략.
- 일반 100킬 기대 회복: 랭크0 10HP, 랭크5 60HP(회복 상한 적용 전).
- 정예 100킬 기대 20/120HP. 보스 1킬 6~16HP.
- ST01 기존 파일의 49킬을 모두 일반로 가정하면 기대 2.45번, 4.9HP(랭크0) 또는 29.4HP(랭크5). 이는 새 전투 성적이 아니라 조건부 기대값이다.
- 5%는 20킬당 1회 평균이지 20킬마다 보장 아님. 49킬에서 일반 하트 0회 확률 약 8.1%. 초기에는 pity/강제 드롭 미도입. 무득 체감이 문제면 실제 로그를 보고 확률 조정.

## 5. 낙하 시각·월드 상태

DropWorld (RefCounted, scripts/world/drop_world.gd)와 초기 밸런스 상수 모듈 (scripts/world/drop_rules.gd 또는 기존 데이터 패턴에 맞는 단일 파일). 월드 스프라이트는 데이터에서 그리며 UI 전역 singleton이나 개별 물리 body가 필요하지 않다.

- spawn: 적 사망 시 u.center() 저장. 적이 이미 사라진 뒤 좌표를 조회하지 않는다. 토큰마다 id, death_id, kind, amount, spawn_tick, delay_ticks, start_pos, target_pos, duration_ticks, position 및 상태를 보유. 다수 코인/하트는 중심 좌우로 부채꼴 분산, 보스 2~3묶음으로 최대 0.25초(15틱) 지연. 하트와 코인 시각적 겹침 최소화.
- trajectory: y 증가가 성 방향(+Y). 목표는 field_width 안에 clamp된 x와 wall_top - sprite_height/2(하단이 성벽에 접촉). 실제 위치가 이동하는 낙하; HUD로 바로 날아가거나 처치 즉시 카운터만 증가시키지 않는다. 시작과 도착 위치는 저장하고 elapsed normalized t로 계산. 첫 0.10초 안팎의 작은 튀어오름(최대 8px) 후 가속 낙하, x는 +/- 12px(보스 +/- 32px) 이내로 분산. 중간 y는 필드 상단 밖으로 나가지 않게 clamp.
- duration_seconds=clamp(0.35+distance_to_wall/900, 0.45, 1.25). 60Hz 정수 ticks ceil. 좌표에 따라 약 0.45~1.25초, 최대 지연 포함 1.50초. 최후 거리까지 실제 착지하도록 끝점 보정. 매 프레임 delta에 의존하는 별도 tween 보상 로직 금지. 일시정지/스킬트리/호환되지 않는 카메라 전환 시 전투와 함께 멈춤.
- coin/heart는 적, 공, 보호막, 가벽과 충돌하지 않고 통과. 적 공격/탄환과 구분해 레이어에 배치. 보스/분수 발동은 여러 개의 실물 스프라이트로 표현하며 숫자만 보여주는 대체 금지.
- draw order: 배경/장판 → 적 → 드롭 → 플레이어 공·적 탄 → 기존 HUD. 가시 범위 내에 render. 착지 시 짧은 0.15~0.25초 작은 밝기/소멸 피드백. 고액 또는 보스는 성벽 도착 위치에 합산 +N 팝업(0.5초) 제안, 하트는 실제 회복량 표시. 동일 0.1초 구간에 팝업 합산, 팝업에 보상 권한 없음. 사운드는 현행 에셋 확인 전 추가하지 않는다.
- 최대 화면 부하 목표: 동시 256 드롭까지 정상 렌더, 512 이상 시 프로파일링. 임의로 드롭 삭제하거나 정상 상황에서 다수 스프라이트를 한 개로 압축하지 않음. 성능 병목 시 snapshot/배치/텍스처 드로우부터 최적화. 보상 데이터는 렌더 비용과 분리되어 손실 없음.

## 6. 데이터 흐름 / 생명주기

```text
Sim.hit()/DOT/AOE → _kill() (emitted; 좌표/스탯 복사)
 → Sim.drain_deaths() [CombatWorld 단일 소비자]
 → DropRules.roll(death, economy_rules, seed)
 → DropWorld.spawn(tokens) → 60Hz step → arrivals
 → main/apply_drop_rewards(coins, healing) → Phase6Model → UI changed
 → 종료 정산 완료 → 결과 및 campaign checkpoint
```

- main은 매 유효 틱에 model.tick 후 economy_rules() snapshot을 CombatWorld에 전달. 죽음 틱의 강화 수치로 보상 고정; 낙하 도중 스킬을 환불/강화해도 기존 amount 변경 없음. World.step 호출 계약은 기존 테스트 호환을 위해 명시적 선택 인자 또는 configure 형태로 확장하고 모든 호출자 검토. 테스트에서 legacy no-drop 모드가 필요하면 프로덕션 경로와 구분.
- CombatWorld.step()의 sim.step 반환 직후 drain_deaths(); sim._finish()가 _release()해도 _deaths는 clear()까지 유지되므로 최종 tick 사망을 반드시 처리. 사망 큐는 한 번만 비우고 death_id 중복 방지는 원천 emitted 및 안정적인 토큰 ID 기반. 드롭 도착을 큐에 유지하고 성공 승인 후 제거(재시도 시 이중 지급 금지). 렌더러/게임 세션 모델에서 drain 호출 금지.
- apply_drop_rewards(coins:int, heal:float) 신규 모델 명령: active/interactive/mode 및 _publishing/_requesting 검증, nonnegative/finite/INT32_MAX 검증, HP>0, clamp 회복. 동일 tick의 다수 도착은 합산하고 실제 변경 시 1회 publish. 실패 시 상태 부분 수정 금지; 예외를 로그/검사 오류로 노출. credit_coins/set_health의 기존 테스트 계약은 불필요하게 제거하지 않는다. HUD 잔액·HP는 기존 snapshot/changed로 갱신. 비용 표시는 기존 model.price() 사용.
- 일반 tick 순서: model.tick → combat.step(적 이동/공격/피해 포함) → 사망 수집 → 낙하/도착 → 지급 → 상태·결과 판단. 같은 tick에 성 HP가 0이 되면 패배 우선. 회복으로 이미 끝난 전투를 뒤집지 않는다. 첫 생성 tick에는 elapsed 0 표시, 바로 착지하지 않음.
- 승리: sim.outcome=="survived"이고 HP>0이면 전투 입력/발사/적 공격/수리/쿨다운/스테이지 타이머를 동결한 SETTLING 상태로 진입. sim.step은 재호출하지 않고 별도 고정 tick으로 DropWorld만 진행(최대 90틱), 실제로 떨어지는 마지막 드롭까지 지급 후 model.set_combat_status(...true), _stop_combat(), _show_stage_result(), 체크포인트. 정산 중 HUD·업그레이드/스킬트리 전환/스테이지 시작/저장 요청의 동작을 명시적으로 제한; pause는 정산도 멈춤. model의 일반 전투 명령은 봉쇄하고 reward settlement 전용 허용 경로만 열기. CombatView._draw의 sim.ended early return은 승리 정산을 위해 분리. 빈 큐면 즉시 결과. 최대 시간 경과 시에도 미지급 존재하면 오류(정상적으로 버리지 않음).
- 패배: 이미 착지해 지급된 코인은 현행 재도전 성장 정책과 동일하게 보존. 패배 순간 미도착 토큰은 소멸하고 지급/회복 없음(같은 tick의 lethal damage 우선). 오류/abort 역시 자동 정산 보상 금지. 재도전 새 world에서 ID 및 드롭 초기화. 재도전 코인 파밍 가능성은 별도 경제 분석 지표; 이번 설계에서는 페널티 추가 안 함.
- 일반 스킬트리 왕복은 같은 CombatWorld를 유지하므로 드롭/남은 시간도 보존. 체크포인트는 원래 영구 성장/코인만 저장. 새 스테이지/새 게임/메뉴 종료/실제 월드 해제는 드롭도 해제. 저장된 잔액에 도착한 금액만 포함. 기존 campaign retry/v1 경로를 회귀 검증.

## 7. 스킬 가격 및 경제 기준

가격은 V1에서 새 재화와 먼저 결합해 실제 수입을 확보할 수 있도록 기존 `price(id, level)=20+5×(skill_stage-1)+15×level` 유지. level은 현재 보유 영구 랭크 또는 현재 전투 bonus(0부터). skill_stage는 노드 정의의 계층이며 전투 ST01~16과 다름. 시작 자금 300 유지. 이 값은 새로 추정한 최적값이 아니라 현행 호환 기준을 명시적으로 선택한 초기값이다.

| 스킬 노드 계층 | R1 또는 +1 | R2 또는 +2 | R3 또는 +3 | R4 | R5 |
|---:|---:|---:|---:|---:|---:|
| 1 | 20 | 35 | 50 | 65 | 80 |
| 2 | 25 | 40 | 55 | 70 | 85 |
| 3 | 30 | 45 | 60 | 75 | 90 |
| 4 | 35 | 50 | 65 | 80 | 95 |
| 5 | 40 | 55 | 70 | 85 | 100 |
| 6 | 45 | 60 | 75 | 90 | 105 |

각 노드 max/extra 상한을 따른다. coin/heart는 계층1 각 250코인 총합, fountain은 계층5 총 350코인. 모든 37노드의 139 영구 랭크를 단순 합산하면 7,585코인(선행/슬롯/전투 임시 강화 제외, 실제 빌드 목표 아님). 기존 구매 및 환불 기능, paid history 복원, 전투 임시강화 비용 동일 정책 유지. 가격 변경 시 기존 V1 저장은 과거 실제 지불액 대신 새로운 가격으로 이력을 복원하게 되는 결함이 생길 수 있으므로, 후속 가격 조정은 가격 정책 버전 또는 실제 paid history 저장·마이그레이션을 함께 설계해야 함.

### 7.1 기초 자료 및 예상 수입

- 실제 기존 로그(새 드롭 미적용): `build/combat_rework/20261215_094311_919/combat_integration.log`의 ST01 무강화 center aim seed1234 49킬/108입장/594 예정, 180초 생존, HP37.216. `balance_s02.log`는 ST02 동일 노드0/seed1234 39킬/162입장, 약132초 패배. 과거 로그이며 이번 재실행 아님. 신규 공 직경/하트/코인으로 결과 달라질 수 있음.
- stage_enemy_profile.gd의 각 phase requests×unit_specs(특수 편성 1회 교체)에서 집계한 예정 적 수(분열 자식 제외): ST01 594, 02 988, 03 1080, 04 1467, 05 3006, 06 2748, 07 2863, 08 2977, 09 4230, 10 4193, 11 4070, 12 4095, 13 7725, 14 7529, 15 7743, 16 7511. 이는 실제 입장/처치 수가 아님. 가격 결정에 전량 처치를 가정하지 않는다.
- ST01 약한 적 49킬, base 1~2라고 가정하면 49~98코인. 실제 적 구성/치명타/스킬 사용에 따라 달라짐. 초기 자금 300이 있어 첫 전투부터 여러 랭크를 구매할 수 있으며 (300+49~98) 중 후속 1~3개 저계층/고랭크 구매 여지가 있음. 단 UI에서 언제 구매 가능한지는 기존 전환 규칙에 따름.
- 비교 시나리오(실측 아닌 조건부 계산):

| 가정 | 코인 노드0/분수0 | coin3/분수2 기대(배율 1.3×1.24=1.612) | coin5/분수5 기대 |
|---|---:|---:|---:|
| 50킬, 평균 V=1.5 | 75 | 120.9 | 180 |
| 150킬, 평균 V=2 | 300 | 483.6 | 720 |
| 300킬, 평균 V=3 | 900 | 1450.8 | 2160 |
| 600킬, 평균 V=4 | 2400 | 3868.8 | 5760 |

일반/정예만 포함, 보스 보상 별도, 미도착 패배 손실 제외. 초반 수입 부족과 후반 수입 급증이 동시에 가능한 구조. 최대 성장의 코인 기대 배율은 2.4이므로 투자 회수 및 후반 인플레이션을 실제 테스트로 점검한다. coin R1(20) 비용 회수에 기본 가치 누계 200 필요, heart R1(20)은 회복 기대 2배, fountain R1(40)은 일반 코인 기대 +12%로 기본 가치 누계 약333 필요(다른 배율 무시).

### 7.2 튜닝 기준(출시 기준 아님)

초기 설계 목표: ST01~04에서 보통 생존 플레이가 전투당 의미 있는 영구 구매 1~3회, ST05~12는 2~5회, ST13~16은 특화 상위 노드/추가 강화에 여유가 있으나 전 노드 무제한 구매가 상시 가능하지 않게. 먼저 실제 전투 수입 분포를 측정하고 필요 시 V/가격 중 한 축씩 조정. 단일 seed/고정 조준 결과를 일반 사용자 평균으로 사용하지 않는다.
- 16ST×3 seeds 이상, 무강화/합법 성장/공격·방어·경제 특화 및 전투 임시강화 구매 정책. 수입 중앙값/p10/p90, 처치/입장/드롭 생성·수집·미도착·소멸, 코인/hr, 지출/보유, 구매 횟수, 회복 생성/실효/초과, 사망/재도전, 보스 보상 비중, FPS/프레임 타임을 기록.
- 비교 후보: 일반 하트 3/5/8%, 하트 1/2/3HP, 정예 가치 단계 ±20%, 보스 수익 ±20%. 가격의 후반 인상은 실제 수입이 과다할 때만 검토. 무리하게 적 수·피해·드롭·가격을 한꺼번에 변경하지 않는다.

## 8. 구현 순서 및 검증

| 단계 | 작업 | 완료 기준 |
|---|---|---|
| 1 | 에셋 권리 및 3종 PNG 적용, orb 재착색, source/child 태그, ball 직경 변경 | 실제 참조/Nearest 확인, 크기·충돌·계열 색 QA |
| 2 | 사망 payload 확장, DropRules 정수값/확률/시각 분배, 고정 seed | 사망 원인별 동일 보상, 중복/확률/합계 검증 |
| 3 | DropWorld 궤적, snapshot, CombatView 렌더 | 월드 시작점/벽 도착점, 코인 1/3/보스 다수, 하트 1~6 실제 표시 |
| 4 | Phase6Model 도착 배치, main 정산/패배/전환, HUD 갱신 | 착지 전 미지급, 정확한 합계·회복·상한, 최종 저장 반영 |
| 5 | 테스트/밸런스 runner 확장, 문서/번역 동기 | 회귀, 16ST 분석, Native/Web QA 및 수정→재실행 |

테스트 계획:
- 새 `tests/drop_economy_runner.gd`: N 1~5, E 시즌 경계, S/C/B, 코인·하트 랭크0/5, 분수 forced true/false, fractional rounding, 독립 RNG, 10만 회 고정 seed 통계(확률 오차 0.5%p 이내), 이벤트마다 토큰 가치 합 일치.
- 사망: 기본/화상/장판/AOE/파편/관통/분열/보스 최종 타격, 중복 hit, 보스 페이즈 변경, 만료, 적 제거, 같은 tick 다중 사망. 좌표와 값이 원래 죽은 적에서 나온다. 실제 생성 토큰은 1 또는 3; 보스 12/16/20 또는 +2; heart_count 1~6, boss 3~8.
- 시간: 60Hz 정확, pause 및 tree 왕복, 화면/카메라 바꿈, 드롭의 x clamp/y 착지, 같은 tick 도착 배치, 코인 잔액 한도/NaN/HP 초과·0HP, 풀 HP, 동일 토큰 이중 소비 방지. 결과 전 마지막 드롭, lethal 동시 도착, 저장 실패·재도전·신규 세션 초기화.
- 기존 foundation/phase6 model/legion runtime/enemy catalog/combat integration runner, 공 sweep 및 skill damage/size/frag/split 회귀. 기존 _full_s01의 "300 no drop" assertion은 초기 300+실제 지급액-지출로 교체하고 별도 노드0 정책 테스트 유지. 가격/환불/legacy retired wall 환불 수치는 변경 없음.
- Native 캡처: spring/winter 각 14/7 월드 px와 카메라 화면 크기, 흰/화염/냉기/폭발 식별, 적/공/하트/코인 겹침, 보스+분수, 하트 최대 6, 승리 정산 UI. Web 동일 및 콘솔 오류 확인. 새 PNG의 원본 색/alpha/Nearest 검사.
- 기존 README 절차에 따라 .\tools\verify.ps1 -Godot <4.7.2 console 경로> -Export, 기존 runner 및 새 runner를 실행. godot --headless --path . --script res://tests/drop_economy_runner.gd; 기존 combat_integration_runner.gd; native UI runner 및 node tools/web_qa.mjs. 로그의 종료 코드/성공 마커/경고 확인, 실패 원인 수정 후 재실행. 새 테스트를 미리 통과한 것으로 간주하지 않는다.

## 9. 이번 설계의 결정 및 남은 위험

- 사용자 지정이 없는 수량·확률·가치·회복량·낙하 속도·정산/패배 규칙은 본 문서에서 초기 후보로 결정. 특히 가격표는 기존 유지, 14/7은 원본 정수배, 보조포대와 스킬 파편 구분, 보스 3곳(ST08/12/16)만 다수 기본 드롭, 하트 풀HP에도 낙하, 패배 미도착 보상 소멸을 채택.
- 노드 가격 최적성, 모든 계절 화면의 픽셀 가독성, 실제 플레이 진행 속도, 동시 드롭 비용, 공개 소스 재배포 권리의 구체적 범위는 구현/실행/권리 검토가 필요.
- 분석: 소스/PNG/팔레트/기존 로그 확인 PASS. 새 룰 구현/테스트/Import/Export/Native/Web/실제 플레이/가격 튜닝 NOT_RUN(설계 단계). 이번에는 문서만 추가, 별도 명령 실행/커밋/push 없음.
