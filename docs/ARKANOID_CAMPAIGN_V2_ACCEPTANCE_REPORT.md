# Arkanoid 캠페인 V2 최종 인수 검증 보고서

> 2026-12-18: 실제 Windows 프로젝트의 최종 전체 모드 실행 `20261218_170030_863` 완료. 통합 검증 266/266 PASS, 240개 밸런스 결과 및 80개 집계, 오류/미실행 자동 검사 0. 계획 대비 검증 포함 완료율은 54/55 = 98.18%이며, 사람이 직접 플레이하여 재미·난이도 및 행동을 평가하는 항목은 NOT_RUN.

- 대상: `C:\GPT-Workspace\arkanoid` / main / HEAD `6632817704362316f74de711686612c329c20a9b`
- 기준: 명세 §§1–12 및 부록 A/B, 개발 상세기획서 §§1–8, 원본 JSON v2 (SHA-256 `415db435ab5e2470d95d5ea11e6ff7b032d9fecef40dbb61fac1fda200370580`)
- 승인된 D1–D7 적용. 원본 문서·데이터와 기존 작업을 수정하지 않았다. 기존 스킬·성장·전장·그래픽·환경·저장 형식을 지정 변경 외에 보존하였다.
- 게임용 릴리스와 검사용 강제 경계/스크린샷 프로젝트는 분리한다. 후자는 제품 플레이나 밸런스 수치로 간주하지 않는다.
- 판정: PASS=실행 성공, FAIL=실행 실패, NOT_RUN=미실행, N/A=범위 밖. 검증 실행 횟수는 요구사항 완료율의 분모가 아니다.

## 최종 인수 판정

최초 개발 상세기획서 §§3–5의 체크 항목 및 P5 보스 16행, §6.1 두 항목 및 §6.2 일곱 항목을 합계 55개로 계산한다. 명세 §11 16행과 D1–D7은 이미 포함된 교차 검증이므로 중복 집계하지 않는다. 각 항목에 동일 가중치를 적용하고 복합 항목은 모든 조건이 검증된 경우에만 완료로 집계한다. P8 §6.2(7)의 기술적 Native/Web QA 부분은 PASS이나 실제 사람의 재미·난이도 평가가 미실행이어서 항목 전체를 완료로 계산하지 않는다.

|단계|완료/전체|완료율|판정|
|---|---:|---:|---|
|P1 데이터|4/4|100%|PASS|
|P2 대형·입장|5/5|100%|PASS|
|P3 적 행동|6/6|100%|PASS|
|P4 전투 상태|6/6|100%|PASS|
|P5 보스|19/19|100%|PASS|
|P6 경제|3/3|100%|PASS|
|P7 UI·진행|3/3|100%|PASS|
|P8 검증·인수|8/9|88.89%|1 NOT_RUN|
|합계|54/55|98.18%|기능 구현·자동 검증 완료, 주관적 플레이 인수 미완료|

|최초 요구사항 12개|구현·검증 판정|
|---|---|
|1 JSON 기반 캠페인|PASS: 원본·생성본·PCK 일치, 잘못된 입력 실패 및 화면·세이브 보존|
|2 16 스테이지/506 웨이브|PASS: 전 스테이지 연속 실제 app/physics 실행, 506 입장|
|3 12 대형·무작위 배치|PASS: 812 편성, 306 변형 후보, seed 42의 97 전환·FIFO·대칭|
|4 적 49종 수치/행동|PASS: catalog·runtime·실제 충돌·역할별 특수 행동|
|5 정예 120회·분열|PASS: 예약/역할 분리, 12회 분열 예약과 부모·자식 행동|
|6 일반→보스 전환|PASS: 같은 경계 틱, 정리·상태 보존, 동시 파괴 패배|
|7 보스 16종|PASS: 각 공격 패턴·체력 경계·production step|
|8 호위·소환·적탄·예고|PASS: 개별 행동·예약 상한·요격·사망·화면|
|9 코인·하트·드롭·정산|PASS: 고정소수점 잔액, 보상 자격, 90틱 경계·보존식|
|10 보스 HP·전투 시계·정보 UI|PASS: Native 및 Chrome 실제 렌더, 60분·정산 동결|
|11 진행·재도전·저장·최종 완료|PASS: 16맵 연속 진행, 패배·저장 실패·동일 시드, S16 결과|
|12 자동·회귀·Web·QA|기술 검사 PASS; 실제 사람 플레이 평가 NOT_RUN|

