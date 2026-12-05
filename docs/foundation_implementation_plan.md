# Arkanoid 게임 기반 구조 개발상세계획서

## 1. 작업 계약과 기준선

사용자의 「Arkanoid — 게임 기반 구조 구축」 1–18절을 요구사항 원본으로 적용한다. 이 문서는 그 요구사항을 파일, 데이터 계약, 작업 순서와 검증 기준으로 구체화한다. 작업 대상은 `C:/GPT-Workspace/arkanoid`이며 저장소는 https://github.com/xcliming-svg/arkanoid 이다. 프로젝트 루트 및 변경 경로에 적용되는 하위 `AGENTS.md`를 먼저 읽는다. `C:/GPT-Workspace/castle-arkanoid/demo/index.html`과 `UI_RULES.md`는 화면 구성과 에셋 역할을 파악하는 읽기 전용 참조다. 필요한 관찰을 `docs/reference.md`와 대조한다. HTML/CSS/JavaScript, Godot 로직, 임시 보정과 테스트 도구, 원본·가공 에셋 및 데모의 밸런스나 세부 규칙을 이식하지 않는다.

계획 작성 시 `main`의 HEAD는 `cf638e5`였으며 추적 파일의 staged/unstaged diff는 비어 있었다. `scripts/main.gd.uid`는 이미 미추적 상태였다. 구현 시작 시 HEAD, staged/unstaged 상태와 미추적 파일을 다시 확인한다. 이 계획 문서와 기존 사용자 파일을 보존하고 동일 파일에 변경이 있으면 실제 diff를 기준으로 작업을 맞춘다. 프로젝트에 한정하여 수정하고 외부 참조 프로젝트는 그대로 둔다. 별도 승인 없이 stage, commit, push, 원격 workflow 실행이나 배포를 수행하지 않는다.

README, 로컬 검증과 CI의 엔진 계약은 **Godot 4.7.2 Standard**, `project.godot`의 기능 수준은 `4.7`이다. 실제 실행 파일의 `--version`과 일치하는 Web 템플릿은 구현 환경에서 확인한다. Compatibility, 1024×576 논리 해상도, 16:9, 기존 stretch 모드 `canvas_items / keep`, Nearest를 유지한다. `Web` preset은 단일 스레드이며 GitHub Pages의 정적 호스팅을 유지한다. PC와 Web은 핵심 GDScript를 공유하고 종료, 포커스, 저장 지속성, 오디오 재생 제약만 필요한 호출 지점에서 처리한다. Steam은 장기 PC 배포 목표로 기록하고 Steam SDK/API, 신규 외부 라이브러리와 애드온은 도입하지 않는다.

현재 `scenes/main.tscn`과 `scripts/main.gd`는 검증용 시작 화면이다. 두 파일을 앱 진입점으로 재구성하는 것을 우선 검토하고 기존 UID 및 참조를 유지한다. `ARKANOID_SETUP_READY`는 새 진입점에서 초기화와 타이틀 부착이 성공한 경우에 한 번만 발생시킨다. 기존 `tools/verify.ps1`, `.github/workflows/deploy-web.yml`, `ARKANOID_VERIFY_OK`, Web 산출물 검사와 PCK 부팅 검사를 기준선으로 삼는다. 검증 계약 변경이 필요한 경우 이유를 기록하고 양쪽 소비자를 함께 점검한다.

## 2. 파일과 책임

아래 경로는 현재 저장소 구조에 맞춘 구현안이다. 기존 이름과 중복되거나 동일 책임을 분할할 근거가 없으면 합치고 결과 문서에 실제 경로를 쓴다.

| 경로 | 책임과 공개 연결 |
|---|---|
| `scenes/main.tscn`, `scripts/main.gd` | Bootstrap, 서비스 생성 및 주입, 화면·오버레이 호스트, 타이틀 최초 표시, 종료 및 전체 수명 관리 |
| `scripts/app/screen_router.gd` | 현재 화면과 전환 요청을 한 곳에서 소유. 화면 ID와 `PackedScene` 연결, 허용 전이 검사, 다음 화면 준비 및 교체, 실패 반환 |
| `scenes/title/`, `scenes/menu/`, `scenes/battle/`, `scenes/skill_tree/`, `scenes/result/` | 화면별 독립 `.tscn`과 필요한 표시 스크립트. UI는 타입이 지정된 의도 시그널을 발행하고 전달받은 표시 데이터를 렌더링 |
| `scripts/session/game_session.gd` 및 필요 시 인접 스크립트 | 세션 ID, 재개 지점, 성장 상태, 세션 단위 결과의 유일한 소유자. 개별 전투의 일시적 실행 상태는 전투 런타임이 소유. UI에 복사본 또는 읽기 API 제공 |
| `scenes/ui/`, `assets/ui/` | 공통 Theme, 필요한 재사용 버튼·패널, 일시정지·설정·확인 오버레이. 입력과 포커스는 앱/UI 경계에서 처리 |
| `scripts/persistence/` | 설정과 진행 파일의 검증·직렬화·복원·실패 반환. 저장 서비스는 화면 인스턴스나 UI 프리젠테이션을 받지 않음 |
| `default_bus_layout.tres`, `scripts/audio/` | Master, BGM, SFX 버스와 설정 적용. 필요 시 장면을 넘는 재생 플레이어를 앱 루트가 보유 |
| `assets/i18n/` | 번역 키와 한국어 리소스. 실제 글리프 검증을 거친 공통 폰트 구성 |
| `assets/…`, 필요 시 `scripts/content/` | 안정 ID를 가진 정의 리소스와 실제 사용처에 필요한 등록·조회. 자산 등록과 미래 콘텐츠 추가 절차는 문서화 |
| `tests/`, `tools/` | 검증 러너, 픽스처, 장애 주입, 기존 검증 스크립트. 런타임에서 참조하지 않으며 릴리스 export에서 제외 |
| `docs/architecture.md`, `README.md` | 구현 후 구조와 계약, 로컬 실행 및 검증 진입점, 확장 절차 |

앱 루트가 화면과 서비스에 의존성을 주입한다. 방향은 **UI 의도 → 앱 명령 → 세션/라우터/서비스 → 반환값 또는 타입이 지정된 시그널 → UI 표시**다. 세션 모델은 UI, SceneTree, 파일 I/O와 렌더링을 참조하지 않는다. 진행 저장은 세션에서 만든 스냅샷을 받아 검증하며 역직렬화 결과도 새 후보 객체로 넘긴다. 화면을 교체해도 앱 루트가 살아 있으므로 기본적으로 Autoload가 필요 없다. 실제 요구가 생기면 앱 씬 수명 밖에서 서비스를 유지해야 하는 이유를 기록한다. 전역 이벤트 버스, 문자열 동적 호출, 공유 가변 Resource, 사용처가 없는 매니저는 추가하지 않는다.

