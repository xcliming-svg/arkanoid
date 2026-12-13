# Legion V2.1 — 병목 계측 및 단일 최적화 도입 계획
작성: 2026-12-13. 범위: 진단·설계. 제품 전투 코드 및 렌더러 변경 없음.

## 재현 조건 및 로그
- Godot 4.7.2 stable official, Windows, Ryzen 5 7535HS, AMD Radeon(TM) Graphics, GL Compatibility, 1024×576, 60Hz 모니터, Engine.max_fps=0, 저전력 처리 모드 false, 60Hz 물리 설정, 로컬 atlas 존재.
- 기존 winter stress fixture, seed501, 실제 500/1500 활성 개체, 120틱/120 process_frame 구간, 12프레임 워밍업(전투 미진행). 각 실행은 독립 프로세스. 렌더러 비표시는 Legion CanvasItem만 숨기고 전장·SubViewport·시뮬레이션은 유지. VSync는 시험 프로세스 안에서만 변경; 프로젝트 설정 불변.
- tests/legion_load_runner.gd --native --probe=baseline|vsync-off|hidden|hidden-uncapped|grid-detail. TimedRenderer 및 TimedGrid는 기존 구현의 super 호출만 계측. stdout LEGION_FRAME 각 틱의 원시 JSON, LEGION_PROFILE 집계 mean/P50/P95/P99/max, LEGION_LOAD 기존 인수 결과. 측정 중 파일 I/O 없음. tools/verify_legion.ps1 -Full -Export -Resume에서 정규 성능 게이트와 분리 실행.
- 1차 소스 E8867423941316B292709122AEC063C6308348B29002E069C96BCEFA0F4BF40A, 8×120=960 raw 프레임. build/legion/profile-E8867423-profile-results.json 및 profile-E8867423-profile-*.log로 원본 보존.
- 2차 소스 BB15FEC67C334CBAA7E69475CB2EFEEE816BD404C8E2AC69B2929CF0ABF1FFC1, 9×120=1080 raw 프레임(8대조군 반복+1500 grid-detail). build/legion/profile-results.json 및 profile-*.log. 각 raw 120행/틱1~120, 동해시 스탬프, 진단 marker, 활성수 유지, 마지막 겹침/경계오류0, 표시군 draw_script_count=120, 비표시군0, 수치 유한 확인. Quick 350/350 PASS, foundation/battlefield/V5 회귀 pass. 정규 캠페인/전체 native/Web 새 해시 재인수는 미완료. 이전 ECFF20AF 결과는 baseline-ECFF20AF-*.json 보존.

## 결과: process_frame 사이 P95 ms (실제 화면 표시 간격과 구분)
| 조건 | 500 1차 | 500 2차 | 1500 1차 | 1500 2차 |
|---|---:|---:|---:|---:|
| VSync ON, 표시 |43.644|43.982|66.934|69.976|
| VSync OFF, 표시 |12.455|13.050|35.789|39.218|
| VSync ON, 숨김 |42.605|42.985|63.454|64.201|
| VSync OFF, 숨김 |11.488|12.198|32.125|35.644|

- VSync 모드 변경의 큰 영향이 재현됨. 단, process_frame 간격을 직접 scan-out/Present 대기로 해석할 수 없음. 원인(드라이버/창 합성/엔진 pacing/fixture coroutine)은 미확정. 제품 VSync OFF를 성능 합격으로 대체하지 않음. 실제 main._physics_process 경로와 frame_post_draw, 표시 타이밍을 따로 대조. PresentMon은 Windows ETW 기반의 보조 후보이며 OpenGL/Vulkan 일부 metric 정확도 제한, 설치/실행 아직 안 함.
- 1차 1500 VSync OFF 평균 sim29.434ms, P95 30.772. draw_script 평균3.331/P95 3.652ms, viewport CPU 0.162/0.195ms, GPU0.460/0.656ms, Draw Call 평균6.59/P95 9. viewport setup 및 각 viewport 합계 로그 존재. 이 fixture에선 GPU/Draw Call 주요 병목 아님. P95 차이를 직접 합산하지 않음. 테스트 활성수 순회 평균1.204ms, 로그 sampling0.055ms. 현재 FX/탄막 미포함(공 최대2/적탄0); GPU 측정이 드라이버/동기화 대기 전체를 뜻하지 않음.
- 1차 1500 VSync OFF sim 단계 평균(ms): movement15.984, auras7.918, attack_support2.987, front_sort1.580, status0.870, admission0.004. 이동+오라 약81.2% of sim29.434. 2차 movement17.520, auras8.653, sim32.089; 약81.6%. 두 결과로 병목 재현, 절대 시간 편차 있음.
- grid-detail 1500 VSync OFF: sim31.427ms mean/P95 33.942; movement17.688/19.103; auras8.122/9.009. grid.clip_axis 1648.1회/틱, 제한된 이동498.6회, mean5.966/P95 6.351ms; grid.put 1571.6회, mean2.490/P95 2.872ms; query_centers_in_cells 119.5회, 6150.7 반환 후보/틱(중복 개체 포함), mean1.120/P95 1.281ms. grid.query 0.775회 mean0.0053ms, vacant0.017회 mean0.00009ms. TimedGrid 계측 자체 오버헤드·실행 편차가 있고, method time은 상위 phase에 포함(합산 금지). clip+put 약8.46ms/틱, 나머지 이동 호출/속도/좌표/조건/재편 등 세부 미확정. 오라 조회만 없애도 실제 최대 효과 적용/순회 비용은 남음.

