# 스킬 노드 아이콘 제작 규격 (Skill Icon Art Direction)

- 버전: 1.0 · 2026-12-07
- 범위: Arkanoid 스킬트리 노드 및 동일 artwork를 사용하는 장착 슬롯/상세 미리보기의 **그림 제작**. 일반 UI 상태·조작 아이콘, 프레임, 게임 규칙은 별도.
- 상태: 사용자 요청으로 저장한 공통 제작 기준. 개별 artwork의 제품 적용, 권리 승인 및 시각 인수는 별도 게이트.
- 상위 기준: [UI_DESIGN_SYSTEM.md](UI_DESIGN_SYSTEM.md) DS-03/05/09/13/19/20 및 [UI_ASSET_GUIDE.md](UI_ASSET_GUIDE.md).

## 1. 신규 노드 작업 전 확인 (필수)
1. 최신 `assets/ui/data/skill_definitions.gd`의 ID, 계열, 효과 키, 선행 관계와 `assets/i18n/ko.po`의 NAME/DESC/APPLIES/GROWTH를 대조한다. 이름만으로 게임 효과를 추측하지 않는다.
2. `assets/ui/data/skill_map.gd`의 별도 루트/노드 위치와 실제 소비자(`scripts/ui/skill_tree_screen.gd`, `scripts/ui/components/phase6_slot_face.gd`, 공통 artwork resolver 및 전투/상세 화면)를 확인한다. 이미 존재하는 그림을 우선 재사용하거나 변형한다.
3. `assets/ui/generated/phase6_tokens.gd` 등 최신 활성 규격에서 실제 표시 영역, 프레임, 레벨, 확대율을 확인한다. 아래 제작 규격은 원본 캔버스이며 런타임 크기를 강제하지 않는다.
4. 신규 아이콘의 노드 ID, 의미, 실루엣, 팔레트 부분집합 및 유사 아이콘과의 구별점을 기록하고 프롬프트를 작성한다.
5. 원본 파일을 생성/추출/정제하고 정적 검사, 실제 표시 검사, 실패 수정 및 재검사를 수행한다. 권리·적용 승인 전에 제품 파일을 반입하거나 artwork를 연결하지 않는다.

## 2. 참조 에셋과 스타일

공통 방향: **Muted Medieval Dark Fantasy Pixel Icons**. 어두운 중세 판타지 세계관의 저채도 기능성 픽셀 심볼. 작은 크기에서의 식별성을 우선하며 사실적 인벤토리 삽화는 지양한다.

참조 위치: sibling 프로젝트 `C:/GPT-Workspace/castle-arkanoid/demo/`. 환경별 경로이며 제품의 절대경로 의존성을 만들지 않는다.

| 팩 | 적용 요소 | 확인 표본 |
|---|---|---|
| GuiAssets | 절제된 회색, 단순 조형, 단계적 명암 | GuiAssets/GuiAssets/sprites/gdp_icons.png, gdp_styles.png |
| pixel-cursors-icons-r4 (Willosuna) | 픽셀 덩어리, 공/코인/하트/원소 형태 | x1/orb.png, fire.png, snowflake.png, coin.png, heart.png, shield.png; x4는 확대 참조 |
| 🏰 MEDIEVAL KINGDOMS — SIDE-SCROLLER TILESET | 회녹색 석재, 성채와 방벽 구조 | 6. Medieval Fortifications, Gates & Siege Structures.png |
| DarkMonsterPack | 차가운 암부, 절제된 판타지 강조색 | DarkMonsterPack/DarkMonsterPack/spritesheet.png |

위 대표 PNG의 실제 픽셀 및 시각 비교를 사용했다. 전체 팩 전수 검사는 아니다. 일반 UI용 GuiAssets 내부 아이콘 채택 제한은 그대로 유지한다.

## 3. 공용 16색 팔레트

배경 1색 + 전경 15색. 이 목록이 스킬 artwork 색상 기준이며 기존 UI 토큰을 변경하지 않는다. 최종 artwork는 불투명 픽셀에 전경 부분집합만 사용한다.

| HEX | 역할 | 출처/근거 |
|---|---|---|
| #2B2F36 | 생성/검토 배경 | UI SURFACE |
| #181420 | 공용 외곽선 | Willosuna |
| #535658 | 석재 암부 | Medieval Kingdoms 방벽 시트 |
| #868A81 | 석재 중간색 | UI FRAME |
| #B9B9AD | 밝은 석재 | UI EDGE_OWNED |
| #D7D4C9 | 따뜻한 회백색 | UI TEXT |
| #9997A2 | 흰 공의 선택적 음영 | GuiAssets gdp_styles |
| #F0EEF5 | 흰 공/밝은 강조 | Willosuna |
| #912D2D | 적색 암부 | GuiAssets gdp_styles |
| #F59632 | 화염 주황 | Willosuna fire |
| #BE8C1E | 금색 음영 | Willosuna coin |
| #FAD246 | 금색 강조 | Willosuna coin/fire |
| #31354A | 차가운 암부 | DarkMonsterPack |
| #468CE6 | 보호막/얼음 청색 | Willosuna shield |
| #5ADCF0 | 얼음 청록 | Willosuna snowflake |
| #DC3C46 | 하트 적색 | Willosuna heart |

