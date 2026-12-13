# Arkanoid 기반 구조 — 구현 계약

## 구성 및 의존 방향

- `scenes/main.tscn` / `scripts/main.gd`: 앱 루트, 화면/오버레이 호스트, 초기화, 세션 및 서비스 수명. 정상 Title 부착 후에만 `ARKANOID_SETUP_READY`를 한 번 출력한다.
- `scripts/app/screen_router.gd`: 화면 ID와 씬 매핑, 허용 전이, 숨은 후보 준비, commit/abort. 기존 화면은 후보와 저장 준비가 완료되기 전까지 제거하지 않는다.
- `scenes/{title,menu,battle,skill_tree,result}/`: 독립 씬. `scripts/ui/screen.gd`는 공통 프레젠테이션 및 StringName 의도 시그널을 담당한다. Battle/Skill Tree는 동일 세션의 V5 스킬 모델을 공유한다. 실제 물리 전투 월드는 아직 연결되지 않았다.
- `scenes/ui/overlay.tscn`, `scripts/ui/overlay.gd`: Pause/Settings/Confirm. 앱이 최대 두 단계의 스택, ESC 소비, 이전 process mode 및 포커스의 저장/복원을 소유한다.
- `scripts/session/game_session.gd`: 세션 ID, 재개 지점, 복제된 성장 Dictionary, 최종 결과의 소유자. UI/파일/SceneTree 참조 없음.
- `scripts/persistence/json_store.gd` / `schemas.gd`: 버전별 데이터 경계, 트랜잭션 및 오류 반환. 앱에 Store를 주입할 수 있다.
- `scripts/audio/audio_settings.gd`, `default_bus_layout.tres`: Master/BGM/SFX 설정. 곡이나 효과음, 재생 정책의 최종 연출은 없음.
- `assets/ui/foundation_theme.tres`, `assets/i18n/ko.po`, `scripts/ui/ui_text.gd`: 임시 공통 Theme, 한국어 메시지 키, 누락 키 진단. en/ja/zh/es 추가 예정. 중국어 간체/번체 미확정.
- `tests/`: 별도의 시나리오 러너와 장애 주입 Store. 런타임에서 참조하지 않는다. `tools/check_pack.gd`는 격리된 패키지 내용 점검용이며 tools는 .gdignore 및 export 제외 상태다.

UI 의도 → 앱 → 라우터/세션/저장/오디오 → 표시 데이터. Autoload, 외부 애드온, Steam SDK를 추가하지 않았다.

## 화면과 명령

Title → Menu → Battle 또는 Skill Tree(유효 Continue). 세션이 있는 상태에서 Battle↔Skill Tree, 두 화면에서 최종 Result 또는 Pause. Result → Menu. Pause → Resume/Settings/메뉴 확인/종료 확인. 설정을 닫으면 원래 화면/모달로 돌아온다. Web Exit 버튼은 비활성. ESC 키 반복은 무시하고 가장 위 모달만 닫는다. 창 포커스 상실 시 현재 pause 액션을 해제한다. 자동 일시정지는 미확정이다.

미래 게임플레이 컨트롤러가 사용하는 앱 명령:
- `request_session_screen(target)` — 등록된 세션 화면으로 전환, 성공 시 재개 지점 갱신.
- `record_battle_outcome(won)` — 개별 전투 결과 알림 `battle_outcome_recorded(won)`; 세션 최종 분기를 일으키지 않는다.
- `request_final_result(success)` — 세션 결과 확정 및 Result 화면.
- `save_checkpoint()` — 명시적 진행 저장. 임시 세션에서는 거부.
- `session_snapshot()` — UI/호출자에게 Dictionary 복사본 제공.

V5 모델은 첫 Battle 진입 후 전투 상태를 초기화하고, 화면 왕복 및 모달 동안의 타이머 정지를 구분한다. 개별 전투 결과 기록에서 종료하고 새 개별 전투는 `request_battle_start()`로 시작한다. 릴리스 UI에 강제 전환/결과 버튼은 없다. 일시정지 동안 원래 화면 및 자식 노드는 유지하고 처리와 포커스를 막는다. 실제 전투 런타임의 세부 수명/물리 상태 보존 정책은 후속 기획이다.

## 저장

`user://progress_v1.json`: schema_version=1, session_id(1~64자 ASCII 영숫자/밑줄/하이픈), resume_point_id(battle/skill_tree), growth(최대 128개 안정 ID → 0~2147483647 정수). 성장 값 범위는 구조 검증용일 뿐 실제 게임 밸런스가 아니다.

