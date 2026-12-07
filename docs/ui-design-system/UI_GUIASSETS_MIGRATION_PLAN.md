# GuiAssets 기반 UI 이전 및 공통 디자인 시스템 교정 — 상세기획서 조사 초안

- 조사일: 2026-12-07 (KST)
- 대상: `C:/GPT-Workspace/arkanoid`, `main`, HEAD 단축 SHA `0eca713` (`Refine Phase 6 UI states and purchase input handling`)
- 읽기 전용 원본: `C:/GPT-Workspace/castle-arkanoid`, `devel`, HEAD 단축 SHA `2519a20`
- 상태: **Before PASS / CC0 subset 17 crop·26 PNG 재현 PASS / 공통 생성 Theme 연결 및 After 통합 2087/2087 PASS / 6해상도 대표 화면 직접 검토 완료 / 전체 이전 인수 미완료**. 앞선 NOT_RUN은 이력. Stone/b·HP·Willosuna 권리/계보 미확정 보류, artwork 미채택 유지. 최신 근거 §13.
- 착수 당시 대상 작업 트리·스테이징 깨끗함. 원본은 `AGENTS.md`, `export_presets.cfg` 수정 및 기존 미추적 파일 다수. 대상에는 이번 문서·QA·생성기·승인 에셋·Theme/공통 UI 수정이 존재한다. 원본 변경·삭제, Git stage/commit/push/deploy 금지.
- 조사한 지침: 양쪽 루트 AGENTS, 원본 demo/AGENTS, 대상 docs/ui-design-system/AGENTS. `UI_DESIGN_SYSTEM.md` DS-01~20, `UI_MIGRATION_PLAN.md`, `PHASE_6_EXECUTION_PLAN.md`, `UI_PRODUCT_STANDARD.md`, `UI_ASSET_GUIDE.md`, `UI_COMPONENTS.md`, `UI_INTERACTION_SPEC.md`, `UI_VALIDATION.md`, `UI_VALIDATION_LOG.md`, `UI_ASSET_MANIFEST.json`을 참조했다. 역사 기록과 신규 측정을 구분한다.

## 1. 기준선 및 적용 게이트

README: Godot 4.7.2 Standard/GDScript/Compatibility. `project.godot`: `res://scenes/main.tscn`, viewport 1024×576, canvas_items/keep, GL Compatibility, nearest 기본. `export_presets.cfg`: Web preset, 단일 스레드, all_resources, docs/tools/tests/build 제외, build/web/index.html 출력. 실제 바이너리와 템플릿의 현재 설치 상태는 재확인 필요. 이전 검증 문서의 콘솔 실행 파일 경로: `C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`. 이전 엔진 문자열 4.7.2.stable.official.ed1daf0bf.

기존 최종 인수 기록(2026-12-06): 11단계 PASS, 모델 969/969, Foundation 91/91, Phase6 Native 843/843, 기존 Native 30/30, Web 58/58, 총 1991/1991. 역사적 기록이며 이번 검사 결과가 아니다. `build/ui_standard_final/`의 PNG, assertions.json 및 로그 존재 확인; 문서가 지목한 `build/web_qa_sKR3PX/` 폴더 존재 확인. 최신 캡처 생성 당시 SHA/데이터와 현재 HEAD의 연결, 이미지의 실제 출력 크기/DPR/시각 판정은 추가 확인 필요. 기존 소스 캡처 후보는 `docs/ui-design-system/.qa/`에 있을 수 있으나 구체적인 실행 디렉터리는 미확인. 기존 QA runner의 source-only 모드 사용. 원본에 쓰지 않고 별도 profile 및 출력으로 브라우저 실행.

Native runner `tests/ui/phase6_native_runner.gd`는 `phase6_fixture.gd`, `ui_gallery.tscn`, 실제 `MainScene` 및 `Store`를 사용. `matched_source_battle` L115, `matched_source_tree` L131, `matched_source_tree_all` L142, `matched_source_tree_detail` L145, `matched_source_battle_wall` L169 캡처 호출을 확인. 상태 데이터의 실제 값 및 원본 대응을 다시 읽어 확정해야 한다. 기존 저장값 대신 fixture/random isolated user://만 사용. Native geometry 리포트 통과 후 Web QA 실행. 이전 결과 덮어쓰기 방지를 위해 별도 loop tag/QA 경로 사용.

## 2. 적용 대상표

표의 HTML 라인은 이번 원본 텍스트 조회 기준이다. 실제 브라우저 computed CSS/이벤트 및 일부 호출자 추적은 미완료이며 후보를 확정으로 취급하지 않는다.

| ID | HTML 활성 화면·상태 및 근거 | Godot 실제 진입점/소비자 | 보존할 계약 | 완료 기준 |
|---|---|---|---|---|
| GA-01 | L1878–1885 `originalGuiProfiles.b`, `stoneSlotProfiles.b`, `activeHudProfile()` 40×40; L1915 `selectedFrameSource()` 비동기 생성·cache | main.tscn → battle_screen.gd `_build` L30, `_refresh` L164; skill_tree_screen.gd `_build` L71, `_refresh` L309; phase6_ui.gd `_pixel_frame` L86, `_install_frames` L106; phase6_slot_face.gd `_layout` L73 | 슬롯 ID, 장착/잠금, rank, caption, 클릭 영역, 동일 48px 공통 슬롯 | 승인 원본·파생 Texture2D 참조, 4px 코너/테두리 보존, selected/hover/focus 구분, 6해상도 실물 |
| GA-02 | L1883 `originalGuiAssets`; L2248 `recolorResumePixels`, L2261 `brightenHoverPixels`, L2273 `prepareSharedHoverTextures`, L2281 `prepareResumeButtonTextures`; `gameButton` 및 공통 완료/재개 계열 CSS 확인 필요 | phase6_ui.gd `apply` L10, `_install_frames` L106, `role_button` L189; overlay.gd `_ready` L17, `_button` L49; 생성 arkanoid_theme.tres | 기존 title/menu/pause/result/confirm/settings 라우팅, 버튼 hit, disabled 및 focus | 일반·resume 상태별 실제 PNG 연결, browser RGBA와 생성 RGBA 동일, pressed/hover 중복 없음 |
| GA-03 | L1878 b 구매 버튼 40×18, L2318 `applyCentralTheme()` → `--slot-buy-*`; UI_RULES `.buy::before` hover | battle_screen.gd `_refresh` L164, `_begin_buy` L203, `_complete_buy` L207, `_buy` L215, `_buy_wall` L218; Phase6Buy | 부족/최대/중복 입력/키/마우스/원래 인덱스 및 가격 의미 | normal/hover/pressed/disabled, 24px 기존 hit 후보 유지, 실제 구매/부족 회귀 |
| GA-04 | L2318 이후 `--detail-slot-frame`=active b slot; UI_RULES 4px nine-slice, panel 228px/12px padding; `game-panel` CSS 추가 조사 | skill_tree_screen.gd `_build_details` L191, `_refresh_detail` L448; Phase6Detail/Status/MenuPanel/SlotFrame; overlay.gd | 상세 경계/스크롤/zoom 독립, 모달 input 차단/복귀 | 원본 계보 패널/별도 margin, 공통 실측, 모든 제품 화면 |
| GA-05 | UI_RULES focus-visible 독립; b `focus.png`, 일반 `focus.png` 후보; active CSS 우선순위 미확정 | phase6_ui.gd `_install_frames` L106; 생성 Theme의 Focus StyleBoxFlat; skill_tree_screen.gd `_update_focus_chain` L387 | focus vs selected 독립, keyboard Tab/Enter 복원 | selected+focus/selected+hover/pressed+hover, disabled 차단 실제 비교 |
| GA-06 | 실제 스크롤·체크박스·range·select 선택자 및 GuiAssets gdp_theme.tres 대응 resource 조사 미완료 | phase6_ui.gd L146–158 `_control_mark` L160; VScrollBar, HSlider, CheckButton; overlay.gd `_add_bus` L54; select 실제 소비자 추가 확인 | 기존 audio/settings 값·scroll 및 input | 역할별 texture, hover/focus/disabled, 설정 값 유지; select 소비자 없음이면 근거와 N/A |
| GA-07 | Willosuna x1 coin/skull/cursor_hourglass, lock/check/exclamation/cross; `willosunaRole` 실제 구현 위치 추가 조사; UI_RULES 역할/크기 | phase6_ui.gd `price_icon` L195, `status_row` L47, `Phase6Resources/coin`; phase6_status_icon.gd `_draw` L11; battle/skill_tree `_price_icon`; phase6_skill_button.gd `_update_indicator` L57 | 의미, 가격/텍스트 색 및 정렬, 상태 독립 | 승인 아이콘만 실제 텍스처, 잔존 임시 그림 검사, 역할/소비자 검증 |
| GA-08 | index L320–321 `#wrap[data-logical-grid="32"] #castleControls .floor-hp` 및 `.health-fill` → floor-hp-frame-32/fill-32; 실제 active grid 분기 미확정 | battle_screen.gd Health preload; phase6_health.gd `present` L11, `_draw` L20; model/provider 기존 clamp | HP 비율/0·1·50·99·100, 최대/회복, pointer IGNORE | 원본 frame/fill 승인 연결, width/ratio 정확, zero 등 상태 pixel 검증 |
| GA-09 | UI_RULES `setDragImage`, `validSlotDrop`, `clearSlotDrag`, `selectedFrameSource`, `treeSlotFrame` 실제 호출 추적 추가; cursor 역할/hotspot 미확정 | phase6_skill_button.gd `_get_drag_data` L72, `_can_drop_data` L91, `_drop_data` L98, `_notification` L37; skill_tree_screen.gd `_drop_result` L531, `_slot_click` L508 | payload owner/origin/id/source/revision, model.can_place/place_skill, cancel/stale/drop atomic, click move | drag origin/valid target/invalid/preview frame, selection/focus 독립, cursor hotspot 실제 테스트 |
| GA-10 | L2371 `willosunaSkillMap` 28 매핑, L2374 `skillIconMarkup` x1 크기×2×scale | assets/ui/data/skill_definitions.gd; phase6_ui.gd `artwork_of` L81, phase6_slot_face.gd `set_artwork` L47 | 기존 스킬 artwork 미채택 및 전투 world 별도 | 신규 skill artwork/전투 world 무단 도입 0, 기존 데이터·caption 보존 |
| GA-11 | 원본 main/combat/settings/result/tree/debug UI_RULES | title/menu/battle/tree/overlay/result 실제 씬 전체 호출 경로 추가 확인; `main.tscn` 진입 | 저장 v1, 모델, 라우팅, 설정, pause, confirmation | 실제 제품 Native/Web 모든 화면; gallery만으로 합격 금지 |
| GA-12 | 공통 문서 및 검증 | tools/ui/generate_tokens.mjs L42–45, final_acceptance.ps1, 8개 현행 가이드 | 기존 기능/입력 assertion 유지 | 생성 drift/권리/해시/리소스/캡처/전체 회귀 PASS |

## 3. 에셋 매핑표 및 권리

`G`=GuiAssets 계열(정확한 pack/version/제작자 및 라이선스 미확인), `W`=Willosuna Pixel Cursors & Icons r4(폴더명 기준, manifest 버전 추가 확인). GuiAssets 폴더 및 demo/assets 아래 파일명 LICENSE/license/SOURCE 검색 결과 없음. `GuiAssets/GuiAssets/faq.txt`는 1200×800 viewport, keep/scale3 및 nearest 필터 안내이며 이용·수정·공개 재배포 허가가 아니다. `W` 원문 `pixel-cursors-icons-r4/LICENSE.txt`는 개인·상업 프로젝트, 게임/앱 이용 및 수정·재착색·스케일 허용, 출처 표기 불필요, 다음 제한 명시: “Resell, redistribute or give away the image files themselves, either as-is or modified, as an asset pack, library or collection.” 게임 패키지 이용 허용과 공개 Git 이미지 파일 컬렉션 재배포 권리는 구분. 공개 Git의 역할별 원본/파생 파일 포함 가능 여부를 확인하지 않았으므로 두 계열 모두 이번 공개 저장소 및 Export 반입 보류. 기존 임시 표현을 완료로 취급하지 않는다. 새 artwork나 다른 팩으로 대체하지 않는다.