### 계열별 기본 부분집합 (배경 제외)
- 일반 공격·물리: #181420, #535658, #9997A2, #F0EEF5; 충돌 강조가 필요할 때만 #FAD246.
- 화염·폭발: #181420, #912D2D, #F59632, #FAD246.
- 얼음: #181420, #31354A, #468CE6, #5ADCF0, #F0EEF5.
- 성채·가벽: #181420, #535658, #868A81, #B9B9AD, #D7D4C9.
- 보호막: #181420, #31354A, #468CE6, #D7D4C9.
- 코인: #181420, #BE8C1E, #FAD246.
- 하트·회복: #181420, #912D2D, #DC3C46, #F0EEF5.
- 보조공: #181420, #9997A2, #F0EEF5.

혼합 효과는 필요한 계열의 색을 조합하되 전경 3~5색을 기본 상한으로 삼는다. 원본 2색 실루엣도 허용하고 복합 그림에서 5색을 초과해야 하면 이유를 기록하고 검토한다. 신규 RGB를 임의로 추가하지 않는다. 전체 색온도는 중성~약간 차갑게, 암부는 차가운 청회색, 석재는 따뜻한 회색, 화염/코인/하트/얼음에만 의미상 고채도 허용. 색만으로 효과를 구분하지 않는다.

## 4. 픽셀 및 크기 규격

| 항목 | 40×40 논리 px 기준 |
|---|---|
| 정방형 원본 캔버스 | 40×40 |
| 기본 그림 유효 영역(외곽선 포함) | 약 24×24 |
| 최대 그림 경계 | 28×28 (사방 6px 이상 여백) |
| 단독 공 지름 | 14~18px |
| 보조/복합 공 지름 | 약 10~12px; 다수 배치 시 최대 경계·간격 우선 |
| 복합 심볼 | 약 22~28px |
| 외곽선 | #181420, 1~2px |
| 내부 디테일 | 1~2px |
| 개체 간 최소 간격 | 2px (의도적 충돌/중첩 제외) |
| 정렬 | 광학적 중앙, 동일 역할의 시각적 무게 유지 |
| 광원 | 좌측 상단 |
| 명암 | 최대 3단계(본체/음영/강조) |
| 형태 | 정면 또는 평면 심볼, 계단형 대각선 |
| 샘플링 | 원본 정제는 정수 배율/Nearest Neighbor, 디더링 없음 |

그림은 작은 픽셀 덩어리 위주로 구성한다. 그라데이션, AA, 블러, 반투명 발광, 3D/등각 투시, 과도한 장식 및 개별 버튼 프레임을 금지한다. 상태(잠금/장착/선택), 레벨, 글자, 아이콘 번호는 UI가 별도로 표현하며 artwork에 넣지 않는다.

현재 Godot 슬롯은 48×48px, frame/inset 4px, 내부 40×40px. 현재 데모 슬롯(40×40px, 내부 32×32px) 및 실제 artwork 표시 영역과 구분한다. 런타임의 레벨 행/축소·확대에 따라 표시 크기가 달라질 수 있으므로 최신 레이아웃에서 검증한다. 원본 픽셀 규격을 지키기 위해 기존 UI의 비정수 스케일 정책이나 입력 영역을 임의 변경하지 않는다.

## 5. 반복 사용 모티프 및 의미 규칙