## 입력 재계산

|맵|일반전 초|웨이브|초기 개체|배율 전 일반 코인|보스 포함 비교 코인|
|---|---:|---:|---:|---:|---:|
|S01|180|11|342|426|551|
|S02|240|15|431|707|1073|
|S03|300|16|404|1022|1624|
|S04|360|19|538|1378|2192|
|S05|360|29|777|1464|2799|
|S06|480|28|866|2687|4848|
|S07|540|30|985|3238|6355|
|S08|600|35|1133|4105|8264|
|S09|600|29|980|4179|9276|
|S10|720|32|1121|6076|12207|
|S11|780|38|1410|6902|14790|
|S12|900|43|1616|8480|18415|
|S13|720|42|1495|7214|15971|
|S14|840|42|1477|9057|19887|
|S15|900|50|1703|10118|22814|
|S16|900|47|1752|12097|24784|
|합계|9420|506|17030||165850|

- 적 49개 ID, 보스 16회. E 120회, S 12회, 변형 가능 306회. 기본/대체 812개 편성. 시드 42 전환 97회.
- 대형: M10 W9 D24 P50 V43 L43 R88 X52 H28 G27 E120 S12.
- 초기 개체는 자식·보스·호위·소환 제외, 비교 코인은 고정소수점 일반 배율과 본체 보상 합산(추가 성장 배율 제외).

## 구현 연결

|단계|실제 구현 경로|
|---|---|
|P1|campaign_data.gd → stage_enemy_profile / enemy_catalog / legion_simulation; generate_campaign.gd → verify.ps1 / CI → Web PCK 검사|
|P2|stage_enemy_profile → legion_layout → legion_simulation FIFO 입장·대칭·차단선·분열 자리 예약, SHA-256 변형|
|P3|enemy_definition / enemy_variant / enemy_runtime → legion_simulation, player_ball_world: 49개 수치, 공격/저항/방패/치유/강화/돌격/회피/광폭/정예|
|P4|legion_simulation.step → combat_world.advance_battle → phase6_model → main: 정수 60 Hz, 전환 정리, 성 파괴 우선, 본체 사망·정산 확정|
|P5|legion_simulation → 실제 이동/HP/예고/탄 발사/호위·소환/탄 상한과 요격; boss.params|
|P6|사망 이벤트 → drop_rules → drop_world → model 도착 승인, 고정소수점 잔액, 중복/무보상 제거 차단|
|P7|simulation snapshot → combat_view / battle_screen → main / session: 보스 HUD, 시간, 재도전·체크포인트·S16 완료, 번역|
|P8|campaign_v2 / 회귀 runner / combat_balance / native / web_qa, verify_campaign_v2 진입점, CI fast check|

## 보스별 경계

|맵·ID|실제 동작 검증 항목|
|---|---|
|S01·03|단발→57틱 추가타, 추가탄 예고 원점 유지|
|S02·10|64px 돌격 48틱/복귀60, 후반 연속 돌격|
|S03·14|정면 60% 감소, 측면 우회, 후반 120틱 해제|
|S04·12|3회→2회마다 ±16°, 개방108틱 피해1.5|
|S05·17|75%/50% 각각 좌우 한 쌍, 예약/빈자리/D1|
|S06·23|2→1 회차, 반 거리 분리/자탄 ±12°/60% 및 D5|
|S07·21|8% 방패, 절반 재생, 두 번째 파괴 후 120틱 피해1.35|
|S08·24|20 호위, 96px/66틱 후반 돌격, 주기0.82|
|S09·29|±64px 발사점, 14° 교차/교대|
|S10·31|33 호위 2기 15% 단일 강화, 후반 사망 90틱 정지|
|S11·36|360틱 벌어짐·복귀, 실제 복귀 시 후반 5% 방패 1회|
|S12·37|39 호위 2기, 180틱마다 2% 장막, 파괴120틱 피해1.4|
|S13·43|2회마다 돌격80px 60틱, 복귀66틱, 후반 ±18°|
|S14·45|44 호위 동시 사격/정지 독립, 정면45%, 후반144틱 개방|
|S15·22|짝수→매회, 중앙탄 성 명중만 기본발사 18틱 지연|
|S16·49|41 호위 6→3→0발, 전후반 순서 변경, 96틱, 25% 독립 추가72틱|