진입 시 세션 연결을 명시적으로 제공하고 해제 시 연결·타이머·입력 대상을 정리한다. 공유 Resource는 콘텐츠 원형으로 읽으며 개별 런타임 상태는 인스턴스에 둔다. 정의 ID는 파일명이나 한국어 표기와 독립된 고정 문자열로 한다. 필요한 정의만 등록하고 중복 ID, 잘못된 타입, 필수 리소스 누락을 로드 경계에서 검출한다. 진단에는 연산, 원인, 화면 ID 또는 리소스 경로를 남기며 파일 원문이나 개인정보는 출력하지 않는다.

## 3. 화면 전이와 수명

| 현재 상태 | 승인된 요청과 다음 상태 | 상태 보존 |
|---|---|---|
| Bootstrap | 초기화 성공 → Title | 초기화 중 입력 차단. 필수 화면을 열 수 없으면 진단과 복구 가능한 안내를 표시 |
| Title | 시작 입력 → Main Menu | 앱 설정 유지 |
| Main Menu | New Game 또는 유효한 Continue → Battle/Skill Tree, Settings 열기, Exit 요청 | 새 세션 후보 준비가 성공해야 메뉴를 떠남. Continue는 스냅샷의 유효한 재개 지점에 진입 |
| Battle | 세션 제어를 통한 Skill Tree 또는 최종 Result 요청, ESC → Pause | 개별 전투 결과와 세션 전체 결과를 별개 타입·신호로 처리. 전투 승패만으로 전체 결과를 자동 결정하지 않음 |
| Skill Tree | 세션 제어를 통한 Battle 또는 최종 Result 요청, ESC → Pause | 같은 세션 ID와 성장 값 유지. 전투 일시 상태의 보존 정책은 실제 게임 규칙으로 확정하지 않음 |
| Pause | Resume → 원래 화면, Settings 열기, Main Menu 또는 Exit 요청 | 원래 화면 인스턴스 유지. 메뉴 복귀에 성공하면 활성 세션을 정리하고 기존 영구 진행 파일은 별도로 보존 |
| Settings | 닫기 → 실제 진입점(Main Menu 또는 Pause) | Pause를 통해 왔다면 설정을 닫은 뒤에도 일시정지 유지 |
| Result | Success/Failure 표시 → Main Menu | 최종 결과 값은 세션에서 전달. 실패가 진행 파일을 삭제하거나 변경하는 정책은 유보 |
| Exit | 데스크톱 종료, Web 환경에는 지원 상태를 UI에서 표시 | Web에서 탭 닫기를 강제하지 않음. 종료 시 예약된 작업 또는 적용 중 저장의 처리 결과 확인 |

라우터는 전환 요청의 출발 화면, 현재 세션 유효성, 목적지 등록, 잠금 여부를 확인한다. 허용하지 않는 요청은 선택적 사용자 안내와 함께 이유를 반환한다. 후보 씬의 로드·인스턴스 검사와 의존성 연결을 먼저 완료하고 원래 화면은 성공이 확인될 때까지 유지한다. 각 단계가 실패하면 후보를 해제하고 기존 화면·세션·포커스를 복구한다. SceneTree 변경이 지연되는 경우 현재 요청이나 화면이 여전히 유효할 때만 완료 콜백을 반영한다. 전환 중 입력과 중복 요청을 차단하며 잠금 해제는 성공·실패 양쪽에서 보장한다. 연결을 반복 생성하지 않고 새 세션 진입 및 메뉴 복귀 시 이전 화면이 해제되는 것을 검사한다. 미확정 로딩·전환 연출은 만들지 않는다.

`InputMap`에 일시정지 액션을 두고 기본 UI 입력과 게임 액션을 구분한다. 가장 위에 열린 모달이 ESC를 한 번만 소비한다. 키 반복, 동시에 열린 확인창 및 버튼 연속 클릭을 막고 해당 조작에 대한 포커스를 모달 안에 둔다. 닫을 때 이전 Control이 유효하면 기존 포커스, 아니면 기본 탐색 위치를 복원한다. 전투 런타임과 오버레이의 process mode를 분리해 모달·일시정지·전환 중 진행을 멈춘다. 창 포커스를 잃으면 눌린 게임 입력을 정리하고 복귀 시 지난 입력을 다시 발행하지 않는다. 창 비활성 시 자동 일시정지 여부는 게임 기획으로 남긴다.

## 4. 진행 저장과 사용자 설정

진행 스냅샷과 사용자 설정은 별도 `user://` 파일과 별도 `schema_version`으로 읽고 쓴다. 개발 기본안은 진행 `user://progress_v1.json`, 설정 `user://settings_v1.json`이다. 필요 시 후보 이름을 바꾸되 파일 버전과 스키마 버전의 역할을 문서에 명시한다. 진행 v1의 최소 필드는 `schema_version`, `session_id`, `resume_point_id`, `growth`다. `resume_point_id`는 Battle/Skill Tree 중 등록된 안정 ID만 받는다. 성장 값은 빈 구조 또는 테스트에 필요한 최소 유효값을 받고 구현이 소비하지 않는 필드와 실제 콘텐츠 규칙을 미리 정의하지 않는다. 설정은 Master/BGM/SFX의 볼륨과 음소거를 보존한다. 메모리의 객체, NodePath, 씬 파일명, UI 문자열을 저장 ID로 쓰지 않는다.