- 기본공: Willosuna x1/orb.png(7×7, 불투명 3색: #181420, #A064E6, #F0EEF5)의 계단형 원형 실루엣과 상단 강조를 기준으로 한다. 보라색 #A064E6을 #F0EEF5로 재착색한다. 원본 그대로의 재착색을 우선하고 #9997A2 음영은 구분이 필요할 때만 제한적으로 적용한다. 모티프의 확대는 nearest/정수 배율 우선.
- 보조공 계열: 공만 그린다. aux는 흰 공 2개, auxexpand는 흰 공 4개. 포대, 대포, 발사기, 기계, 성채를 그리지 않는다.
- 폭발 계열: 폭발 현상 자체를 그린다. bomb은 단일 방사형 폭발, chainbomb은 이동 경로를 따라 연속된 폭발. 폭탄 물체, 심지, 폭약은 금지.
- 방벽/가벽: wallUnlock과 wall은 가벽 자체만 표현한다. 동일한 석재 모티프를 사용하고 내구도는 블록 두께/강화된 형태로 구분한다. 통과/넉백/회복 등 파생 효과는 같은 벽에 의미 전달에 꼭 필요한 공·충격·하트만 최소한으로 결합한다. 망치, 자물쇠, 장식 방패 등 설치 도구 금지.
- 보호막: 손에 든 방패가 아닌 청색 마법 장벽. 기본은 반원형, 광역은 더 넓은 돔/아치.
- 성채: 정면의 단순 석조 건축. 루트, 방어, 수리의 기본 형태를 공유한다.
- 코인·하트: 기존 Willosuna 계열 색과 실루엣을 유지한다. 증가/통과/분수 등의 효과는 개수와 배치로 표현한다.
- 화염/얼음: 공 자체 전환과 장판/파편/지속 효과의 실루엣을 구분한다. 불바다·서리장판은 정사각형 범위 심볼, 고드름은 아래로 떨어지는 결정.
- 공 개수/발사주기/분열/재분열은 동일한 공을 사용하되 정적 배치/연속 궤적/분기 구조로 구분한다. 공격/치명타/치명타 피해 역시 서로 다른 충돌 실루엣을 사용한다.

## 6. 생성 프롬프트 공통 템플릿 (신규/추가 노드)

아래 영문 공통부와 이번 작업의 **실제 노드 ID, 의미, 개별 실루엣**을 결합한다. 41개 수량이나 그리드를 미래 작업에 고정하지 않는다.

```text
Create cohesive muted medieval dark fantasy pixel art skill icons for a castle-defense Arkanoid game. Minimal functional symbols, compact readable stepped silhouettes, crisp square pixels, orthographic/front-facing or flat symbolic composition. Reference GuiAssets subdued UI shading, Willosuna Pixel Cursors & Icons R4 silhouettes, Medieval Kingdoms gray-green stone, and DarkMonsterPack cold shadows.

Use ONLY these 16 colors:
#2B2F36 (flat background), #181420 (universal outline),
#535658 #868A81 #B9B9AD #D7D4C9 (stone/neutral),
#9997A2 #F0EEF5 (white orb),
#912D2D #F59632 #BE8C1E #FAD246 (fire/gold),
#31354A #468CE6 #5ADCF0 (cold/ice/shield),
#DC3C46 (heart).
Use a limited subset per icon, normally 3–5 foreground colors, upper-left light, at most three discrete shading levels. No new colors.

Each icon has a native logical 40x40 px square canvas. Typical ink bounds 24x24 px, maximum 28x28 px, at least 6 px outer margin, 1–2 px outline and internal strokes, 2 px minimum gap between separated objects. Optically centered, consistent visual weight. Single white orb 14–18 px; small orb 10–12 px, or smaller only if needed for a multi-orb arrangement.
Use Willosuna orb.png shape recolored from purple to soft white #F0EEF5, #181420 outline, optional #9997A2 shadow. Auxiliary icons contain white balls only. Explosions depict blasts, not bomb objects. Basic wall icons depict the stone wall itself only. Reuse established family motifs and distinguish mechanics by shape/arrangement, not color alone.

Draw exactly [ICON_COUNT] distinct icons in the listed row-major order, in a regular [COLUMNS] x [ROWS] grid of equal square cells, with any remaining cells empty. For one icon, use a single square cell. Logical atlas resolution: columns*40 by rows*40; optional integer 4x concept scale, 160x160 px per cell, 4–8 px outline at 4x. Uniform #2B2F36 background, no visible grid lines, no individual frames. All icons independently extractable.

ICON LIST: [ID — exact effect — silhouette description — palette subset]

Negative: photorealism, painted inventory art, vector smooth curves, 3D/isometric, anti-aliasing, gradients, bloom, soft shadow, translucent particles, excessive details, decorative frames, status badges, text/numbers/labels, watermark, inconsistent pixel scale, irregular cells, clipping, duplicate or extra icons, bomb objects, fuses, auxiliary cannons/turrets, wall construction tools.
Output a concept atlas for manual pixel cleanup, strict palette normalization and extraction, not a guaranteed production-ready texture.
```

## 7. 2026-12-07 최초 작업 스냅샷 (41종)

현행 정의 40종 + 별도 성채 루트 1종. 아래는 최초 7열×6행 시트의 추출 순서이며 이후 노드 추가 시 최신 정의로 다시 계산한다. 마지막 칸은 빈 칸. 논리 280×240px, 4배 예시 1120×960px.

| 행 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|---|---|---|---|---|---|---|---|
| 1 | root | attack | rate | crit | critd | size | speed |
| 2 | count | knock | frag | fragp | split | resplit | pierce |
| 3 | life | bomb | chainbomb | fire | burn | firefrag | field |
| 4 | ice | slow | frost | icicle | aux | auxexpand | coin |
| 5 | heart | coinpass | coinfountain | def | repair | emergency | shield |
| 6 | wideShield | wallUnlock | wall | wallpass | wallknock | wallheal | 빈 칸 |

노드 ID는 데이터와 대소문자까지 일치시킨다. 에셋 파일명은 기존 snake_case 규약을 따른다(예: wideShield → wide_shield.png, wallUnlock → wall_unlock.png). 실제 매핑은 명시적으로 기록하고 데이터 ID 자체를 임의 변경하지 않는다.

## 8. 후처리, 적용 및 검증

1. 생성 시트의 행/열, 수량, ID 순서, 독립 경계를 확인한다. 생성 모델의 정확한 색상·격자 준수는 보장되지 않으므로 실제 결과를 측정한다.
2. 개별 그림을 분리하고 40×40 정방형 RGBA 원본으로 정규화한다. 자동 축소가 실루엣을 손상시키면 논리 픽셀 그리드에서 재정제한다.
3. 지정 팔레트로 양자화(디더링 없음), 외곽선과 유효 경계 정리. 배경 #2B2F36을 투명화하고 최종 alpha는 0 또는 255만 허용. 최종 투명 픽셀의 RGB는 0으로 정리한다. 전경에 배경색을 사용하지 않는다.
4. 정적 검사: PNG 크기/alpha/전경 RGB 허용 목록, 유효 영역·여백·파일명/ID 유일성, 수량·누락·중복, 파일 해시와 원본/파생 관계. 수치 예외는 이유와 범위를 기록한다.
5. 실제 표시 검사: 40/32/24px 비교, 현재 트리 기본/최소 확대율 및 레벨 표시, 장착/전투 슬롯/상세창, 잠김·선택·드래그·호버 상태, 필요한 Native/Web 환경. 유사 효과 식별성, 픽셀 대비, 잘림·겹침, 배율 및 기존 UI 회귀를 확인한다. 정적 검사와 시각 검사를 구분한다.
6. 원본/생성 결과/정제 PNG의 계보, 프롬프트, 버전·변환 및 라이선스/이용 조건을 기록한다. 참조 팩의 게임 사용 허용과 독립 재배포/공개 저장소 허용은 구분한다. 미승인 원본이나 파생물을 공개 저장소에 넣지 않는다.
7. 승인 후 공통 artwork 연결 경로 및 manifest/관련 문서를 갱신한다. 실패 시 원인 수정→재검사. 팔레트와 스타일 변경은 기존 아이콘 전체 및 소비자 영향 검토 후 승인받는다.

## 9. 문서 이력

- 1.0 (2026-12-07): 사용자 요청으로 참조 에셋 분석 기반 공용 팔레트, 40×40 비율, 반복 모티프, 프롬프트 템플릿 및 신규 노드 절차를 영속화. 최초 수량/시트는 스냅샷으로 분리. 실제 artwork 생성·런타임 적용 및 시각 인수는 이 문서 작성 범위가 아니다.

### 원본 통합 이력 (2026-12-09)
사용자 제공 nodes.zip의 41개 그림은 재생성·크롭·재착색·재인코딩 없이 로컬 적용하였다. 경계 예외32 및 전경색 수 예외8은 이번 원본에 한하여 유지하고, 기존 아트 방향 일반 규격을 변경하지 않는다. Windows AUX 파일명 예외 aux_skill.png 승인, ID aux와 SHA 불변. 40/32/24px Gallery 검증 PASS; 최소 줌 세부 형상 및 이름 가독성 제한은 SKILL_ICON_IMPLEMENTATION_PLAN.md §12에 기록. 공개 사용 권리는 미확인, 비공개 로컬 QA만 승인.


### 2026-12-09 공개 배포 권한 확인
2026-12-09: 사용자가 스킬 아이콘 41개에 대한 공개 저장소 및 게임 내 재배포 권한을 보유한다고 명시적으로 확인하고 관련 문서 갱신, 커밋, 푸시 및 자동 배포를 승인함. 별도 저작자명·일반 공개 라이선스 식별자는 제공되지 않았으므로 추정하지 않으며 이번 승인을 제3자의 별도 이용 허락으로 확대 해석하지 않는다. 원본 ZIP은 배포하지 않는다.
이전 로컬 전용 제한은 당시 기록으로 보존하며 현재 권한 상태는 SKILL_ICON_IMPLEMENTATION_PLAN.md §13 및 UI_ASSET_MANIFEST.json의 skillIcons를 따른다. 사용자 최종 시각 인수 및 배포 후 실행 검증은 별도이다.