## 기술 선택: 먼저 Incremental Uniform Grid (dense index)
- 기존 64px 점유 격자·정밀 axis sweep의 알고리즘과 반환 계약을 유지하되, Dictionary 기반 cell membership을 연속 메모리 정수 인덱스 기반으로 변경하는 후보를 한 가지 먼저 비교. 범위가 명확한 직사각형 전장, 대부분 32px, 모든 점유 셀 인덱싱, 순차 front-to-back movement 직후 갱신 요구에 부합. 정적 snapshot을 틱에 한 번 rebuild하는 counting-sort grid는 오라 단계엔 가능하지만 현재 이동의 즉시 갱신을 대체하지 못함. 혼합 32~160px와 음수 spawn, 방패, 확장 영역은 명시적으로 처리. cell size는 첫 비교에서 64 유지; 변경은 이후 독립 실험.
- 첫 후보: cell_heads, membership_next/prev/slot 등의 PackedInt32Array, stable UID→slot 변환 및 재사용 free list, 다중 셀 membership, 변동 셀만 insert/remove, 기존 정확한 half-open coverage 및 swept AABB/0.001 분리 유지. 범위 밖 좌표를 누락/clip하지 말고 설정 가능 격자/확장 처리. 첫 실험에서 오라 center index, 전체 EnemyState, 렌더러, 효과/밸런스 및 60Hz 불변. 기존 grid를 reference backend로 유지, 같은 인터페이스. 구현 전후 query/vacant/clip 순서 및 ID 정렬 등 관측 계약을 전수 비교. 성능이 악화되면 미채택.
- 정밀 판정과 분리되는 Broad-phase는 정설. Dynamic AABB tree(Box2D)는 크기 분포/희소도 확장에 좋은 대안이지만 현재 dense rectangular map에서 동적 갱신 비용/구현 복잡도는 별도 확인. 첫 grid 실험 실패 시 비교하며 여러 방식 동시에 적용 금지. 기존 grid 자체가 broad-phase이므로 단순 재도입이 아니라 저장·증분 갱신 비용 검증.
- 후보별 최소 3회, 600 측정 프레임 이상(정식 장시간 QA 별도), 고정 동일 시드/배치/입력/60Hz/해상도/엔진, A/B 또는 ABBA 반복, 동일 전투 hash(UID 위치/HP/shield/barrier, contacts, RNG, 스폰·처치·타격·만료/승패) 및 mixed sizes, negative spawn, shield break, obstacle, knockback, high churn/재사용, 무작위 query 대비 검사. 500/750/1000/1500 및 확장 fixture는 별도(설계 상한 변경하지 않음). PASS는 정확도 무손실, 이전 변동 폭보다 확실한 반복 개선, 메모리/프레임 P95/P99/풀 고갈 보고. 제안 채택 기준 movement p95 >=15% 감소, sim p95 >=5% 감소, 소규모/혼합 크기 회귀 없음(확정 인수 기준 아닌 제안). 목표 달성 안 되면 다음 병목 재계측 후 다음 하나만 변경. grid 성능 개선을 60FPS 보장으로 해석 금지.
- 다음 별도 최적화: 이동 hot-path 상세 프로파일, 오라 종류별 provider 인덱스 및 정확 max 조기종료 A/B, 공·적탄 swept broad-phase는 실제 부하에서 필요 확인 후. 대규모 SoA 재작성, C++ GDExtension, 멀티스레드, MultiMesh는 현재 미채택. 오라·충돌·게임 규칙 및 local art/Web 격리 불변.