아래 `H`는 기존 문서에서 보고된 **역사적 실측**, 신규 SHA-256/decoded RGBA 검증 아님. `U`=미측정·미확정. 모든 행의 신규 원본/파생 SHA-256, 전체 팔레트, alpha/ink bounds 및 padding은 U. `res://`는 예정 구조, 실제 생성/연결된 경로가 아니다. 정확한 atlas rect, texture margin, axis mode, 표시 크기와 hit/content margin은 분리 기록한다.

| ID/역할·상태 | 원본 상대 경로 | 계보/권리 | 파일 SHA·크기·알파·ink·팔레트·여백 | atlas/nine-slice·변환 | 예정 res://·소비자·표시/hit/content |
|---|---|---|---|---|---|
| GA-01 normal | assets/slot-border-palettes/stone/b/slot.png | G 보류 | H 40×40, opaque1600, interior #2B2F36 1024px; SHA U | H 4px ring; atlas U; 4px texture margins, stretch 또는 tile은 edge 실측 후 확정 | assets/ui/approved/frames/slot_normal.png; Phase6Slot/SlotFrame; 48×48, hit=외곽, face inset4, passive input ignore |
| GA-01 selected | 같은 폴더 selected.png(비교), 실제 selectedFrameSource() | G 보류 | H 저장 selected 밝은 ring #E4E4D8 vs runtime #E0C58A/#AD9565; SHA/RGBA diff U | L1890 이후 alpha/ring1·2 후보, 원래 normal 입력; exact algorithm 재조회; selected hover는 선택 프레임 ×1.25 | generated/slot_selected.png; 위 동일 |
| GA-02 normal/hover/pressed/disabled | assets/gui/original/{normal,hover,pressed,disabled}.png | G 보류 | H normal opaque157 transparent12, pressed opaque40 partial117 transparent12, 각각 13×13; SHA U | H atlas gdp_styles.png rect normal (1,29,13,13), pressed (1,57,13,13), historical 169/169 RGBA. CSS slice T/R/B/L 3/3/3/4; source .tres L/R 10/10 차이. active general hover는 normal에서 밝기 생성 | approved/buttons/general_*; Phase6Command/Compact/MenuButton/IconButton; 32/24/40/24px 역할별 hit, x padding 8/12, y4 후보 |
| GA-02 resume/완료 | 위 normal/pressed/disabled에서 파생 | G 보류 | 신규 SHA/RGBA U | L2248–2293 palette → alpha composite base [43,47,54] → alpha255(비투명) → hover only brightness; 정확 palette U | generated/buttons/resume_*; 완료/재개/상세/메뉴 공통, 기존 역할 min size 유지 |
| GA-03 구매 | assets/original-gui-profiles/b/buttons/{normal,hover,pressed,disabled}.png | G 보류 | H normal 40×18, opaque708/transparent12, #35452F 502px; SHA U | L2318 assigns all; CSS `.buy::before` normal filter; runtime hover/저장 hover 관계 및 slice U | approved/buttons/buy_*; Phase6Buy 48×24 후보; hit 전체, padding 별도 |
| GA-04 패널 | assets/slot-border-palettes/stone/b/slot.png; assets/gui/original/{panel,popup}.png 후보 | G 보류 | H slot 위와 동일, 나머지 U | detail active slot 4px; panel/popup actual CSS U | Phase6Detail/Status/MenuPanel; content margin role별, 상세 288px 폭 유지 후보 |
| GA-05 focus | assets/original-gui-profiles/b/focus.png, assets/gui/original/focus.png | G 보류 | U | CSS 및 중첩 실측, transparent center, separate layer; slice U | Theme focus, no hit/layout effect |
| GA-06 설정 controls | GuiAssets/GuiAssets/gdp_theme.tres 및 styles/{buttons,checks,containers,panels,scrollbars}, icons/; assets/gui/original/arrow.png | G 보류 | 실제 세부 파일/atlas rect U | scroll/checkbox/slider/select 대응 slot 추적 U | Theme VScrollBar/HScrollBar/CheckButton/HSlider/OptionButton(실사용 확인 후), layout hit 유지 |
| GA-07 coin/time/kills | pixel-cursors-icons-r4/x1/{coin,cursor_hourglass,skull}.png | W 보류 | H 9×9/8×9/9×8; coin #FAD246, #BE8C1E, #181420, SHA U | 원본 그대로, 코인 외곽선 제거는 UI_RULES 특정 가격 필터 적용 경로 확인 | approved/icons/{coin,time,kills}.png; status 12px cell, 4px gap 후보; source 1x/2x 근거 적용 |
| GA-07 lock/check/new/close | pixel-cursors-icons-r4/x1/{lock,check,exclamation,cross}.png | W 보류 | H lock7×8, check9×8, cross8×8, exclamation U | 체크 마스크 별도: UI_RULES green body 7×6 crop, nearest9×8, coin tint; 실제 caller U | approved/icons/*; tree/condition/close; visual vs hit 분리 |
| GA-08 hp frame/fill | assets/hud/floor-hp-frame-32.png; floor-hp-fill-32.png | G 계보 추적 필요/보류 | H 둘 1024×6, opaque6144(과거 문서); SHA/현재 file U | grid32 branch 실제 실행, crop/fill width 적용, edge stretch 필요 시 실측 | approved/hud/hp_*; Phase6Health existing role size, mouse ignore |
| GA-09 cursor | pixel-cursors-icons-r4/x1/cursor_*.png; manifest.json/README.txt | W 보류 | 역할별 PNG·alpha·ink/hotspot U | 역할별 active CSS `cursor` 및 fallback, hotspot x/y/scale 추적; 원본·x4 혼용 금지 | approved/cursors/*; OS/Web role/hotspot 검증, 클릭 영역 UI와 독립 |
| GA-09 drag preview | active slot + 식별 이미지(현행 스킬 artwork 제외) | G/W 보류 | 위 hash 및 preview pixel U | 원본 tree 32, slot40; Godot 48 공통 후보, origin/drop frame 상태 분리 | Phase6SkillButton `_get_drag_data`, 기존 compact_name/tooltip 정책 보존 |
| GA-10 skill artwork/world | willosunaSkillMap 및 demo/assets/skill-icons, 전투 배경/몬스터 등 | 별도 범위 | 신규 조사·복사 대상 제외 | 변환 없음 | N/A, 기존 artwork key 빈 값 및 backdrop 유지 |

### 파생 알고리즘에 관한 현재 직접 확인

- `selectedFrameSource(normalSrc)` L1915: cache에 null을 먼저 넣고 정상 이미지를 load, 자연 크기 canvas에 smoothing off로 draw, getImageData, `recolorSelectionFrame`, putImageData, canvas.toBlob PNG, object URL. cache 준비 전 normal 반환; 실패·재렌더링 후 소비자 추적 추가. `SLOT_SELECTION_PALETTE` #E0C58A/#AD9565; `frameLuma` 계수 .2126/.7152/.0722. 링 0/3 dark outline, 링1/2 visible bevel 주석. 정확한 색 분류/threshold/알파 조건을 재조회한 뒤 고정해야 함.
- `recolorResumePixels` L2248: alpha=0이면 skip, 나머지 palette lookup RGB 또는 원래 RGB → 각각 Math.round((rgb[c]*alpha+base[c]*(255-alpha))/255) → alpha=255. base=(43,47,54). palette 전체 표 미조회. Canvas PNG decode/premultiplication round-trip으로 입력 RGBA 차이가 있을 수 있으므로 browser getImageData를 입력으로 분리 측정.
- `brightenHoverPixels` L2261: alpha>0일 때 RGB 각각 min(255, Math.round(channel*factor)), alpha 그대로. `hoverBrightness`는 #wrap --slot-hover-brightness, fallback 1.25. 일반 hover L2273: original normal, guiManagementAssets.normal에서 직접 밝기 생성. resume L2281: hover 입력도 normal, recolorResumePixels 먼저, hover에 한하여 brighten 뒤 encode. PNG 파일 SHA와 decoded RGBA SHA는 별도. fully transparent 픽셀은 알고리즘에서 untouched이나 브라우저 canvas decode 시 RGB 보존 여부를 실제 확인해야 함. 저장된 selected/hover PNG를 런타임과 같다고 가정하지 않음.

## 4. 가이드 변경표

| ID | 현행 기준 | 실측·화면 근거(현재 확보 정도) | 변경할 규칙(후보) | 영향/검증 |
|---|---|---|---|---|
| GA-01 | 48px slot, inset4, 10px 2줄 | HTML 40/32; 과거 Godot 48은 세 줄 실패 후 두 줄 구성; 6+wall group 392 vs bay436, 기존 Native 실측 기록 | 48px를 우선 유지, 40px 텍스처를 단순 1.2배 확대하지 말고 4px texture margins로 corner/edge 분리, 중앙32→40; edge가 균일하면 stretch, 무늬 주기 필요 시 tile 검증. texture margin vs content margin vs hit 분리 | Battle, Tree, detail preview, drag; 실제 최소해상도 재검증 후 확정 |
| GA-02/03 | runtime procedural 12×12, 공통 24/32/40 버튼 | 역사적 13px source/40×18 구매, UI_RULES state | 실제 atlas/derived texture state를 생성 Theme에 등록; hover 1.25 곱셈을 Godot lightened()와 혼용 금지. 일반/구매/resume 용도 분리 | Phase6UI, overlay, menu, pause, detail, battle |
| GA-04 | role padding 상세/HUD/modal, panel 4px procedural | HTML detail 228px/12 padding, Godot 288px 긴 글자/스크롤 | 기존 외부 크기와 content margin을 유지하면서 source 4px texture margins 사용 후보; 표시 결과에 따라만 조정 | 상세/모달/상태 패널 |
| GA-05 | 독립 Focus StyleBoxFlat/selected 상태 | HTML focus-visible 별도, actual CSS 미확정 | selected+focus와 selected+hover는 별개, pressed가 hover보다 우선, disabled 입력 불가 | keyboard/drag/slot 모든 상태 |
| GA-06 | 설정 runtime frame/mark | 실제 source 대응 미확정 | 승인 Theme 스타일/아이콘으로 전환 후 접근성, scroll input 계약 확인 | 설정/상세 스크롤 |
| GA-07/08/09 | 임시 coin·status·HP·drag mark, OS 기본 cursor | source UI_RULES 및 함수; 실물 신규 미검증 | 승인 실제 이미지와 공통 role mapping, alpha/hotspot/clip 규칙, icon cell/spacing 독립; 권리 미확정은 보류 | HUD/Tree/설정/drag |
| GA-12 | 정수 nearest, 비정수 UI linear, 월드 nearest; small body token | 이전 Loop7~final 기록; 853 작은 글씨/linear frame 흐림 관측 | 기존 filter/font profile 우선 보존; 새 texture의 코너/정수·비정수 실물 대조 후에만 변경 | 6해상도 Native/Web, phase6_font_scale.gd `_sync` L28 |

현행 문서 8개는 신규 실측과 제품 구현에 일치하는 차이만 갱신한다: UI_DESIGN_SYSTEM.md, UI_PRODUCT_STANDARD.md, UI_ASSET_GUIDE.md, UI_ASSET_MANIFEST.json, DESIGN_TOKENS.json, UI_COMPONENTS.md, UI_INTERACTION_SPEC.md, UI_VALIDATION.md. 과거 기록 삭제 금지. 생성된 arkanoid_theme.tres 직접 수정 금지. generate_tokens.mjs의 현행 size validator는 *_factor가 1보다 크면 거부하므로 밝기 multiplier=1.25를 기존 lightened amount와 구분하고 역할 전환 후 validator/consumers 동시 검토 필요. 새 토큰 정의 방식은 권리/실측 게이트 이후 확정한다.

## 5. 구현·검증표

| 순서/ID | 변경 파일·생성기·산출물·소비자 | 의존성/회귀 | 명령·성공 마커 | 비교 캡처·판정 | 현재 상태 |
|---|---|---|---|---|---|
| A GA-01~12 | 계획 저장 및 재읽기, 양쪽 git/지침, source inventory | 원본 읽기 전용, 기존 변경 보호 | git status/diff/log, 파일 조회 | HEAD 및 source SHA, fixture data | 초안 저장·재읽기 PASS; 조사 부분 완료 |
| B GA-01~11 | 원본 qa_review.mjs --source-only, 기존 Native/Web runner | 사용자 저장과 분리, Native geometry 먼저, 이전 증거 보존 | 별도 승인 명령(아래), Native marker ARKANOID_PHASE6_NATIVE_OK, Web ARKANOID_WEB_QA_OK | before/HTML 같은 상태·해상도·실제 출력/DPR | NOT_RUN 신규; 기존 캡처 후보 있음 |
| C GA-01~09 | 원본/derived mapping 및 생성기, audit report(승인된 결과만 assets/ui), manifest | 권리·atlas·decoded RGBA·alpha/ink/hotspot 확정 | SHA256/PNG decode/browser oracle; deterministic re-run | PNG palette/edge/alpha diff 0 기대 | NOT_RUN, 권리 미확정, 터널 단절 |
| D GA-01~06 | DESIGN_TOKENS.json, generate_tokens.mjs → arkanoid_theme.tres/phase6_tokens.gd; phase6_ui.gd/slot_face/skill_button | 승인 mapping/실물 baseline/계획 저장; no manual tres edit; existing state/input | node tools/ui/generate_tokens.mjs; --check → ARKANOID_PHASE6_TOKENS_OK | 48px, Nine-slice, selected+focus, hover_pressed, margins | NOT_RUN |
| E GA-07~09 | phase6_status_icon.gd, phase6_health.gd, phase6_skill_button.gd, battle_screen.gd, skill_tree_screen.gd, overlay.gd | model clamp/revision/router/save untouched; missing path/role must fail; artwork separate | model/Native tests | partial HP, buy/poor, drag valid/invalid, status icons/cursor | NOT_RUN |
| F GA-11/12 | actual scenes and guides; extend final_acceptance.ps1; approved asset/path/hash/link/placeholder audit | no test weakening, per-role approved vs blocked not hidden; case sensitive resource checks, export exclusion | git diff --check; token check; static audit; verify.ps1 → ARKANOID_VERIFY_OK | source/before/after role-state alignment | NOT_RUN |
| G GA-12 | existing model, Foundation, Phase6 Native, legacy Native | existing fixtures/geometry contract | ARKANOID_PHASE6_MODEL_OK; ARKANOID_FOUNDATION_OK; ARKANOID_PHASE6_NATIVE_OK; ARKANOID_NATIVE_UI_OK | Native six res/state matrix and existing assertions | NOT_RUN |
| H GA-12 | verify.ps1 -Export, tools/check_pack.gd, tools/web_qa.mjs | successful Native report before Web; matching templates; isolated PCK | ARKANOID_VERIFY_OK; ARKANOID_PACK_ISOLATION_OK; ARKANOID_WEB_QA_OK | actual browser/console/DPR/screenshot six res | NOT_RUN |
| I GA-12 | defect → patch → rerun relevant then final_acceptance | retain historical evidence; fail exit/missing markers/script errors; no stage/commit/deploy | .\tools\ui\final_acceptance.ps1 -Godot $Godot → UI_FINAL_ACCEPTANCE_FAILED=0 | final paths + visual decision by state/res/platform | NOT_RUN |

### 실행·승인 요청 (현재 미실행)

CWD `C:/GPT-Workspace/arkanoid`. 다음은 현재 baseline 조사 명령의 제안이며, 정확한 명령 문자열의 사용자 명시 승인이 필요하다. 실제 설치/템플릿/실행 경로를 확인하고 기존 최종 산출물은 보존한다. 실행 전에 qa_review.mjs --source-only 옵션의 출력·fixture와 native loop tag 구현을 재확인한다. 기존 최종 acceptance를 곧바로 덮어쓰지 않는다.

```powershell
$Godot = 'C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'; if (-not (Test-Path -LiteralPath $Godot)) { throw 'Godot console not found' }; & $Godot --version; if ($LASTEXITCODE -ne 0) { throw 'Godot version failed' }; Get-ChildItem -LiteralPath (Join-Path $env:APPDATA 'Godot\export_templates') -ErrorAction Stop | Select-Object Name; node --version; git status --short --branch; git rev-parse HEAD; git diff --cached --stat; git -C ..\castle-arkanoid status --short --branch; git -C ..\castle-arkanoid rev-parse HEAD; git -C ..\castle-arkanoid diff --cached --stat
```

예상 산출물: 콘솔 엔진 버전/템플릿 목록/Node 버전/양쪽 full SHA 및 Git 상태(읽기 전용). 후속 원본 브라우저 baseline: `node docs/ui-design-system/qa_review.mjs --source-only` (대상 .qa/review-*에 isolated profile/report/capture; 원본 읽기 전용). Native baseline용 기존 runner는 별도 `ARKANOID_UI_QA_LOOP` 태그로 구분하며 실제 경로 규칙을 재조회한 뒤 정확한 명령 승인 요청. Web baseline에는 먼저 통과한 Native geometry report를 사용하고 기존 export를 최신 SHA와 대조한다. 신규 구현 완료 후 기존 final_acceptance.ps1 호출을 별도 승인받아 수행. 실행 시간 제한은 SE 도구 제약 범위 내에서 단계별 분할하고 로그/마커로 결과 확인.

### 시각 인수 매트릭스

각 플랫폼에서 853×480, 1024×576, 1280×720, 1920×1080, 2048×1152, 1024×768 모두 actual PNG 출력 크기/viewport logical scale/DPR 기록. HTML은 실제 source computed style 및 동일 상태/viewport를 확인한다. Native 4:3 캡처는 과거 콘텐츠 viewport, Web 4:3은 keep letterbox 포함이었다. 출력 차이를 별도 기록. title/menu/battle/skill tree/loadout/detail/drag/pause/settings/confirm/result; buy available/poor/max, selected/focus, selected/hover, pressed+hover, disabled, lock/new/check, valid/invalid drop, HP 0/1/50/99/100 및 modal focus/cancel. 실제 source artwork와 48px 공통 슬롯 관계, corner/edge, coin-price gap, font/ink alignment, clipping, hit, filtering, focus distinction을 직접 연다. HTML 절대 좌표는 합격 기준 아님. 각 행의 HTML/before/after 캡처 파일 및 판정은 신규 실행 후 기록하며 현재 NOT_RUN.

## 6. 조사 중단 및 다음 조건

SE 터널 오류: `NOT_FOUND: Tunnel-client did not poll after this request was enqueued. Ensure tunnel-client is running and connected, then retry.` 재조회에서도 동일 오류. 대상 저장소에 계획 저장·제품 수정·에셋 복사·Git stage/commit/push/deploy를 수행하지 못했다. 이번 명령 실행 승인 또한 없음. 현재 파일은 대체 전달용 조사 초안이며 요구된 모든 원본 함수/활성 CSS·라이선스/sha·실측·제품 씬 호출자를 완결하지 못했다. 터널 복구 후 추가 조사, 기준선 확보, 문서 원격 저장을 완료하고 권리 확인된 범위만 구현한다. GA-01~12 제품 완료 0/12; 신규 실행 NOT_RUN; GA-10 범위 유지 자체는 구현 범위 외(N/A), 기존 미채택 정책 변경 없음. 최종 인수 완료로 보고하지 않는다.

## 6. SE 재접속 후 추가 조사 (2026-12-07)
- 재접속 직후 대상 main 0eca713 및 깨끗한 작업 트리, 원본 devel 기존 수정·미추적 파일 목록이 앞선 조사와 동일함을 확인했다. 대상 문서 디렉터리에 본 파일이 아직 없음을 확인했다. 이후 추가 조회에서 터널 재단절이 발생했다. 두 번째 재접속에서 대상 git_status clean 재확인.
- index.html L1895–1913 recolorSelectionFrame: ring=1 또는 2, alpha=255, luma≥65 픽셀만 후보. RGB별 빈도 상위 2색을 휘도 오름차순으로 정렬하며 휘도 차가 1 미만이면 실패. 후보별 t=(luma-low)/(high-low), dark #AD9565 및 light #E0C58A를 채널별 선형 보간 후 [0,255] clamp 및 Math.round. ring0/3 및 내부 보존. L1915–1932 cache miss 시 normal 반환, 생성 성공 후 syncOrbArtwork/syncTreeSelectedArtwork, 실패 시 normal fallback 및 warning. stored selected와 실제 decoded RGBA 대조는 아직 NOT_RUN.
- index.html L2237–2247 resumeButtonPalette 원문 매핑: (13,13,17)→(22,25,27); (47,42,52)→(43,47,54); (35,28,38)→(39,43,50); (71,67,79)→(57,61,68); (96,90,102)→(70,75,82); (184,178,191)→(70,75,82); (0,0,0)→(39,43,50); (31,31,31) 및 (32,32,32)→(43,47,54). 미매핑은 원래 RGB, alpha 0 skip, 합성 및 hover 순서는 3절대로 유지.
- L357–367 b 구매의 표시 40×18, hit 40×(18+2×3)=40×24 후보(CSS 변수 기본값), ::before 표시 top 3px. hover는 저장 hover 대신 normal+brightness; active pressed+filter:none, disabled 전용 이미지. L403–404 focus-visible도 normal brightness, active focus는 pressed. L335의 outline보다 L366–367 및 L400/403의 outline:none 규칙 우선 후보. tree node/loadout L598 focus-visible #D7D4C9 1px, offset 2×su. L610 status panel은 stone frame 4 fill stretch, padding 2px 8px. L350 slot icon 32px box 4px inset, L609 coin 9px, L333/341 gap 2px. 실제 computed/runtime 재검증 필요.
- 기존 source QA 디렉터리 docs/ui-design-system/.qa/review-cyip63 존재 확인; 내용 및 캡처 검증은 미실행. 선행 게이트를 유지한다.
- 두 번째 재접속에서 SE write_file 성공, read_text_file 재조회 성공 및 git_status에 본 문서만 미추적 표시 확인. 원격 저장 PASS, stage 없음. 나머지 검증 게이트 유지.


### 기존 HTML 기준선 후보의 실재 확인
`docs/ui-design-system/.qa/review-cyip63/review-report.json`: 2026-12-06T01:26:16.217Z~01:26:26.763Z, Chrome, Node v24.13.1, source SHA256 `9e34ca9831ad843aa96d77290a0a99722c770bbf87cda9e15872c509b29794d2`, profile b, 1024×576. 역사적 15/15 PASS, errors=[], 11 PNG 파일 존재. main/settings/battle/wall edit/exit/win/tree/all/locked detail/loss 상태. win/loss/wall은 debug-assisted, concealed detail은 DOM fixture event. 이 실행은 source-only로 assets/pngMetrics/guiReferences가 비어 있고 자연 전투/전체 drag/설정 저장/다해상도 미검증. 현재 HTML SHA 재계산과 캡처 직접 열람, Native 상태와의 동등성 확인 전 기준본 확정 금지. 신규 실행으로 집계하지 않는다.

## 7. 2026-12-07 신규 실행 증거
- 환경 확인 명령 Exit 0: Godot `4.7.2.stable.official.ed1daf0bf`, 템플릿 디렉터리 `4.7.2.stable`, Node `v24.13.1`; 대상 full HEAD `0eca713a69be0484c26a574849e364054cc4b000`, 원본 `2519a205166bc64460dc30dfc03b1037b774b939`. 대상 문서만 미추적, 기존 원본 변경 보존, staged diff 없음. 실제 Export는 별도.
- `node docs/ui-design-system/qa_review.mjs --source-only` Exit 0, 15/15 PASS, errors=[], 신규 `.qa/review-3E95lS/review-report.json` 및 11 캡처, 2026-12-07T00:58:03.429Z~00:58:16.373Z, source SHA256 `9e34ca9831ad843aa96d77290a0a99722c770bbf87cda9e15872c509b29794d2` (이전과 동일), 모든 geometry 1024×576/profile b. main/settings/battle/wall edit/exit/win/tree/all/locked detail/loss 상태. debug-assisted win/loss/wall 및 DOM fixture concealed detail. 직접 시각 판정, DPR, 동등한 상태 및 다른 해상도는 별도. 현재 native runner L14/21–26은 환경변수 1..11/final 외에 l1에 출력하므로 기존 증거를 덮어쓰지 않는 별도 QA 경로 필요. L110–145 source_preview() fixture coins=300/capacity=6 및 tree fragp 상세; L757 random user:// phase6_native_ 경로 사용. 제품 코드는 변경하지 않았다.

### 추가 소스 매핑과 기준선 비교 (2026-12-07)
- L915 WORLD_CELL=32, L2304 syncGridHud sets data-logical-grid, L2307 hudProfile=b, L2316 호출; 따라서 L320–321 32px HP asset branch 정적 활성 확인. FLOOR_HP_HEIGHT=6 (L917). L884/888 willosunaRoleMap/Role: coin→coin, hourglass→cursor_hourglass, skull→skull, lock→lock, check→check, warning→exclamation, close→cross, down→arrow_down, etc. L1964/HUD, L2507/tree role, L2818 main emblem home/result coin/game-check consumers. L2333 treeSlotFrame uses activeHudProfile().slot; L2603–2614 loadout; L2621–2686 validSlotDrop/placeSkill and drag; ghost 32px from tree/40px from slot, center hotspot, preview markup from skillIconMarkup else name, no model mutation before drop. L1803/2144/2197–2200 cursor CSS keyword default/crosshair/not-allowed/pointer, not evidence of custom Willosuna cursor PNG use; OS keyword hotspot browser-dependent, pack hotspot unverified. Willosuna README identifies r4 folder pack 121, author, x1/x4, v1.2 RPG Maker addition; exact release version otherwise unverified. Skill artwork remains excluded.
- L384–392 general GUI styles & select border-image 3 3 3 4 fill stretch; L406–409 arrow 10×7 shell, L716–717 tree select 26px. L632–635 resume-derived gameButton/detail/skillNext/resume states override; underlay 3 rectangles, outer #16191B and hover scaled; L772 active detail stone 4 fill stretch, padding12/gap10. L809/814/822 game-panel stone, modal padding12/gap10, scrollbar thin #868A81/#16191B. L829–832 HTML checkbox 13×13 with 9×8 Willosuna check, range browser-native accent #E0C58A; do not assert these are GuiAssets PNG. L837–844 gameButton 26/32, settingValue22, close hit18/art8, focus 1px outline offset1. Native scroll/check/slider/option atlas mapping is a separately measured candidate, not a claimed identical HTML texture.
- GuiAssets gdp_theme.tres (6,479,996 bytes; bounded header/tail read): Button normal Rect2(1,29,13,13), pressed (1,57,13,13), disabled (1,1,13,13), focus (15,1,13,13), stored hover (1,15,13,13), legacy margins L/R10 T/B3, content_top4; CSS slice differs as above. CheckBox unchecked (1,248,7,7) and disabled (1,240,7,7), checked/disabled external styles/checks/*_7px.tres; CheckButton icons AtlasTexture_8vlie/758op/j7xm5/4fers plus mirrored. H/VScrollBar track and grabs external h_scroll_7x5px/v_scroll_5x7px and h/v_grabber*; HSlider grabber AtlasTexture_7fw7e/7wjmx/vu6qt, area StyleBoxTexture_n0a2v/ghuhf, slider apolk; OptionButton arrow AtlasTexture_qng7u, normal yn3e7, hover 7ucmd, pressed jcvud; Panel f5s40, PanelContainer ipkt1, PopupPanel p1af6. Exact referenced subresource rects and pixel equivalence pending audit. FAQ is not license; no local license located, no verified author/version. Public web search for gdp_styles/TinyPixie2 exact identification returned no results; no clearance inferred.
- Direct visual observation: `.qa/review-3E95lS/source_battle.png`, `source_locked_detail.png`, and historical `build/ui_standard_final/matched_source_battle.png` opened. All visually 1024×576; HTML battle six equipped, coins300, buys 20/20/25/25/20/20, HP red strip, icon/coin/text alignment and gray 40px frames; Godot historical battle shows same six IDs, coins/price, text caption 48px frames and procedural icons. HTML detail has thin stone border, lock art, conditions with empty boxes, disabled action, 6 equipped; visual correspondence not completed, historical Godot not yet certified current baseline. World excluded.

### QA-only implementation addendum (before product modification)
To avoid overwriting past output, extend the existing Native test runner's explicit loop tags with `guiassets_before`/`guiassets_after` only; no change to assertions, fixtures, model, or product code. Add an opt-in read-only audit module and `--guiassets-audit` mode to existing source QA runner: PNG byte SHA/decoded RGBA, alpha/ink/palette/ring metrics, atlas refs, independent deterministic selection/hover/resume transforms and browser blob decoded comparison; reports only in existing ignored `.qa/review-*`, no asset PNG output or import. Audit mismatch is FAIL, missing paths/license/hotspot remain explicit. Gather live CSS/grid, viewport+DPR and PNG sizes, capture additional dimensions using existing CDP and same current result state; no product state/storage changes. Existing source-only/default modes remain intact. Audit implementation and baseline require actual Node/Windows command approval. Preserve old build outputs; run new Native tag then verify/export/Web with new geometry after the baseline is approved. No new substitute artwork; no product migration until rights and baseline gate pass.

## 8. 공식 권리 근거 보강 (2026-12-07)
- GuiAssets 제작자 후보를 Flatus / Generic Dark Pixel UI로 식별했다. 공식 페이지 https://flatus.itch.io/generic-dark-pixel-ui 및 https://flatus.itch.io/generic-dark-pixel-ui/purchase 는 `GuiAssets.zip` (135 kB), `sheets.zip` (30 kB), 13px GUI, Godot 4 beta 6 Theme, TinyPixie2 font, `Asset license: Creative Commons Zero v1.0 Universal` / `Free ( CC0 ) UI Pack`을 명시한다. 로컬 동일 패키지명·두 sprite sheet·13px atlas rect·beta `margin_*` 속성·TinyPixie2와 부합한다. 배포 판본의 정확한 버전 번호는 미표기. 제작자 공개 파일과 로컬 atlas SHA 일치 검사는 아직 미실행(공식 다운로드 바이너리 미확보). 기존 '라이선스 없음'은 로컬 faq만 조사한 역사적 기록으로 유지하되, 현재 CC0 공식 근거와 에셋별 계보 확인을 구분한다.
- CC0 1.0 원문 https://creativecommons.org/publicdomain/zero/1.0/legalcode.en (공식 한국어 https://creativecommons.org/publicdomain/zero/1.0/legalcode.ko), 제2절 권리 포기 및 제3절 보충적 허락. 권리자가 CC0 적용한 원본에 대해 게임 이용·수정·공개 소스 재배포·Web/PCK 포함을 허용하는 근거. 다른 출처의 artwork나 타인의 권리까지 확대 해석하지 않는다. 동일 atlas에서 직접 crop 또는 확인된 변환으로 생성한 역할부터 승인 매핑 후보. stone/b, 구매, HP 등 기존 custom 파일은 원본 region 및 변환 계보 확인 후 확정; 확인 전 제품 반입 없음. 기존 폰트 유지.
- Willosuna 공식 https://willosuna.itch.io/pixel-cursors-icons 의 license는 개인/상업 프로젝트 이용과 asset pack 재배포 제한을 명시하며 local LICENSE.txt 및 README와 부합. v1.2 RPG Maker 추가 및 v1.1 추가 75개, x1/x4 native/nearest. 공개 Git의 분리 가능한 이미지 파일 묶음으로 재배포하는 권리는 아직 확정하지 못했으므로 original/derived PNG와 Web/PCK 반입 보류. 기존 그림과 다른 팩으로 대체하지 않는다.
- QA-only 파일 생성/수정: `docs/ui-design-system/guiassets_audit.mjs` (Node built-ins, CRC/PNG decode, SHA256, RGBA/alpha/ink/rings/atlas crops, Theme refs, independent transforms vs actual browser blobs, reports only), `qa_review.mjs --source-only --guiassets-audit` opt-in 6 resolution matrix, PNG IHDR size/DPR/grid, no source writes, `tests/ui/phase6_native_runner.gd` isolated output tags. Node 코드 V8 compile-only PASS, 실제 Node/Godot 실행 및 browser oracle NOT_RUN. 이 결과는 제품 에셋 승인이나 시각 인수 아님.

## 9. 신규 감사·Native 기준선 실측 (2026-12-07)
- 승인 명령 두 건 실제 실행 Exit 0. git diff --check, 두 Node --check, source-only --guiassets-audit 19/19 PASS; Native `ARKANOID_PHASE6_NATIVE_OK 844/844`, FAIL 0, wall/drag OS real focus signals=1. 원본 결과 `.qa/review-XOaqbU/review-report.json` (source SHA 9e34ca9831ad843aa96d77290a0a99722c770bbf87cda9e15872c509b29794d2); Native `build/ui_guiassets_before/assertions.json` 및 native.log. Native 66 PNG 및 기존 경로 보존. 원본 66 PNG, 11 상태×6 해상도, actual IHDR sizes 853×480,1024×576,1280×720,1920×1080,2048×1152,1024×768. DPR=1, 1024×768 wrap 1024×576. Runtime fixture coins=300, HP100, kills0, slots attack/rate/size/speed/def/coin, ranks 5/5/5/5/5/5 + repair5/crit1. Native matched source fixture 동일 ranks/slots; 실제 wall fixture 차이 및 활성 clock 이동은 비교 시 구분. 이전 Godot과 직접 비교: 853×480 source_battle(6 슬롯) vs acceptance_battle(6+wall, state 차이, 동일 배율 경계 비교만); Native matched_source_tree_detail(1024×576 fragp)와 HTML source_locked_detail. 프레임/아이콘/버튼 계보 차이 및 Native 비정수 linear softness 확인, 동일 좌표는 합격 기준 아님. 모든 상태의 직접 시각 판정 미완료. Web before 신규 실행 별도.
- 63 PNG CRC/디코딩, manifest에 존재하는 파일 hash 일치 PASS. atlas styles SHA fa8f0d062ed3e0df0ed77761cdeecf294a246b3b1b23ac563a1db038814f73e0; icons SHA 19994e7071ddeb7638fcc550aa683c706b6885c3a3718a323ff31fc1211254df. Theme SHA 674f7fe59517dc58a5fa6d04736b9df6e76bb15625b796d58e6bf7343b1c41a9; top-level 참조 존재·대소문자 33개 중 오류 0. 원본 exact crop 7개(normal, hover, pressed, disabled, focus, panel, popup). 로컬 팩 식별/CC0 근거와 exact crop에 따라 해당 7개 및 Theme에서 명시한 atlas rect에 한정하여 권리상 진행 가능 후보로 판정; 공식 zip 바이트 대조 미수행은 제한사항. arrow는 styles atlas에 없음; icons atlas (37,27,10,7)과 비교 필요. Stone/b 및 buy 확대/재색 계보, HP 원저작권은 추가 입증; 임시 표현 유지. Willosuna 공개 소스 권리 보류.
- stone/b normal vs 저장 selected 156 변경 픽셀, 저장 selected vs 실제 런타임 444 변경 픽셀/1332 채널/max206. b/slot→stone/b/slot 576 변경 픽셀, alpha 차이0, deterministic palette map {"0d0d11ff":["16191bff"],"b8b2bfff":["a2a399ff"],"d1ced4ff":["b9b9adff"],"f3f2f2ff":["e4e4d8ff"],"9997a2ff":["868a81ff"],"2b2f36ff":["2b2f36ff"]}. b/selected→stone/b/selected도 576 변경/alpha0. 원본 b/slot이 어떤 atlas crop을 확대·변환한 것인지는 여전히 별도 입증해야 함.
- pressed PNG raw→Canvas RGBA 62픽셀/186채널/max1 차이. canvasModel의 premultiplied RGB=Math.round(RGB*A/255), unpremultiply=Math.round(premul*255/A), A0 RGB0 적용 후 모든 6 input과 브라우저 디코딩 일치. 변환 후 browser round-trip 같은 모델 적용; 모든 7 실제 derived blob과 독립 RGBA hash 일치, mismatch0. 실제 배포용 PNG byte SHA는 생성 전 NOT_RUN.

### 에셋 매핑표 실측 부록 (2번 표의 증거; 경로 demo/ 기준)
각 원본 파일의 원본 SHA, actual RGBA metrics. alpha 열은 opaque/partial/zero 픽셀 수, ink=[x0,y0,x1,y1] exclusive, margins=[left,top,right,bottom]. 완전한 RGBA palette/rings는 위 JSON의 guiAudit.assets[].palette/rings; 배포 생성물은 아직 없음. 제작자/권리/역할/표시·hit는 앞선 표 및 §8과 함께 읽는다.

| 원본 경로 | 크기 | alpha | ink / margin | SHA-256 PNG | exact styles atlas rect | historical hash |
|---|---:|---|---|---|---|---|
| `GuiAssets/GuiAssets/sprites/gdp_styles.png` | 256×256 | 33619/1980/29937 | [1,0,255,255] / [1,0,1,1] | `fa8f0d062ed3e0df0ed77761cdeecf294a246b3b1b23ac563a1db038814f73e0` | — | N/A |
| `GuiAssets/GuiAssets/sprites/gdp_icons.png` | 256×256 | 24365/0/41171 | [1,1,256,255] / [1,1,0,1] | `19994e7071ddeb7638fcc550aa683c706b6885c3a3718a323ff31fc1211254df` | — | N/A |
| `assets/slot-border-palettes/stone/b/slot.png` | 40×40 | 1600/0/0 | [0,0,40,40] / [0,0,0,0] | `3ff7fc89b226ccca0faf96e92737bd07b024069ff5abbe0ae8a6f33e7e8f64d5` | — | PASS |
| `assets/slot-border-palettes/stone/b/selected.png` | 40×40 | 1600/0/0 | [0,0,40,40] / [0,0,0,0] | `09125db0fbaf59faa9dc5ac222a73f55782be0386ef798fd77a07f2c0cb1afe3` | — | PASS |
| `assets/gui/original/normal.png` | 13×13 | 157/0/12 | [0,0,13,13] / [0,0,0,0] | `ef2c612fc4d83e37da85f5d015b044b3b5ee0195424f13a1d84384efbe8ef9c6` | 1,29,13,13 | PASS |
| `assets/gui/original/hover.png` | 13×13 | 157/0/12 | [0,0,13,13] / [0,0,0,0] | `917d12cd8ee61162f75358ef044c41b32c218f35b3aba719659eab7fb5669b87` | 1,15,13,13 | PASS |
| `assets/gui/original/pressed.png` | 13×13 | 40/117/12 | [0,0,13,13] / [0,0,0,0] | `d3a22cd64ea927a3165e70f7a4c19c8cd04342eba390b80fcb80c0a4bffa10ce` | 1,57,13,13 | PASS |
| `assets/gui/original/disabled.png` | 13×13 | 157/0/12 | [0,0,13,13] / [0,0,0,0] | `3bf159e8a5108ff1afea00647011a4f0c6e8c7485a60d2a00164770a78ecfbb2` | 1,1,13,13 | PASS |
| `assets/gui/original/focus.png` | 13×13 | 40/0/129 | [0,0,13,13] / [0,0,0,0] | `4629de698a0c39ac08da43a1738ba5f2d5b48465e011060bb7a6b55c18287339` | 15,1,13,13 | PASS |
| `assets/gui/original/panel.png` | 16×16 | 192/64/0 | [0,0,16,16] / [0,0,0,0] | `3f7cf34265c024386a41ee885ce20b9e4e293a84203737430afe90e322ba0e5e` | 171,239,16,16 | PASS |
| `assets/gui/original/popup.png` | 13×13 | 169/0/0 | [0,0,13,13] / [0,0,0,0] | `d111a7f424ede9795b7b7e4bde448b9b68dac008bf101ad031f7a93c9b229302` | 29,15,13,13 | PASS |
| `assets/gui/original/arrow.png` | 10×7 | 44/0/26 | [0,0,10,7] / [0,0,0,0] | `48045497116e7c3d65a1af15bd978b69345fb6248bae9b730b9ac25b842118b4` | — | PASS |
| `assets/gui/original/lock.png` | 10×10 | 88/0/12 | [0,0,10,10] / [0,0,0,0] | `a4cd68721a4d620cb755ebca371a70282f4660fca349d4765879f5411ac205fe` | — | PASS |
| `assets/original-gui-profiles/b/buttons/normal.png` | 40×18 | 708/0/12 | [0,0,40,18] / [0,0,0,0] | `4ae59ec3f5ddfcbeea263f54de4d6081728057034443f3ebfafd74f29011b1db` | — | PASS |
| `assets/original-gui-profiles/b/buttons/hover.png` | 40×18 | 708/0/12 | [0,0,40,18] / [0,0,0,0] | `8c7180a2fe52f0724064185ff3ae64d239915d61b2f046d2e79c3f354eb5e216` | — | PASS |
| `assets/original-gui-profiles/b/buttons/pressed.png` | 40×18 | 708/0/12 | [0,0,40,18] / [0,0,0,0] | `988c2b632101578ef7d5266032197f63852dd4b0bceec702a3d5877328e4b407` | — | PASS |
| `assets/original-gui-profiles/b/buttons/disabled.png` | 40×18 | 708/0/12 | [0,0,40,18] / [0,0,0,0] | `4142560bc99cde89488a3a49d763f3a57a3ef08285be26a91b2446ec91f9991d` | — | PASS |
| `assets/original-gui-profiles/b/focus.png` | 40×18 | 708/0/12 | [0,0,40,18] / [0,0,0,0] | `60775190316ad5434d823c5c1b705bd7941735bfa7ba73e9cf511480008365f2` | — | PASS |
| `assets/original-gui-profiles/b/slot.png` | 40×40 | 1600/0/0 | [0,0,40,40] / [0,0,0,0] | `7673a8c42e467237674dcdc8a3e789df4eaa44523207de5bc5bb80b1e25e944c` | — | PASS |
| `assets/original-gui-profiles/b/selected.png` | 40×40 | 1600/0/0 | [0,0,40,40] / [0,0,0,0] | `075b9bcc55d8735fb11805edbe1156a3b5fedfd7a1bd6be576af4116b9f24afc` | — | PASS |
| `assets/slot-border-palettes/stone/base/slot.png` | 36×36 | 1296/0/0 | [0,0,36,36] / [0,0,0,0] | `da357a9992727ef1b3193b95d3461a36249e6841ed25363d90f992ad497a03e8` | — | PASS |
| `assets/slot-border-palettes/stone/base/selected.png` | 36×36 | 1296/0/0 | [0,0,36,36] / [0,0,0,0] | `086feebc66547ae458d6ad5cf64d074e009deb7630877eecc7f042ab9bff4a86` | — | PASS |
| `assets/fixed-slot-source.png` | 36×36 | 1296/0/0 | [0,0,36,36] / [0,0,0,0] | `f7e82f8c092e0af2ff2197ef9ec9b5fb40a9f6e24ab8de0feb727bf9a21903c4` | — | PASS |
| `assets/gui-management-assets/normal.png` | 82×27 | 2202/0/12 | [0,0,82,27] / [0,0,0,0] | `ec3d242211fcae0373d428ae70d645dce0a0a01ba494afd4b49c499302e903b1` | — | PASS |
| `assets/gui-management-assets/hover.png` | 82×27 | 2202/0/12 | [0,0,82,27] / [0,0,0,0] | `c6151c7a96e8ca43a93154d05f68c9a0bbbe2550ccd736e812a3ee3e105a2e2d` | — | PASS |
| `assets/gui-management-assets/pressed.png` | 82×27 | 206/1996/12 | [0,0,82,27] / [0,0,0,0] | `48769bd70e99ddcfbd8225857f53af32f56574193f69d6d35cd8171c5411ea6f` | — | PASS |
| `assets/gui-management-assets/disabled.png` | 82×27 | 2202/0/12 | [0,0,82,27] / [0,0,0,0] | `c53ae051b92a8cfa29620368716b84639d20a890db9e6aac60ccda359a5789f5` | — | PASS |
| `assets/hud/floor-hp-frame.png` | 960×6 | 5760/0/0 | [0,0,960,6] / [0,0,0,0] | `984eb63ec2702d9b3aabe4a54cf415d6e6e46cb037e18d20f0a7b64991cdd2d8` | — | PASS |
| `assets/hud/floor-hp-frame-32.png` | 1024×6 | 6144/0/0 | [0,0,1024,6] / [0,0,0,0] | `c645de4e694c8c929098bdf31e225ddf85e8f59c112456a0cf05d7095eb4c504` | — | PASS |
| `assets/hud/floor-hp-fill.png` | 960×6 | 5760/0/0 | [0,0,960,6] / [0,0,0,0] | `8ac1027de90784fd2d1bff00ec7f732bcf0d54b36dde3ce5ce6ff20a51d329be` | — | PASS |
| `assets/hud/floor-hp-fill-32.png` | 1024×6 | 6144/0/0 | [0,0,1024,6] / [0,0,0,0] | `36832430664711a6b5337696bf5638e9cfe18c3884be38640bd562849e9512ea` | — | PASS |
| `pixel-cursors-icons-r4/x1/coin.png` | 9×9 | 57/0/24 | [0,0,9,9] / [0,0,0,0] | `ed36f0e13cfda02ce93f7abf62e16f6d2f88580170e6560000f48563068379f7` | — | N/A |
| `pixel-cursors-icons-r4/x1/skull.png` | 9×8 | 56/0/16 | [0,0,9,8] / [0,0,0,0] | `ec1a13c33f521ccd58ac078c307e0351eab66148d3256391cbbf4f71d0fdc534` | — | N/A |
| `pixel-cursors-icons-r4/x1/lock.png` | 7×8 | 48/0/8 | [0,0,7,8] / [0,0,0,0] | `e1bd55b8dd9173caff3ed86c90d393e2d87ed01c56f8d1bbc44588cbb16e97f5` | — | N/A |
| `pixel-cursors-icons-r4/x1/check.png` | 9×8 | 32/0/40 | [0,0,9,8] / [0,0,0,0] | `37d98a57ba320b1759f581a7402a1edf8e2608df2ca8382bf38689bcec4b0c76` | — | N/A |
| `pixel-cursors-icons-r4/x1/exclamation.png` | 7×8 | 18/0/38 | [2,0,5,8] / [2,0,2,0] | `1c68f86e0883bb7ed41ebb4b562841caf3d5a81cb8ff63c8b71746c92cf203cd` | — | N/A |
| `pixel-cursors-icons-r4/x1/cross.png` | 8×8 | 44/0/20 | [0,0,8,8] / [0,0,0,0] | `84257875429ea69c7b7d01c382501133d325fdcd1227cde6d298e239d5452c14` | — | N/A |
| `pixel-cursors-icons-r4/x1/arrow_down.png` | 7×8 | 28/0/28 | [0,0,7,8] / [0,0,0,0] | `63101c4b72d441ba1205bc6b19eb437a64fb7365d89a4f93b0bf85dc5756a113` | — | N/A |
| `pixel-cursors-icons-r4/x1/arrow_right.png` | 8×7 | 28/0/28 | [0,0,8,7] / [0,0,0,0] | `097a595248fdb55a3da6831d1c6a46d09290b9af9c680335c0940caf924c7dd6` | — | N/A |
| `pixel-cursors-icons-r4/x1/hammer.png` | 7×8 | 38/0/18 | [0,0,7,8] / [0,0,0,0] | `7ec9f5410ab2d2738d7f4ab432bf9535c2325493de7ab766e3766ff1ebe92194` | — | N/A |
| `pixel-cursors-icons-r4/x1/home.png` | 9×9 | 50/0/31 | [0,0,9,9] / [0,0,0,0] | `4e5649bb8e525809a58c9022ce0d807adaf1ba4b2c32ec21b336e1ed8e3248b4` | — | N/A |
| `pixel-cursors-icons-r4/x1/gear.png` | 9×9 | 54/0/27 | [0,0,9,9] / [0,0,0,0] | `e6f852f8866f6fd54bc910f295dada75a2028a937016cf2f0670be7e9740beb0` | — | N/A |
| `pixel-cursors-icons-r4/x1/menu.png` | 7×7 | 41/0/8 | [0,0,7,7] / [0,0,0,0] | `21a8973bdaffe73836983ed976c3e4a9f8c3d909a322e1073ad0d6cd7958279b` | — | N/A |
| `pixel-cursors-icons-r4/x1/clock.png` | 9×9 | 68/0/13 | [0,0,9,9] / [0,0,0,0] | `d830363567f85b52ea946789b89d6560a6058beb68a7a799f55a565f085a16aa` | — | N/A |
| `pixel-cursors-icons-r4/x1/shield.png` | 9×9 | 59/0/22 | [0,0,9,9] / [0,0,0,0] | `3b3f41f6451d41e588bfe5d5913304c63fcab88c4cddd88d26e41b62aec451b5` | — | N/A |
| `pixel-cursors-icons-r4/x1/plus.png` | 7×7 | 25/0/24 | [0,0,7,7] / [0,0,0,0] | `6eab6df9078dcf3f322535327ea48d5bb86a3cdf9dd095809c93260ab5b6f955` | — | N/A |
| `pixel-cursors-icons-r4/x1/minus.png` | 7×3 | 17/0/4 | [0,0,7,3] / [0,0,0,0] | `ac5be21ab8ad1f3e0c8c7af3a4987dd15a765c894be657ccc8a97a278303de4f` | — | N/A |
| `pixel-cursors-icons-r4/x1/key.png` | 10×7 | 43/0/27 | [0,0,10,7] / [0,0,0,0] | `bedfe345379dd10015a88a0cad79f2c20b4d33c7d75b07a915dc6a2bae4c738d` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_arrow.png` | 10×12 | 62/0/58 | [0,0,8,12] / [0,0,2,0] | `ad46d368b688b2df62c0bb460973f7cddad5fd91bc64929fd0ce7cb4fc8816d6` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_hand.png` | 10×12 | 85/0/35 | [0,0,10,12] / [0,0,0,0] | `80565e6baa6214366b2e9e6404467db348b148e058f87a96067d008e6a39f54e` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_crosshair.png` | 10×10 | 52/0/48 | [0,0,10,10] / [0,0,0,0] | `a89204f4cf7d01dcfcedfb0f9684bda443cdf544ecb942914dc3a1032f73c511` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_sword.png` | 10×10 | 45/0/55 | [0,0,10,10] / [0,0,0,0] | `2e9452efc10e7ad2983173d58a55e32a662f46ed42459300550cb34c08506d15` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_magnifier.png` | 10×10 | 56/0/44 | [0,0,10,10] / [0,0,0,0] | `e47ea5567daa1eb57e7a9b6a45f689b1e47cb2759011d1d1f4dd228f69432c98` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_hourglass.png` | 8×9 | 56/0/16 | [0,0,8,9] / [0,0,0,0] | `9ab009651f316d5919c6fb6a38ad2aa90645ea27cdf0e9a162092ffc5394562f` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_text.png` | 7×9 | 41/0/22 | [0,0,7,9] / [0,0,0,0] | `5c87da00d6bd5cd498854d42e55c99595384ed388e26b43210555fbc3cf68507` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_resize_h.png` | 9×7 | 43/0/20 | [0,0,9,7] / [0,0,0,0] | `46b8d182c622aaa8e1458d57f04017d859fe032d8e37a57d2fcf12325add5898` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_resize_v.png` | 7×11 | 45/0/32 | [0,0,7,11] / [0,0,0,0] | `0b6c7f4c0fc580e94d050289d2acde1c67d9b127e9ccb9bf6c91ccb93afc17a5` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_move.png` | 9×9 | 41/0/40 | [0,0,9,9] / [0,0,0,0] | `e6b13f136357e5e1caf885311bbe097469497021925d350baadd96a3f7a8f257` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_forbidden.png` | 9×9 | 67/0/14 | [0,0,9,9] / [0,0,0,0] | `cc057fb71ddbd3528b93cd141b36d0f539cdb355cfa2d9553e9bcd8935d370dc` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_grab.png` | 10×9 | 66/0/24 | [0,0,10,9] / [0,0,0,0] | `3ff6dc53615932a272e1f7ab05ea7734f020d2fe86e9036e81c557aa8f0ad4b5` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_target.png` | 9×9 | 49/0/32 | [0,0,9,9] / [0,0,0,0] | `3fdb478906708260d45bd9b0f9c1edd6404fea5cd4b3f473b3d5d3df01a839cc` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_pickaxe.png` | 9×8 | 38/0/34 | [0,0,8,8] / [0,0,1,0] | `425d1b15660c290a7fae19059b3f671cdb566913d9a096c006369e252a8e7789` | — | N/A |
| `pixel-cursors-icons-r4/x1/cursor_talk.png` | 9×9 | 64/0/17 | [0,0,9,9] / [0,0,0,0] | `98897018ca503c6a5e94d822c52fa30a4228e725331c50cc5e15729cb5218ef4` | — | N/A |

| runtime 변환 | 크기 | 독립 및 브라우저 RGBA SHA-256 | pixel mismatch | 판정 |
|---|---|---|---:|---|
| selected | 40×40 | `1eaaee1da093eff1b60c646bf20d3d31096826c9bcbdff71f95da60f7af969dc` | 0 | PASS |
| hover | 13×13 | `9e390cde53e38e468a2a690a9fde2614009859021a1eccbf4dd933ee0471f962` | 0 | PASS |
| managementHover | 82×27 | `36186e1859063305d6b1fd5be82bde5ff297386dff4d29254062e23c3d7fe19b` | 0 | PASS |
| resume_normal | 13×13 | `1d5c956134f5b3da4ae7c3e461502db155e458797ffa7abaed8ba11619f1a8e2` | 0 | PASS |
| resume_hover | 13×13 | `6b2a91cd9576e8d0d2485b9cde12f8feb3b80a96cc94564e703ea0b51e95624a` | 0 | PASS |
| resume_pressed | 13×13 | `fe75e5e51945df24f0d715a540da23807c463182815f5e3dbcb26c9ccb92c8a9` | 0 | PASS |
| resume_disabled | 13×13 | `e57a8f84783e48dcff3adb00e39bb116442c6ffad616350e69f60691483f1632` | 0 | PASS |

### GuiAssets Theme 실제 리소스 대응표 (원본 beta 속성 그대로)
현행 Godot 4.7.2의 texture_margin_*으로 옮길 경우 원본 CSS·시각 및 content margin 기준과 별도로 설정. 미사용/미채택 역할은 포함하지 않는다. 아래는 관측 원본 테마 매핑이지 제품 생성 Theme 참조가 아님.

| 역할/상태 | resource ID | 원본 경로 | rect/margins |
|---|---|---|---|
| Button/styles/disabled | StyleBoxTexture_dyv63 | inline | content_margin_top = 4.0; texture = ExtResource("6_4qquo"); margin_left = 10.0; margin_top = 3.0; margin_right = 10.0; margin_bottom = 3.0; region_rect = Rect2(1, 1, 13, 13) |
| Button/styles/focus | StyleBoxTexture_7f5tt | inline | content_margin_top = 4.0; texture = ExtResource("6_4qquo"); margin_left = 10.0; margin_top = 3.0; margin_right = 10.0; margin_bottom = 3.0; region_rect = Rect2(15, 1, 13, 13) |
| Button/styles/hover | StyleBoxTexture_as4fx | inline | content_margin_top = 4.0; texture = ExtResource("6_4qquo"); margin_left = 10.0; margin_top = 3.0; margin_right = 10.0; margin_bottom = 3.0; region_rect = Rect2(1, 15, 13, 13); draw_center = false |
| Button/styles/normal | StyleBoxTexture_1vesb | inline | content_margin_top = 4.0; texture = ExtResource("6_4qquo"); margin_left = 10.0; margin_top = 3.0; margin_right = 10.0; margin_bottom = 3.0; region_rect = Rect2(1, 29, 13, 13) |
| Button/styles/pressed | StyleBoxTexture_udmiu | inline | content_margin_top = 4.0; texture = ExtResource("6_4qquo"); margin_left = 10.0; margin_top = 3.0; margin_right = 10.0; margin_bottom = 3.0; region_rect = Rect2(1, 57, 13, 13) |
| CheckBox/icons/checked | 2_4j11b | GuiAssets/styles/checks/checked_7px.tres | atlas = ExtResource("1_rrd6s"); region = Rect2(1, 232, 7, 7) |
| CheckBox/icons/checked_disabled | 3_7pwx5 | GuiAssets/styles/checks/checked_disabled_7px.tres | atlas = ExtResource("1_65juf"); region = Rect2(1, 224, 7, 7) |
| CheckBox/icons/radio_checked | 4_c5yxy | GuiAssets/styles/checks/radio_checked_7px.tres | atlas = ExtResource("1_j5bvp"); region = Rect2(9, 232, 7, 7) |
| CheckBox/icons/radio_checked_disabled | 5_07r66 | GuiAssets/styles/checks/radio_checked_disabled7px.tres | atlas = ExtResource("1_yvdpb"); region = Rect2(9, 224, 7, 7) |
| CheckBox/icons/radio_unchecked | 6_1xuxf | GuiAssets/styles/checks/radio_unchecked_7px.tres | atlas = ExtResource("1_t0xil"); region = Rect2(9, 248, 7, 7) |
| CheckBox/icons/radio_unchecked_disabled | 7_osj8j | GuiAssets/styles/checks/radio_unchecked_disabled_7px.tres | atlas = ExtResource("1_jh6h2"); region = Rect2(9, 240, 7, 7) |
| CheckBox/icons/unchecked | AtlasTexture_v00gc | inline | atlas = ExtResource("6_4qquo"); region = Rect2(1, 248, 7, 7) |
| CheckBox/icons/unchecked_disabled | AtlasTexture_6yvlu | inline | atlas = ExtResource("6_4qquo"); region = Rect2(1, 240, 7, 7) |
| CheckBox/styles/disabled | StyleBoxEmpty_upmvr | inline |  |
| CheckBox/styles/focus | StyleBoxEmpty_3dr08 | inline |  |
| CheckBox/styles/hover | StyleBoxEmpty_8g2k6 | inline |  |
| CheckBox/styles/hover_pressed | StyleBoxEmpty_vfaid | inline |  |
| CheckBox/styles/normal | StyleBoxEmpty_0r86v | inline |  |
| CheckBox/styles/pressed | StyleBoxEmpty_p084g | inline |  |
| CheckButton/icons/checked | AtlasTexture_8vlie | inline | atlas = ExtResource("6_4qquo"); region = Rect2(17, 232, 14, 7) |
| CheckButton/icons/checked_disabled | AtlasTexture_758op | inline | atlas = ExtResource("6_4qquo"); region = Rect2(17, 224, 14, 7) |
| CheckButton/icons/checked_disabled_mirrored | AtlasTexture_e1e88 | inline | atlas = ExtResource("6_4qquo"); region = Rect2(17, 224, 14, 7) |
| CheckButton/icons/checked_mirrored | AtlasTexture_epknj | inline | atlas = ExtResource("6_4qquo"); region = Rect2(17, 232, 14, 7) |
| CheckButton/icons/unchecked | AtlasTexture_j7xm5 | inline | atlas = ExtResource("6_4qquo"); region = Rect2(17, 248, 14, 7) |
| CheckButton/icons/unchecked_disabled | AtlasTexture_4fers | inline | atlas = ExtResource("6_4qquo"); region = Rect2(17, 240, 14, 7) |
| CheckButton/icons/unchecked_disabled_mirrored | AtlasTexture_hddmt | inline | atlas = ExtResource("6_4qquo"); region = Rect2(17, 240, 14, 7) |
| CheckButton/icons/unchecked_mirrored | AtlasTexture_fxtle | inline | atlas = ExtResource("6_4qquo"); region = Rect2(17, 248, 14, 7) |
| CheckButton/styles/disabled | StyleBoxEmpty_ngsp0 | inline |  |
| CheckButton/styles/focus | StyleBoxEmpty_5epo6 | inline |  |
| HScrollBar/styles/grabber | 9_bmnjv | GuiAssets/styles/scrollbars/h_grabber_7x5px.tres | content_margin_left = 0.0; content_margin_top = 0.0; content_margin_right = 0.0; content_margin_bottom = 0.0; texture = ExtResource("1_n672h"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(55, 182, 7, 5) |
| HScrollBar/styles/grabber_highlight | 10_h1d5l | GuiAssets/styles/scrollbars/h_grabber_highlight_7x5px.tres | content_margin_left = 0.0; content_margin_top = 0.0; content_margin_right = 0.0; content_margin_bottom = 0.0; texture = ExtResource("1_7ci7w"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(55, 188, 7, 5) |
| HScrollBar/styles/grabber_pressed | 11_y73pp | GuiAssets/styles/scrollbars/h_grabber_pressed_7x5px.tres | content_margin_left = 0.0; content_margin_top = 0.0; content_margin_right = 0.0; content_margin_bottom = 0.0; texture = ExtResource("1_yx60e"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(55, 194, 7, 5) |
| HScrollBar/styles/scroll | 12_oo5et | GuiAssets/styles/scrollbars/h_scroll_7x5px.tres | content_margin_top = 1.0; content_margin_bottom = 1.0; texture = ExtResource("1_41ycr"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(55, 200, 7, 5) |
| HScrollBar/styles/scroll_focus | 12_oo5et | GuiAssets/styles/scrollbars/h_scroll_7x5px.tres | content_margin_top = 1.0; content_margin_bottom = 1.0; texture = ExtResource("1_41ycr"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(55, 200, 7, 5) |
| HSlider/icons/grabber | AtlasTexture_7fw7e | inline | atlas = ExtResource("6_4qquo"); region = Rect2(48, 151, 7, 6) |
| HSlider/icons/grabber_disabled | AtlasTexture_7wjmx | inline | atlas = ExtResource("6_4qquo"); region = Rect2(48, 165, 7, 6) |
| HSlider/icons/grabber_highlight | AtlasTexture_vu6qt | inline | atlas = ExtResource("6_4qquo"); region = Rect2(48, 158, 7, 6) |
| HSlider/icons/tick | AtlasTexture_bhxlc | inline | atlas = ExtResource("6_4qquo"); region = Rect2(56, 87, 1, 7) |
| HSlider/styles/grabber_area | StyleBoxTexture_n0a2v | inline | texture = ExtResource("6_4qquo"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(55, 199, 5, 6) |
| HSlider/styles/grabber_area_highlight | StyleBoxTexture_ghuhf | inline | texture = ExtResource("6_4qquo"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(61, 174, 7, 6) |
| HSlider/styles/slider | StyleBoxTexture_apolk | inline | texture = ExtResource("6_4qquo"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(55, 199, 7, 6) |
| OptionButton/icons/arrow | AtlasTexture_qng7u | inline | atlas = ExtResource("7_iwi3x"); region = Rect2(37, 27, 10, 7) |
| OptionButton/styles/hover | StyleBoxTexture_7ucmd | inline | content_margin_top = 4.0; content_margin_bottom = 2.0; texture = ExtResource("6_4qquo"); margin_left = 4.0; margin_top = 3.0; margin_right = 3.0; margin_bottom = 3.0; region_rect = Rect2(1, 15, 13, 13) |
| OptionButton/styles/normal | StyleBoxTexture_yn3e7 | inline | content_margin_top = 4.0; content_margin_bottom = 2.0; texture = ExtResource("6_4qquo"); margin_left = 4.0; margin_top = 3.0; margin_right = 3.0; margin_bottom = 3.0; region_rect = Rect2(1, 29, 13, 13) |
| OptionButton/styles/pressed | StyleBoxTexture_jcvud | inline | content_margin_top = 4.0; content_margin_bottom = 2.0; texture = ExtResource("6_4qquo"); margin_left = 4.0; margin_top = 3.0; margin_right = 3.0; margin_bottom = 3.0; region_rect = Rect2(1, 57, 13, 13) |
| Panel/styles/panel | StyleBoxTexture_f5s40 | inline | texture = ExtResource("6_4qquo"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(29, 29, 13, 13) |
| PanelContainer/styles/panel | StyleBoxTexture_ipkt1 | inline | texture = ExtResource("6_4qquo"); margin_left = 3.0; margin_top = 4.0; margin_right = 4.0; margin_bottom = 3.0; region_rect = Rect2(1, 57, 13, 13) |
| PopupMenu/icons/checked | 6_yq3th | GuiAssets/styles/checks/checked.tres | atlas = ExtResource("1_qvnne"); region = Rect2(32, 230, 5, 5) |
| PopupMenu/icons/checked_disabled | 7_am4tv | GuiAssets/styles/checks/checked_disabled.tres | atlas = ExtResource("1_xkfv6"); region = Rect2(32, 230, 5, 5) |
| PopupMenu/icons/radio_checked | 6_tei88 | GuiAssets/styles/checks/radio_checked.tres | atlas = ExtResource("1_r6tnn"); region = Rect2(38, 230, 5, 5) |
| PopupMenu/icons/radio_checked_disabled | 7_lh75v | GuiAssets/styles/checks/radio_checked_disabled.tres | atlas = ExtResource("1_40eof"); region = Rect2(38, 224, 5, 5) |
| PopupMenu/icons/radio_unchecked | 8_baucp | GuiAssets/styles/checks/radio_unchecked.tres | atlas = ExtResource("1_b4wkd"); region = Rect2(38, 236, 5, 5) |
| PopupMenu/icons/radio_unchecked_disabled | 9_6hb2e | GuiAssets/styles/checks/radio_unchecked_disabled.tres | atlas = ExtResource("1_blen0"); region = Rect2(38, 242, 5, 5) |
| PopupMenu/icons/unchecked | 12_krpu0 | GuiAssets/styles/checks/unchecked.tres | atlas = ExtResource("1_v8mfj"); region = Rect2(32, 236, 5, 5) |
| PopupMenu/icons/unchecked_disabled | 13_7jyrj | GuiAssets/styles/checks/unchecked_disabled.tres | atlas = ExtResource("1_h7rli"); region = Rect2(32, 224, 5, 5) |
| PopupMenu/styles/hover | 20_r63wo | GuiAssets/styles/panels/popup_item_hover.tres | content_margin_left = 0.0; content_margin_top = 0.0; content_margin_right = 0.0; content_margin_bottom = 0.0; texture = ExtResource("1_46l3r"); margin_left = 1.0; margin_top = 1.0; margin_right = 2.0; margin_bottom = 1.0; region_rect = Rect2(43, 15, 13, 13) |
| PopupMenu/styles/labeled_separator_left | StyleBoxTexture_7m71r | inline | texture = ExtResource("6_4qquo"); margin_left = 9.0; margin_top = 1.0; margin_bottom = 1.0; region_rect = Rect2(28, 56, 9, 3) |
| PopupMenu/styles/labeled_separator_right | StyleBoxTexture_bo201 | inline | texture = ExtResource("6_4qquo"); margin_top = 1.0; margin_right = 9.0; margin_bottom = 1.0; region_rect = Rect2(34, 56, 9, 3) |
| PopupMenu/styles/panel | 21_h1gc1 | GuiAssets/styles/panels/popup_panel.tres | content_margin_left = 1.0; content_margin_top = 1.0; content_margin_right = 1.0; content_margin_bottom = 1.0; texture = ExtResource("1_wbtuh"); margin_left = 3.0; margin_top = 3.0; margin_right = 3.0; margin_bottom = 3.0; region_rect = Rect2(29, 15, 13, 13) |
| PopupMenu/styles/panel_disabled | 22_mmeej | GuiAssets/styles/panels/popup_panel_disabled.tres | content_margin_left = 1.0; content_margin_top = 1.0; content_margin_right = 1.0; content_margin_bottom = 1.0; texture = ExtResource("1_exe8a"); margin_left = 3.0; margin_top = 3.0; margin_right = 3.0; margin_bottom = 3.0; region_rect = Rect2(29, 1, 13, 13) |
| PopupMenu/styles/separator | StyleBoxTexture_75twh | inline | texture = ExtResource("6_4qquo"); margin_left = 7.0; margin_top = 1.0; margin_right = 8.0; margin_bottom = 1.0; region_rect = Rect2(28, 56, 15, 3) |
| PopupPanel/styles/panel | StyleBoxTexture_p1af6 | inline | texture = ExtResource("6_4qquo"); margin_left = 3.0; margin_top = 3.0; margin_right = 3.0; margin_bottom = 3.0; region_rect = Rect2(43, 29, 13, 13) |
| VScrollBar/styles/grabber | 30_a7ufr | GuiAssets/styles/scrollbars/v_grabber_5x7px.tres | content_margin_left = 0.0; content_margin_top = 0.0; content_margin_right = 0.0; content_margin_bottom = 0.0; texture = ExtResource("1_2xnue"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(48, 174, 5, 7) |
| VScrollBar/styles/grabber_highlight | 31_h6dqj | GuiAssets/styles/scrollbars/v_grabber_highlight_5x7px.tres | content_margin_left = 0.0; content_margin_top = 0.0; content_margin_right = 0.0; content_margin_bottom = 0.0; texture = ExtResource("1_pv5nr"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(48, 182, 5, 7) |
| VScrollBar/styles/grabber_pressed | 32_7usuw | GuiAssets/styles/scrollbars/v_grabber_pressed_5x7px.tres | content_margin_left = 0.0; content_margin_top = 0.0; content_margin_right = 0.0; content_margin_bottom = 0.0; texture = ExtResource("1_j6h3f"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(48, 190, 5, 7) |
| VScrollBar/styles/scroll | 33_umc8k | GuiAssets/styles/scrollbars/v_scroll_5x7px.tres | content_margin_top = 1.0; content_margin_bottom = 1.0; texture = ExtResource("1_86c83"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(48, 198, 5, 7) |
| VScrollBar/styles/scroll_focus | 33_umc8k | GuiAssets/styles/scrollbars/v_scroll_5x7px.tres | content_margin_top = 1.0; content_margin_bottom = 1.0; texture = ExtResource("1_86c83"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(48, 198, 5, 7) |
| VSlider/icons/grabber | AtlasTexture_il1fn | inline | atlas = ExtResource("6_4qquo"); region = Rect2(57, 150, 6, 7) |
| VSlider/icons/grabber_disabled | AtlasTexture_bn11x | inline | atlas = ExtResource("6_4qquo"); region = Rect2(57, 150, 6, 7) |
| VSlider/icons/grabber_highlight | AtlasTexture_nuags | inline | atlas = ExtResource("6_4qquo"); region = Rect2(57, 150, 6, 7) |
| VSlider/icons/tick | AtlasTexture_ue76o | inline | atlas = ExtResource("6_4qquo"); region = Rect2(48, 69, 7, 1) |
| VSlider/styles/grabber_area | StyleBoxTexture_g0y36 | inline | texture = ExtResource("6_4qquo"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(48, 200, 6, 5) |
| VSlider/styles/grabber_area_highlight | StyleBoxTexture_3621r | inline | texture = ExtResource("6_4qquo"); margin_left = 2.0; margin_top = 2.0; margin_right = 2.0; margin_bottom = 2.0; region_rect = Rect2(54, 174, 6, 7) |
| VSlider/styles/slider | StyleBoxTexture_clfkw | inline | texture = ExtResource("6_4qquo"); margin_left = 2.0; margin_top = 2.0; margin_right = 3.0; margin_bottom = 2.0; region_rect = Rect2(48, 198, 6, 7) |

### 다음 게이트
기존 Web 빌드를 직접 덮어쓰지 않고 별도 before export 디렉터리 사용, 신규 passing geometry를 전달해 실제 Web QA를 먼저 수행한다. 현 시점 제품 변경 없이 QA 준비·권리 승인 가능 매핑·생성기 설계만 진행. 기존 기능 및 시각 인수 판정 유지.

## 10. 권리·계보 추가 판정 및 승인 가능한 역할의 준비 구현
- 추가 실행: 동일 승인 source-only --guiassets-audit 명령 Exit0, 19/19 PASS, `.qa/review-jxmCVt/review-report.json` (추가 provenance audit). 구매 normal/pressed/disabled 원본 13×13 atlas rect 각각 (1,29)/(1,57)/(1,1), 4/4/4/4 Nine-slice nearest + 상태별 exact RGBA palette map으로 40×18 저장 원본 720/720 픽셀 재현 가능. normal/disabled는 여러 margins가 동일 결과를 내며 실제 제작 당시의 유일한 recipe를 입증한 것은 아님. 공통 4px를 선택한 근거는 pressed에도 exact 결과를 내는 동일 recipe. hover 저장 파일은 비교용, 실제 normal×1.25. focus 저장은 해당 crop 변환 불일치 및 실제 비사용. arrow는 icons atlas (37,27,10,7) exact. Stone/b 원본 b/slot에 대한 9..20px square, 4-margin nearest, one-to-one palette 전수 후보 0. 원본 pack의 직접 계보 확정 전 stone slot/panel/HP 반입 보류(원본 UI 주석의 출처 주장만으로 확정하지 않음). Willosuna 보류 유지. 
- `GUIASSETS_RECIPE.json`: source Theme/atlas SHA 및 확인된 17 input crops, 26 output, pack/author/license/evidence, exact raw/derived RGBA 기대값, source file SHA, operation order, rolePlan 및 hold 항목. 일반/Resume/구매 button, VScrollBar, HSlider, CheckButton에 한정. Native toggle은 GuiAssets Theme CheckButton 역할, Willosuna badge의 대체가 아님. product 48×24 purchase, source40×18, 4px corner preservation, 48×24 hit 유지 후보. 일반/Resume [L4,T3,R3,B3], scrollbar/slider [2,2,2,2], 양축 stretch. slider handle 및 toggle x2 nearest, 현재 설정 입력 영역/레이아웃은 실제 검증 후 확정. 별도 focus overlay, hover_pressed는 pressed texture, 독립 StyleBox resource. 실제 제품 적용·시각 검증 전 미완료.
- `tools/ui/generate_guiassets.mjs` 작성: 독립 PNG decoder/CRC, 명시적 stored-DEFLATE+Adler32 deterministic encoder, 원본 Theme/atlas SHA와 case-sensitive 경로, source crop/기존 raw/derived PNG hash 및 RGBA 일치, 17 source crops를 tools excluded 경로에 저장, 26 approved output 및 LICENSE.txt와 generated manifest, 재생성 drift 검증. --prepare는 사전 검증 후 동일한 기존 파일만 허용하고 다른 파일을 덮어쓰지 않는다. --check-source는 읽기 전용 원본 재대조, --check는 원본 sibling 없이 독립 재현. V8 syntax compile-only PASS (실제 Node generator 실행 전 NOT_RUN). `tools/web_qa.mjs` 기존 기본 build/web 유지, before/after tag만 별도 export root 허용. Web before fresh export+QA 선행 후 생성, 이어서 실제 Theme generator/consumer wiring 및 검증. 현재 제품 코드 변경 0, 외부 PNG 반입 0, 기존 source read-only.

### 명령별 승인 요청
작업 경로 C:/GPT-Workspace/arkanoid, 순서 Web before PASS → generator. 기존 Web 빌드 보존.
```powershell
$Godot = 'C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'; $LogDir = 'build\ui_guiassets_before'; $WebDir = 'build\web_guiassets_before'; New-Item -ItemType Directory -Force -Path $WebDir | Out-Null; & $Godot --headless --path . --export-release Web (Join-Path $WebDir 'index.html') *> (Join-Path $LogDir 'web-export.log'); $Code = $LASTEXITCODE; $Body = Get-Content -LiteralPath (Join-Path $LogDir 'web-export.log') -Raw; if ($Code -ne 0 -or $Body -match '(?m)SCRIPT ERROR:|^ERROR:|instances were leaked' -or -not (Test-Path -LiteralPath (Join-Path $WebDir 'index.pck'))) { Get-Content -LiteralPath (Join-Path $LogDir 'web-export.log') -Tail 50; exit 1 }; $env:ARKANOID_UI_WEB_BUILD = 'web_guiassets_before'; $env:ARKANOID_UI_GEOMETRY = 'build\ui_guiassets_before\assertions.json'; node tools/web_qa.mjs; exit $LASTEXITCODE
```
산출물 build/web_guiassets_before/, build/ui_guiassets_before/web-export.log, 신규 build/web_qa_*/. Exit0, ARKANOID_WEB_QA_OK, errors=0, passing Native geometry prerequisite. 실행 전 NOT_RUN.
```powershell
node --check tools/ui/generate_guiassets.mjs; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; node tools/ui/generate_guiassets.mjs --prepare; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; node tools/ui/generate_guiassets.mjs --check-source; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; node tools/ui/generate_guiassets.mjs --check; exit $LASTEXITCODE
```
산출물 tools/ui/guiassets_inputs/ 17 PNG, assets/ui/approved/guiassets/ 26 PNG 및 LICENSE.txt, docs/ui-design-system/GUIASSETS_GENERATED.json. GUIASSETS_GENERATOR_OK 각 모드. 기존 파일 내용 변경/원본 변경/스테이징/커밋/배포 없음. 실행 전 NOT_RUN.

