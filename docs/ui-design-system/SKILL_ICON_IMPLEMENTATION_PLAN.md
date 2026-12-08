# 스킬 노드 artwork 통합 구현 설계서

- 작성일: 2026-12-09
- 상태: 로컬 구현·필수 QA PASS (after_retry10); 사용자 공개 재배포 권한 확인 및 배포 승인, 최종 사용자 시각 인수 별도
- 대상: C:/GPT-Workspace/arkanoid (main)
- 입력: 사용자 제공 C:/GPT-Workspace/nodes.zip (41 PNG, 이전 emergency.zip과 SHA-256 일치 확인), 현행 제품 코드와 SKILL_ICON_ART_DIRECTION.md
- 상위 기준: AGENTS.md, UI_DESIGN_SYSTEM.md, UI_ASSET_GUIDE.md, SKILL_ICON_ART_DIRECTION.md
- 목적: 동일한 노드 ID가 표현되는 모든 제품 UI에서 동일한 artwork를 사용하며 기존 상태/입력/게임 계약을 유지한다.

## 1. 현행 분석

- assets/ui/data/skill_definitions.gd: 구매 가능한 스킬 정의 40개, artwork 빈 문자열 40개.
- assets/ui/data/skill_map.gd: root 포함 좌표 41개. root는 구매 가능한 스킬이나 장착 대상이 아니다.
- scripts/session/phase6_model.gd: definition(id), ids(), rank(), eligible(), state()의 데이터 공급자. root를 _defs에 추가하지 않는다. 모델 테스트의 40개 ID, 45개 req edge, 5개 시작 스킬, 41개 지도 좌표 계약 유지.
- scripts/ui/components/phase6_ui.gd: artwork_of(model,id)가 definition의 Texture2D만 반환한다. 이미 준비된 공통 resolver를 활용한다.
- scripts/ui/components/phase6_slot_face.gd: TextureRect, set_artwork(), Nearest 및 비율 유지 구현이 존재한다. 현재 작은 노드에서는 rank가 있으면 artwork가 숨겨질 수 있다. 그래프는 별도 이름 caption을 사용한다.
- scripts/ui/skill_tree_screen.gd: 일반 노드(_refresh L338), 장착 슬롯(L352), 상세(L456)는 resolver 사용. root(L121~122)와 벽 슬롯(L175~179)은 텍스트만. 잠김/배타 노드는 artwork를 null로 넘기는 현행 conceal 정책.
- scripts/ui/battle_screen.gd: 장착 스킬(L172)은 resolver 사용. 벽 모드 슬롯(L186)은 텍스트만. 빈 카드에서 continue 하기 전에 이전 artwork를 명시적으로 제거하지 않는다.
- scripts/ui/components/phase6_skill_button.gd: _get_drag_data(L72~89)가 별도 Face를 생성하나 tooltip의 첫 줄만 표시한다. 장착 슬롯 tooltip은 번호·이름·레벨 결합이므로 실제 skill_id를 사용해야 한다.
- tests/ui/phase6_native_runner.gd: _face_content(L155~164)는 _name.visible을 강제하므로 artwork 우선 표시와 충돌한다. 기존 명세인 identity/index/value, inset, 겹침, 입력 검증을 이미지 기준으로 확장해야 한다.
- phase6_tokens.gd: SLOT/PREVIEW 48, SLOT_INSET/FRAME 4, BODY 10, MICRO 2, NODE_MIN 24, ZOOM_MIN 0.35 / DEFAULT 0.80 / MAX 1.50. 48px 슬롯 내부는 40px이나 레벨/키 행을 제외하면 실제 artwork 공간은 더 작다. 1024x576 논리 viewport, canvas_items stretch/keep, GL Compatibility, nearest 기본 설정. 생성 토큰 수동 편집 금지.

## 2. 첨부 자료 정적 검사 및 승인 조건

emergency.zip SHA-256: 23146876cec02a02faa4865de47186f6b5ed0b97aa5d889b7fe65c88ae1fbc5f

| 검사 | 결과 |
|---|---|
| ZIP 구성 | 독립 PNG 41개, 다른 파일 없음 |
| 크기/형식 | 41/41 40x40 RGBA |
| alpha | 41/41 0/255만 사용, 투명 RGB 모두 0 |
| 팔레트 | 41/41 지정 전경 15색 부분집합; 배경색 및 신규 RGB 없음 |
| 중복 | 파일 SHA-256 41종, 디코딩 RGBA SHA-256 41종 |
| ID | 직접 파일명 일치 40/41, aux ↔ _aux.png 예외 1개. 정규화 후 41/41 대응 |
| 그림 경계 | 9/41 제작 기준 최대 28x28 및 사방 6px 이상 여백 만족; 32개 예외, 최대 32x32, 최소 여백 4px |
| 전경색 수 | 33/41 5색 이하; 8개 6~7색 |
| 권리·시각 승인 | 미확인 / NOT_RUN |

경계 예외 32개: emergency, repair, def, root, heart, coinfountain, coin, wallpass, coinpass, wallheal, wall, icicle, frost, slow, field, burn, firefrag, chainbomb, life, pierce, resplit, speed, count, split, fragp, frag, knock, rate, auxexpand, aux, wideShield, shield.
전경색 예외: emergency(6), repair(7), def(6), wallpass(6), coinpass(6), wallheal(6), wall(6), shield(6).

권장 처리: 원본 픽셀을 자동 축소/재착색하지 않는다. 실제 40/32/24px 및 축소 노드에서 식별성을 확인하고 경계·색상 예외를 승인 기록에 남기는 방향을 제안한다. 승인되지 않으면 해당 PNG만 정제하고 동일 검사 반복. ZIP에 라이선스/출처 문서가 없으므로 사용자 제공 사실만으로 공개 Git/다운로드 가능한 Web PCK의 재배포 권한을 단정하지 않는다. 참고 팩의 독립 에셋 재배포 제한도 검토 후 반입. 권리 승인 전 제품 반입·커밋·배포 금지.

## 3. 파일 구조 및 ID 매핑

제안 제품 위치: res://assets/ui/approved/skill_icons/
- 정규화된 PNG 41개, Godot가 생성한 .import, NOTICE.txt(출처/권리/파생·승인 이력), docs 쪽 manifest.
- ZIP 원본은 제품 res:// 및 공개 저장소에 넣지 않는다. PNG 원본 바이트는 승인 전 변경하지 않는다.
- 기존 camelCase ID 유지, 파일명만 snake_case. 대소문자 일치와 원본↔제품명 기록.