## 확장 설계 및 스트레스 매트릭스
- Simulation(고정 60Hz, stable UID, gameplay collision 및 authoritative state) -> Render/FX 표현 데이터 단방향. 기존 Runtime 소유권 유지. 몬스터/공/적탄/공격 판정 효과는 룰 기반, 시각 전용 FX는 collision index에 넣지 않음. 크기/변형/새 병종은 데이터 정의, 고유 행동은 좁은 인터페이스; 기존 순서 보존.
- 렌더링 백엔드는 renderer API와 표현 데이터 분리. 시각 효과는 material/atlas/layer 종류별 batch 가능하도록 설계, GPU/Draw Call 병목이 실측되면 공식 MultiMesh 시험. 피격/방패/예고/HP·순서 보존 및 Web fallback. FX 풀은 생성/해제 지연·메모리 고갈 측정 근거가 있을 때 별도 적용. 시각 FX 표시 품질/개수 조정은 gameplay damage/physics와 분리.
- 확장 시험 프로파일: E(적 수×크기·방패 혼합), B(공/적탄 및 요격), F(시각 FX/텍스처·재질·블렌드·가시 개수), C(스폰/사망 churn), M(혼합 실제 S13~16), Web 실제 브라우저·기기. 제안 부하 목표 수치는 측정 후 확정, 현재 fixture는 이들을 대표하지 않음. 프레임/틱/render draw time·draw count·CPU/GPU·메모리 peak 및 각 단계 시간, FX 생성/사망, 탄 수, 처리 대기, 실제 개체수, 결과 해시를 같은 schema 기록. 렌더링과 gameplay는 상호 독립 측정. 정규 60Hz/60FPS 인수 유지.

## 근거 문헌(2026-12-13 조사)
- Godot CPU profiling: https://docs.godotengine.org/en/stable/tutorials/performance/cpu_optimization.html
- Godot general optimization: https://docs.godotengine.org/en/stable/tutorials/performance/general_optimization.html
- RenderingServer viewport timing: https://docs.godotengine.org/en/stable/classes/class_renderingserver.html
- Godot 2D batching/GPU: https://docs.godotengine.org/en/latest/tutorials/performance/gpu_optimization.html
- Godot packed arrays: https://docs.godotengine.org/en/stable/classes/class_packedvector2array.html
- Spatial partition pattern (Robert Nystrom): https://github.com/munificent/game-programming-patterns/blob/master/book/spatial-partition.markdown
- NVIDIA GPU Gems broad-phase concepts: https://developer.nvidia.com/gpugems/gpugems3/part-v-physics-simulation/chapter-32-broad-phase-collision-detection-cuda
- Box2D dynamic AABB tree: https://box2d.org/documentation/group__tree.html
- Godot community counting-sort grid case (self-reported, not Arkanoid-equivalent): https://forum.godotengine.org/t/thousands-of-2d-enemies-in-plain-gdscript-flat-arrays-a-counting-sort-grid-and-multimesh/146378
- Godot MultiMesh: https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
- PresentMon: https://github.com/GameTechDev/PresentMon (OpenGL timing caveats)

## 2026-12-13 단일 후보 1: dense incremental uniform grid — 미채택
- 제품 기본 Grid, 오라 계산, 렌더러, 전투 규칙 및 프로젝트 설정 불변. scripts/legion/spatial_grid_dense.gd는 실험용 Grid 상속 백엔드로만 구현. 64px 및 half-open coverage, 기존 정확 axis narrow phase, center index 보존. cell heads/linked memberships/UID 슬롯/재사용 free list, 점유 변경분만 갱신, 도메인 밖 등록 시 확장(조회는 도메인 교차). query(sort_ids=true)는 기존 정렬 계약 일치; sort_ids=false는 순서가 아니라 집합만 일치, 실제 제품 body query 호출은 모두 기본 정렬 사용. 비정상적으로 먼 좌표/희소 세계에서 dense domain 면적 증가 위험은 별도 한계.
- tests/legion_grid_ab_runner.gd: contract 11006/11006 PASS(1600 혼합 크기 이동/음수 위치/장애물/방패 축소/erase 및 재등록, 전수 사각형 query oracle, sorted 결과와 unordered membership, center 순서, 얇은 겹침/정확 경계, 1500 high-churn 및 대형 UID, clear). Churn 후 live slot/membership 0, slot_capacity1, membership_capacity9. 테스트가 모든 가능한 입력을 증명하지는 않음.
- 동일 PC/Godot 4.7.2, headless, seed501, 동일 기존 겨울 fixture(공 최대2, 적탄0), 각 600틱(독립 초기화 120틱×5, 연속 600틱 아님). 규모당 reference/dense 각각 3회, 1차 A/B, 2차 B/A, 3차 A/B. 24/24 완료, 14400 측정틱. 각 block 끝 활성 유지/비겹침/경계 PASS. native Variant 직렬화 SHA256(위치/HP/방패/보호막/상태/탄/난수/요청·처치·피해 등 최종 스냅샷), 모든 동일 규모 반복과 백엔드 해시 일치. 틱별 hash 또는 전체 캠페인·탄막/FX 동등성은 미검증.
- 반복 3회 P95 중앙값(ms):

