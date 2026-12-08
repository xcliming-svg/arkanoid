# 에셋 표준 및 계보

신규/추가 스킬 노드 그림의 제작 기준: [SKILL_ICON_ART_DIRECTION.md](SKILL_ICON_ART_DIRECTION.md). 공용 16색 팔레트, 40×40 원본, 반복 모티프, 생성 프롬프트 및 정제/검증 규칙을 관리한다. 일반 UI 상태 아이콘이나 프레임과 구분하며 개별 artwork의 제품 적용 및 권리 승인은 별도다.

아래에는 0.1.1 분석의 에셋 관측 결과와 채택 후보가 함께 있다. 신규 에셋의 선택과 승인 기준은 [현행 UI 가이드의 에셋 표준](UI_DESIGN_SYSTEM.md#5-에셋-표준-ds-13)을 따른다.

우선순위: 실제 사용 custom 표현 → 원본과 비교 → 개선 승인 → 프로젝트 approved asset. raw GuiAssets 직접 적용 금지. 일반 아이콘/커서는 Willosuna x1 우선, GuiAssets 아이콘 제외; 기존 스킬 그림은 미채택. public repo에 원본 팩 또는 재배포 불명확한 가공 이미지 등록 금지.

## 확인된 표본
| 원본/커스텀 | 실제 확인 | 계보/다음 |
|---|---|---|
| GuiAssets/GuiAssets/sprites/gdp_styles.png | PNG 헤더 256×256 | atlas source 후보; 정확한 rect, 저작권/license 미확인 |
| assets/slot-border-palettes/stone/b/slot.png | 40×40 이미지 열람 | 회색 석재·어두운 내부; 원본 rect 확인 필요, 4 ring 유지 후보 |
| .../stone/b/selected.png | 40×40 이미지 열람 | 저장 파일 색과 selectedFrameSource 런타임 결과가 같은지 비교 필요 |
| assets/gui/original/normal.png | 13×13 이미지 열람 | resume용 palette/alpha/nine-slice 변환 대상 |
| assets/original-gui-profiles/b/buttons/normal.png | 40×18 이미지 열람 | 구매 전용 녹색 계열 기존 custom; resume 버튼과 용도 구별 |
| assets/hud/floor-hp-frame-32.png | PNG 헤더 1024×6 | HP fill/trim과 실제 1px border 검증 필요 |
| Willosuna x1 manifest | 121 항목, coin 9×9, lock 7×8, check 9×8, cross 8×8 | 원본 manifest 기반 크기, 파일 픽셀 전수검사 아님 |
| Fusion Pixel | 대상 assets/ui/fonts 7 지역 10px TTF + OFL/SOURCE/LICENSES 존재 | 8/12 기존 demo는 WOFF2/TTF; 라이선스 및 locale 실제 glyph test |

UI_ASSET_MANIFEST.json: 188 historical extracted manifest entries(해시 재계산 아님), 75 literal reference 후보의 별도 기록, 원본 아이콘 catalog 121, inline PNG header 5, derived rule. 런타임 role mapping/embedded cache/문자열 조합, 전체 원본 atlas 좌표와 alpha bounding box는 아직 미검증. catalog_only ≠ 미사용. 레거시 제거 승인 별도.

## 파일 및 변경 정책
예정 assets/ui/approved/{frames,buttons,icons,cursors,fonts,hud}, assets/ui/generated/ (derived; generated hash), source packs는 프로젝트 외부 또는 별도 private storage. 승인 manifest ID, source pack/version/license URL or local text, SHA-256, exact region, operations/order, source & ink bounds, pixel pivot, display/hit size, scale, state, source evidence, consumers, Godot res path, approval/review 기록. 파일 snake_case, 의미 기반 예: slot_stone_normal.png. 원본 파일명과 의미는 manifest에서 연결.
- 원본 PNG alpha 유지, nearest sampling, mipmap/filter 정책 per asset; 1x/2x 정수 배율 우선. 실제 DPR/fractional/scale 비교. 투명 padding과 실제 ink 중심 따로 기록.
- Nine-patch: corner border 보존, center 반복/확장 비교, texture_margin ≠ content_margin; 13px source의 border slice는 픽셀 측정 후 결정.
- 호버 생성 A-D02, selected A-D01, resume alpha A-D03, check mask A-D04, coin filter A-D05. runtime마다 재가공하지 말고 재현 가능한 오프라인 파생 규칙 후보; palette 변경 시 재생성 및 golden diff. 생성물 자체 승인·권리 필요.
- Cursor hotspot: 이미지 원점/aim tip/hand tip 개별 측정, OS/DPI 제한·web fallback 검사. manifest 크기만으로 hotspot 확정 금지.
- 원본 Willosuna LICENSE 개인·상업 이용 및 수정 가능, 독립 asset pack/collection 재배포 금지. 게임 내 이용과 공개 source tree/추출 가능한 배포는 별도 검토. GuiAssets faq는 라이선스 아님. Chaicon MIT 기록/다른 비교팩은 UI_RULES에 기록된 권리 주장과 실제 원문을 확인할 때까지 승인 보류. 대상 Fusion Pixel OFL의 실제 지역 라이선스 확인 후 유지.
- 이번 Gallery는 source sibling 참조만; 복사/변형 파일 출력 없음. 브라우저 파일 제한/다른 위치에서는 누락 표시. 정식 Godot Gallery는 approved res://만 사용.

## 0.1.1 실측 보완
- Willosuna inline 33종과 실제 x1 파일 바이트 33/33 일치, PNG CRC/IHDR 33/33, 비교 테마 33종 CRC 통과, 별도 cache 16/16 일치. 기존 스킬 그림 파일의 재사용 승인을 의미하지 않음.
- 8종 실제 PNG 및 내장 33종의 zlib/deflate, Adler32, CRC, scanline filter 복원 후 alpha/ink/dominant colors/alpha-weighted center 기록. alpha-weighted center는 광학 중심과 다른 계산값이다.
- atlas normal(1,29), pressed(1,57) 각 13×13 crop의 기존 PNG와 RGBA 169/169 일치. .tres 원본 left/right 10/10; 실제 source button border-image slice top/right/bottom/left 3/3/3/4. Godot texture_margin과 content margin 분리. Normal alpha opaque157/transparent12; pressed opaque40/partial117/transparent12; corner 12px 보존하고 nonzero alpha를 기존 palette의 panel 색으로 flatten하는 목적이 확인됨.
- stone/b slot opaque1600, interior #2B2F36 1024px; selected 저장 파일의 밝은 링 #E4E4D8로 gold runtime과 다름. source 변환(링 1,2, alpha255, luminance threshold 및 두 주색 mapping)을 기준으로 파생물 비교 후 승인. Gallery에서 원본·저장 파일·runtime 파생·개선 후보를 구분.
- coin 9×9, opaque57/transparent24, 중심 [4.5,4.5], 주색 #FAD246 25px, 외곽 #181420 20px, 음영 #BE8C1E 12px. exclamation 7×8, ink [2,0,5,8], opaque18, 중심 [3.5,3.833]. 사각 canvas 크기와 유효 그림 폭 다름. 기존 9px 원본을 임의 늘리거나 모든 mark를 같은 크기 PNG로 저장하지 않음.
- 구매 normal 40×18, opaque708/transparent12, #35452F 502px(녹색). HP frame/fill 1024×6, 각각 opaque6144; 기존 HP fill의 복수 red tone과 단색 후보를 구별.
- 전체 추출 파일 188개 재해시, 나머지 88개 x1 아이콘 픽셀/alpha, 전체 원본 TRES 의존 관계, 화면별 최종 표시 크기 및 cursor hotspot은 qa_review.mjs 실행 및 실제 화면 검사 필요. 원본 GuiAssets 권리는 여전히 미확정.


## Phase 6 임시 에셋 운용 (2026-12-06)
UI_ASSET_MANIFEST.json의 phase6Placeholders와 함께 관리. 원본 Willosuna LICENSE.txt는 게임 사용/수정 허용 및 이미지 자체 재배포 제한을 명시한다. GuiAssets faq.txt는 이번에 읽었으나 렌더 설정 안내이며 공개 저장소 재배포 권리 증거가 아니다. 원본/파생 이미지·스킬 artwork는 복사하지 않았다. 공통 Theme의 StyleBox, 색, 텍스트 및 기본 입력 표현으로 검증 후보를 구현했다. 권리 확인 후 역할별 원본/출처·라이선스·크기·해시·파생 규칙 및 승인 기록을 추가하고 skill_definitions.gd artwork 및 공통 컴포넌트 소비자를 연결한다.


## 2026-12-07 신규 확인된 GuiAssets 부분 채택
Flatus / Generic Dark Pixel UI / CC0-1.0: https://flatus.itch.io/generic-dark-pixel-ui 및 https://creativecommons.org/publicdomain/zero/1.0/legalcode.en. 로컬 Theme·atlas와 브라우저 활성 에셋의 exact crop·RGBA 변환 확인. 공식 zip 자체 SHA 동등성은 미검증(제작자 페이지, 로컬 구조, 픽셀 계보로 제한적 채택); 다른 팩과 custom 영역으로 확대하지 않는다.
- `GUIASSETS_RECIPE.json`: 17 crop과 26 output allowlist, rolePlan, 보류 범위. `GUIASSETS_GENERATED.json`: 실제 SHA-256, 크기/alpha/ink/margins/palette 및 가공 순서. `tools/ui/generate_guiassets.mjs --check`는 sibling 원본 없이 동일 재생성, `--check-source`는 원본과 독립 대조. 두 명령과 --prepare 실제 PASS.
- 배치: `tools/ui/guiassets_inputs/`는 export 제외, 제품 경로 `res://assets/ui/approved/guiassets/`에 26 PNG와 LICENSE.txt. 공통 생성 Theme만 역할에 연결한다. 저장 원본 selected는 활성 selection과 444/1600픽셀 차이로 직접 사용 금지.
- 일반/Resume/구매 버튼, VScrollBar, HSlider, CheckButton 승인 범위 구현 후보. stone/b 패널/슬롯, HP, Willosuna 상태/커서는 보류, artwork는 미채택. 기존 임시 coin·status·slot·HP의 외부 그림으로의 신규 교체 없음. 구매 버튼의 40×18 원본과 48×24 제품 표시/입력 규격은 구분한다. 적용 후 Native/Web/PCK/시각 검증은 아직 NOT_RUN.


## 2026-12-07 GuiAssets 부분 이전 실행 결과
신규 통합 실행 Exit 0, 13/13 단계 PASS, model 969/969 + Foundation 91/91 + Native 939/939 + legacy Native 30/30 + Web 58/58 = 2087/2087, PCK 승인 PNG 26개/라이선스 포함 및 crop 제외 PASS, Web errors=[]; before 844개 대비 Native 신규 95개 검사. 이전의 After NOT_RUN은 이력. 6해상도 Native 최대밀도·Web 초기 상태 대표 화면과 주요 조작/모달 화면 직접 확인, 853px 비정수 softness/작은 글자 및 dark skin 대비 제약, Native OS DPI 미계측/모든 상태×DPR 미검증. Stone/b·HP·Willosuna 보류, artwork 제외. 전체 이전/사용자 미학 인수 미완료. 정확한 증거 경로·geometry 차이·판정: UI_GUIASSETS_MIGRATION_PLAN.md §13. Git stage/commit/push/deploy 없음.

## 2026-12-07 렌더링 품질 보존 정책
승인 GuiAssets 26 output, generated Theme 및 source crop 해시는 변경하지 않는다. 런타임 보정은 원본 StyleBoxTexture를 provenance로 보유하며 불투명 균일 center에만 직접 색상 채우기를 적용한다. 기존 margin/axis/content padding, 부분 투명 state 및 원본 icon 유지. 절차형 프레임의 12×12 원본 RGBA8 4px ring은 팔레트 기반 직접 그리기. 원본 재생성 및 Native 312행(168 적용/144 center N/A) 단색 내부 일치, 제품 Web 기능/패키지 통과. 밝고 어두운 배경에서 변경되지 않아야 하는 alpha/edge 영역의 전후 일치 여부는 통합 검사에서 별도로 판정. 에셋 권리 및 보류 범위 확대 금지.

## 2026-12-07 렌더링 교정 최종 실행 결과
PS-017 최종 retry1 통합 48/48 PASS, 모델969 + Foundation91 + 제품 Native1044 + legacy30 + 실제 Web58 = 2192/2192. Native/Web 각각 procedural30, asset preservation312(균일 불투명 center168/168, center N/A144), tree input96, roles204 및 독립 Range12, HUD6 모두 지정 검사 기준 통과. 원본 전체 텍스처를 그린 뒤 균일 불투명 center만 독립 fill하여 center/outline raster tie의 배경 노출 Native444+Web16픽셀도 제거. 원본/Theme/hash 변경 없음, RGB0 기준 유지; Web 실제 SUBPIXEL_BITS=4의 경계 ownership 반영, 기존 실패 증거 보존. 최종 증거 build/ui_rendering_quality/after_retry1/, 상세 UI_RENDERING_QUALITY_CORRECTION_PLAN.md §22. 위 과거 미실행 표기는 해당 시점의 기록. 일반 입력/상태 자동 검증 및 대표 시각 비교 통과를 전체 디자인의 개별 육안 승인, screen-reader focus, DPR1 이외 환경 또는 비정수 배율에서 모든 글꼴/texture 흐림 제거로 해석하지 않는다. 기존 폰트 AA 및 853px 밀집 캡션 제한 유지. 실제 공개 배포 상태는 GitHub Actions/배포 URL에서 별도 확인.

### 스킬 노드 승인 원본의 로컬 반입 결과 (2026-12-09)
사용자 제공 nodes.zip 41 PNG를 assets/ui/approved/skill_icons/에 원본 바이트 그대로 반입. 파일명만 _aux.png→aux_skill.png(Windows AUX 예약명 사용자 승인 예외), wallUnlock.png→wall_unlock.png, wideShield.png→wide_shield.png. ID 변경 없음. 40×40 RGBA8, CRC/alpha/팔레트/파일 및 픽셀 SHA 41/41 PASS. 신규 import lossless, mipmaps off, fix_alpha_border=false. 경계32/색수8 예외 원본 유지. UI_ASSET_MANIFEST.json skillIcons 및 NOTICE.txt가 ID별 감사와 출처 기록. 로컬 필수 QA 8/8 PASS, 공개 저작권·라이선스·재배포는 미확인으로 비공개만 허용. 기존 일반 지침을 변경하지 않는 개별 반입 기록이다.


### 2026-12-09 공개 배포 권한 확인
2026-12-09: 사용자가 스킬 아이콘 41개에 대한 공개 저장소 및 게임 내 재배포 권한을 보유한다고 명시적으로 확인하고 관련 문서 갱신, 커밋, 푸시 및 자동 배포를 승인함. 별도 저작자명·일반 공개 라이선스 식별자는 제공되지 않았으므로 추정하지 않으며 이번 승인을 제3자의 별도 이용 허락으로 확대 해석하지 않는다. 원본 ZIP은 배포하지 않는다.
이전 로컬 전용 제한은 당시 기록으로 보존하며 현재 권한 상태는 SKILL_ICON_IMPLEMENTATION_PLAN.md §13 및 UI_ASSET_MANIFEST.json의 skillIcons를 따른다. 사용자 최종 시각 인수 및 배포 후 실행 검증은 별도이다.