`user://settings_v1.json`: schema_version=1, buses(Master/BGM/SFX), volume(0~1 선형 유한 수), muted(bool). 기본 1.0 및 false. 선형 0은 실효 음소거 처리한다.

두 파일은 64 KiB 상한, 엄격한 루트/필드/버전/ID 및 값 검증을 갖는다. JSON 해석 후 전체 검증을 통과한 경우에만 스키마 버전과 성장 값을 int, 볼륨을 float로 정규화한다. 쓰기 전 유효성 검사는 호출자 데이터를 변경하지 않는다. 반환: ok, missing, invalid, unsupported_version, io_error. 진행 파일이 없으면 Continue 비활성. 정상 진행이 있으면 명시 확인 후에만 덮어쓰기. invalid/unsupported는 원본을 유지하고 임시 세션으로 진입할 수 있다. 설정이 손상되면 기본값으로 실행하되 손상 원본을 자동 덮어쓰지 않는다.

같은 디렉터리 .tmp 기록/flush/close/내용 검증 → 정상 본파일 .bak 이동 → .tmp 승격 → .bak 정리. 승격 실패 시 .bak 복구, 실패 시 .bak 보존. 다음 읽기에서 본파일이 없을 때만 유효한 .bak 복구. 본파일이 손상/미지원 상태면 .bak으로 조용히 대체하지 않는다. .tmp만으로 정상 저장을 인정하지 않는다. 동일 Store의 재진입 쓰기 방지. 프로세스 간 파일 잠금/전원 차단 시 OS 수준 fsync 내구성은 제공하지 않으며 실제 Windows rename 및 Web IndexedDB 지속성 확인이 필요하다. 향후 버전 추가 시 현재 스키마 검증을 별도 버전 함수로 유지하고 명시적인 마이그레이션을 테스트한다. 슬롯 수, 자동 저장, 실패 시 영구 진행 삭제는 미확정.

## UI·번역·오디오 확장

Container와 anchor, 공통 Theme 기반의 최소 화면. 공식 Fusion Pixel Font 10px proportional TTF v2026.11.10의 지역별 7종을 assets/ui/fonts에 포함하고, 앱 초기화에서 locale에 해당하는 폰트를 공통 Theme에 지정한다. 안티앨리어싱 및 서브픽셀 위치를 비활성화하고 기반 UI의 글자 크기는 10px의 정수배를 사용한다. 한국어 기본 locale에서 PC/Web 실제 렌더링 정상 확인. 8/12px 및 다른 언어의 번역 UI는 후속 범위다. 출처, 공식 archive SHA256, OFL 및 원천 라이선스 3종은 assets/ui/fonts의 SOURCE.txt 및 LICENSES에 기록한다. 공식 다운로드 재현: tools/install_fusion_font.ps1. 기존 참조 폰트 파일을 복사하지 않았다. 문구는 ko.po의 안정 키로 정의하고 UiText.get_text를 사용한다. 숫자 퍼센트 표시는 설정 UI에서 계산한다. 번역 누락은 공통 문구/진단으로 대체한다.

앱 루트의 오디오 설정은 장면 교체와 독립이다. 실제 콘텐츠 도입 시 앱 소유 BGM 플레이어에 트랙 ID를 두어 동일 트랙을 중복 재생하지 않고, 화면 소유 SFX를 해당 수명 종료에 정리한다. Web에서는 사용자 제스처 후 재생을 시작한다. 현재 오디오 파일/플레이어와 페이드는 도입하지 않는다.

## 콘텐츠 및 에셋 추가

전장/스테이지/적/공·발사체/스킬/성장/효과/이벤트/규칙/오디오 정의는 실제 소비자 구현 시 Resource로 추가한다. 고정 ID를 명시하고 등록 경계에서 타입, 중복 ID, 필수 경로 및 누락을 검증한다. 원형 Resource는 읽기 전용으로 다루고 가변 상태는 전투 런타임·세션 인스턴스에 보관한다. 지금은 재개 지점 외 소비 가능한 콘텐츠 정의가 없어 별도 콘텐츠 등록기를 추가하지 않았다.

추가 화면: 독립 씬 생성 → 화면 ID/라우터 SCENES 및 허용 전이 명시 → UI 의도 및 앱 처리 → 표시 데이터 연결 → 전환 실패, 포커스, 이전 화면 해제, export 포함 여부 테스트.