- 읽기는 파일 존재, 크기 상한, 파싱, 루트 타입, 버전, 필수 필드, 숫자의 정수성·유한성·범위, ID 정합성을 검증한다. `missing`, `invalid`, `unsupported_version`, `io_error`, `ok`를 구분한다. 지원되는 마이그레이션은 버전별 검증 경계로 연결할 수 있게 하며 가상의 이전 버전을 구현하지 않는다. 유효한 재개 지점만 Continue를 활성화한다.
- 개발 단계에서 New Game은 초기 재개 스냅샷을 한 번 생성하여 정상 실행 경로에서 종료 후 Continue를 검증할 수 있게 한다. 이 동작은 기반 구조 검증용 체크포인트다. 정상 파일이 있으면 명시적 덮어쓰기 확인을 받은 경우만 교체한다. 취소 시 기존 파일과 앱 상태를 유지한다. 손상 또는 미지원 데이터의 원본을 보존한다. 이 경우 새 세션 진입이 필요하면 파일을 건드리지 않는 임시 세션임을 명확히 표시한다. 진행 저장이 필요한 미래 호출자를 위한 명시적 API는 실제 테스트에서 사용한다. 최종 슬롯 수, 자동 저장 주기, 전투 중 저장, 실패 시 진행 유지 정책은 정하지 않는다.
- 쓰기는 같은 디렉터리의 임시 파일에 기록, close 및 검증을 마친 뒤 교체한다. Godot에서 사용하는 파일 API의 반환값을 확인하고 Windows에서 대상이 존재할 때의 rename 동작을 검증한다. 단일 경로의 동시 쓰기를 막고 교체 직전 기존 정상 파일을 복구 가능한 이름으로 보존한다. 교체 실패 시 기존 파일을 복구하거나 명확하게 오류를 반환한다. 중단 후 재실행에서는 정상 본파일을 우선하고 교체 중 생성된 유효한 복구본만 사용할 수 있다. 지원하지 않는 버전이나 손상된 본파일을 오래된 값으로 조용히 덮지 않는다.
- New Game에는 같은 임시 후보와 전환 가드를 사용한다. 화면 준비가 끝나기 전 기존 진행 파일을 변경하지 않으며, 영구 교체가 실패하면 세션 활성화를 확정하지 않는다. 저장 완료 이후에 실패할 수 있는 작업을 남기지 않도록 교체 순서를 설계하고, 남는 실패 지점에는 복구 경로를 둔다. 읽기/쓰기 거부, 용량 부족과 중단을 테스트 디렉터리 또는 주입된 파일 연산 실패로 재현한다. 사용자 저장 파일이나 실제 디스크를 대상으로 장애를 유발하지 않는다.
- Web에서는 `user://` 사용 가능 여부와 같은 origin에서 새로고침한 뒤의 복원을 구분해 검사한다. 임시 프로필이나 브라우저 정책으로 지속성이 제한되면 상태를 안내하고 검사에서 기록한다. 브라우저 설정이나 저장소가 지속성을 허용하는지 확인하기 전 플랫폼 전체의 저장 보장을 주장하지 않는다.

## 5. UI·다국어·오디오·콘텐츠

- 공통 Theme 탑재 후 버튼과 패널을 `Control`/`Container`/anchor로 배치한다. Normal, Hover, Pressed, Disabled, Focus, Selected 각각을 기본 테마 또는 공통 스타일로 표현한다. 키보드 포커스와 선택 표시를 독립적으로 확인한다. 기본 또는 최소 리소스로 16:9 유지, 축소 가능성, 한국어 줄바꿈과 모달 포커스를 검사한다. 데모 규칙은 비교 시 참고하되 픽셀 수치와 표현을 완성 디자인에 편입하지 않는다.
- Godot TranslationServer와 등록된 번역 리소스를 이용해 `ko` 기본 및 폴백을 제공한다. 화면 문구, 확인·오류 메시지, 동적 값의 템플릿은 키로 관리한다. 번역 누락을 검사하고 런타임에서 안전한 공통 문구와 진단으로 복구한다. 한국어 글리프 표시를 실제 Windows/Web에서 확인하고 필요하면 공개·재배포가 확인된 최소 글꼴과 라이선스를 사용한다. 글자 길이, 줄바꿈, 치환, 수치 표시를 프레젠테이션에서 다룬다. `en`, `ja`, `zh`, `es`는 추가 예정으로 문서에만 기록하고 중국어 간체/번체는 유보한다.
- `Master`, `BGM`, `SFX` 버스가 시작에 존재하고 설정이 적용되어야 한다. 볼륨 단위·유효 범위를 설정 모듈에서 검사한다. 재생 정책은 앱이 소유해 BGM의 씬 간 유지, 동일 트랙 중복 방지, 씬 종료 시 단기 SFX 정리를 연결할 위치를 문서화한다. 오디오 없는 현재 상태에서 null 참조나 오류 없이 실행한다. 필요한 엔진 연결만 구현하고 최종곡, 효과음, 페이드, 씬별 배치와 일시정지 시의 최종 음향 연출은 유보한다. Web은 사용자 제스처 이전 자동 재생에 의존하지 않는다.
- 전장·스테이지·적·공/발사체·스킬·성장·효과·이벤트·규칙·추가 화면·오디오의 확장 지점을 문서화한다. 해당 소비자가 있을 때 정의를 `Resource`로 도입하고 원형과 가변 런타임을 나눈다. 필요한 정의의 경로, 고정 ID 및 누락·중복 처리 방법을 명시한다. 에셋 원본 위치, 가공 기록, 저작자, 라이선스, 공개 Git에 원본 포함 가능 여부 및 게임 패키지 배포 가능 여부를 따로 적을 수 있게 문서 양식을 둔다. 기존 에셋의 복사·가공과 시각 디자인 확정은 구현 범위 밖이다.
- 전투 물리·충돌, 적 AI, 데미지, 실제 스킬 트리와 스킬 효과, 경제·보상, 스테이지 구성과 밸런스는 구현하지 않는다. Battle과 Skill Tree는 실제 전환 API를 쓰는 최소 씬으로 만들고 게임 규칙 대신 테스트 러너가 합법적인 세션 명령을 발행해 반복 전환과 최종 성공/실패를 검증한다. 릴리스 화면에는 테스트 전환 버튼이나 강제 결과 메뉴를 노출하지 않는다. 테스트 시나리오, 입력 단축키, 전용 픽스처와 러너는 일반 부팅에서 부르지 않으며 Web 및 추가 배포 preset에서 제외한다. 기존 Web preset은 `all_resources`이므로 참조 제거와 별개로 필터 및 PCK 포함 여부를 확인한다.

## 6. 구현 순서