| 구분 | 기존 ID | 첨부 PNG | 제품 PNG |
|---|---|---|---|
| 루트 | root | root.png | root.png |
| 공격 | attack | attack.png | attack.png |
| 공격 | rate | rate.png | rate.png |
| 공격 | crit | crit.png | crit.png |
| 공격 | critd | critd.png | critd.png |
| 공격 | size | size.png | size.png |
| 공격 | speed | speed.png | speed.png |
| 공격 | count | count.png | count.png |
| 공격 | knock | knock.png | knock.png |
| 공격 | frag | frag.png | frag.png |
| 공격 | fragp | fragp.png | fragp.png |
| 공격 | split | split.png | split.png |
| 공격 | resplit | resplit.png | resplit.png |
| 공격 | pierce | pierce.png | pierce.png |
| 공격 | life | life.png | life.png |
| 공격 | bomb | bomb.png | bomb.png |
| 공격 | chainbomb | chainbomb.png | chainbomb.png |
| 공격 | fire | fire.png | fire.png |
| 공격 | burn | burn.png | burn.png |
| 공격 | firefrag | firefrag.png | firefrag.png |
| 공격 | field | field.png | field.png |
| 공격 | ice | ice.png | ice.png |
| 공격 | slow | slow.png | slow.png |
| 공격 | frost | frost.png | frost.png |
| 공격 | icicle | icicle.png | icicle.png |
| 공격 | aux | _aux.png | aux_skill.png |
| 공격 | auxexpand | auxexpand.png | auxexpand.png |
| 경제 | coin | coin.png | coin.png |
| 경제 | heart | heart.png | heart.png |
| 경제 | coinpass | coinpass.png | coinpass.png |
| 경제 | coinfountain | coinfountain.png | coinfountain.png |
| 방어 | def | def.png | def.png |
| 방어 | repair | repair.png | repair.png |
| 방어 | emergency | emergency.png | emergency.png |
| 방어 | shield | shield.png | shield.png |
| 방어 | wideShield | wideShield.png | wide_shield.png |
| 방어 | wallUnlock | wallUnlock.png | wall_unlock.png |
| 방어 | wall | wall.png | wall.png |
| 방어 | wallpass | wallpass.png | wallpass.png |
| 방어 | wallknock | wallknock.png | wallknock.png |
| 방어 | wallheal | wallheal.png | wallheal.png |

모든 ID의 집합은 Map.POSITIONS.keys()와 정확히 동일해야 한다. 모델의 스킬 집합은 그 집합에서 root를 뺀 것과 일치한다. 미래 노드 추가 시 실제 정의 집합을 기준으로 검사한다.

## 4. 공통 데이터/렌더링 설계

기존 artwork 인터페이스를 확장하며 별도의 매니저/Autoload를 만들지 않는다.

```text
승인 PNG 41종
    └─ skill_definitions.gd: 40개 artwork=preload(Texture2D)
       + 별도 ROOT_ARTWORK=preload(root.png)
            └─ Phase6UI.artwork_of(model, id)
               ├─ root → ROOT_ARTWORK
               ├─ 유효한 skill ID → definition(id).artwork
               └─ 빈 ID / 알 수 없는 ID → null
                    └─ Phase6SlotFace.set_artwork(texture)
                       ├─ 그래프 / 루트 / 상세
                       ├─ 트리 장착 슬롯 / 벽 전용 슬롯
                       ├─ 전투 장착 슬롯 / 벽 모드
                       └─ 드래그 미리보기
```

- 기존 40개 artwork 빈 문자열을 명시적인 preload 참조로 교체. root는 같은 데이터 파일의 별도 상수(구매 정의 배열 바깥). 런타임 동적 경로 조합 및 매 프레임 load 금지. 파일명이 곧 ID라는 암묵 규칙에 의존하지 않는다.
- resolver는 공유 Texture2D를 반환한다. 같은 ID는 모든 소비자에서 같은 리소스 경로/텍스처를 사용한다. 상태는 호출자가 결정하고 텍스처 자체를 변형하지 않는다.
- Phase6SlotFace는 표시만 담당. 현재 set_artwork/present의 순서·초기화 이전/이후 호출과 resized/theme_changed 재배치를 안전하게 유지. name/caption은 artwork 미사용 또는 실패 시 fallback으로 유지. art가 null인 상태에서 이전 texture와 가시성이 남지 않도록 한다.
- 실제 ID가 알려져 있으나 artwork 누락은 개발/QA 오류로 검출. 출하 PCK에서는 41개 전부 로드되어야 함. 빈 슬롯/잠금은 의도적 null이며 누락과 구분한다.
- root, wallUnlock, wall, coin, heart 각각의 의미를 구분. 일반 재화 coin, HP, 가격, 상태 및 조작 UI 아이콘/프레임/월드 오브젝트는 스킬 artwork가 아니다. 동일 문자열 때문에 일괄 치환하지 않는다.

## 5. 소비자별 적용 설계

| ID | 화면/소비자 | 실제 연결 | 유지할 요소 |
|---|---|---|---|
| C01 | 트리 일반 노드 40개 | skill_tree_screen._refresh → _node_faces[id] | 별도 이름 caption, rank/max, +/!, 상태, edge, 포커스, zoom |
| C02 | 성채 root | skill_tree_screen._build → _root_face, root | 비구매·비장착·비클릭 유지; 별도 성채 caption으로 이름 유지 |
| C03 | 선택 상세 preview | _refresh_detail → _detail_preview | 제목, rank, desc, 해금/강화/환급/장착, 고정 배치 |
| C04 | 트리 장착 슬롯 1~6 | _refresh → _loadout_faces[i], slots[i] | 번호, Lv, 잠금/빈 슬롯, 삭제/이동 |
| C05 | 트리 벽 전용 슬롯 | _wall_face ← wallUnlock | 현재 클릭이 wallUnlock 상세를 선택하므로 해당 ID artwork; B, 해금 조건 유지 |
| C06 | 전투 장착 슬롯 1~6 | battle_screen._refresh → _faces[i], slots[i] | 번호, +n, 가격/MAX, 빈 카드 숨김·원래 키 인덱스 |
| C07 | 전투 벽 건설/재고 슬롯 | _wall_face ← wall | 실제 벽 재고/건설 역할이므로 wall artwork 제안; B, stock, 건설 중 표시, 토글·구매 유지 |
| C08 | 그래프 출발 drag preview | SkillButton._get_drag_data → Face | skill_id로 resolver, 기존 payload와 target 검사 유지 |
| C09 | 장착 슬롯 출발 drag preview | 동일 C08 코드, source/번호 독립 | 동일 ID artwork, 취소·교환·복귀·실패 피드백 |
| C10 | 상세의 선행/배타 조건 목록 | 현행 문자열 참조를 필요 시 공통 mini icon + 기존 문장 행으로 구성 | 조건 체크, 필요/현재 레벨, 긴 이름, 줄바꿈, 스크롤; conceal 유지 |
| C11 | Native Gallery / fixture / QA | 실제 제품 화면이 resolver를 사용, 별도 테스트용 아이콘도 공통 리소스 참조 | 기존 fixture, 캡처/geometry 감사 |

C10은 사용자 요청의 '노드를 사용하는 모든 곳'을 넓게 적용한 설계 제안이다. 일반 도움말, 이름-only tooltip, 구매 실패 문장, 가격·상태·조작 아이콘에는 신규 그림을 억지로 붙이지 않는다. 선행/배타 조건처럼 특정 ID가 명시된 목록은 기존 텍스트를 보존하면서 식별 가능한 노드만 보조 artwork를 표시한다. 기존 목록에 보이지 않던 스킬 정체성을 artwork로 노출하지 않는다.
벽 슬롯의 wallUnlock/wall 구분은 현재 클릭/재고 역할에서 도출한 기술적 제안이다. 두 슬롯을 동일 artwork로 통일하려면 명시적 디자인 결정으로 처리한다.

## 6. 표시 레이아웃