에셋 등록 양식: ID | 원본 위치/URL | 제작자 | 라이선스/증빙 | 가공 이력 | 공개 Git 원본 재배포 허용 여부 | 최종 패키지 배포 허용 여부 | 소비 씬/리소스. 미확인 에셋은 공개 저장소에 넣지 않는다. 기존 참조 데모를 복사하지 않았다.

## 검증 (저장소 루트)

```powershell
git status --short --branch
git diff --check
godot --version
.\tools\verify.ps1
godot --headless --path . --script res://tests/foundation_runner.gd
.\tools\verify.ps1 -Export
```

시나리오 러너의 FOUNDATION_PASS/FOUNDATION_FAIL, ARKANOID_FOUNDATION_OK, 종료 코드와 SCRIPT ERROR/ERROR/누수 로그를 함께 확인한다. 예상된 장애 주입 경고는 별도 검토한다. PCK 검사: 먼저 verify -Export로 새 PCK를 부팅하고, 소스 프로젝트 외 임시 디렉터리에서 패키지에 접근해 `tools/check_pack.gd`를 실행한다. 검사 스크립트는 격리된 위치에서 실행해야 소스 res://가 결과를 오염시키지 않는다. 검사 마커는 ARKANOID_PACK_ISOLATION_OK이며 기존 CI 성공 마커와 별개다.

```powershell
$pack = (Resolve-Path .\build\web\index.pck).Path
$checker = (Resolve-Path .\tools\check_pack.gd).Path
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("arkanoid-pack-" + [guid]::NewGuid())
New-Item -ItemType Directory $tmp | Out-Null
Copy-Item $checker (Join-Path $tmp "check_pack.gd")
Set-Content -Path (Join-Path $tmp "project.godot") -Encoding ASCII -Value 'config_version=5'
godot --headless --path $tmp --script res://check_pack.gd -- $pack
```

실행 후 임시 검사 디렉터리는 사용자가 정리할 수 있다. 검사기는 ProjectSettings.load_resource_pack으로 PCK를 읽으며 별도 빈 프로젝트에서 패키지 리소스의 존재 여부를 검사한다. 해당 명령의 실제 동작 확인은 필요하다.

Native: F5 또는 godot --path .; Title/Menu, 키보드/마우스, 모달 포커스, 16:9, 축소, 한국어, Exit를 실제 창에서 확인. Web: 최신 export 산출물 기준 `python -m http.server 8000 --bind 127.0.0.1 --directory build/web`, http://127.0.0.1:8000/에서 동일 origin 리로드, 입력/포커스/ESC, 저장, console, 한국어, Web Exit 검사. 헤드리스 검사는 시각·브라우저 검사를 대체하지 않는다.

## 상태

2026-12-06: 실제 Godot 4.7.2.stable.official.ed1daf0bf 및 단일 스레드 Web 템플릿, 기존 verify.ps1와 -Export, PCK 기동 PASS. 초기 시나리오 9개 실패를 JSON 숫자 타입 정규화로 수정하고 85개 assertion 모두 PASS. 실제 Windows 파일 교체/주입 실패 복구 및 UID 생성 확인. 이전 build 리소스 재패킹 방지를 위해 export 제외 필터와 로컬 build/.gdignore 적용. 신규 네이티브 UI 러너(`godot --path . --script res://tests/native_ui_runner.gd`)는 별도 user:// 픽스처를 쓰며 캡처는 build/ui_qa에 저장한다. 네이티브 실제 UI/독립 PCK 검사/브라우저 및 전체 인수는 아직 미확인. 기존 verify.ps1 및 CI는 변경하지 않았다. 상세 실행 기록은 foundation_implementation_plan.md 참조.

### 3차 검증 추가 결과
13개 GDScript 개별 --check-only, 독립 PCK 검사, 기존 verify -Export 및 실제 네이티브 Viewport GUI 22개 assertion 통과. build/ui_qa 캡처 5개에서 한국어 및 화면 배치 확인. Web은 tools/web_qa.mjs로 로컬 HTTP/격리 Chromium 프로필을 사용해 점검할 수 있도록 구성했다(`node --check tools/web_qa.mjs`, `node tools/web_qa.mjs`). 설치 브라우저와 Node WebSocket 지원 필요. Web 실행은 명령 승인 전 미실행이다.