| 단계 | 실행 작업 | 단계 완료 기준 |
|---|---|---|
| 1. 기준선 확인 | 저장소와 하위 규약을 재확인하고 참조 데모를 검토한다. Godot 실제 버전, 템플릿, InputMap, 검증 경로를 확인한다. 가능하면 기존 검증을 실행해 출발 상태를 기록한다. | 사용자 변경이 보존되고 실제 엔진 및 검증 가능 범위가 기록됨. 적용 경로와 계획 차이는 코드 수정 전에 업데이트 |
| 2. 앱 셸 | Bootstrap, Title, Main Menu, 독립 씬 라우팅, 전환 가드와 오류 반환을 구성한다. 필요 시 실패 복구용 공통 표시를 추가한다. | 기존 import/부팅이 통과하고 타이틀이 붙은 뒤 기존 마커를 확인 |
| 3. 세션과 오버레이 | 화면과 세션을 연결하고 Battle/Skill Tree/Result 경로를 구성한다. Pause, ESC, Settings 복귀, 입력 및 포커스를 연결한다. | 반복 전환에서 같은 세션, 중복 입력 차단, 중간 화면에서 이어지는 상태가 확인됨 |
| 4. 저장·설정·플랫폼 | 분리 저장, 유효한 Continue, 새 게임 보호, 볼륨 및 음소거, 플랫폼 종료 차이를 가동한다. | 정상 복원과 쓰기 실패/중단 이후 정상 원본 보호를 확인 |
| 5. UI·번역·콘텐츠 | 공통 UI 상태, 한국어 키/폴백, 오디오 없는 경로, 필요한 Resource 경계, 테스트 export 제외를 연결한다. | 한국어 UI가 실행되고, 누락 파일의 복구와 릴리스 격리 기준을 만족 |
| 6. 검증·문서 | 요구사항·diff·타입/리소스 참조를 대조한 뒤 자동·수동 실행과 export를 시행한다. 장애를 수정하고 영향 검사를 재실행한다. 실제 코드로 문서를 갱신한다. | 검증표와 근거가 정리되고 남은 실패 및 환경 차단이 식별됨 |

각 단계에서 **요구사항 대조 → 코드/의존성·상태 검토 → 정적 검사 → 실행 → 원인 수정 → 영향 범위 회귀 검사**를 적용한다. 경고, 객체 누수, 해제 참조, 초기화 순서, 늦은 콜백, 시그널 중복, 타입·범위, 누락·중복 ID, NaN/INF, 빈 데이터, 스타일과 경로 대소문자를 해당 변경 경계에서 확인한다. 실제로 실행되는 경로가 있어야 단계 완료로 본다. 같은 실패가 반복되면 가설·전제와 전환 또는 저장 설계를 다시 확인한다. 실패를 숨기는 로그 변경, 검증 조건 완화, 테스트 기대값 임의 변경이나 기능 삭제로 통과시키지 않는다.

## 7. 검증 명령과 인수 테스트

Windows PowerShell, 저장소 루트 기준 명령이다. 엔진이 PATH에 없으면 README의 `-Godot '<설치 경로의 콘솔 실행 파일>'` 인자를 쓴다. `@se`에서 PowerShell 실행 도구를 사용할 때는 도구가 요구하는 정확한 명령 승인을 따른다. 처음과 마지막의 기준선·변경 확인은 읽기 전용 Git 도구를 사용할 수 있다. 코드 편집 및 독립 검사는 환경에서 가능한 범위까지 진행한다.

```powershell
git status --short --branch
git diff --cached --stat
git diff --check
.\tools\verify.ps1
.\tools\verify.ps1 -Export
```

`verify.ps1`은 버전, 헤드리스 import, 시작 마커를 확인한다. `-Export`는 `Web` release export, 크기가 0보다 큰 `index.html`, `index.wasm`, `index.pck`, PCK 헤드리스 실행을 검사한다. 필요한 GDScript 정적 검사와 시나리오 실행을 기존 검증 진입점 또는 후속 명령에 붙이고 명령·판정 기준을 기록한다. 각 검사는 종료 코드, 마커, 오류·누수 로그와 필요 시 산출물로 판단한다. 실제 UI 검증은 Godot F5 또는 버전이 확인된 실행 파일로 진행한다. Web 산출물은 기존 preset의 정적 호스팅 조건에 맞춰 로컬 HTTP로 구동하고 Chromium 계열 브라우저에서 콘솔, 입력, 저장 리로드를 확인한다. 로컬 브라우저 검사에서 Pages 배포를 트리거하지 않는다.

| ID | 검사 | 통과 기준과 관찰 근거 |
|---|---|---|
| T01 | 초기화, Title, Main Menu | 시작 화면이 뜨고 마커가 1회 출력됨. 타이틀에서 입력으로 메뉴 진입. 설정과 데스크톱 Exit의 정상 동작 |
| T02 | New Game / Continue | 빈 파일 기준 Continue 비활성. New Game으로 초기 상태 생성과 Battle 진입, 종료·재실행 뒤 Continue로 재개. 기존 정상 파일 덮어쓰기 취소 시 파일 바이트 및 세션 유지 |
| T03 | 진행 파일 방어 | 손상/미지원 버전/잘못된 타입·범위·ID/초과 크기/읽기 오류를 분별. 유효하지 않으면 Continue 제한. 기존 원본 보호 |
| T04 | 쓰기 실패와 중단 복구 | 쓰기/교체 실패, 디스크 부족에 해당하는 실패, 교체 중 중단 재현. 사용 가능한 기존 정상 상태 유지 또는 복구, 임시 파일이 정상 저장으로 오인되지 않음 |
| T05 | 화면 반복과 세션 수명 | Battle↔Skill Tree를 여러 차례 실행하고 세션 ID·테스트 성장 값이 동일함을 확인. Pause에서 화면 인스턴스·전투 상태 유지. Main Menu 복귀 후 새 세션 생성 시 이전 연결·상태 정리 |
| T06 | Pause, 설정, 입력 | 두 세션 화면에서 ESC, 메뉴 열기·닫기 및 Resume. 메인 메뉴/연결된 Pause에서 설정을 열고 원래 지점으로 복귀. 키 반복·중복 클릭·중첩 모달·전환 중·포커스 상실 시 중복 실행 없고 전투 진행이 차단됨 |
| T07 | 결과와 에러 화면 | 테스트에서 성공/실패를 별도로 요청하고 결과 표시 후 양쪽 모두 메인 메뉴 복귀. 개별 전투 승패만으로 최종 분기되지 않음. 허용되지 않은 이동, 씬 누락이나 로드 실패 시 기존 화면·세션·입력 복구 |
| T08 | 사용자 설정, 다국어, 오디오 | 설정 파일에서 볼륨·음소거 복원, 진행 파일과 독립. 오디오 리소스 없이 정상 실행. 한국어 글리프/치환/길이, 다른 환경 언어에서 한국어 폴백, 누락 키 진단 확인 |
| T09 | 반복 생성·해제와 정적 오류 | 타입, 리소스 경로·UID·참조·InputMap이 유효. 여러 전환 뒤 오류/누수 로그, 중복 시그널, 늦은 콜백 없음 |
| T10 | 네이티브 UI | 실제 창에서 16:9/스케일, 마우스·키보드 동작, 포커스 및 공통 UI 상태 확인. 종료가 프로세스에 반영됨 |
| T11 | Web 산출물·격리 | 버전 일치 템플릿으로 export 성공. 필수 산출물의 존재·크기, PCK 부팅 마커, 테스트 폴더·러너·픽스처 미포함을 확인. PCK 부팅 결과와 브라우저 실행 결과를 별도 기록 |
| T12 | Web 브라우저 | 같은 origin에서 UI·Canvas 포커스, ESC·단일 스레드 실행, 브라우저 콘솔과 한국어 표시, 저장 허용 프로필의 리로드, Web 종료 처리, 오디오 제약의 영향을 확인 |

