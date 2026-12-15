# Castle Arkanoid — combat-rework 세션 인수인계

작성 기준: 2026-12-15. 이 문서는 몬스터 설계 세션의 인수인계이며 구현 완료 보고가 아니다.

## 1. 작업 위치 및 Git 관계

- 저장소: C:\GPT-Workspace\arkanoid
- 작업 브랜치: feature/combat-rework
- HEAD: ca5c4bb — Make battlefield layout and camera changes atomic
- main / origin/main: a006df0 — Save Arkanoid balance and fun simulation checkpoint (66.7%; tuning pending)
- restore-ca5c4bb: ca5c4bb
- main의 Git 로그에 ca5c4bb가 포함됨을 확인. 그 이후 main에 아래 7개 커밋이 존재한다(오래된 순서).
  1. 664541d — Implement Legion V2.1 campaign and validate native and Web integration
  2. 3a8903d — Implement Legion tactics and telemetry, track 134 requirements; current changes unverified, S16 entry and platform acceptance open
  3. c22a7ce — Complete Legion V2.1 functional fixes and natural combat verification
  4. 3631840 — Track original monster atlas for private project source
  5. 639303c — Add reusable Legion balance lab and measured baseline; tuning pending
  6. 6c3104c — Add fast balance simulator and adaptive validation tools; tuning pending
  7. a006df0 — Save Arkanoid balance and fun simulation checkpoint (66.7%; tuning pending)
- feature/combat-rework는 위 7개 커밋을 병합하지 않은 독립 재설계 작업 출발점이다. 현재 main을 향후 사용하지 않을 수 있다는 사용자 방침이 있으나 main 폐기/삭제/강제 변경이 결정된 것은 아니다.
- 이 세션에서는 지정 문서를 읽기 위해 일시적으로 main을 체크아웃하고 원래 feature/combat-rework로 복귀했다. main, origin/main, restore 브랜치 내용/커밋은 변경하지 않았다. merge/rebase/cherry-pick/commit/push/fetch/pull은 수행하지 않았다. 원격 main은 로컬 원격 추적 ref의 값이며 최신 원격 네트워크 상태를 별도 확인하지 않았다.

## 2. 다음 세션에서 읽을 문서

### 현재 작업 브랜치의 구현 기준 문서(우선)

C:\GPT-Workspace\arkanoid\docs\ARKANOID_MONSTER_LEGION_COMBAT_REWORK_V1.md

- 53,113자, §1~17, 저장 후 재읽기 일치 확인.
- §1~9: 몬스터 카탈로그, 전장·점유율, 성장 참조 및 HP, 9대형, 소부대, 16 ST/80구간 출현 일정.
- §10~17: 적 데이터 계약, 모든 병종의 상세 공격·피격·이동·상태이상·지원·변형·투사체·대형 생성, 스테이지/구간별 실제 스탯 전개표.
- 문서 내부 상충 시 §10~17 우선. 기존 main의 몬스터 수치/스폰 기대값보다 새 재기획서가 feature의 적 설계 기준이다. 새 문서는 최초 구현 기준이며 출시 밸런스 확정값이 아니다.

### main에서만 참조한 원본

- C:\GPT-Workspace\arkanoid\docs\ARKANOID_STAGE_LEGION_DESIGN_V2_1.md
- C:\GPT-Workspace\arkanoid\docs\ARKANOID_STAGE_LEGION_DEVELOPMENT_SPEC_V2_1.md

위 두 파일은 feature/combat-rework의 현재 HEAD에서 존재하지 않아 main에서 읽었다. 다른 세션에서 필요할 때 브랜치를 바꾸지 않고 아래처럼 지정 파일만 조회하는 것이 안전하다.

```powershell
git show main:docs/ARKANOID_STAGE_LEGION_DESIGN_V2_1.md
git show main:docs/ARKANOID_STAGE_LEGION_DEVELOPMENT_SPEC_V2_1.md
```