### Fusion Pixel 적용 및 최종 검증 (2026-12-06)
공식 v2026.11.10 archive SHA256 cccdaef5abca366b014895981c1856e7831e617a0cff7f2326515848fd5c0935 일치. 7개 지역 TTF 원본 및 4개 라이선스 동봉. 이전 Web 시스템 폰트 글리프 결함을 해결했다. Godot 4.7.2 import/verify/Export/PCK boot, 85/85 foundation, 13/13 --check-only, 22/22 native, 독립 PCK(font/import 및 license 포함, tests/tools/docs/build 제외), 16/16 Chrome Web QA 통과. Web QA는 저장된 session ID, BGM 42% 및 SFX mute 적용/동일 origin reload 유지, Continue 화면, 비활성 Exit 클릭 후 ESC 재개, console errors=0 확인. 캡처: build/ui_qa 및 build/web_qa_viijEW. PCK 14,044,224 bytes. 실제 오디오 콘텐츠/자동재생·별도 네이티브 프로세스 재실행·OS 포커스 상실/입력 경쟁·모든 언어 번역의 실물 검사는 미실행 또는 범위 밖이며 전체 T 판정은 계획서 참조. CI/verify.ps1 변경 없음.

### 잔여 인수 검증 완료
2026-12-06: 네이티브 러너가 실제 별도 Godot 프로세스 두 개를 순차 기동하여 같은 격리 저장 파일의 새 게임/이어하기 스냅샷 및 PID/종료 코드 대조. 창 focus_exited, ESC held action 해제, Pause 유지 및 Battle processing 차단, echo와 빠른 중복 클릭을 검증했다. 최초 자식 검사 3건 실패 원인은 미확정; 로그 보강 후 29/29 및 30/30 재실행 PASS. 최종 verify -Export, 13개 parser, PCK 격리, native 30/30, Web 16/16 재확인. 생산 코드 변경 없이 T02/T06 인수 PASS로 갱신하여 계획서 T01–T12 12/12 PASS. 검사 범위 및 미확정 사항은 계획서 12절 참조.

## V5 스킬 및 월드 계약

- `Phase6Model`: 영구 랭크/구매 영수증/장착과 전투 추가 랭크/CD/방어 효과 상태를 분리한다. 39개 노드 정의와 AND/OR 관계는 `assets/ui/data/skill_definitions.gd`, 상대 좌표는 `skill_map.gd`에 있다.
- `set_world_adapter(Callable)`는 명시적 bool 수락 계약이다. 미연결·거절은 시전 성공 또는 CD 소비로 기록되지 않는다. 테스트 어댑터는 tests에서만 제공한다. `skill_request`, `tick`, `apply_castle_damage`, `validate_wall_area`, `shield_reflection_half_width`, `shield_reflection_full_width`, `economy_rules`를 월드에서 이용할 수 있다.
- 가벽 위치/폭/개수, 적/포대/차단선 위치와 실제 물리·충돌·파생 효과 생성은 월드 책임이며 미확정이다. 효과 데이터에 논리 단위, 원인 이벤트, 파생 효과와 중복 방지용 식별자 계약을 제공한다.
- `GameSession.snapshot()`의 schema_version=1 및 기존 growth 일반 정수 맵은 변경하지 않는다. V5 성장 상태는 세션에서만 유지된다. 이전 ID 및 한도 초과 값의 디스크 정리·이관은 하지 않는다.

## 군단 캠페인 V2.1 연결 (기능 회귀 통과, 인수 미완료)