- 40x40은 투명 여백 포함 원본 캔버스다. 48x48 slot, inset 4의 full inner 40x40에 대응하되 키/레벨 행까지 포함해 40을 강제 확대하지 않는다.
- 공통 Face의 내부 rect를 기준으로 artwork와 정보 rect를 분리. 제안 기본: 키/레벨 한 행과 MICRO 간격, 남은 정방형을 정렬된 artwork 영역으로 사용. root/정보 없는 preview는 full inner 사용. 48px에서 BODY 10 기준 실제 artwork 공간은 대략 28px 이하(실제 font metrics로 산정). 비율 유지, nearest, 픽셀 정렬, 원본 이상의 불필요한 확대 금지.
- artwork 모드에서 caption 텍스트와 중복 그림을 강제로 동시에 넣지 않는다. 이름은 그래프 외부 caption, 상세 제목 및 기존 tooltip에 유지. root는 별도 caption. 벽 B/재고/건설 상태는 artwork 때문에 사라지지 않도록 독립 표시. 클릭/드래그 target +/-/X는 그림·텍스트를 가리지 않는 영역으로 배치한다.
- 중요: 기존 two_rows 조건에서 작은 node에 rank가 있으면 artwork가 꺼진다. 그래프의 compact 모드를 명시적으로 분리하고 축소 때도 artwork를 유지. NODE_MIN=24이면 inset을 뺀 내부는 16px뿐이므로 두 행을 강제하지 않는다. 최소 배율에서는 artwork를 슬롯 내부 중앙에 두고 rank/상태를 그래프 외부 caption 영역의 별도 표시 또는 압축된 텍스트로 배치하는 안을 제안한다. 이름/레벨은 기존 tooltip와 상세에도 유지. 모든 배율에서 캡션/선/노드/클립 경계 실측으로 확정; 기본 fit의 이름 caption을 유지한다. 기존 그래프 최소 배율, 히트 영역, 위치나 토큰을 검증 없이 바꾸지 않는다. 별도 rank 영역이 간섭을 일으키면 측정 결과에 따라 디자인 변경 승인 후 확정.
- 기존 conceal 유지: 미발견 성장 view 숨김; 전체 view의 locked/excluded 및 상세는 ?/잠김 표시, 실제 artwork null. available/owned/장착/최대 등 식별 가능 상태는 실제 artwork. 해금된 벽 전용 슬롯만 표시. 사용자의 모든 노드 적용 요청은 이미지 리소스 완전성 및 노출 가능한 모든 화면을 뜻하며 게임의 정보 공개 규칙을 변경하지 않는다.
- 프레임 hover/pressed/focus/selected, drag alpha 0.40, 배타·잠금, 구매 MAX/부족/종료, 기존 모달/포커스 규칙 그대로. 원본 PNG에 레벨, 숫자, 상태, 프레임 합성하지 않는다.

## 7. 변경 대상 및 구현 순서

1. 정적 자산 감사/권리·예외 승인. 원본 해시 및 PNG별 SHA-256, alpha bounds/색상 수, 정확한 매핑, source/author/license/derivation/consumers 기록. 기존 사용자 수정 문서는 보호한다.
2. 승인 PNG 반입/정규화된 이름, NOTICE; Godot import. lossless/nearest, mipmap 비사용 등 실제 import 설정 검증. 신규 에셋 외 기존 GuiAssets/theme/font는 변경하지 않는다.
3. skill_definitions.gd artwork 40개 및 별도 root 상수, phase6_ui.gd 공통 resolver. 현재 모델 ID/rank/req/cat/max/extra/좌표/번역 계약 불변 테스트.
4. phase6_slot_face.gd: 공통 artwork 배치, resize/font-scale 및 clear; 그래프 compact, root, wall B 표시, 필요한 경우 mini icon 공통 표시.
5. skill_tree_screen.gd: root, graph, detail, slots, wall, 조건 행. battle_screen.gd: 슬롯, 벽, 빈 카드 clear. phase6_skill_button.gd: drag preview resolver 및 ID 기반 title, 기존 payload 유지. 조건 행의 UI 바뀌면 상세 스크롤·키보드 테스트 확장.
6. tests/ui/phase6_model_runner.gd 및 phase6_native_runner.gd, ui_gallery.gd(필요 시 전체 41 아이콘 감사용 fixture), tools/check_pack.gd, tools/web_qa.mjs 확장. 정적/헤드리스/Native/Web QA 통과 후 UI_ASSET_MANIFEST.json, UI_ASSET_GUIDE.md, UI_COMPONENTS.md, UI_INVENTORY.md, UI_VALIDATION_LOG.md, Gallery 관련 기록을 갱신한다. 기존 HTML Gallery는 제품 런타임이 아닌 문서 참조용이므로 같은 artwork 적용 상태를 표시하되 별도 런타임 데이터 원천을 만들지 않는다.
7. diff 및 저장/게임 동작 회귀 확인, 실제 화면 검사, 실패→원인 수정→관련 테스트 반복. 승인 범위 밖 commit/push/배포 없음.

## 8. 검증 및 완료 기준

| 검증 | 통과 조건 |
|---|---|
| 자산 계약 | 41/41 unique ID, texture valid 40x40, PNG 검사/권리·예외 승인, 3개 파일명 정규화 정확 |
| 모델 회귀 | 40개 정의/41개 위치/45 edge/5 시작 스킬, rank/가격/선행/환급/용량/배타, revision 및 저장 계약 기존 유지 |
| 소비자 감사 | C01~C11의 적용 가능한 모든 instance에서 expected texture.resource_path 일치. root 및 wall 전용 슬롯 포함. null/숨김 의도 상태 확인 |
| all/growth 상태 | 잠김/배타 conceal, available/owned/장착/최대/선택 전환, 신규 발견, 방벽 해금/환급, root 항상 올바름 |
| 장착/전투 | 0~6 슬롯, 모든 점유 마스크, 빈/잠김/이동/삭제/환급으로 stale texture 미표시; 실제 슬롯 인덱스 키 1~6 및 B 동작 |
| drag | 그래프/슬롯 출발 모두 동일 texture, 유효/무효 교환·교체·취소·focus loss/모달, payload/revision 결과 동일 |
| layout | 40/32/24 원본 렌더 비교; zoom .35/.80/1.50 및 Fit/Reset, 1024x576, 853x480, 기존 native runner 다해상도/폰트 프로필 및 Web DPR. 그림 잘림/겹침 없음, 정보 및 hit area 유지. 작은 graph에서 art가 사라지지 않음 |
| 입력/상태 | artwork 및 관련 장식 mouse_filter IGNORE, 클릭·드래그·키보드 focus·ESC·팝업·구매 회귀 없음 |
| PCK | 승인 PNG 41개 전부 실제 로드, NOTICE 포함, 원본 ZIP/테스트/도구 제외; 기존 GuiAssets 26개 체크 보존 |
| 시각 QA | 실제 Native 창과 Web 브라우저 캡처 비교 및 콘솔 오류 없음. 사용자 미학 인수 별도 |

_face_content 기존 assertion은 artwork가 있는 경우 _artwork.visible + resource identity + artwork/key/value non-overlap + bounds를 검사하고, 의도적 text-only case는 기존 name 검사를 유지. 단순히 기존 실패 assertion을 삭제하지 않는다. 전체 40 ID를 동시에 owned로 강제하는 비정상 fixture 대신 유효 branch별 fixture와 all-view reveal/독립 asset audit로 전수 검사한다.