## 명세 §11 판정표 (16/16 PASS; campaign_v2_runner + integration)
1. S01 10799→10800→10860, 00:01→00:00→00:01; 본체만 등장
2. 전환 대기·적탄·살아 있는 적 제거, 드롭/공/효과/획득 보존
3. 시간 승리 금지, 보스 10분 생존; HUD 60분 이상 표기
4. 일시정지와 재개 시 틱·예고 동결
5. 본체 우선 처치, 호위·적탄 정리, 정산 ≤90틱, S16 완료
6. 같은 틱 성·본체 파괴 시 패배, 본체 보상/해금 0
7. 기본/대체 좌우 대칭 및 한쪽 죽음 독립
8. ID20 정면 방패와 측면 우회, 저항 적용
9. S08 170초 H0 27 치유 생존/사망 비교
10. 분열 1회, 자식 2, 합계 기본 코인 4
11. S05 86초 정예12와 360초 본체17 독립
12. 2발 묶음 포화 시 전량보류 후 1회 발사
13. S06 중앙탄 분리 전 요격·자탄 없음
14. S15 요격 지연0 / 명중18틱, 기본발사만
15. S16 전후반 공격 순서 및 호위 6→3
16. S16 25% 추가탄 72틱, 호위 부활 없음

## D1–D7 (7/7 PASS)
- D1: S05 80→40% 두 예약, 두 자리 동시 확보, 본체 사망 취소.
- D2: S10/11/12 호위 2→1→0, 기존 보호막 소모·만료와 S10 후반 정지 분리.
- D3: 정예37 노출 동안 피격은 다음 3타 누적 제외.
- D4: 예고 중 HP 경계/상한 대기 기존 묶음 유지, 실제 발사 기준 주기.
- D5: S06 중앙탄+추가 자리 예약, 분리 전 요격 두 자리 반환.
- D6: 승리한 본체만 기존 보스 하트 경로 1회. 호위/소환/동시파괴 0, 회복 상한.
- D7: 동일 캠페인/맵 재도전 및 저장·이어하기 동일 시드, 새 캠페인 새 시드.

## 파일 변경 목록 (보고서 포함 총 42개)
### 수정 31개
- `.github/workflows/deploy-web.yml`
- `.gitignore`
- `README.md`
- `assets/i18n/ko.po`
- `export_presets.cfg`
- `scripts/main.gd`
- `scripts/session/game_session.gd`
- `scripts/session/phase6_model.gd`
- `scripts/ui/battle_screen.gd`
- `scripts/world/combat_view.gd`
- `scripts/world/combat_world.gd`
- `scripts/world/drop_rules.gd`
- `scripts/world/drop_world.gd`
- `scripts/world/enemy_catalog.gd`
- `scripts/world/enemy_definition.gd`
- `scripts/world/enemy_runtime.gd`
- `scripts/world/enemy_variant.gd`
- `scripts/world/legion_layout.gd`
- `scripts/world/legion_simulation.gd`
- `scripts/world/player_ball_world.gd`
- `scripts/world/stage_enemy_profile.gd`
- `tests/combat_balance_runner.gd`
- `tests/combat_integration_runner.gd`
- `tests/drop_economy_runner.gd`
- `tests/enemy_catalog_runner.gd`
- `tests/legion_runtime_runner.gd`
- `tools/check_pack.gd`
- `tools/combat_remaining_verify.ps1`
- `tools/verify.ps1`
- `tools/verify_drop_economy.ps1`
- `tools/web_qa.mjs`

### 생성 11개 (이 보고서 포함)
- `scripts/world/campaign_data.gd`
- `scripts/world/campaign_data.gd.uid`
- `tests/campaign_v2_runner.gd`
- `tests/campaign_v2_runner.gd.uid`
- `tests/campaign_web_qa.gd`
- `tests/campaign_web_qa.gd.uid`
- `tests/campaign_web_qa.tscn`
- `tools/generate_campaign.gd`
- `tools/verify_campaign_v2.ps1`
- `tools/verify_campaign_web.ps1`
- `docs/ARKANOID_CAMPAIGN_V2_ACCEPTANCE_REPORT.md`

삭제: 0개. 기존 미추적 문서 7개는 개발 생성 목록에서 제외. 무시 경로에 생성 데이터 `data/campaign/arkanoid_campaign.json`, Web 산출물 `build/web/`, 검증 로그/캡처 `build/combat_rework/`, 실행 관리 로그 `build/campaign_v2/`가 있다.