| 활성 수 | 이동 ref | 이동 dense | 이동 개선 | sim ref | sim dense | sim 개선 | sim P99 ref/dense |
|---:|---:|---:|---:|---:|---:|---:|---:|
|500|7.984|7.624|4.51%|15.563|15.222|2.19%|16.076/15.604|
|750|11.808|11.425|3.24%|22.290|21.797|2.21%|23.324/22.340|
|1000|16.097|15.199|5.58%|30.023|28.839|3.94%|31.053/29.596|
|1500|24.167|23.292|3.62%|44.891|44.044|1.89%|46.108/45.224|

- 1500 static memory peak median 39,675,343→39,498,247 bytes (Godot static memory only, not process/GPU memory). dense 1500 fixture 1536 heads, 1500 slots, 3390 live membership/3392 allocated. 기존 15% movement P95 및 5% sim P95 제안 기준 모두 미달. 작은 개선과 성능 목표 미달, 구조 복잡도/확장성 위험 고려하여 제품에 채택하지 않음. 시험 코드와 결과는 유지. 타 솔루션과 병합하지 않음.
- 다음 독립 후보는 기존 reference grid를 그대로 유지한 채 오라 provider의 종류별 공간 검색+정확 max 조기 종료(공격/속도/감소 최대값, 자기 제외, 음수 provider 제외, 같은 시점 계산). provider density/효과 다양성/반경 별 비용을 측정 후 A/B; 기존 all-pairs oracle 및 최종 상태 해시 대조, 실패시 보류. 실제 이동 내부 나머지 비용도 개별 함수로 세분화(알고리즘 변경 전). 현 시점 C++/MultiMesh/전체 SoA 전환 미채택. 이전 분석의 VSync/display pacing 원인 및 실제 탄막/FX/Web 부하는 별도 미완료.
- 최신 시험 소스 D96B79F65FDEF33B438D53619FF5F388EE613752D62240709A4CC0357471BE9C. build/legion/grid-ab-results.json, grid-ab-contract.log 및 grid-ab-*-r*-*.log, 동일 소스 stamp. verify/foundation/battlefield/v5-model/legion-quick PASS, 전체 새 해시 native/Web/정규 캠페인 및 프로파일 재실행은 미완료. 기존 정규 성능 FAIL 유지, Git commit/push/deploy 없음.

## 후속 성능 세션 인계(2026-12-13 13:18)
- 기능 개발 완료 전까지 성능 최적화를 보류한다. docs/ARKANOID_LEGION_SESSION_HANDOFF.md의 세션 B를 참조. 현재 제품 Grid/renderer는 기존 방식이며 dense-grid 실험은 미채택 유지. 기능 수정으로 성능/결정론 기준선이 변경될 수 있으므로 완료된 기능 소스에서 재측정하고, 이전 병목 데이터는 역사적 비교로만 사용한다. 우선 오라 provider 종류별 인덱싱/정확 max 조기 종료를 단독 검증하고 탄막/FX/churn/혼합 부하를 분리한다. 이번 문서 인계 작성은 추가 최적화나 검증 실행이 아니다.


## 2026-12-14 — 구현 감사 이후 계측 상태
- 최종 기능 검증 해시 DD0633DC6BE91BADB40C48CC18C99DEC5FF46A3E1DC3090F310B16CEB72641DD. 위 성능 수치는 과거 해시에서 측정된 것이며 신규 해시 성능 실측이 아니다. 구현 14/14 검사는 FPS 인수와 무관하다. 성능 튜닝/그리드 시험 플래그 제품 채택 없음.
- 기존 500/750/1000/1500 headless/native runner 및 -Performance 경로 유지. `& .\tools\verify_legion.ps1 -Full -Export -Resume -Performance` 향후 실행. 기존 profile raw frame, P95/P99 및 grid/렌더 분해, 동시 개체 통계 보존. 현재 load-results.json은 빈 배열이므로 신규 부하 인수 PASS로 해석 금지.
- verify_legion.ps1은 실행 전 build/legion/archive/<UTC>-<hash prefix>-<GUID>/prior-results에 기존 JSON을 복사하고, 각 재실행 전 로그·스탬프·시간·체크포인트를 분리 보존. run.json에 신규 signature/engine/옵션, next-attempt.json에 실행 인자 기록. 이전 성공/실패 원본은 삭제하지 않는다. 과거 스탬프 없는 파일의 정확한 source identity는 별도 기록에 의존.
- 남은 계측 검증: 신규 해시 4부하 실측, Web 실제 부하, 메모리/CPU/GPU/동시 공·적탄/혼합 전투 및 churn 시험의 일관된 비교 schema. 기존 Native 측정 원본은 유지하였으나 이번 요청의 계측 기능 전수 정상 작동은 아직 확인하지 못했다. 성능 목표 완화 없음. 향후 동일 해시·seed·엔진·VSync·해상도·fixture·실행 인자끼리 비교. 현재 성능 측정 NOT_RUN.
