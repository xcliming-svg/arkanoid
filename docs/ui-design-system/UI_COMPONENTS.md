# 공통 컴포넌트 계약 (후보)

> **V5 우선 적용:** 스킬 및 전투 입력/효과/장착 규칙은 [V5 원본](../SKILL_SYSTEM_V5_IMPLEMENTATION_PLAN.md)과 [상세기획](../SKILL_SYSTEM_V5_DEVELOPMENT_SPEC.md)을 적용한다. 아래 Phase 6 기록은 과거 검증·디자인 자료이며 배타 계열, 선행 랭크, 재고 가벽, 누적 랭크 슬롯 및 숫자키 강화 계약은 현행이 아니다. 신규 3개 노드의 이미지는 비워 두며 문자·아이콘 대체를 하지 않는다. 공용 테마 및 접근성 원칙은 유지한다.

아래 컴포넌트 구조·ID·수치는 0.1.1 설계 후보다. 신규 UI는 [현행 UI 가이드](UI_DESIGN_SYSTEM.md)를 기준으로 역할, 재사용 범위, 규격 및 검증 항목을 결정한다.

UI는 읽기 전용 typed snapshot과 command signal을 사용하고 게임 데이터를 직접 수정하지 않는다. 기존 Screen.intent 계약과 함께 단계적 확장. 경로 예정. ID와 허용 variant를 공개하고 임의로 새 상태를 만들지 않는다.

| ID / 후보 Scene | 역할·구조/입력 | 출력·변형·상태 | 토큰/검증 |
|---|---|---|---|
| C01 GameButton | BaseButton + 라벨/선택 아이콘; text_key, variant, enabled, disabled_reason | intent; primary/secondary/menu/purchase/confirm; normal, hover, pressed, focus, disabled; selected는 toggle만 | component.button, semantic colors; pressed 1회, disabled no action, 긴 번역 |
| C02 IconButton | C01 변형; icon_role, accessible_label, hit size | close/zoom/menu; tooltip, enabled 상태 | component.icon/button; 실측 hit/간섭 |
| C03 StonePanel | PanelContainer+MarginContainer | surface, header/body/footer 슬롯; none/noninteractive | component.detail/modal; 4px nine-slice/최소크기 |
| C04 ModalDialog | scrim+panel+heading/actions; content + confirm/cancel | focus restore, modal only, pending/error; settings/result/confirmation | component.modal; ESC/Tab/중복/하위 입력 |
| C05 ResourceValue/StatRow | 아이콘 셀, label, value, full value; role/format | coin/kills/time/HP; 변화/부족 보조 단서 | component.icon, semantic.type/color; 우측 숫자 열 |
| C06 SkillSlotFrame | TextureRect/NinePatch or StyleBox, artwork placeholder, rank, badge | visual-only combat variant / loadout interactive variant; locked, empty, owned, selected, dragging, drop target | component.slot; 40/32, rank inset, disabled etc |
| C07 UpgradeCard | C06 visual + C01 purchase; skill_id, slot_index, bonus, limit, cost, affordability | buy(slot_index); normal/poor/max/ended. 프레임 클릭은 전투 조작 아님 | purchase dims; 0~6 및 sparse indices |
| C08 BarrierCard | C06+C01; unlocked, stock, pack, edit_mode, cost, resume variant | edit/buy/resume intent; hidden/zero/selected/invalid/MAX; zero는 유지 | gap 16; B/ESC·비용·회수 |
| C09 HealthBar | TextureProgressBar 또는 마스크; hp/max | normal/damage/empty/full; 숫자/접근 가능한 설명 후보 | component.hp; 0/1/99/100, hit ignore |
| C10 SkillNode | C06+node-specific hit; id, discovery, rank, eligible, equipped, selected | inspect/drag; hidden/concealed/available/new/owned, purchase state 독립 | slot, tree zoom; 숨김 및 비밀 유지 정책 확인 |
| C11 SkillGraph | node host, edge draw layer, camera controls | inspect/pan/zoom; no model mutation. edge locked/ready/owned | component.tree; 보이는 노드 관계만, 40+ 확장 |
| C12 SkillDetail | C03 + preview + status/description + requirement rows + actions | unlock/equip/unequip/upgrade/refund/close; required/met, full/poor/blockers/max | component.detail; width 228 후보, 32 preview 고정, edge clamp |
| C13 LoadoutBar | C06 interactive ×6 + C08 별도; capacity, slot IDs, current selection | move/swap/replace/remove, locked/empty/occupied, valid/invalid drag | component.slot; thresholds는 모델 |
| C14 SettingRow | label + CheckButton/CheckBox/HSlider/OptionButton; value | change/apply/cancel 계약은 target에 맞춤; enabled, focus, pressed | common text/space; label과 value 연동 |
| C15 RequirementRow | static check indicator + text | met/unmet/unknown; 조작 금지 | requirementBox, color/icon; 비색상 단서 |
| C16 StatusNotice/Tooltip | text + anchor + severity, full value | info/warn/error; show/hide, edge clamp, no input steal | semantic/type; 중요 오류는 persistent, tooltip 대체 접근 |
| C17 BuildGuide | world draw grid/preview + cursor state | valid/invalid/remove; confirm placement intent via controller, stock snapshot | component.build + world geometry; no double action |
| C18 Menu/ResultComposition | C03/C01/C05/C04 조합 | route intent; loading, ready, win/loss, native/web | common layout; 기존 기능 매핑 유지 |
| C19 NavigationSelect | OptionButton with label/arrow | selected value, open/close, disabled; reset action 확인 | C01 styling; 키/마우스·Esc |
| C20 CursorService | approved role asset + hotspot table; world/UI mode | default/aim/pointer/forbidden/grab; native cursor fallback | A01; hotspot/DPI 실측 후 승인 |