프로젝트 루트에서 실행 예정(실행 전 Godot 4.7.2 stable console 실제 경로 확인):
```powershell
.\tools\verify.ps1
godot --headless --path . --script res://tests/foundation_runner.gd
godot --headless --path . --script res://tests/ui/phase6_model_runner.gd
godot --path . --script res://tests/ui/phase6_native_runner.gd
godot --path . --script res://tests/native_ui_runner.gd
.\tools\verify.ps1 -Export
node tools/web_qa.mjs
```
추가로 tools/check_pack.gd의 실제 실행 인자/기존 통합 runner 호출 규격을 확인하여 PCK 감사 수행. verify.ps1은 import, startup, 선택 Web export/pack smoke만 수행하므로 모델/GUI/Web 검사를 대체하지 않는다. 기존 ARKANOID_VERIFY_OK, ARKANOID_FOUNDATION_OK, ARKANOID_PHASE6_MODEL_OK, ARKANOID_PHASE6_NATIVE_OK 등 마커와 종료코드/스크립트 오류/경고를 모두 확인. QA 출력은 build/ 하위에 보관.

완료 기준: 자산 41/41 + 적용 대상 C01~C11의 실제 구현/검증 + 필수 테스트 PASS + 권리 및 수치 예외 승인 + 실제 화면 QA를 충족해야 한다. 현재 정적 ZIP 검사와 주요 소스 연결 확인만 수행. 구현/실행/Export/시각 QA/권리 승인 NOT_RUN 또는 미확인. 전체 repository 참조 전수 검색 시 도구 호출 한도에 걸렸으므로 핵심 런타임 파일과 관련 테스트/문서는 확인했지만 구현 착수 시 전체 소스 텍스트 검색으로 추가 소비자 유무를 재검증한다.

## 9. 이번 작업의 경계 및 결정사항

- 사용자 요청은 설계서 작성으로 해석하여 이 문서만 신규 작성한다. PNG 반입, 코드/씬/설정/기존 문서 변경, git stage/commit/push 및 배포 없음.
- 작업 시작 시 Git 상태: main...origin/main, 기존 M docs/ui-design-system/UI_ASSET_GUIDE.md 및 UI_DESIGN_SYSTEM.md, untracked SKILL_ICON_ART_DIRECTION.md. 모두 보존.
- 결정 제안: existing artwork 필드를 이용한 preload, root 별도 상수, snake_case 파일명, wallUnlock/벽 재고 역할 분리, 잠김/배타 conceal 유지, 조건 행의 ID artwork 보조 표시 및 축소 compact 레이아웃. 구현 착수 및 승인 전 최종 디자인 인수로 간주하지 않는다.
- ZIP 원본 수정하지 않음. artwork의 그림 의미/계보와 경계·전경색 예외의 승인, 최소 배율의 최종 표시 레이아웃은 잔여 검토 항목.


## 10. 2026-12-09 실제 소스 기반 상세기획 확정 (사전 조사 PS-01)

### 10.1 기준선 및 승인 범위
- HEAD `f36b0110b35070f446efd9a8bbaa4d748976f4ef`, main...origin/main, staged diff 없음. 사용자 변경: UI_ASSET_GUIDE.md, UI_DESIGN_SYSTEM.md (M), SKILL_ICON_ART_DIRECTION.md, 본 문서 (untracked). 두 기존 tracked 문서의 diff 및 staged diff는 `build/skill_icons_20261209_053117/before-{unstaged,staged}.diff`에 보존. 원본과 기존 사용자 변경을 폐기하지 않는다.
- 입력 실제 `C:/GPT-Workspace/nodes.zip`, 25344 bytes. SHA-256 재검증 PASS (23146876cec02a02faa4865de47186f6b5ed0b97aa5d889b7fe65c88ae1fbc5f), ZIP entry 41개 모두 PNG. 이전 emergency.zip 표기는 동일 해시의 역사적 기록. §2/§3 매핑을 유지하되 CRC/RGBA/팔레트/경계·색수 및 픽셀 해시 재검증은 반입 스크립트에서 수행한다. 현재 해당 측정은 NOT_RUN.
- 최신 사용자 승인 범위에 따라 원본 그대로의 **비공개 로컬 구현 및 QA Export** 허용. 저작자·라이선스·재배포 권리 미확인으로 공개 Git, 공개 PCK·배포 금지. §2/§9의 구현 보류는 이전 설계 요청 당시 이력이다. §3의 41개 ID 매핑 및 3개 파일명 정규화가 활성 계약이다. 원본 ZIP과 분석물은 res:// 승인 경로 밖.
- AGENTS.md(루트), docs/ui-design-system/AGENTS.md, README, project.godot, export preset, UI 가이드·art direction 확인. Node v24.13.1, Python 3.11.9, export_templates/4.7.2.stable 존재 확인. Godot PATH 없음: 이전 검증 기록의 `C:/GPT-Workspace/not use/godot/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`를 실제 --version으로 재확인 예정. 브라우저 실행·버전·템플릿 일치 검증은 NOT_RUN.
- PS-01 Exit 0. line-based git grep 결과 `build/skill_icons_20261209_053117/references.txt`. 다음 조사에서는 41 ID 전체와 signal/call/fixture도 현재 원본(생성물 제외)에서 함께 검색하고 별도 UTF-8 결과를 보존한다. Baseline은 현재 working tree의 파일 복제본에서 기존 검증 러너를 사용하여 과거 build·일반 사용자 저장 데이터를 건드리지 않는다. 복제본의 QA 전용 변경만 허용(활성 drag/wall capture 추가, 동일 수정 After에 재현).