자동 테스트에서 임시 픽스처와 앱 명령을 사용하고 필요할 때만 장애 주입을 추가한다. 테스트 저장 디렉터리는 개발용 일반 `user://` 파일과 구분한다. 플랫폼 또는 권한이 없어 실행할 수 없는 검사는 정확한 명령·실행 위치·기대값과 차단 원인을 남긴다. 네이티브 UI나 브라우저의 결과를 헤드리스 실행으로 대체하지 않는다. 기능·검증은 `PASS`, `FAIL`, `NOT_RUN`, `N/A`로 기록하고 `NOT_RUN`을 통과율에 포함하지 않는다.

## 8. 문서와 최종 보고

`docs/architecture.md`에 실제 디렉터리, 의존성과 공개 계약, 화면 전이와 수명, 저장 스키마/복구 및 마이그레이션, 번역/오디오/에셋 등록 방식, 신규 씬 추가 절차를 기입한다. README의 임시 검증 화면 설명을 실제 범위와 실행·테스트 명령으로 갱신한다. 상시 규약의 위치는 `AGENTS.md`로 유지한다. 문서에는 확정된 기반과 후속 기획을 구분해 기록한다.

최종 보고에는 변경 파일, 현재 구조와 이전 구조의 차이, 선택한 설계와 근거, 원본 1–18절별 구현/검증 결과, 실제 실행 명령, T01–T12별 상태와 근거, 발견한 결함·수정 및 재실행, 남은 위험, 미확정 사항, 확장 방법을 포함한다. 작업 중 확인한 사용자 변경과 보존 결과도 기록한다. 임시 전투 및 스킬 씬은 검증용 기반으로 적고 실제 게임플레이 구현률에 합산하지 않는다. 필수 검사를 실행하지 못했거나 실패 상태이면 해당 부분을 미검증 또는 미완료로 보고한다.

## 9. 구현 착수 시 기준선 및 환경 차이 (2026-12-05)

- HEAD `cf638e5`, `main...origin/main`, staged/unstaged 추적 파일 diff 없음. 미추적 `docs/foundation_implementation_plan.md`, `scripts/main.gd.uid` (기존 UID `uid://b457ef62vv36f`) 보존. 하위 AGENTS.md 검색 결과 루트 외 없음.
- README/project.godot/Web preset/verify.ps1/CI 확인: 4.7.2 계약, Compatibility, 1024×576, canvas_items/keep, nearest, Web 단일 스레드 유지. 기존 .godot 캐시와 build/web 산출물 존재는 확인했으나 현 실행 파일/템플릿 및 산출물 유효성을 증명하지 않음.
- 참조 데모 HTML 및 UI_RULES.md 읽기 전용 조회: 1024×576/32 격자, 메뉴·전장·트리·설정·전투 결과, 버튼 상태/포커스 규칙 확인. docs/reference.md와 일치하는 관찰만 활용하며 코드·수치·에셋을 이식하지 않음.
- SE PowerShell 도구는 정확한 명령별 명시 승인 없이는 실행 불가. 현재 그 승인이 없어 실제 엔진 버전/템플릿, 기준선 실행, 실행 검사, export/PCK, 실제 UI/브라우저 검증을 진행할 수 없다. 읽기/쓰기 도구로 독립 가능한 구현 및 소스 대조를 진행하고 모든 실행 미확인 항목은 NOT_RUN으로 남긴다. 원래 엔진·CI 계약은 변경하지 않는다. 별도의 원본 1–18절 문서는 제공되지 않아 본 계획서의 계약을 구현 기준으로 사용한다.
- 단계별 구현: (2) 독립 화면과 라우터, (3) 세션/모달/입력, (4) 버전별 저장과 복구 및 오디오, (5) 공통 UI/번역/격리, (6) 시나리오 검증 코드와 구조 문서 및 Git 대조. 한국어는 우선 플랫폼 폰트 후보로 구성하며 실제 글리프 확인 전 배포 적합성을 보장하지 않는다.

## 10. 구현 및 검증 기록 (2026-12-05)

- 구현 범위: 앱 셸/독립 화면, 라우팅 후보와 commit/abort, 세션과 결과, 모달과 ESC, 진행/설정 v1 파일, 트랜잭션, 오디오 버스, 공통 Theme/ko.po, 테스트 격리 및 PCK 검사 도구, README/architecture.md. 전투/스킬 등 실제 게임 규칙과 Steam 연동은 제외.
- 최종 소스 대조: 읽기 도구로 25개 코드/설정/리소스 파일 재조회. 명시적 res:// 리소스 참조 43건, 번역 키 34개 및 코드 리터럴 사용 55건, 동적 버스 키 3개, 다섯 화면 ID, 시작 마커 소스 1개, 테스트 참조 및 export 제외 필터, GDScript 들여쓰기/후행 공백 검사에서 발견된 불일치 0건. 이는 문자열/경로 기반 검사이며 GDScript 파서, 엔진 import, 실제 실행을 대체하지 않는다.
- 소스 검토 수정: 앱의 개별 전투 결과 시그널 분리, 세션 생성 방식 단순화, 포커스 Control 타입 명시, 저장 경로의 부모 디렉터리 확인, 임시 파일 원문 바이트 검증(숫자 JSON 왕복 표기 차이 회피), Master 버스 명시 및 설정 적용 전 검사, 볼륨 치환의 번역 키화, 소스와 분리된 PCK 마운트 검사. 변경 후 소스 대조 재실행. 런타임 오류의 재현/수정은 실행 권한 제약으로 미실시.
- Git 읽기 전용 확인: main HEAD cf638e5 유지, staged diff 없음. 추적 파일 변경은 README.md, export_presets.cfg, project.godot, scenes/main.tscn, scripts/main.gd. 기존 사용자 계획서 및 main.gd.uid 보존; verify.ps1, CI, AGENTS.md, reference.md 변경 없음. commit/push/원격 배포 없음.