## 상태 및 확장
C06/C10/C13은 시각 프레임을 공유하되 실제 상호작용은 별도 adapter로 구성. locked node는 inspect 가능할 수 있고 locked loadout은 drop 불가: disabled와 혼동 금지. 신규 스킬 그림은 art_key, native size, ink bounds, alignment, fallback initials/label/neutral placeholder, 상태 tint를 데이터로 주입. 그림 자체는 기존 것 미평가·미승인. 스킬 노드의 랭크 n/max와 전투 +n, 가격 MAX는 서로 다른 의미. 구매 버튼 가격은 포맷 함수 공유, tooltip/accessible label에 원래 값.
모든 C01~C20은 valid state fixture, invalid combination test, min/max data, locale, focus route 및 visual baseline을 가져야 한다. 상태표는 UI_INTERACTION_SPEC. Panel/Row/graph line에 버튼 hover 강제 금지. 기존 컴포넌트의 variant/slot/property로 해결 못할 때만 확장/신규 제안. Scene 내부에서 원시 색/여백 복제 금지; 공통 resource/variation으로 적용. 화면 조합은 container/anchors, 데이터/명령 연결만 담당.


## Phase 6 공통 컴포넌트 구현 후보 (2026-12-06)
- assets/ui/generated/phase6_tokens.gd, arkanoid_theme.tres: 후보 생성물. 원본 DESIGN_TOKENS.json의 phase6 키를 수정하고 tools/ui/generate_tokens.mjs로 두 생성물을 함께 갱신/검사한다.
- scripts/ui/components/phase6_ui.gd: 공통 버튼/패널/레이블/상태 행, Phase6Button·Phase6Panel 변형. 기존 UI Theme와 폰트 계약 보존.
- phase6_health.gd: 모델 HP/max 소비, 비대화형 fill 및 숫자 표현. phase6_graph_edges.gd: req 기반 edge 및 grid. phase6_skill_button.gd: 슬롯·노드 드래그와 revision/owner 검증 데이터, 임시 상태 표기.
- 신규 화면은 phase6_screen.gd의 configure/refresh/cancel_local 계약을 사용한다. battle_screen.gd·skill_tree_screen.gd 및 tests/ui/ui_gallery.tscn이 실제 컴포넌트 소비자다. 재사용 후보 A 40/18, B 44/28은 시각 승인 전이다.