원본 몬스터 에셋(읽기 전용):
C:\GPT-Workspace\castle-arkanoid\demo\DarkMonsterPack\DarkMonsterPack\
- 224×224 7×7 spritesheet.png, sprites/sprite1.png~sprite49.png 목록 확인.
- 원본 카탈로그 이름과 정확한 셀/개별 PNG 매핑은 미검증. 행 우선 좌표는 대조 후보일 뿐이다.

사용자가 이번 설계 세션에서 지정한 참조 범위는 위 두 기획서와 원본 에셋뿐이었다. 다른 main 문서나 코드, 스킬 실제 수치 파일, 경제 파일, 예전 데모는 열지 않았다. 다음 작업에서 추가 파일이 필요한 경우 해당 작업의 사용자 지시 범위를 따른다. 기존 문서를 새 브랜치로 복사하거나 main 구현 전체를 이식하지 않는다.

## 3. 사용자 확정 설계 및 이번 설계의 산출물

- 전체 49종, 16 ST, 80 출현 구간, 총 전투 시간 157분. 기존 9개 대형 M/W/V/L/R/H/G/X/Z 및 원문 80구간 진형을 유지.
- 적은 여러 행과 소부대가 구성된 군단으로 동시에 등장한다. 한 줄씩 시간차 생성하지 않는다. 모든 대형에 소부대 사이 세로 통로, 군단 사이 가로 통로가 있어 공이 측면/후방에도 들어갈 수 있어야 한다.
- 점유율 분모는 성벽을 제외한 전체 전투 영역(front_field, y=[0,wall_top)). 발사 안전영역 64px도 분모에 포함하되 적은 진입할 수 없다. 빈 통로는 점유 면적에 포함하지 않는다.
- S05 이후 진행시간 2/3 시점 전투 영역 점유율 약 2/3. S05 04:00 507/760칸, S16 10:00 1323/1984칸 목표.
- 기본 진격 속도와 요청 간격: S05 10.105 월드 px/s, 19초; S16 5.818 월드 px/s, 33초. 다른 ST는 본문 §6/11 참조. 실제 전투 결과가 아닌 잔존율 25% 시험 가정의 산술 역산.
- 약병 한 방, 중장 4~5방, 정예/분열/보스 별도. S01 참조 기본공 피해 10(노드0 가정), S05 T2 19/39 노드·24랭크·기본공 피해 12, S16 T7 36/39 노드·122랭크·기본공 피해 15. 성장 스냅샷은 경제/실제 습득 보장값 아님.
- S08 보스 ID24 1300 HP, S12 ID37 1764 HP(물리 저항), S16 ID49 4800 HP. 정면 기본공 환산 100/180/320회. 모든 보스는 군단 호위와 등장.
- 316 군단 요청 시점, 특수 대체 편성 15개. 335개 병종/구간/변형 스탯 조합 전개(중복 포함). 실제 HP/고유막/공격/개인 기동 수치는 §17.
- 상세 계약: 공격 예고·주기, 적탄 9종/요격, 피격·저항·방패·보호막, 회피/돌격, 지원 오라/회복, 상태이상, 분열/정예/보스, 사망 이벤트, 고정 틱 및 군단 생성/재편.
- 승리 조건은 원문대로 시간 종료 시 성 HP>0, 보스 처치 필수 아님. 숨은 플레이어 성장 기반 실시간 난이도 조절 금지.

## 4. 검증 상태 및 반드시 남겨야 할 미결 사항

PASS(정적):
- 49종 및 최초 ST 일치, 16 ST/80구간/157분, 원문 80대형 일치.
- 95개 기본/특수 편성의 명목 셀 배치 검사, 대형 개체 44개, 일반 슬롯 17,914개 할당. 슬롯 중복 및 예약 통로 침범 0.
- 335개 스탯 조합의 산식과 기본공 목표 명중 횟수 일치.
- 원본 파일 목록 및 시트 육안 확인, 새 문서 저장 및 재읽기 동일성 확인.