## 11. 수정 전 Web 및 승인 에셋 준비 완료 / 적용 상세
- 승인 Web before 명령 Exit0, ARKANOID_WEB_QA_OK 58/58, `build/web_guiassets_before/` 및 `build/web_qa_sBt1Ld/` (Chrome 158.0.8127.108), single-thread, save/settings, actual purchase and viewport checks, console/runtime errors absent. Native geometry 844 prerequisite. 기존 build/web 보존. 원본 QA 19/19와 Native 844/844를 함께 before baseline으로 고정.
- 승인 generator 명령 Exit0: `--prepare`, `--check-source`, `--check` 각각 GUIASSETS_GENERATOR_OK, inputs17/outputs26. 승인 부분만 source/derived PNG 실제 생성 및 exact hash/RGBA, source Theme/atlas hash, canonical PNG drift 검증. `GUIASSETS_GENERATED.json`에 모든 실제 byte hash 및 RGBA/alpha/ink/palette/rings 확정. 공식 다운로드 zip byte 동일성 미검증은 계속 기록. 
- 적용: `generate_tokens.mjs`에서 recipe rolePlan 및 generated manifest 경로/PNG SHA를 검증하고 ext_resource 및 StyleBoxTexture/Theme 매핑을 직접 생성. 기존 역할 content margin(좌우 compact4/normal12, 상하4), 기존 min/hit sizes, fonts, label colors, keyboard focus overlay 유지. hover_pressed는 pressed texture와 별개 StyleBox instance. 구매 button source40×18을 현재 제품48×24까지 4px Nine-slice; 48×24 hit를 그대로 유지(원본 CSS 40×18 visual/24hit와 다른 제품 규격). base Phase6Button/compact/icon general, menu/command resume, Buy green. Phase6Slot/SlotFrame/Detail/Status/MenuPanel 기존 procedural 유지, no new artwork, no state model changes. Existing focus overlay 유지로 원본 구매의 brightness-only focus와 다름; 제품의 현재 접근성/검사 계약을 의도적으로 보존. 후속 시각 검증 필요. ScrollBar and slider exact rect, 2px margin; current layout content padding same; CheckButton native actual toggle x2 nearest, no semantic Willosuna icon substitution. 
- `phase6_ui.gd`는 migrated role override 제거, held slot/panel 임시 frame 및 coin만 유지. `tools/ui/final_acceptance.ps1`에는 generated-asset --check/isolated after outputs 및 source audit 재현성 검사; pack checker는 26 approved output path/notice 포함 및 tools/inputs exclusion; Native audit는 imported resource path, 9-slice margins, pressed/hover_pressed texture identity, slider/toggle actual sizes, disabled texture 및 preserved focus 검증 추가. 기존 regression 기대값 변경하지 않음. 적용 후 headless import, native/legacy/model/foundation, web export and pack isolation/actual Web QA 필요; visual per state & resolution separate. 