| ID | 상태 | 작성된 검사 또는 차단 사유 |
|---|---|---|
| T01 | NOT_RUN | 초기화/Title/Menu 시나리오 작성. 엔진 및 실제 Exit 미실행 |
| T02 | NOT_RUN | New/Continue/재생성/취소 바이트 비교 시나리오 작성 |
| T03 | NOT_RUN | 손상/버전/타입/범위/크기/경로/임시 세션 테스트 작성 |
| T04 | NOT_RUN | 임시 기록·승격·복구 실패 주입 및 중단 상태 복구 시나리오 작성 |
| T05 | NOT_RUN | 반복 전환, 성장/ID, 화면 인스턴스 및 명시적 체크포인트 테스트 작성 |
| T06 | NOT_RUN | ESC/echo/모달/입력 차단 테스트 작성; 실제 포커스·중복 클릭 검증 필요 |
| T07 | NOT_RUN | 개별/최종 결과, 등록 누락과 실패 전환 테스트 작성 |
| T08 | NOT_RUN | 설정 독립, 오디오 복원, 한국어 폴백/누락 키 테스트 작성; 실제 글리프 미확인 |
| T09 | NOT_RUN | 소스 참조 대조만 통과, 엔진 파서/반복 실행/누수 미검사 |
| T10 | NOT_RUN | 실제 네이티브 UI 및 종료 미검사 |
| T11 | NOT_RUN | export 제외 필터 확인, 새 export/PCK 실행/격리 미검사 |
| T12 | NOT_RUN | 실제 Web 브라우저 및 리로드/저장/콘솔 미검사 |

실행 차단 공통 사유: SE PowerShell 명령별 명시 승인 없음. 정확한 실행 명령과 검사 기준은 README 및 architecture.md 참조. Godot 실행 및 템플릿 버전 미확인. 원본 요구사항 1–18절은 별도 원문 부재로 본 계획서 기준만 대조. 시스템 폰트 후보의 Web 한국어 표시, Windows 파일 교체 및 실제 디스크 장애, Web IndexedDB 복원, 생성되는 UID, 프로세스 간 동시 파일 접근과 정전 내구성은 남은 위험. 최종 인수 상태는 미완료이며 T01–T12에 대한 PASS는 주장하지 않는다.

### 후속 실행 검증 1차
승인된 `git status --short --branch`, `git diff --check`, `godot --version`, `Get-ChildItem "$env:APPDATA\Godot\export_templates"`, `.\tools\verify.ps1` 실행. 명령 묶음 종료 코드 1. Git 상태 유지, diff --check 오류 출력 없음, 4.7.2.stable 템플릿 디렉터리 존재. godot 및 godot_console PATH 탐색 실패(CommandNotFoundException). 기존 verify.ps1은 7행에서 중단되어 import/기동은 NOT_RUN. 읽기 전용 파일명 검색에서 C:/GPT-Workspace/not use/godot/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe 등 후보 3개 발견; 실제 바이너리 버전과 Web 템플릿 파일은 추가 실행 확인 필요. CI 버전 및 PATH 설정은 변경하지 않음.

