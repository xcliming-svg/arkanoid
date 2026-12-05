# UI 인벤토리 (정적 조사)
기준 index.html 2849행. [UI_SOURCE_INDEX.json](UI_SOURCE_INDEX.json): 정규식 후보 117 ID 참조, 212 함수 선언 후보, 98 이벤트 등록 후보, 75 로컬 경로 패턴, 5 data:image PNG 및 40개 스킬 데이터/50개 루트 포함 연결 후보. 중복·템플릿·미사용 후보 포함; 실행 가능한 화면 총수로 해석 금지. 상태 분류: S=정적 주 경로 확인(실행 미검증), C=조건부 정적, P=부분 구현, N=미구현, D=디버그, L=미사용 근거 확인 시만, U=불명. 이번 실제 실행 확인 0.

| ID | 화면/컴포넌트 및 조건 | source line / 함수 | 상태·액션·데이터 | 분류 |
|---|---|---|---|---|
| I01 | 메인/로딩 | 859~863, 2785~2808, 2848 | 준비 중 버튼 disabled, 최초 시작, 세션 이어하기, 트리, 새 전투(조건), 설정; ready/roundStarted/menuReturn | S/C |
| I02 | 플레이어 설정(메인/전투) | 864~871, 2809~2810, 2820~2844 | 완료/전투 재개, 메인 메뉴, 개발자 진입(전투만), 전체 화면 허용/실패 notice, scenery/motion/sound on/off, volume 0~100 | S/C |
| I03 | 중단 확인 | 2816 전후, 2715 | browser confirm: 현재 전투 종료→스킬 편집/새 전투, 스킬 초기화; 취소/확인 | C |
| I04 | 결과 공통 팝업(승리/패배) | 872~876, 2578~2585, 2812~2827 | 메달/제목/캡션, 처치·HP·시간·코인, 트리, 다음/재도전, 메인. lastBattleResult snapshot | S/C |
| I05 | 전투 HUD 하단 HP | 1967, 2118~2133 | progressbar, 0~100, HP cut; input 없음 | S |
| I06 | 전투 장착 슬롯 그룹 | 2074~2089, 2090~2102, 2118~2133 | 0~6 장착, 빈 슬롯 미표시, +n 전투 추가 강화, 가격/MAX, 부족/최대/종료 disabled, 키 1~6 원래 인덱스 | S/C |
| I07 | 방벽 슬롯/구매 | 1867~1870, 2083~2085, 2119~2130 | 해금 전 숨김, 0 수량 유지, B/버튼 mode, 구매/최대/부족, resume check 또는 별도 indicator | C |
| I08 | 전투 우측 상태 패널 | 1963~1967, 2135~2141 | 코인/처치/남은 시간, 아이콘 및 숫자 정렬, tower shaft 경계 | S |
| I09 | 전투 조준/발사/피드백 | 1750~1827, 2142~2145, 2211~2233 | 마우스/Space, touch release, crosshair/default, projectile, particles, 월드 하단 클릭 차단, 타이머 | S/C |
| I10 | 방벽 월드 편집 | 1095~1209, 2156~2210 | build grid, valid/invalid ghost, pointer/forbidden, 설치·회수, 수량/충돌, pointer cancel; ESC resume | C |
| I11 | 트리 헤더 | 876, 2539, 2586~2595 | 결과/준비 제목, 보유 코인, 해금/장착 수, 보기 selector(growth/all/fit/reset), 결과별 상태 | S/C |
| I12 | 트리 본체/성채 root/노드/연결선 | 1846~1861, 2499~2534 | 미발견 숨김, all, 잠김/excluded conceal, available/new, owned, equipped, selected, 구매 가능/poor/max 독립; 40개 데이터 | S/C |
| I13 | 확대/축소/패닝 | 2407~2494, 2721~2728 | zoom +/- 및 wheel, default .8, .6~1.5, pointer capture, threshold 4, reset/fit | S/C |
| I14 | 스킬 상세 | 2381~2400, 2420~2449, 2536~2577 | 노드 선택, 조건, unlock/upgrade/equip/unequip/refund, max/poor/full/blocked, 닫기/Esc, 좌우 배치, locale | C |
| I15 | 하단 장착 슬롯 | 2603~2622 | 6개/해금 threshold, 빈/점유/잠김/선택, click 이동, 방벽 자동 슬롯, slotNotice | S/C |
| I16 | 드래그·교환 피드백 | 2621~2696 | 노드/장착 출발, valid target, ghost, 금색 프레임, 40% alpha, 교체/교환/취소; click 이동 별도 | C |
| I17 | 트리 하단 완료/통계 | 876, 2586~2595, 2742 | 결과 통계, 안내, 전투 시작. locale ko/en/ja/zh/es 선택 경로 | S/C |
| I18 | 일시적 안내·툴팁 | 2119~2130, 2616, 2573~2575, 2833 | native title/aria-label, 조건 미충족, 저장/전체화면 오류 등; 성공 메시지 의도적으로 없음 | C |
| I19 | 스킬트리 직접 진입 | 2848 | ?tree=1 준비 경로; 기본 main. URL 진입은 제품 유지 여부 검토 | C |
| I20 | UI 아이콘 테마 비교 | 892~908, 875~876, 2756, UI_RULES | Willosuna 기본, 기존/Chaicon/Minimalist/1-bit 비교; 역할만 전환, 스킬 그림 불변. 사용자 정책상 비기본 후보 보류 | C/U (디버그 성격, 실제 노출 검사 필요) |
| I21 | 개발자 설정/테스트 | 859, 2698, 2732~2744 | roof/season/scenery/crowd/resume style, unlock preview, undo/clear, win/loss, max/empty/coins, test bridge castleProgressionTest | D (디자인 점수 제외) |
| I22 | 전투 스킬 효과 연결 | 2379~2380, 1866 | applyCombatValues() 빈 함수; 구매 데이터 경로와 실제 게임 효과 구분. 개별 스킬 효과 구현 여부 별도 조사 | P |
| I23 | 배경음악·새로고침 전투 복원 | UI_RULES 메인 메뉴 절 | BGM 미구현, HTML 이어하기 페이지 세션만 | N |
| I24 | 이전 스킨/프로필·HTML 복사본·백업 | index 1876~1885, directory listing | base/기존 테마 정의 및 백업은 런타임 사용 증명 아님. activeHudProfile b 고정; 제거 금지 | U (평가 제외, 별도 reachability) |