### 10.2 파일·함수별 구현 명세 및 호출 경계
| 파일 / 함수(변경 전 기준) | 실제 역할 / 계획 / 판정 |
|---|---|
| assets/ui/data/skill_definitions.gd NODES, 40개 artwork L18~802 | 각 ID별 명시적 preload, 별도 ROOT_ARTWORK. 데이터 원래 ID/cat/req/max/extra/reqLevels/번역 키 전부 보존. Map.POSITIONS root 제외 정확히 동일. |
| scripts/session/phase6_model.gd _init/definition/state/eligible/incompatible_specializations | 기존 definition(id).duplicate(true)는 Dictionary 복제이며 Resource 공유를 확인해야 함. 모델·게임·저장 코드는 변경하지 않음. root 미등록, unknown null, repeated resolver 동일 객체를 모델 회귀로 검사. |
| scripts/ui/components/phase6_ui.gd artwork_of L83~85 | root 별도 상수, 빈/미등록 null, 기존 정의 Texture2D 반환. 새 전역 관리자/동적 경로 조합 금지. 공통 조건 artwork mini TextureRect는 nearest/IGNORE, 별도 status coin과 구별. |
| scripts/ui/components/phase6_slot_face.gd _ready/present/set_artwork/_layout L14~114 | TextureRect 기존 expand_ignore_size/keep_aspect_centered/nearest/IGNORE 유지. 48px slot inset 4 → inner40. art가 있는 일반 슬롯은 실제 label 최소 높이 + MICRO2를 제외한 영역에 정방형 최대40 배치. 정보 없는 preview는 inner 전체. 폰트 default10/small12 실제 minimum으로 행 산정. art 없는 경로의 기존 name/key/value 유지. compact 그래프에서 art가 있는 경우 2행이 불가능하면 art 유지, rank/mark는 그래프 caption에서 별도 표시(최소 zoom에 name/level 공간이 충돌하면 실제 layout 실측으로 결정, full tooltip/detail 유지). resize/theme/초기화 이전 set/clear 모두 검사. |
| scripts/ui/skill_tree_screen.gd _build L121/137/166/177/210 | root artwork, 외부 root 이름 caption 필요. root PanelContainer mouse IGNORE, 비구매/비장착 유지. 노드 40개는 기존 _node_faces, caption, node.skill_id 흐름 사용. loadout/wall/detail 공통 Face 사용. |
| skill_tree_screen._refresh L312~369, _update_graph_nodes | node conceal status locked/excluded + 성장 미발견. 기존 name/rank/mark meta, tooltip/selection/edge/shown/eligible 유지. _zoom=.35/.80/1.50에서 target=round(48*zoom).max(24), root 기존 최소와 실제 비교. 최소 24 inner16에 두 행 강제 금지. caption width=88*zoom 최소24, pixel alignment 기존 유지. wall art는 visible 해금 시 wallUnlock, 환급 후 null. loadout disabled/empty null 유지. |
| skill_tree_screen._build_details / _refresh_detail L450~495 / _schedule_detail_layout / _position_detail | 현행 단일 _detail_conditions Label은 req별 [+]/[ ] + 이름 + 필요 Lv./현재값, incompatible_specializations 및 실패/용량/환급 사유를 한 문자열로 구성. 같은 순서/문장/줄바꿈을 각 조건별 HBox mini artwork + 기존 wrap label로 분리; 선택 자체/조건 대상 locked/excluded 또는 미발견은 mini texture null. 일반 이유 문장은 그대로(비노드). 기존 _detail_conditions 접근 및 QA 의존을 조사해 텍스트 보존용 계약 유지 또는 실제 row 검증으로 교체; 스크롤 영역·포커스·상세 재배치 유지. 숨긴 상세의 이전 texture clear. |
| scripts/ui/battle_screen.gd _refresh L166~196 | id 빈 카드 분기 전 _faces[i].set_artwork(null) 및 stale text/tooltip 초기화. 기존 활성 id, key, +bonus, tooltip, MAX/price, 구매 race 유지. _wall_face wall(해금 시) / null(미해금). B/stock, 실제 building 상태(pressed/tooltip 및 visible short state)를 유지. 월드 backdrop, HP, coin, 가격 아이콘 변경 금지. |
| scripts/ui/components/phase6_skill_button.gd _get_drag_data L72~89 | model.eligible(skill_id), 기존 PanelContainer + Face preview, skill_id로 Phase6UI.artwork_of; tooltip 첫 줄 대신 UI.name_of/compact_name. 기존 owner/origin/id/source/revision payload, _can_drop_data/_drop_data/dropped, drag begin/end alpha/indicator/cancel/복귀 유지. |
| tests/ui/ui_gallery.gd, phase6_fixture.gd | Gallery는 실제 battle/tree screen 생성. 별도 states 화면은 컬러/일반 버튼이며 제품 노드 그림 소비자 아님. 41개 감사용 art sample 추가 시 resolver와 실제 Face 재사용, fixture는 정상 모델 command로 생성. Fixture 0/1/2, source_preview/poor_wall 보존. |
| docs/ui-design-system/UI_GALLERY.html / gallery.js / qa_review.mjs | 역사적 독립 HTML fixture, 중립 기호 및 원본 레거시 비교용(제품 경로 아님). 실제 적용 기록 및 로컬 Godot Gallery 참조를 갱신; 제품의 또 다른 mapping 원천을 만들지 않음. 과거 비교를 실제 제품 캡처로 둔갑시키지 않음. |
| tests/ui/phase6_model_runner.gd | 40/41/45/5 기존 계약 유지 + 전체 map ID별 texture 40×40/resource_path, duplicate/null/identity across Model 및 root 검증. |
| tests/ui/phase6_native_runner.gd _face_content L155, _drag_cases L680, _run | 기존 5개의 identity/index/value, inset, no overlap, row gap, fit 검사에서 그림 있는 경우 실제 TextureRect geometry/texture/object/input을 검사하며 이름-only 기존 검사를 그대로 유지. root/node/detail/wall/slot/condition/clear/drag preview 실제 path 및 conceal을 추가. 기존 1044개 등의 기능 기대값 완화 금지. |
| tests/ui/rendering_quality_matrix*.gd / tools/ui/rendering_quality_matrix_web.mjs | 기존 실제 제품 fixture 6해상도와 .35/.80/1.50/.607142857, selected/graph drag 상태를 동일 조건으로 활용. 필요 시 slot drag·조건 상세·wall building case 추가, Web QA-only 복제 export로 제품 패키지와 구분. DPR1 실측, 별도 DPR2 비교는 실행 기록으로 판정. |
| tools/check_pack.gd | 최소 격리 project + pack user arg, 기존 26 GuiAssets 및 font license 검사 보존. 승인 skill_icons PNG 41개 load/size, NOTICE 및 ZIP/source/docs/tests/tools/build 제외 검사 추가. |
| tools/verify.ps1, tools/web_qa.mjs, export_presets.cfg | 기존 verify 실행 우선(4.7.2 stable, import/startup, -Export, main-pack). 고정 build 경로를 새 결과로 덮어쓰지 않도록 QA 복제/고유 경로 사용. Node QA fresh browser profile, native assertions.json geometry 의존. 별도 pack checker로 NOTICE 포함/제외 검증. 기존 export preset의 assets/**/*.txt 포함 및 docs/tools/tests/build 제외를 실제 PCK에서 확인. 필요하면 zip 제외만 명시적으로 확장. |
| UI_ASSET_MANIFEST.json, NOTICE.txt, UI_COMPONENTS.md, UI_INVENTORY.md, UI_VALIDATION_LOG.md, UI_ASSET_GUIDE.md, Gallery 기록 | 41 ID/filename/sha/pixel sha/경계/색수/소비자/권리 및 변경 이력. 기존 사용자 문서 수정 보존. 완료율 및 필수 검사 PASS/FAIL/NOT_RUN/N/A, 명령/exit/marker/log, before/after, 실패 수정 및 Git 상태를 실제 실행 결과로 갱신. |