### 2026-12-06 후속 실행 검증 2차 및 동일 명령 재검증
승인된 PowerShell 명령: `$Godot = "C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"`, `& $Godot --version`, `Get-ChildItem "$env:APPDATA\Godot\export_templates\4.7.2.stable"`, `.\tools\verify.ps1 -Godot $Godot`, `& $Godot --headless --path . --script res://tests/foundation_runner.gd`, `.\tools\verify.ps1 -Godot $Godot -Export`.
- 실제 엔진 `4.7.2.stable.official.ed1daf0bf`, 단일 스레드 debug/release Web 템플릿 및 Windows 템플릿 존재. 기존 검증, import, startup, export 파일 크기, PCK boot PASS. 기존 환경 계약 일치.
- 최초 시나리오: 83개 중 9 FAIL (T02 valid read, T04 replace/ignore temp/recovery 3건, T08 settings independent, T05 growth and id stable 4건). 명령 전체 최종 종료코드 0과 중간 assertion 실패를 구별. JSON 해석 시 버전/성장 정수의 실수 타입 복원 문제가 실패 원인으로 확인됨. 기존 기대값 유지하고 schemas.gd에서 모든 필드 검증 후 read 시에만 version/growth int 및 volume float 정규화. json_store.gd의 validator read 경계에서 이를 요청; T02/T08 타입 회귀 검사 2건 추가.
- 최초 export 로그에서 이전 build/web 산출물 PNG 및 import 메타데이터가 재패킹되는 것을 발견. export_presets.cfg에서 build 폴더를 제외하고 로컬 Git 무시 상태인 build/.gdignore 작성. 기존 빌드 파일은 삭제하지 않음. 이후 export 로그에서 build 및 tests/tools/docs 리소스 경로 미관찰.
- 동일 승인 명령 재실행: `ARKANOID_FOUNDATION_CHECKS 85 failed=0`, `ARKANOID_FOUNDATION_OK`, 기존 두 verify 실행의 `ARKANOID_VERIFY_OK` 및 startup marker 확인. SCRIPT ERROR/ERROR/누수 문구 미검출(반환 로그 기준). 예상 장애 주입 경고 10건: 저장 실패/복구 실패, 잘못된 진행 파일, 누락 번역/씬. 새 PCK 4,842,932 bytes 확인. Git staged diff 없음 및 신규 엔진 생성 .gd.uid 11개 확인, 기존 main.gd.uid 유지.
- 후속 단계: tests/native_ui_runner.gd 추가(독립 user:// 픽스처, 네이티브 Viewport GUI 입력/폰트/스크린샷/종료 확인), tools/check_pack.gd의 금지 경로에 build 및 신규 네이티브 검사기 추가. 두 파일 및 후속 독립 PCK 검사, --check-only, native GUI, 브라우저 검증은 새로운 명령 승인 전 미실행. T01/T02/T06/T08/T09/T10/T11/T12는 전체 인수 기준 일부가 미확인. T03/T04/T05/T07 자동 검사 통과; 실제 OS 권한/정전/플랫폼 간 시각 검사는 별도 한계. CI/verify.ps1 수정 없음, stage/commit/push/deploy 없음.

### 2026-12-06 후속 실행 검증 3차
- 승인 명령: `.\tools\verify.ps1 -Godot $Godot -Export`, scripts/tests 각 .gd에 `& $Godot --headless --path . --check-only --script res://<경로>`, build/pack_qa_<GUID> 빈 프로젝트의 `& $Godot --headless --path $tmp --script res://check_pack.gd -- $pack`, `& $Godot --path . --script res://tests/native_ui_runner.gd`, Get-Command python/py/node/msedge/chrome, git diff --check 및 git status. Godot 절대경로는 2차와 동일.
- 기존 verify -Export PASS, 13개 개별 GDScript EXIT=0, ARKANOID_PACK_ISOLATION_OK / PACK_CHECK_EXIT=0, ARKANOID_NATIVE_UI_CHECKS 22 failed=0 / ARKANOID_NATIVE_UI_OK / NATIVE_UI_EXIT=0. 반환 로그의 SCRIPT ERROR/ERROR/누수 없음. git diff --check 오류 없음, 기존 변경 및 미추적 UID 보존.
- 실제 네이티브 렌더링 캡처 5개(native_title, menu, settings, pause, scaled)를 읽어 한국어 표시, 배치 및 포커스 상태를 육안 확인. Viewport GUI 입력을 통한 키보드/마우스, ESC 중첩 복귀, 800×600 스케일, 새 게임/이어하기, 종료 확인 통과. 실제 OS 포커스 상실·모든 버튼 시각 상태 및 별도 프로세스 재실행은 추가 확인 필요.
- Python 3.11 및 Node 실행 파일 PATH 확인. 브라우저 실행 파일은 PATH에서 발견되지 않아 설치 표준 위치를 확인하는 로컬 Chromium QA 스크립트 tools/web_qa.mjs 작성. 외부 패키지 설치 없음, 신규 격리 프로필·loopback 임시 HTTP, CDP 콘솔/렌더 캡처/입력/IndexedDB 저장 및 같은 origin reload 검사. Node WebSocket 및 설치 브라우저 실제 가용 여부, 실행 결과 및 Web 한국어 표시 미확인. 명령별 명시 승인 없이는 실행 불가.
- 현재 T01/T03/T04/T05/T07/T09/T11 통과 근거 확보. T02/T06/T08/T10/T12는 전체 세부 기준 중 미확인 항목이 있으므로 보수적으로 NOT_RUN 유지(이미 통과한 하위 검사는 위에 별도 기록). CI/verify.ps1 변경 없음, stage/commit/push/deploy 없음.

### 2026-12-06 Web 검증 1차 및 결함
승인된 `node --check tools/web_qa.mjs`, `node tools/web_qa.mjs`, `git diff --check`, `git status --short --branch` 실행. Chrome 설치 경로 확인, Web QA 9/9 자동 assertion 및 콘솔 오류 0건. WebGL2 Compatibility, 단일 스레드, Canvas, 입력, IndexedDB, 동일 origin reload 복원 확인. 그러나 build/web_qa_W7fZlu 화면 캡처 육안 검사에서 모든 한국어가 대체 글리프로 렌더링됨. T12 FAIL, T08 Web 글리프 FAIL. 자동화 성공과 전체 인수 실패를 구분.
- 수정 계획: 시스템 글꼴에 의존하지 않고 공식 google/fonts의 Noto Sans KR(OFL 1.1, 저작권 Adobe, Reserved Font Name Source) 원본 및 OFL.txt를 신규 반입하여 PC/Web 공통 Theme에 적용. https://raw.githubusercontent.com/google/fonts/main/ofl/notosanskr/OFL.txt 확인. 기존 참조 데모의 에셋은 복사하지 않음. 원본 파일 해시·출처·라이선스 동봉 확인 예정. 앱 부팅 시 필수 한국어 글리프 진단 추가 및 Web Continue 실제 화면 비교/Exit 제한 검사 추가. 현재 폰트 바이너리 다운로드 및 새 Export는 미실행, 소스 변경 이후 기존 export는 이전 버전. 신규 정확한 실행 명령 승인 필요.

### 글꼴 선택 변경 (사용자 지정)
Noto Sans KR 계획 취소(다운로드 미실행). castle-arkanoid/demo의 읽기 전용 조사에서 Fusion Pixel 8/10/12px proportional TTF/WOFF2 v2026.11.10 및 7개 지역별 변형, OFL 및 원천 LICENSES 확인. 참조 폰트 파일은 복사하지 않는다. 공식 TakWolf/fusion-pixel-font GitHub release 2026.11.10의 10px proportional TTF archive를 API metadata SHA256 검증 후 직접 다운로드하도록 tools/install_fusion_font.ps1 작성. 현 기반 UI에는 10px 정수배를 적용; 8/12px는 향후 콘텐츠 UI에서 필요할 때 별도 검토. ko/latin/ja/zh_hans/zh_hant/zh_hk/zh_tw 7종 및 OFL/원천 3종 라이선스 모두 포함 예정. 한국어 기본, 언어 선택 시 지역별 글꼴을 사용하도록 로딩 경계 마련; 실제 다국어 번역 구현은 이번 범위 외. 폰트 바이트·라이선스 PCK 검사 및 Web 글꼴 마커 추가. 다운로드·Import·전체 회귀 검사는 아직 미실행(새 명령 승인 필요).

## 11. 최종 통합 검증 (2026-12-06)
- 승인된 `.\tools\install_fusion_font.ps1` 실행: GitHub 공식 release asset digest 대조 성공, `ARKANOID_FUSION_DOWNLOAD_OK cccdaef5abca366b014895981c1856e7831e617a0cff7f2326515848fd5c0935`. 7개 원본 지역 TTF 및 OFL/원천 3종 라이선스, SOURCE.txt 확보. demo에서 복사하지 않음. Godot가 7종을 pixel font로 인식하고 import 메타데이터 생성. 런타임 Theme 폰트 지정, antialias/subpixel 비활성화, 10px 정수배 UI 크기 적용. PCK 내 font/import, 4개 license notice 확인. PCK 14,044,224 bytes (기존 4,842,932 bytes 대비 증가).
- 기존 승인 2차/3차/Web 명령 그대로 재실행. `ARKANOID_VERIFY_OK` (import, startup, Web export 및 PCK boot), `ARKANOID_FOUNDATION_CHECKS 85 failed=0` / `ARKANOID_FOUNDATION_OK`, 13개 --check-only EXIT=0, `ARKANOID_PACK_ISOLATION_OK` / PACK_CHECK_EXIT=0, `ARKANOID_NATIVE_UI_CHECKS 22 failed=0` / `ARKANOID_NATIVE_UI_OK` / NATIVE_UI_EXIT=0. 네이티브 캡처에서 픽셀 글꼴/설정/스케일 확인.
- Web 최초 글리프 실패 해결 확인(build/web_qa_Sw0kEx). 추가 Exit 전체 화면 바이트 비교는 disabled 클릭 때 Resume 포커스 테두리가 해제되어 12개 중 1 실패. 두 캡처에서 실제 모달 유지 및 Exit 비활성 확인. 비교 영역에서 포커스 테두리를 제외하고 ESC 이후 Battle 화면까지 검사하도록 테스트 수정(앱 동작 변경 아님), 13/13 통과(build/web_qa_XVuesY).
- 최종 동일 Web 승인 명령 재실행: `node --check tools/web_qa.mjs`, `node tools/web_qa.mjs`, `git diff --check`, `git status --short --branch`. `ARKANOID_WEB_QA_CHECKS 16 failed=0` / `ARKANOID_WEB_QA_OK`. 추가 BGM 42%/SFX mute 저장 및 동일 origin reload 유지, 진행 파일 독립 확인. 최종 캡처 및 console.json: build/web_qa_viijEW. 실제 한국어 UI 정상, 콘솔/런타임 오류 0. 실 오디오 음원과 autoplay 재생은 범위 밖. 네이티브 캡처 build/ui_qa. Git diff --check 오류 없음, staged diff 없음, commit/push/deploy 없음.

| ID | 최종 판정 | 근거 및 잔여 범위 |
|---|---|---|
| T01 | PASS | 시작 마커, 네이티브 Title→Menu, 설정/Exit, 정상 프로세스 종료 |
| T02 | NOT_RUN | 새 게임/이어하기/덮어쓰기 취소 바이트 비교, Web 엔진 reload 재개 PASS; 별도 네이티브 프로세스 종료 후 재실행 미검사 |
| T03 | PASS | 손상/미지원 버전/타입/범위/ID/크기/경로 오류 원본 보호 |
| T04 | PASS | 임시 기록/교체/복구 실패 주입 및 backup 회복, orphan tmp 무시. 물리적 디스크 부족/전원 차단은 미재현 |
| T05 | PASS | 반복 Battle↔Skill Tree, ID/성장, Pause 인스턴스, 새 세션 정리 |
| T06 | NOT_RUN | ESC, echo, 중첩, 입력 차단 및 실제 GUI 포커스 복원 PASS; 실제 OS focus-loss/입력 경쟁 미검사 |
| T07 | PASS | 개별/최종 결과 분리, 양쪽 결과/메뉴, 누락 씬 실패 복구 |
| T08 | PASS | PC/Web 한국어 표시, 폴백/누락 키, 볼륨/mute 복원, 진행 파일 독립, 음원 없는 상태 정상 |
| T09 | PASS | 13개 parser, 반복 전환/노드 개수, 오류/누수 메시지 미검출(검사된 경로 한정) |
| T10 | PASS | 실제 native 창 22/22, 5개 캡처, 마우스/키보드/포커스/스케일/종료 |
| T11 | PASS | Web export 필수 산출물, PCK boot, 독립 격리 및 폰트/라이선스 확인 |
| T12 | PASS | Chrome Web 16/16 및 시각 검증, 단일 스레드/Canvas/ESC/저장/설정/reload/Exit/콘솔 확인; 음원 재생 하위 검사는 N/A |

총 PASS 10, FAIL 0, NOT_RUN 2, N/A 0(T 단위). 123개 개별 assertion(85+22+16) 및 13개 parser 검사 통과. NOT_RUN은 통과로 합산하지 않음. 범위: 기반 구조, 전투/스킬 실규칙/최종 아트/실오디오 및 추가 언어 번역 제외. 1–18절 별도 원문 부재로 계획서 기준 대조만 가능. 실제 OS focus-loss, 프로세스 간 저장 잠금/전원 차단, 별도 native restart, 다국어 전체 렌더링, Chrome 외 기기/브라우저는 잔여 검증. 현재 main 변경은 로컬 작업 트리이며 원격 배포하지 않음.

## 12. 잔여 인수 검증 종료 (2026-12-06)
- T02/T06 보강: tests/native_ui_runner.gd에 고정 seed/resume 자식 모드, 고유 격리 user:// 픽스처, 15초 자식 종료 제한, 종료 코드/프로세스 ID/저장 스냅샷 대조, 네이티브 focus_exited 관찰, held pause 해제, 기존 Pause 및 Battle process disabled 유지, 실제 GUI echo 및 빠른 중복 클릭 검사 추가. Windows 실제 네이티브 렌더링 환경 사용. 정상 사용자 저장 파일 미접근. 생산 스크립트 수정 없음.
- 승인 3차 명령 최초 재실행: 29개 중 T02 자식 프로세스 관련 3 FAIL; T06 포커스 상실/held action 해제/일시정지 유지/echo PASS. 첫 실패의 정확한 원인은 로그 미수집으로 미확정. 자식별 --log-file, 인자/종료 코드 출력 보강 후 동일 명령 재실행 29/29 PASS, 두 서로 다른 PID(1920,15688) exit=0 및 일치 스냅샷 확인. GUI 중복 클릭 검사 추가 후 동일 명령 재실행 30/30 PASS, 두 서로 다른 PID(20200,13420) exit=0. ARKANOID_NATIVE_UI_CHECKS 30 failed=0, ARKANOID_NATIVE_UI_OK, NATIVE_UI_EXIT=0. 자식 로그 build/ui_qa/restart_seed.log 및 restart_resume.log. 13개 --check-only, verify -Export, PCK 독립 격리, git diff --check 모두 PASS. 반환 로그에서 SCRIPT ERROR/ERROR/누수 없음.
- 최신 export 대상 동일 승인 Web 명령 재실행: ARKANOID_WEB_QA_CHECKS 16 failed=0, ARKANOID_WEB_QA_OK, console errors=0. 캡처 및 로그 build/web_qa_6E1a6n. 이전 85/85 foundation 결과 유효(생산 코드 미변경). 최신 테스트 결과 기준 총 131개 부모 러너 assertion(85+30+16), 별도 자식 assertion 4개 및 13개 개별 parser 검사 통과.
- 이전 11절 최종 판정 중 T02, T06을 PASS로 갱신한다. T01–T12 모두 PASS(12/12), FAIL 0, NOT_RUN 0, N/A 0(T 단위). 실행한 계획서의 기반 검증 시나리오 범위에 한정. 실제 음원 재생은 하위 N/A, 물리 디스크 부족/전원 차단 및 모든 입력 경쟁 조합, 다른 브라우저/기기와 전 언어 번역/시각 검사는 보장하지 않음. 별도 1–18절 원문은 미제공. 신규 게임플레이 및 최종 아트 범위 외. Git stage/commit/push/deploy 미실행, 기존 CI/verify.ps1 보존.