## 12. 공통 Theme 실제 연결 및 후속 실행 승인
- 실제 수정: `generate_tokens.mjs` 승인 manifest SHA 및 PNG SHA 검사, ext_resource 26개/StyleBox sub_resource 40개/load_steps 67. 동일 생성 함수 두 번 실행 및 저장된 생성 파일 text equality PASS; `.tres`는 생성 함수 결과로 저장(수기 변경 아님). Node 정식 실행 및 Godot 파싱 미실행. `phase6_ui.gd` migrated 역할 override와 _control_mark 제거, hold slot/panel fallback만 유지. `phase6_native_runner.gd` 신규 95개 예상 assertion(실제 개수는 실행 로그), 기존 기대값 변경 없음. `tools/check_pack.gd` 승인 PNG 26개·LICENSE 포함 및 tools crop 제외 검사. `tools/verify.ps1` WebBuild tag, `final_acceptance.ps1` GuiAssetsAfter 및 생성기 독립/원본 검증 추가. 제품 모델/저장/라우터/월드/스킬 그림 변경 없음.
- 갱신 문서: UI_DESIGN_SYSTEM, UI_ASSET_GUIDE, UI_COMPONENTS, UI_INTERACTION_SPEC, UI_PRODUCT_STANDARD, UI_VALIDATION, UI_VALIDATION_LOG, UI_MIGRATION_PLAN, GODOT_UI_ARCHITECTURE, UI_GOVERNANCE 및 UI_ASSET_MANIFEST. 이전 판정은 역사적 증거로 유지. 실제 after 실행 및 화면 확인 전 최종 인수 금지.
- 다음 승인 명령, C:/GPT-Workspace/arkanoid. Node 정식 Theme 생성 + 기존 final_acceptance 확장 실행. 산출물 build/ui_guiassets_after, build/web_guiassets_after, 신규 build/web_qa_*; before/final 보존. 결과 UI_FINAL_ACCEPTANCE_FAILED=0 및 각 단계 마커, 이후 직접 시각 검토. 에셋 rights hold는 자동화 성공과 별개.
```powershell
$Godot = 'C:\GPT-Workspace\not use\godot\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'; node tools/ui/generate_tokens.mjs; if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }; .\tools\ui\final_acceptance.ps1 -Godot $Godot -GuiAssetsAfter; exit $LASTEXITCODE
```