- data/legion/enemies.json, stages.json은 원문 수치를 보관한다. legion_catalog.gd가 타입·범위·시간·최초 출현을 검사하고 spawn_schedule.gd가 [시작, 끝) 요청을 전개한다.
- GameSession은 stage_id, BattlefieldDefinition과 일치하는 battle_runtime 참조를 소유한다. 실제 전투는 main.gd의 고정 물리 틱에서 한 번 진행하며 모달/스킬 트리 동안 동결한다. V1 영구 저장 스키마는 유지하고 캠페인 스테이지는 세션 한정이다.
- battle_runtime.gd는 V5 동기 요청과 공/적탄/방어·장판을 연결한다. enemy_field.gd, enemy_state.gd, spawn_director.gd, spatial_grid.gd는 군단 예약·입장·행동·이동·경계 및 피해를 소유한다. battle_renderer.gd는 월드 상태를 읽으며 Battle HUD에서 조준/스테이지/진행을 표시한다.
- 원본 아틀라스는 assets/legion/spritesheet.png를 우선 읽고, 기존 local/legion/spritesheet.png도 호환한다. 원본 PNG는 Git에서 제외하며, 에셋이 있는 작업 트리에서 로컬 게임 export에 포함한다. 부재 시 대체 도형과 경고를 제공한다. 기존 행 우선 이름-외형 좌표 대응은 사용자 keep 승인으로 확정했다. 제작사 공식 명명 검증은 별개다.
- 사용자 지시에 따라 일반 하단 반사를 제품에서 제거했다. 기본 LOWER_EXIT(legacy)는 일반 공을 즉시 소멸시키며 활성 광역 보호막 범위 내 반사만 유지한다. 과거 반사 정책은 명시적 진단용으로만 유지한다. 성능/난이도 최종 인수는 미완료다.
- 진형은 실제 병종/역할별 행과 H/X/Z 양측 기동을 구분한다. W 짧은 행도 횡폭을 분산하고, V는 중앙 선두의 진행과 기존 쐐기 오프셋을 공유한다. L/R/H/Z는 실제 선행 역할의 점유 범위를 기준으로 후열 이동을 제한하며 H의 보병 측면·중앙 지원, X의 36/48번 기동군 및 혼합 크기 교차 트랙, G의 이동 중 12px 간격을 연결했다. 전열 전체의 남은 예약과 생존 개체를 추적한다. REFORM은 가능한 방패 엄호 열로 재배정하고 이동 완료 후 ADVANCE/ENGAGE로 돌아간다. BROKEN은 우선한다. 구체 기하 경로는 승인된 밸런스 수치가 아니며 이번 코드 변경의 실행 증거는 아직 없다.
- 선택적 diagnostic_enabled는 시뮬레이션 결정에 사용되지 않는다. 원본 이벤트 키별 planned/requested/admitted/entered/expired/not_due 및 종료 미입장 상태, 관측된 입장 차단 사유를 유지한다. V5 모델의 실제 시전 결과 및 회복 이벤트와 Runtime의 물리 효과를 기록하며, 성벽 피해는 모델의 선택적 보고용 Dictionary에서 실제 방어·보호막 흡수·HP 피해·초과 피해를 받는다. 원본 스킬과 파생 스킬 계열 집계는 구분한다. 기존 캠페인 러너는 LEGION_EVENT_REPORT 및 LEGION_METRIC_TOTALS를 별도 출력한다. 체크포인트는 신규 런타임 필드를 보존하며 V1 저장에는 추가하지 않는다.
- 빠른 검사: tools/verify_legion.ps1 -Resume. 기능 우선 장기 검사: tools/verify_legion.ps1 -Full -Export -Resume. 사용자 요청으로 성능 시험은 -Performance 추가 시에만 수행한다(-Full -Export -Resume -Performance). 과거 비교 시험은 -HistoricalTrials 추가 시 재실행한다. build/legion/에 실제 검사 로그, 원본 해시 기반 재개 스탬프, 캠페인 결과와 summary.json을 기록한다. 성능 보류는 PASS가 아니다. 테스트 및 미확정 시험값은 docs/ARKANOID_STAGE_LEGION_PROGRESS_V2_1.md에서 구분한다.
- 이전 Godot import/기동 및 일부 Native/Web 실조작 증거는 보존한다. 마지막 실행 E5BC306B는 Legion 636/636 및 코어/내보내기/체크포인트 비교 통과, Native V5/Foundation 실패, Web QA 미실행이다. 이후 개발 변경은 사용자의 구현 우선 요청에 따라 미실행이다. 고정 작업 ID와 구현 반영(I)/검증 완료(P)/잔여 상태는 docs/ARKANOID_LEGION_EXECUTION_CHECKLIST.md가 단일 기준이다. 원문 수치와 기존 밸런스/성능 인수 기준을 변경하지 않는다.

- 2026-12-14 사용자 keep/reschedule/keep 승인: S16만 `request_end`(배타)로 요청 종료와 구간 종료를 분리한다. Catalog가 범위/반복/수량 검증, Schedule이 요청 종료까지 전개, HUD/전투 종료는 end/duration 사용. 최신 시간표 `ARKANOID_LEGION_APPROVED_SCHEDULE_V2_1.md`; 마지막 743초/900초 종료, 실제 전량 입장은 미검증. 다른 세부 정책/매핑 기존값 승인.