NOT_RUN:
- 실제 Godot 코드 구현, 실행/전투/물리 충돌/적탄 요격/AI/수명/성능, 실제 화면 점유율, 스킬 성장과 경제 검증, 사람 플레이, 보스 실제 처치 시간, 480전 밸런스 보정.
- 원본 에셋 정확한 이름/좌표 매핑.
- V/X/G 등 실제 동적 대형의 전술 표현·이동 중 통로 유지와 공 통과, 실제 투사체 판정.
- 잔존율 .25, 공격 계수 .18, 3개 소부대/32px 최소 통로, 일부 적탄/제어/변형 수치는 새 설계에서 선택한 초기 시험값이며 출시 확정값 아님. 큰 공에 따라 통로를 넓히면 특히 S05 2/3 목표와 충돌할 수 있음.
- 원본 상세기획서 말미의 S16 과거 승인 일정(150초 박쥐 900, 600초 강화 26, 마지막 743초)과 새 군단 시간표는 다르다. 별도 승인 문서는 지정 범위 밖이라 읽지 않았고 기존 승인 변경 여부는 사용자 검토 대상으로 남김.
- 코인/경험치/드롭 수량은 경제 설계가 없으므로 미정. 적 사망 이벤트 계약만 정의. 스킬 자체 수치/발동은 별도 설계.
- main 커밋 제목이나 과거 문서의 독립 전투 검증 결과를 현재 feature의 실제 검증 결과로 인용하지 말 것.

## 5. 다음 세션 시작 및 안전한 작업 절차

1. C:\GPT-Workspace\arkanoid에서 git status --short --branch, git branch --show-current, git log -1 --oneline 확인. 현재 브랜치 feature/combat-rework인지 확인.
2. 이 인수인계 문서와 ARKANOID_MONSTER_LEGION_COMBAT_REWORK_V1.md 전부 읽기. 사용자 작업 지시와 §10~17 우선 규칙에 맞추기.
3. 새 적 설계를 1차 구현 기준으로 사용하되, 구현 요청 시 현재 feature 소스와 기존 전장/스킬 인터페이스를 먼저 검토하고 구현 계획 수립. main 전체 병합/재베이스/체리픽을 자동으로 수행하지 말 것.
4. 구현 시 데이터→군단/대형→이동→피해/공격/지원/특수형→통합 검증 순으로 진행. 실제 실행, 오류 수정, 재실행 반복. 검증 결과 PASS/FAIL/NOT_RUN 구분. 스킬 밸런스가 달라지면 D_s, K_s 등 참조 파라미터와 스폰/통로를 별도로 조정하고 실제 측정.
5. 브랜치의 미래(main 대체/폐기 여부)는 사용자가 별도 결정할 사안. 기존 main은 보존한다.
6. 두 신규 문서는 로컬 작업 트리의 미추적 파일이며 이번 세션에서 commit/push하지 않았다. 같은 PC/저장소를 사용하는 세션에서 읽을 수 있으나 원격 clone/새 worktree/다른 PC에 자동 반영되지는 않는다. 문서를 잃지 않도록 필요한 경우 사용자 승인 아래 별도로 커밋/전달한다.

## 6. 다음 세션에 전달할 짧은 시작 지시문

arkanoid의 feature/combat-rework(ca5c4bb)에서 작업한다. main(a006df0)은 군단 전투와 밸런스 실험이 진행된 별도 후속 이력이며 자동 병합하지 않는다. 먼저 docs/ARKANOID_COMBAT_REWORK_HANDOFF.md와 docs/ARKANOID_MONSTER_LEGION_COMBAT_REWORK_V1.md 전체를 읽어라. 몬스터 재기획서 §10~17이 세부 구현 기준이다. 사용자 지시 범위를 준수하고 현재 브랜치 소스를 기준으로 진행한다. 설계의 초기 수치와 실제 검증 완료를 구분하고, 구현을 요청받으면 계획 수립 후 실행 및 수정-재실행 루프로 검증하라. main의 폐기/대체, 커밋/푸시/병합은 별도 지시 없이 하지 마라.