## 제품 배치 공통 컴포넌트 재작업
Phase6Slot(4px frame), Phase6Buy/Phase6Command(2px frame, 구매만 금색), Phase6SlotFrame/Phase6Detail/Phase6Status(4px frame, 역할별 padding). phase6_status_icon.gd 12px semantic pictograms. SkillButton rank/status square와 별도 이름 caption; full tooltip. 6px floor HP, 3px 구매 gap. UI 적용점은 Battle/Tree 실제 씬; Gallery는 동일 실행 경로. 현재 후보, 실물 QA 미실행.

## 최신 공통 제품 표준
최신 사용자 요구에 따른 UI_PRODUCT_STANDARD.md가 이 파일의 과거 제품 배치 후보/40·18 및 A/B, 원본 절대좌표 일치 기준보다 우선한다. 단일 Theme·SlotFace·공통 크기 및 여백과 실제 화면 조합 구현 후보가 작성되었으며 실행 검증 0/5, 최종 승인 미완료. 이전 관측과 테스트 결과는 삭제하지 않는다.


## 2026-12-07 공통 스킨 연결 (검증 대기)
| 역할 | 제품 스킨 | 경계 및 계약 |
|---|---|---|
| Phase6Button / Compact / IconButton | button_{normal,hover,pressed,disabled} | L4/T3/R3/B3 texture margin, 콘텐츠 pad 별도 |
| Phase6Command / MenuButton | resume_* | 동일 9-slice, 메뉴 40px/기존 20px 폰트 유지 |
| Phase6Buy | buy_* | 원본 40×18 → 48×24, 4px margin, hit 48×24 |
| VScrollBar / HSlider | scroll_* / slider_* | 2px texture margin, existing content pad |
| CheckButton / HSlider grabber | toggle_* / slider grabber 2x nearest | 28×14 / 14×12 실제 native skin |
| Phase6Slot / SlotFrame / Detail / Status / MenuPanel | 기존 임시 표현 | stone/b 권리·계보 미확정; 반입 금지 |
기존 state focus outline 보존, hover_pressed는 pressed texture의 별도 StyleBoxTexture. 실제 role별 hit/focus 및 모든 화면 크기는 이후 검증. 출처와 크기/색/해시는 UI_ASSET_GUIDE 및 GUIASSETS_GENERATED.json 참조.


## 2026-12-07 GuiAssets 부분 이전 실행 결과
신규 통합 실행 Exit 0, 13/13 단계 PASS, model 969/969 + Foundation 91/91 + Native 939/939 + legacy Native 30/30 + Web 58/58 = 2087/2087, PCK 승인 PNG 26개/라이선스 포함 및 crop 제외 PASS, Web errors=[]; before 844개 대비 Native 신규 95개 검사. 이전의 After NOT_RUN은 이력. 6해상도 Native 최대밀도·Web 초기 상태 대표 화면과 주요 조작/모달 화면 직접 확인, 853px 비정수 softness/작은 글자 및 dark skin 대비 제약, Native OS DPI 미계측/모든 상태×DPR 미검증. Stone/b·HP·Willosuna 보류, artwork 제외. 전체 이전/사용자 미학 인수 미완료. 정확한 증거 경로·geometry 차이·판정: UI_GUIASSETS_MIGRATION_PLAN.md §13. Git stage/commit/push/deploy 없음.