## 대상 Godot 발견 화면
| ID | 경로 | 현 상태 |
|---|---|---|
| G01 | scenes/title/title.tscn, scripts/ui/screen.gd | title → main menu; 기존 HTML과 별도 진입 |
| G02 | scenes/menu/menu.tscn | 새 게임/이어하기/설정/종료, 웹 종료 비활성, 저장 손상 안내 |
| G03 | scenes/battle/battle.tscn | placeholder + pause |
| G04 | scenes/skill_tree/skill_tree.tscn | placeholder + pause |
| G05 | scenes/result/result.tscn | 성공/실패 + 메인; 결과 통계 및 다른 경로 없음 |
| G06 | scenes/ui/overlay.tscn, overlay.gd | pause, settings, confirm_new/menu/exit, bus sliders/mutes, apply/cancel/notice |
| G07 | main.gd, screen_router.gd | 화면 prepare/commit/abort, modal stack, focus/processing, init/save error notice |
| G08 | schemas.gd, game_session.gd | v1 save/settings 계약, 진행 및 성장 snapshot; gameplay는 별도 |

README/architecture의 과거 native/headless/web PASS는 기록 확인이며 이번 실행 결과가 아니다. 모든 정적 UI 후보와 source line은 JSON에서 검색 가능. DOM/CSS cascade, 런타임 동적 자산, 실제 접근 가능성, 브라우저/OS 대화상자, animation 순간, target screenshots 미검증. 초기 목록 외 로딩/실패 안내, browser confirm, view reset, direct tree URL, touch 조작, 디버그 및 비교 테마를 발견했다. 최종 누락 없음 선언 불가.

## 과거 별도 실행 증거 (2026-12-04)
기존 프로젝트 루트의 docs/ui-mock-audit.md, docs/ui-g1-review.md, docs/ui-asset-catalog.md, docs/ui-design-system.md 및 .tools/ui-review-update/ui-before-after.html 확인. 11쌍(전투, 메뉴, 설정, 승리, 패배, 트리, 상세, 방벽 수량0, 잠금/재화부족/최대 상세) + Gallery 이미지 1의 목록 확인. 12개 이미지 직접 관찰: I01/I02/I04/I05–I08/I12/I14/I15의 일부 상태가 과거 실제 캡처에 존재. 승패/방벽/잠금 일부는 debug fixture 상태이며 자연 게임플레이 도달 증거가 아님. 기존 코드의 source title/caption과 실제 외형 대조 보완. 최신 실행 도달 확인 상태는 NOT_RUN 유지. Source root의 별도 후보 scripts/ui 등은 기존 작업이며 target에 자동 반입하지 않는다.