### 10.3 검증 실행 설계 및 게이트
- 기존 `tools/ui/final_acceptance.ps1`는 고정 evidence dir를 사용하므로 그대로 재실행하면 이전 결과를 덮을 수 있다. 이 작업의 고유 audit root에 별도 orchestration을 두고 동일 기존 명령을 호출한다. 각 명령 exit/marker/error scan/log를 개별 기록하며 독립 실패를 후속 검사와 분리. Web은 native geometry 및 export 성공 후, isolated PCK는 export 성공 후 실행. 실행 시간 제한은 단계별로 기록; SE 제한으로 여러 실행 그룹이 필요하면 동일 스크립트에 인자만 달리한다.
- Before 실제 캡처: 원래 제품 소스 복제본(HEAD+사용자 변경)에서 Native runner `ARKANOID_UI_QA_LOOP=rendering_before`로 metadata+PNG; graph/slot drag 시작 직후, wall building 진입 직후 capture 추가(QA-only). Web 기존 runner로 actual Chromium product. Native/Web matrix fixture는 동일 zoom, fixture 2, 6 resolutions, graph pointer drag/selected, 필요 시 slot drag/wall building/condition detail 확장. 모든 before 파일과 환경/fixture·DPR·zoom을 audit root에 보존하고 After 동일하게 재현. 원본 저장 파일 또는 기존 QA 산출물 변경 금지.
- 필수 제품 검증은 §8 및 최초 요청의 7개 러너 그룹(verify, foundation, model, Native phase6, legacy Native, verify -Export, isolated pack, Web = 8개) + 신규 asset audit/consumer/visual/Git. 개별 assertion/실행 단계/시각 인수의 분모 별도 기록. 화면을 직접 보지 못하면 시각 NOT_RUN, renderer/헤드리스 성공으로 대체하지 않는다. 권리 미확인은 공개 배포 제한으로 계속 기록.
- **현재 상태:** PS-01 사전 조사 PASS, Before/픽셀 감사/구현/회귀/After NOT_RUN. SE는 각 실제 PowerShell 명령의 별도 명시적 승인을 요구한다. 승인을 받은 조사 명령만 실행했다. 문서 확정 이후 Before 단계가 완료되어야 제품 소스 변경을 시작하며 환경 차단 시 해당 캡처 NOT_RUN 근거를 남긴다.


## 11. 2026-12-09 실제 실행 기록 (Before PASS, After Import FAIL)

### 11.1 기준선 결과
- 공통 증거 루트: `build/skill_icons_20261209_053117/`. `before/environment.json`: Godot 4.7.2.stable.official.ed1daf0bf, Node v24.13.1, Python 3.11.9, Chrome 158.0.8127.108 (실제 브라우저 로그). 4.7.2.stable Web non-threaded release/debug 템플릿 존재 및 Before export 성공.
- Before prepare (verify), native, export, web, matrix_prepare (import/export), matrix_native product/tree_input, matrix_web product/tree_input (1024x576, 853x480): 모두 exit 0. 각 실제 명령·exit·marker·시간·log는 `before/logs/*.json` 및 대응 .log. Native 1050/1050, Web 58/58. Native matrix 78+96=174 captures, Web matrix 13+13+16+16=58 captures. 모든 matrix state_failures=0. Web DPR1; DPR2 NOT_RUN. 6 Native 해상도, .35/.80/1.50/.607142857, fixture 2 및 source preview/normal product QA. 일반 user:// 저장 데이터 대신 기존 runner의 isolated fixture 및 fresh browser profile.
- Native: `before/project/build/ui_rendering_quality/before/native/` (matched_source_tree_all.png, matched_source_tree_detail.png, battle_wall_building.png, active_slot_drag.png, active_graph_drag.png 등). Native matrix: 같은 prefix의 `matrix/native/product/`, `matrix/native/tree_input/`. Web product: `before/project/build/web_qa_7M8Etp/`. Web matrix: 같은 rendering prefix의 `matrix/web/{product,tree_input}_{1024x576,853x480}/`. 실제 열람: Native matched_source_tree_all/detail, battle_wall_building, active_slot_drag, Web 1024x576 tree_input_1_condition/slot_drag. 이전 그림 없는 노드 및 text-only drag(번호 포함 잘린 tooltip identity) 확인. 다른 캡처의 직접 육안 인수는 아직 NOT_RUN.
- 원본 소스 전수 패턴 검색 결과 `before/references_utf8.txt`, 파일별 `before/reference_counts.json`, source hashes `before/source_hashes.json`. 원본 HTML gallery는 중립 fixture이며 실제 소비자와 구분. 실제 Gallery/fixture는 제품 트리·전투를 재사용.

### 11.2 에셋 반입
- 승인 명령 `python .\build\skill_icons_20261209_053117\asset_import.py copy` exit 0, SKILL_ICON_ASSET_IMPORT_OK 41/41. `asset_audit.json`에 41 ID별 원본/복사 파일 및 RGBA SHA256, CRC, bounds, margins, colors, 예외 기록. ZIP SHA 일치, 경계 예외 32, 색수 예외 8로 기존 설계와 일치. 41 파일/픽셀 unique 및 copy hash PASS.
- manifest 및 NOTICE 실제 작성. 사용자 제공 원본의 출처는 확인했으나 저작자/라이선스/공개 재배포 권한 미확인. private local QA만 허용.
- 초기 요청 이름 _aux.png -> aux.png 그대로 생성되었으나, 아래 Windows AUX 문제로 Import 실패. 원본 바이트 자체는 정상(복사본 SHA256 일치).

### 11.3 저장된 구현
- §10 파일별 설계대로 definitions, UI resolver, SlotFace, tree, battle, SkillButton, model/native tests, Gallery, PCK checker, export exclusion을 수정했다. 아직 GDScript compile/runtime/geometry 검증되지 않았으므로 41/41 및 소비자 11/11 검증 완료로 집계하지 않는다.
- 일반 artwork 영역은 실제 label minimum line + MICRO를 제외하고 40px 이하 정방형 배치; compact graph는 24px 미만 art가 되는 경우 rank/mark를 caption 선두에 옮겨 art 공간을 확보한다. 최소 zoom caption 이름 잘림/인접 겹침은 실제 After 캡처로 판정해야 한다. root caption 별도, battle building caption 상단, 조건 행 HBox+24px artwork, 현재 선택과 대상의 conceal 정책 적용. 갱신되는 조건 행 재사용 및 숨은 art null 처리. 실제 레벨/번호·조건·상태의 시각 보존은 NOT_RUN.
- 테스트에서 41 texture path/size/shared identity 및 decoded RGBA SHA256, root/empty/unknown 계약; 실제 graph/slots/detail/conditions/drag/clear, Gallery 123 (41 x 3 extent) sample 검사 추가. 기존 text-only assertion 유지. 새 assertion 실행 전.
- 원본 PNG bytes 뿐 아니라 Godot import RGBA도 유지하기 위해 새 41 PNG에 한해 engine-generated .import의 process/fix_alpha_border=false, lossless compress/mipmap false 확인 후 재import하도록 After runner를 보완했다. 기존 UI asset import와 UID는 변경하지 않는다. 이 보완은 아직 실행 전.

### 11.4 최초 After 오류 및 수정 게이트
- 승인 명령 `python .\build\skill_icons_20261209_053117\run_qa.py after prepare`: exit 1. root_verify FAIL exit 1, verify FAIL exit 1. `after/logs/root_verify.log`, `after/logs/verify.log`: `ERROR: Error opening file 'res://assets/ui/approved/skill_icons/aux.png'.`
- 두 project의 실제 directory listing에 aux.png 존재. SE는 AUX를 확장자 유무와 무관한 Windows reserved device name으로 거부. Godot Import에서는 Win32 filename 처리 문제 발생. 따라서 원래 요청 aux.png는 현 Windows 대상에서 사용 불가하다고 확인. 원본 ZIP _aux.png, 기존 ID aux, 원본 bytes 및 해시를 보존한 채 안전한 product filename aux_skill.png로 바꾸는 최소 예외가 필요하다. 이름 변경은 사용자 명시 조건과 다르므로 별도 승인 필요.
- `build/skill_icons_20261209_053117/repair_aux.py rename` 준비(미실행): 실제 aux.png의 원본 SHA256 재대조, aux_skill.png로 rename only, 데이터/테스트/pack/manifest/NOTICE 연결 변경, 41/41 전체 copy hash 재대조. 기존 실패 로그와 초기 asset_audit.json 보존. incomplete .import*.tmp는 삭제하지 않고 audit scratch로 이동. 새 PNG 생성/재인코딩 없음.
- run_qa.py에 after prepare 재호출 시 새 after_retryN 디렉터리, active attempt routing을 추가하여 실패 증거를 덮어쓰지 않는다. 기존 승인된 After 명령 문자열은 그대로. 기존 실패 after/ 및 Before 보존. 승인된 repair 실행 후 재검증 예정.
- 필수 제품 검증 After 0/8 PASS: verify FAIL, foundation/model/native/legacy Native/Export/PCK/Web NOT_RUN (초기 Import 선행 실패). After 시각 및 기능 회귀, 최종 git diff --check 등 NOT_RUN. stage/commit/push/deploy 없음.