## 검증 기록

검증 명령(Windows 프로젝트 루트):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\verify_campaign_v2.ps1
```

실제 엔진: `4.7.2.stable.official.ed1daf0bf`, Web 템플릿 `web_nothreads_release.zip`, WASM SHA-256 `FC74679E3B97F76878947FCD4FBE1268CBFA6188182A2E33BBC3F5DC9BFA57D0`. Windows 공식 실행 로그를 기준으로 판정하며 Linux 4.8 보조 결과를 인수 판정에 합산하지 않는다.

### 기존 전체 실행과 경계 수정 이력

- `build/combat_rework/20261218_143914_361/`: 260개 중 2개 실패. Web 템플릿 파일명과 PowerShell의 Git CRLF 경고 처리 원인 확인. 실제 no-threads 템플릿 명칭과 zip 내부 WASM의 해시 비교로 수정. CRLF 저장 및 `git -c core.safecrlf=false diff --check` 사용(공백 검증 자체를 제거하지 않음).
- `build/combat_rework/20261218_161240_100/`: 265/265 PASS, 240 raw, 80 group. 그러나 화면 캡처 동기화 Race를 별도로 발견하여 이 실행의 전용 Web PNG를 최종 화면 근거로 사용하지 않음.
- `build/combat_rework/20261218_162212_684/`: 실 상태가 맞을 때 캡처한 뒤 ACK를 반환하고 촬영 전후 동일 상태 및 인접 화면의 서로 다른 PNG를 검사. 64 browser assertions / 73 game assertions / 20 캡처 및 ACK, 오류 0. 복제 프로젝트에 루트 `default_bus_layout.tres`까지 포함하도록 자동화.
- `build/combat_rework/20261218_162722_093/`: 10,329 V2 검사 PASS. 일반 지원 대상/중첩/만료, 정면/저항, 사격 묶음 상한, V 지연/X 이동 추가 검사.
- 이후 좁은 경계 사양을 수정: X 대칭 이동/넉백, S08 호위 효과, S01 추가탄 원점, S05 소환 넉백, S11 실제 복귀, S14·16 호위 독립 시전, 분열 자식 차단선, 편집 가능한 지원 interval, 승리 후보 틱 성 피해, UI 경과 시계 및 데이터 형식/역할/탄 상한 검증. 수정 후 강화된 runner 및 연속 캠페인 재실행.
- `build/combat_rework/20261218_163358_254/`: 전투·보스·시계 및 HUD 최종 동작 기준. 아래 판정/화면 근거.
- `build/combat_rework/20261218_164400_125/`: 원문 중복 JSON 키 검출 후보를 보호된 실행과 분리해 공식 엔진에서 빌드, 검사. 6/6 PASS; V2 10,361개, 실패 0. 일반/이스케이프 중복 키, 동일 이름의 서로 다른 객체 키, 문자열 내부 괄호 검증 포함. 원본 유효 데이터 내용과 파서 결과를 변경하지 않음.

### 20261218_163358_254 이전 완전 실행 회귀·화면 근거

|검사|판정 개수|결과|
|---|---:|---|
|campaign_v2|10,356|PASS|
|environment|480|PASS|
|foundation|91|PASS|
|phase6_model|1,464|PASS|
|battlefield|1,557|PASS|
|enemy_catalog|1,098|PASS|
|legion_runtime|151|PASS|
|drop_economy|4,295|PASS|
|combat_integration|550|PASS|
|campaign_timeline|566|PASS|
|native_ui|30|PASS|
|phase6_native|2,157|PASS|
|native_combat|621|PASS|
|browser_qa|71|PASS|
|campaign_web_qa browser|64|PASS|
|campaign_web_qa game|73|PASS|

연속 캠페인: 일반전 565,200틱(9,420초), 처치 16틱, 관측 총 565,216틱. S01~S16 입장 각각 11,15,16,19,29,28,30,35,29,32,38,43,42,42,50,47 = 506회. 누락/만료 0, 최종 완료. 제어 타격을 사용한 실제 app/physics 흐름의 재현이므로 정상 플레이로 모두 승리했다는 뜻은 아니다.

Native: `build/combat_rework/20261218_163358_254/`의 boss_01/08, warning_16, shot_16, campaign_final, retry_tree 등 실제 렌더 확인. S01·S05·S08·S09·S16 보스 예고 및 발사 캡처, 기존 드롭·차단선·조준·스킬·일시정지·스킬 트리 회귀 검사. Web: Chrome 159.0.8154.108; `web_qa_l1N0TU/` 20장 캡처: normal_01, boss_01, clock_60min, boss_08, warning_09, warning_16, shot_16, defeat_16, retry_16, final_result 등을 직접 열어 확인. 정지/재개/재도전/임계 HUD·회피 예고·보스 HP/경과/호위 표시와 결과 화면을 관찰. 테스트-only scene은 release에 포함하지 않음. 일반 릴리스 browser 71개 검사는 실제 메뉴 및 전투 입력, 코인 획득·일시정지 검증. 캠페인 전용 Web 64 + game 73 및 캡처 ACK 20, 오류 0.

스크립트 오류, ERROR, 객체 누수, 브라우저 console 오류를 검사하고 마커와 종료 코드 모두 확인. storage/fault store, 실패 라우팅, missing fixture translation, fallback result 등 기존 의도적 오류 경로 테스트에서 발생한 WARNING은 테스트 실패와 구별한다.

### 남은 위험 및 별도 검증
- 명세 §10.2의 실제 사람 플레이 판단(역할 인지/조준/수동 스킬/재도전 의향/재미·난이도)은 NOT_RUN. 자동 0코인 중앙 고정 조준, 미수동 스킬 정책은 사람의 누적 성장 플레이를 대표하지 않는다. 밸런스 조정은 승인된 JSON 수치 변경 없이 결과 자료에 근거해 별도 결정해야 한다.
- X 대형의 두 날개가 다른 회피 주기를 갖거나 회피 유닛이 없는 경우 공통 위상 보존을 위해 a→b 역할 우선순위(없으면 해당 맵의 ID15, 그마저 없으면 12px/1.8초)를 사용한다. 각 개체의 고유 진폭은 유지한다.
- 기존 V1 저장 형식 유지. 세션 ID로 배치 시드를 결정. S16의 현재 세션 완료 상태와 기존 마지막 체크포인트는 별도의 신규 영구 저장 포맷으로 변경하지 않았다.
- CI 빠른 V2 검사 연결 완료. 원격 CI 실행/게시/배포는 사용자 금지에 따라 NOT_RUN/N/A. JSON 원본이 미추적이므로 향후 CI 사용 시 사용자 승인으로 원본을 Git에 포함해야 함. 커밋·스테이징·푸시·외부 배포 수행하지 않음.

- `build/combat_rework/20261218_165454_099/`: 동일한 JSON 후보 해시(로더 A01B7A0BA7E4E3540F340C72423821C7C5ED0273F4C9410A1E0B987FCA7A292A, runner 8C93AD6610C38C4032B81EEFE52B7A5D7031E63E70BD3D9717AD954E5CE887B5)를 독립 공식 Windows 빌드에서 재검증. 8/8 PASS; V2 10,361, Native UI 2,157, 실제 후보 릴리스 Chrome 69, PCK 검사 모두 PASS. 통합 main 검증의 71항목과 이 후보 릴리스의 69항목은 실행 모드가 달라 합산하지 않음. MCP 응답 timeout 이후 실제 작업 로그와 complete.json으로 성공 확인.


## 최종 실제 프로젝트 재검증 — 20261218_170030_863

- 완료 기록: `build/combat_rework/20261218_170030_863/complete.json`: mode=full, success=true, checks=266, failed_or_not_run=0, balance_rows=240.
- 실행 로그: `build/campaign_v2/20261218_170030_212.log`, 검사별 로그/판정 `build/combat_rework/20261218_170030_863/checks.json`.
- balance source hash: `EF62D23D364E3E8CAE478E2FE7681C9CC7FA0794DE3E235036CA828F86828AAC`.
- Godot `4.7.2.stable.official.ed1daf0bf`, 공식 no-threads Web 템플릿 ZIP SHA-256 `D3EE2F08CEF0CF3CF6678A6355A92A8DB48CCDD35CBD2E8BFD5F0E8A0B4032A0`. 실제 릴리스 WASM은 템플릿과 일치.
- 후보 격리 최종 `20261218_170550_034` 9/9 PASS. 실제 앱을 비정상 JSON 사본으로 시작하여 새 캠페인/이어하기 모두 거부, 원래 메뉴 화면 동일 객체 유지, 저장 파일 바이트 유지, 예상 중복 키 오류 두 건만 발생하고 다른 오류 없음. 원본 복원 바이트 검증. 이것은 의도적 오류 경로 시험이며 정상 릴리스 오류가 아니다. 최종 실제 프로젝트에 검사한 동일 로더/runner를 사용했다. MCP 요청의 응답 시간 초과는 실제 실행 실패가 아니며 완료 파일로 확인했다.

|최종 검사|판정 개수|실패|
|---|---:|---:|
|campaign_v2|10361|0|
|environment|480|0|
|foundation|91|0|
|phase6_model|1464|0|
|battlefield|1557|0|
|enemy_catalog|1098|0|
|legion_runtime|151|0|
|drop_economy|4295|0|
|combat_integration|550|0|
|campaign_timeline|566|0|
|native_ui|30|0|
|phase6_native|2157|0|
|native_combat|621|0|
|browser_qa (release)|71|0|
|campaign_web_qa browser|64|0|
|campaign_web_qa game|73|0|
|밸런스 사례|240|0|

상위 266건과 runner 내부 단언 개수는 서로 다른 계층이며 합산하여 완료율을 산정하지 않는다. 최종 실행 경고 기록 35건은 의도적인 저장 실패·화면 준비 실패·번역 fixture·내장 fallback 등의 회귀 검증 경로에서 발생했다. 검사별 로그와 종료 마커에서 예상치 않은 오류, 스크립트 오류, 누수, 콘솔 오류는 검출되지 않았다.

연속 실제 app/physics 실행에서 일반전 565,200틱 + 제어된 보스 처치 16틱 = 565,216틱, 16스테이지, 506 웨이브 입장, 누락/만료 0. S16 최종 완료 확인. 제어 타격은 전환·진행 경계 재현용으로, 인간의 정상 플레이 승률을 뜻하지 않는다.

### 최종 Web 및 Native 산출물

- 릴리스: `build/web/index.html` (5,440 bytes), `index.pck` (15,170,652 bytes), `index.wasm` (39,514,754 bytes). 격리 PCK 생성 데이터/원본 일치·docs 제외 확인. 외부 배포하지 않음.
- 릴리스 Chrome `web_qa_kWaD7v/` 71/71. 캠페인 전용 검증 브라우저 `web_qa_0GUFs5/` 64/64, 게임 내부 73/73, 캡처 ACK 20/20, 콘솔 오류 0. 테스트 scene은 릴리스에서 제외.
- 최종 소스 실제 Web PNG `boss_01.png`, `clock_60min.png`, `warning_16.png`, `final_result.png` 직접 열어 HP/60:00/호위·예고/최종 완료 화면 확인. Native `campaign_final.png`, `shot_16.png`에서 최종 결과, 탄, 보스 HUD 확인. 이전 완전 실행의 추가 화면 QA와 최종 자동 화면 검사 모두 통과. 확인한 화면에서 HUD의 명백한 겹침·잘림 없음.

### 밸런스 해석 및 남은 검증

최종 16 stage × 5 policy × 3 fixed seed = 240 raw / 80 groups. 15 승리(모두 S01), 225 패배(S02–S16). 정상 완료는 검사 프로세스·자료 생성 성공이지 전투 승리라는 뜻이 아니다. 0코인 초기 조건, 중앙 고정 조준, 수동 스킬 사용 없음, 맵 사이 누적 성장 없음. `none` 정책 S01 중앙값 3개 실입장/11 요청, 미입장 8, 코인 24; S16 실입장 2, 실제 요청 2(조기 패배), 전체 예정 47 중 미입장 45, 코인 0. 승인 JSON은 변경하지 않았다. 실제 누적 성장 플레이, 수동 조준·스킬 및 재미/난이도/재도전 판단은 NOT_RUN. 후속 사람 플레이 QA와 밸런스 개선은 이 결과를 참고하되 자동 고정 정책 결과만으로 수치 변경을 결정하지 않는다.

### 보존 확인

`git_diff_check` PASS, `preservation` PASS. HEAD `6632817704362316f74de711686612c329c20a9b`, branch main, 원본 데이터와 명세·계획서 해시 유지. 스테이징·커밋·푸시·외부 배포 없음. 실제 프로젝트 최종 변경 31개 수정, 11개 추가(이 보고서 포함), 0개 삭제. 기존 미추적 문서 7개는 별도 보존.