## 13. 2026-12-07 적용 후 통합 검증 및 시각 판정
- 승인 명령 실제 실행 10:40:35–10:42:25 KST, Exit 0, UI_FINAL_ACCEPTANCE_FAILED=0. 13/13 단계 PASS(diff, guiassets, guiassets_source, tokens, web_syntax, verify, model, foundation, native, legacy_native, export, pack, web). Model 969/969, Foundation 91/91, Native 939/939, legacy Native 30/30, Web 58/58 = 2087/2087. Native before 844 대비 95 신규 검사 전부 PASS. OS focus wall/drag 실제 signals=1, detail scroll 0→104 및 zoom/pan 동일. PCK 26 승인 텍스처와 LICENSE 포함, 개발용 crop 제외 검사 PASS. Web console.json errors=[].
- 산출물: build/ui_guiassets_after/ (66 PNG, assertions.json, 통합 로그), build/web_guiassets_after/ (실제 export 및 main-pack 기동 PASS), build/web_qa_RR2K2y/ (48 PNG, console.json), 승인 텍스처 26개 .import 생성 및 보존. before 경로 유지.
- 직접 시각 확인: after Native acceptance_battle/tree 각 6 해상도(853×480,1024×576,1280×720,1920×1080,2048×1152,1024×768). Native 4:3은 1024×576 콘텐츠 캡처, Web 4:3은 1024×768 letterbox 포함. after Web 초기 전투/성장 트리 각 6 해상도, 별도 853×480 실제 구매/상세. Native max-density fixture coins300/6장착+wall; Web 해상도 행렬은 초기 미장착 state이므로 같은 max-density라고 주장하지 않는다. Web CDP deviceScaleFactor=1 설정, source 실제 DPR1. Native OS DPI/DPR 미계측; 고DPI 별도 조합 미실행. Native before/after 동일 settings와 matched_source_battle 직접 대조. 추가 after title/menu/confirm/result, states/poor/drag replace/long detail scroll, Web pause/settings_changed 확인. 구매 녹색 normal과 자원 부족/최대 muted, 일반 및 Resume 공통 skin, 기존 focus outline, 실제 toggle on/off·slider 이동, 세로 scroll, 글자와 요소 경계에 중대한 잘림/겹침 미발견. 모든 114 PNG 또는 모든 상태×해상도 조합을 열람한 것은 아니다. hover/pressed 실제 텍스처 mapping은 자동화로 확인; 모든 조작 순간 캡처 미확보.
- 실제 Native geometry 차이: BGM slider [436,259,110,12]→[435,259,96,12], SFX mute [618,289,58,32]→[603,289,74,32], settings_apply [348,329,328,40]→[347,329,330,40]; 나머지 기록된 rect 동일. 기존 최소 폭96/32 높이 유지, 새 toggle 크기로 자연 레이아웃 변화; 실제 Web 클릭·변경·저장 PASS. 853×480 고밀도 text/아이콘이 작고 비정수 linear softness, slider track/일반 Resume button rim의 낮은 시각적 대비는 원본 스킨/현재 필터의 제약으로 기록. 사용자 미학 승인 또는 전체 시각 인수 아님. 현재 검사에서 재수정이 필요한 기능 결함 미검출, 실패 수정 루프 불필요.
- 판정: 이식된 CC0 subset 기술 검증 PASS, 제한된 직접 시각 검토 완료. 전체 요구 인수 미완료(Stone/b 슬롯/패널/selection, HP 출처 미확정, Willosuna 재배포/핫스팟 권리 미확정; 기존 fallback 유지, artwork 제외; 전체 state/DPR 조합 미검증). 원본 Git 상태 기존과 동일, 대상 작업 트리에 이번 변경만 존재, staged diff empty; commit/push/deploy 없음.