## 12. 최종 구현 및 검증 결과 (2026-12-09)

§11의 대기·실패 기록은 당시 상태의 이력이며 아래 최종 결과로 갱신한다. 사용자 승인 AUX 예외 적용 완료: `aux_skill.png`, ID aux와 원본 SHA-256 불변. `repair_aux.py rename` exit 0 / SKILL_ICON_AUX_REPAIR_OK 41/41. 원본 ZIP SHA-256 일치. PNG 41/41 CRC·40×40 RGBA8·이진 알파·투명 RGB0·팔레트·원본 파일/픽셀 SHA·복사 SHA 검증 PASS. 경계 예외 32, 전경색 개수 예외 8은 승인된 원본 유지 사항이며 삭제·수정하지 않음. Godot import lossless, mipmaps off, fix_alpha_border=false (신규 41개 한정). 공개 저작권/라이선스/재배포 미확인; 비공개 로컬 작업과 QA만 승인.

### 12.1 ID별 결과

전체 SHA-256·디코딩 픽셀 SHA·팔레트·경계·여백·예외 및 QA 상태는 UI_ASSET_MANIFEST.json의 skillIcons.assets와 assets/ui/approved/skill_icons/NOTICE.txt 참조. 아래 PASS는 최종 모델/Native/PCK 로그의 실제 검사 결과이다.

| ID | ZIP | 제품 PNG | 원본 복사 SHA | 리소스 경로·동일성 및 RGBA SHA | Gallery 40/32/24 | 격리 PCK |
|---|---|---|---|---|---|---|
| root | root.png | root.png | PASS | PASS | PASS | PASS |
| attack | attack.png | attack.png | PASS | PASS | PASS | PASS |
| rate | rate.png | rate.png | PASS | PASS | PASS | PASS |
| crit | crit.png | crit.png | PASS | PASS | PASS | PASS |
| critd | critd.png | critd.png | PASS | PASS | PASS | PASS |
| size | size.png | size.png | PASS | PASS | PASS | PASS |
| speed | speed.png | speed.png | PASS | PASS | PASS | PASS |
| count | count.png | count.png | PASS | PASS | PASS | PASS |
| knock | knock.png | knock.png | PASS | PASS | PASS | PASS |
| frag | frag.png | frag.png | PASS | PASS | PASS | PASS |
| fragp | fragp.png | fragp.png | PASS | PASS | PASS | PASS |
| split | split.png | split.png | PASS | PASS | PASS | PASS |
| resplit | resplit.png | resplit.png | PASS | PASS | PASS | PASS |
| pierce | pierce.png | pierce.png | PASS | PASS | PASS | PASS |
| life | life.png | life.png | PASS | PASS | PASS | PASS |
| bomb | bomb.png | bomb.png | PASS | PASS | PASS | PASS |
| chainbomb | chainbomb.png | chainbomb.png | PASS | PASS | PASS | PASS |
| fire | fire.png | fire.png | PASS | PASS | PASS | PASS |
| burn | burn.png | burn.png | PASS | PASS | PASS | PASS |
| firefrag | firefrag.png | firefrag.png | PASS | PASS | PASS | PASS |
| field | field.png | field.png | PASS | PASS | PASS | PASS |
| ice | ice.png | ice.png | PASS | PASS | PASS | PASS |
| slow | slow.png | slow.png | PASS | PASS | PASS | PASS |
| frost | frost.png | frost.png | PASS | PASS | PASS | PASS |
| icicle | icicle.png | icicle.png | PASS | PASS | PASS | PASS |
| aux | _aux.png | aux_skill.png | PASS | PASS | PASS | PASS |
| auxexpand | auxexpand.png | auxexpand.png | PASS | PASS | PASS | PASS |
| coin | coin.png | coin.png | PASS | PASS | PASS | PASS |
| heart | heart.png | heart.png | PASS | PASS | PASS | PASS |
| coinpass | coinpass.png | coinpass.png | PASS | PASS | PASS | PASS |
| coinfountain | coinfountain.png | coinfountain.png | PASS | PASS | PASS | PASS |
| def | def.png | def.png | PASS | PASS | PASS | PASS |
| repair | repair.png | repair.png | PASS | PASS | PASS | PASS |
| emergency | emergency.png | emergency.png | PASS | PASS | PASS | PASS |
| shield | shield.png | shield.png | PASS | PASS | PASS | PASS |
| wideShield | wideShield.png | wide_shield.png | PASS | PASS | PASS | PASS |
| wallUnlock | wallUnlock.png | wall_unlock.png | PASS | PASS | PASS | PASS |
| wall | wall.png | wall.png | PASS | PASS | PASS | PASS |
| wallpass | wallpass.png | wallpass.png | PASS | PASS | PASS | PASS |
| wallknock | wallknock.png | wallknock.png | PASS | PASS | PASS | PASS |
| wallheal | wallheal.png | wallheal.png | PASS | PASS | PASS | PASS |

### 12.2 소비자와 UI 계약

| 소비자 | 최종 자동 QA | 확인 범위 |
|---|---|---|
| C01 트리 일반 노드 40개 | PASS | 40정의/41좌표/45edge/5시작 스킬 유지, 실제 ID, 줌, 상태 |
| C02 성채 root | PASS | 별도 상수·리소스, 비구매·비장착·비클릭 |
| C03 상세 preview | PASS | ID별 artwork/잠금·배타 은폐 |
| C04 트리 장착 슬롯 1~6 | PASS | 번호·Lv·장착·해제·교환·빈 슬롯 clear |
| C05 트리 벽 전용 슬롯 | PASS | wallUnlock, 환불·clear |
| C06 전투 장착 슬롯 1~6 | PASS | +n, 가격/MAX, 빈 카드 clear |
| C07 전투 벽 건설/재고 | PASS | wall, B/stock/건설 토글 |
| C08 그래프 drag preview | PASS | 실제 skill_id·기존 payload/target 계약 |
| C09 슬롯 drag preview | PASS | 실제 ID·취소/교환/복귀 |
| C10 선행/배타 조건 행 | PASS | 24px mini artwork, 체크/필요·현재 레벨, 은폐 |
| C11 Gallery/fixture/QA | PASS | 41×3=123 실제 TextureRect identity/size |