## 2026-12-07 공통 프레임 런타임 교정
UI.apply → _install_frames → _correct_frames. 원본 StyleBoxTexture provenance는 source_frame으로 검사하며 실제 runtime은 split StyleBox를 설치한다. 절차형 Phase6Slot/SlotFrame/Detail/Status/MenuPanel의 원본 4px 명암 ring은 직접 그리기, approved button/resume/buy/scroll/slider 중 불투명 균일 내부만 독립 단색 fill. 비균일/부분 투명 및 icon 원본 유지. 최소 크기/콘텐츠 여백/개별 상태/키보드 focus overlay 보존. Native 1044/1044, Legacy30/30, Web58/58, Native procedural geometry30/30; 전체 역할별 Web/Native 상태·알파 검증 미완료. 상세 교정 계획 및 통합 검사 참조.

## 2026-12-07 렌더링 교정 최종 실행 결과
PS-017 최종 retry1 통합 48/48 PASS, 모델969 + Foundation91 + 제품 Native1044 + legacy30 + 실제 Web58 = 2192/2192. Native/Web 각각 procedural30, asset preservation312(균일 불투명 center168/168, center N/A144), tree input96, roles204 및 독립 Range12, HUD6 모두 지정 검사 기준 통과. 원본 전체 텍스처를 그린 뒤 균일 불투명 center만 독립 fill하여 center/outline raster tie의 배경 노출 Native444+Web16픽셀도 제거. 원본/Theme/hash 변경 없음, RGB0 기준 유지; Web 실제 SUBPIXEL_BITS=4의 경계 ownership 반영, 기존 실패 증거 보존. 최종 증거 build/ui_rendering_quality/after_retry1/, 상세 UI_RENDERING_QUALITY_CORRECTION_PLAN.md §22. 위 과거 미실행 표기는 해당 시점의 기록. 일반 입력/상태 자동 검증 및 대표 시각 비교 통과를 전체 디자인의 개별 육안 승인, screen-reader focus, DPR1 이외 환경 또는 비정수 배율에서 모든 글꼴/texture 흐림 제거로 해석하지 않는다. 기존 폰트 AA 및 853px 밀집 캡션 제한 유지. 실제 공개 배포 상태는 GitHub Actions/배포 URL에서 별도 확인.

### 스킬 노드 artwork 실제 통합 (2026-12-09)
Phase6UI.artwork_of(model,id) 공통 조회 및 Phase6SlotFace로 일반 노드, root, 상세, 트리/전투 장착 슬롯, 벽 슬롯, 드래그 preview, 선행/배타 조건(24px)을 통합했다. 번호·Lv·rank/mark·가격·MAX·재고·키·잠금 은폐·빈 슬롯 clear 기존 계약 유지. 최소 그래프 24px(내부16px), 비상호작용 root 20px(내부12px); 밀집 캡션은 실제 공간에 맞추고 rank/mark 우선, 필요한 경우 이름은 tooltip/detail에 유지. 극소 간격 글꼴 8~9 논리 px. 최종 Native 1831/1831, Gallery 123/123, 캡션 분리 및 52 렌더 비교 PASS. 자세한 결과는 SKILL_ICON_IMPLEMENTATION_PLAN.md §12. 비공개 로컬 QA 한정.


### 2026-12-09 공개 배포 권한 확인
2026-12-09: 사용자가 스킬 아이콘 41개에 대한 공개 저장소 및 게임 내 재배포 권한을 보유한다고 명시적으로 확인하고 관련 문서 갱신, 커밋, 푸시 및 자동 배포를 승인함. 별도 저작자명·일반 공개 라이선스 식별자는 제공되지 않았으므로 추정하지 않으며 이번 승인을 제3자의 별도 이용 허락으로 확대 해석하지 않는다. 원본 ZIP은 배포하지 않는다.
이전 로컬 전용 제한은 당시 기록으로 보존하며 현재 권한 상태는 SKILL_ICON_IMPLEMENTATION_PLAN.md §13 및 UI_ASSET_MANIFEST.json의 skillIcons를 따른다. 사용자 최종 시각 인수 및 배포 후 실행 검증은 별도이다.