공통 조회 Phase6UI.artwork_of(model,id), Phase6SlotFace, 기존 모델/입력 계약 유지. 재화·가격·HP·상태·조작 아이콘, 월드 오브젝트는 이번 artwork 적용 대상 아님(N/A). 일반 그래프 최소24px/그림 내부16px, 비상호작용 root 최소20px/내부12px. 압축 시 인접 프레임과의 실제 공간을 측정해 캡션 backing을 제한하고, rank/mark 우선, 필요한 경우 이름은 기존 tooltip/detail에서 제공. 853×480 극소 간격에서 글꼴 10→9 또는 8 논리 px. 이는 레이아웃 충돌을 해결하기 위해 정한 구현 결정이며 모든 이름을 모든 줌에서 항상 표시한다는 뜻은 아님. Native 6해상도×3줌 및 기본 3개 분리 검사 21 PASS, 1024×576/853×480 각 26 캡션 실제 렌더 비교에서 손실 0픽셀. 세부 형상 구분은 최소 줌에서 제한될 수 있음.

### 12.3 최종 실행 증거

증거 루트: `build/skill_icons_20261209_053117/`. 최종 `after_retry10/logs/`의 .log/.json에 실제 명령·종료코드·마커·판정 저장. 실행 환경 Godot 4.7.2.stable.official.ed1daf0bf, Node 24.13.1, Python 3.11.9, Chrome 158.0.8127.108. 승인된 run_qa.py after 명령으로 루트와 격리 복제 프로젝트 검증.

| 검사 | 종료 | 결과·마커 | 로그(.log) |
|---|---:|---|---|
| 루트 import/startup 및 RGBA import 설정 | 0 | PASS ARKANOID_VERIFY_OK | root_verify, root_verify_pixel_import |
| 격리 verify | 0 | PASS ARKANOID_VERIFY_OK | verify |
| Foundation | 0 | PASS 91/91 ARKANOID_FOUNDATION_OK | foundation |
| Model | 0 | PASS 1219/1219 ARKANOID_PHASE6_MODEL_OK | model |
| Native Phase6 | 0 | PASS 1831/1831 ARKANOID_PHASE6_NATIVE_OK | native |
| Legacy Native | 0 | PASS 30/30 ARKANOID_NATIVE_UI_OK | legacy_native |
| Web export | 0 | PASS ARKANOID_VERIFY_OK | export |
| 격리 PCK | 0 | PASS PACK_SKILL_TEXTURES 41/41, ARKANOID_PACK_ISOLATION_OK | pack |
| 실제 Chrome Web | 0 | PASS 58/58 ARKANOID_WEB_QA_OK | web |
| 매트릭스 fixture import/export | 0 | PASS | fixture_import, fixture_export |
| Native 제품/트리 입력 매트릭스 | 0 | PASS 78+96, RQ_MATRIX_OK | matrix_native_product, matrix_native_tree_input |
| Web 제품/트리 입력 매트릭스 | 0 | PASS 13+13+16+16, RQ_WEB_MATRIX_OK | matrix_web_product_1024x576, matrix_web_product_853x480, matrix_web_tree_input_1024x576, matrix_web_tree_input_853x480 |

필수 제품 검사 8/8, 합산 assertion 3229/3229, 매트릭스 준비 포함 별도 8단계 PASS. Native 174 + Web 58 = 232 매트릭스 캡처, 상태 실패 0/미실행 상태 0. Native 1024×576,1280×720,1920×1080,2048×1152,853×480,1024×768; Web 제품 6해상도 DPR1, Web 매트릭스 1024×576/853×480, 줌 .35/.80/1.50 및 매트릭스 중간값 .607142857.

Before: before/project/build/ui_rendering_quality/before/native/, before/project/build/ui_rendering_quality/before/matrix/, before/project/build/web_qa_7M8Etp/; Native 1050/1050, Web 58/58, 매트릭스 174+58. After: after_retry10/project/build/ui_rendering_quality/after/native/, after_retry10/project/build/ui_rendering_quality/after/matrix/, after_retry10/project/build/web_qa_NoSTzl/. 대표 최종 직접 열람: skill_artwork_zoom_0.35.png, skill_artwork_excluded.png, skill_artwork_40_32_24.png, matched_source_tree_all.png, battle_wall_building.png, active_slot_drag.png, skill_artwork_conditions.png, Web 853x480 tree_input_0_drag와 product tree_input_1_condition. 232장 전수 육안/모든 언어/모든 DPR, 특히 DPR2 및 screen reader 검사는 NOT_RUN. 최소 줌 물리 크기와 명칭 생략으로 식별성 제한 존재. 실제 화면과 자동 상태/기하 검사 결과는 확인하였으나 사용자 최종 시각 인수·공개 승인과 구분.

### 12.4 실패·수정 이력 및 Git

- after: Windows AUX 예약명 Import FAIL, 사용자 승인 후 원본 바이트 그대로 rename.
- retry1: Gallery 장식 TextureRect까지 샘플로 집계해 Native 3 실패, 실제 artwork grid로 한정하고 ID별 123개 검사. retry2 필수 8/8 PASS이나 최소 줌 caption/frame 충돌 관찰, 추가 수정.
- retry3: 격리 clone 폰트 import 프로세스 비정상 종료 -1073741819; retry4 동일 소스 재실행 정상. 잔여 캡션 충돌에 backing clipping 추가.
- retry5~7: 853×480 캡션 실제 픽셀 검사 1 실패; 9px 압축 및 렌더 진단. retry8 안티앨리어싱 1픽셀 차이; 좁은 간격에서 8px 및 물리 좌표 반올림. retry9 Native 1831/1831이나 분리 화면 get_window null로 Foundation 오류 감지, null 안전 처리. retry10 최종 전 필수 검사·매트릭스 PASS. 이전 실패/캡처 증거 보존.
- 시작 main HEAD f36b0110b35070f446efd9a8bbaa4d748976f4ef, 기존 사용자 변경 보호. 최종 Git 검사는 문서 갱신 후 승인된 after git으로 수행하며 after_retry10/logs/git_check.log, git_stat.log, git_diff.log, git_cached.log, git_status.log 및 대응 JSON에 기록한다. stage/commit/push/deploy 금지. 공개 PCK/배포는 권리 확인 후 별도 승인 필요.


## 13. 공개 반영 승인 (2026-12-09)

2026-12-09: 사용자가 스킬 아이콘 41개에 대한 공개 저장소 및 게임 내 재배포 권한을 보유한다고 명시적으로 확인하고 관련 문서 갱신, 커밋, 푸시 및 자동 배포를 승인함. 별도 저작자명·일반 공개 라이선스 식별자는 제공되지 않았으므로 추정하지 않으며 이번 승인을 제3자의 별도 이용 허락으로 확대 해석하지 않는다. 원본 ZIP은 배포하지 않는다.
§12의 비공개 제한은 당시 승인 범위에 관한 이력이며 이번 명시적 승인으로 해당 41개 에셋의 공개 Git 및 게임 패키지 배포 제한을 해제한다. 제품 코드/PNG 변경 없이 권한 기록만 갱신한다. 커밋 대상은 현재 통합 변경이며 main 푸시 이후 Actions 및 실제 공개 게임 실행을 별도 검증한다. 승인 직전 Git 상태 main...origin/main, staged 없음. 로컬 검증 증거는 §12 및 after_retry10/logs/에 보존.
