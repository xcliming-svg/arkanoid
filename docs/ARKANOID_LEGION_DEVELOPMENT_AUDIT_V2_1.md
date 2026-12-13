# V2.1 개발 우선 재감사 — 2026-12-14

원본 134개 ID와 인수 기준을 보존한다. 현재 사용자 지시(게임 실행 금지, 개발 우선, 밸런스/성능 보류)에 맞춰 구현 작업과 실행 증거를 분리한다. 아래는 기존 체크리스트와 실제 변경 소스에 근거한 코드 반영 집계이며 전체 게임 인수율이 아니다. 기존 코드 항목은 이전 증거/코드 연결을 근거로 분류하며 이번 전체 실행 PASS가 아니다.

- 전체 134개 = 개발·결정 N=111 + 실행·인수 보류 21 + 밸런스/성능 실측 보류 2.
- N = 기존 코드 M=90 + 수정/잔여 Z=21.
- 최초 재감사 Z=21: 수정 반영 16 + 미해결/부분 해결 5. 최신 사용자 결정 후 Z=21: 수정/정책 승인 반영 20 + Web 실제 출력/배포 확인 1. 20개 중 L4-25/26은 새 시간표 구현 완료이나 실제 입장 목표 미검증. N=111 중 코드·정책 반영 110이며 인수 완료율 아님.
- Git 기준: ca5c4bb...3a8903d, 2커밋, 68파일, +14374/-42. 원본 패치와 비교 목록 docs/legion-664541d.diff, docs/legion-3a8903d.diff, docs/ARKANOID_LEGION_COMMIT_DIFF_V2_1.md.
- 원본 표 비교: docs/ARKANOID_LEGION_STATIC_AUDIT_V2_1.json, 49 병종/행동, 16 ST, 80구간, 36 성장행, 39 V5 정의 및 수치, 53 관계, 오류 0. 91533명(강화3361), 950시점, 9420초. 승인된 S16 시간표 변경만 예외; 이전 원본 표와 승인 변경서의 교차 대조 오류 0.

| ID | 기존 인수 조건 | 이전 상태 | 개발 분류 | 근거/잔여 |
|---|---|---|---|---|
| L1-01 | 49종 기본 데이터와 원문 일치 | [x] P | 기존 코드 | design-source: enemyRows49 |
| L1-02 | 49종 행동별 확정 수치와 원문 일치 | [x] P | 기존 코드 | design-source: actionRows49; 미확정 돌격 시간 별도 |
| L1-03 | 16 ST 시간·계수·계절·권장 성장·수량 일치 | [x] P | 기존 코드 | design-source: stageRows16 |
| L1-04 | 80구간 순서·시간·간격·진형·병력 기호·수량 일치 | [x] P | 기존 코드 | design-source: segmentRows80 |
| L1-05 | 950시점 및 91533명·강화3361명 합계 | [x] P | 기존 코드 | quick: independent schedule totals |
| L1-06 | 일회/반복 4종 분리, S16 900명/26명 일회, 900초 신규 요청 없음 | [x] P | 기존 코드 | quick: S16 180s/720s; stage expanded schedule |
| L1-07 | 구간 시작 경계 ±1틱 및 다중 시각 처리·중복 방지 | [x] P | 기존 코드 | quick: ST boundary, expanded schedule, no duplicate/end event |
| L1-08 | ID·크기·행동 필드·수치·구간 오류 거절 | [x] P | 기존 코드 | quick: reject invalid species 7종, zero HP, timing gap; catalog |
| L1-09 | T0~T7 36행 원문 성장표 및 테스트 전용 분리 | [x] P | 기존 코드 | design-source: tierRows36; pack-isolation |
| L1-10 | JSON 제품 PCK 로드/실행 및 테스트 코드 격리 | [x] P | 기존 코드 | summary: web-export, pack-isolation |
| L2-01 | LICENSE 및 원본 224×224/49셀·개별 PNG 픽셀 검증 | [x] P | 수정 반영 | 원본 PNG/라이선스 복사, 바이트 동일 확인 |
| L2-02 | 좌표 범위·중복·알파·로컬 시트 경로 검증 | [x] P | 수정 반영 | 49셀 좌표 유지, 제품 경로 우선 |
| L2-03 | 49종 ID/이름과 실제 외형 매핑 확정 | [ ] B | 정책 승인 | 사용자 keep: 기존 행 우선 매핑 확정. 제작사 공식 명명 확인을 뜻하지 않음. |
| L2-04 | 로컬 실제 아틀라스 우선 렌더 | [x] P | 수정 반영 | assets/legion 원본 우선 로드 |
| L2-05 | 49종 각각 크기/방패/피격/강화/예고 표시 실제 캡처 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L2-06 | 로컬 미포함 및 fallback 경고와 실행 | [x] P | 수정 반영 | 에셋 부재 시 경고와 fallback 유지 |
| L2-07 | 공개 Web 원본 그래픽 표시 | [ ] B | 실행·배포 미확인 | 사용자 게임 사용/매핑 승인, 로컬 export 포함 경로 연결. 실제 export/표시 및 공개 배포 없음; 원본 Git 제외 유지. |
| L3-01 | 계절별 기존 battlefield 단일 원천·stop/launch 파생 | [x] P | 기존 코드 | battlefield runner; quick season launch geometry |
| L3-02 | 4계절×14크기 조합 하단 경계 및 방패 돌출 | [x] P | 기존 코드 | quick season size shield stop; battlefield |
| L3-03 | 실제 월드 좌표와 렌더 투영 왕복 | [x] P | 기존 코드 | battlefield 1557; 이전 audit |
| L3-04 | 세션 stage/world/runtime 소유, 중복 시작 방지 | [x] P | 기존 코드 | lifecycle94 |
| L3-05 | S01 03:00~S16 15:00 정확한 초기 시간 | [x] P | 기존 코드 | lifecycle clock resets; quick S01/S16 first timer |
| L3-06 | 고정 60Hz 단일 전투 owner 및 요청→발사 순서 | [x] P | 기존 코드 | quick due troops admitted before automatic fire; lifecycle |
| L3-07 | D 직전 유효 피해·D 시각 이후 피해 및 입장 차단 | [x] P | 기존 코드 | quick deadline/periodic tests; lifecycle cleanup |
| L3-08 | HP0 패배와 시간 승리, 중복 결과 방지 | [x] P | 기존 코드 | lifecycle single automatic result; quick |
| L3-09 | S01~15 다음 ST/동일 ST 재시도/S16 최종 결과 연결 | [x] P | 기존 코드 | lifecycle94; forced deadline fixture, 자연 완주 별도 |
| L3-10 | 계절 전환 3곳의 월드 선택·UI 좌표 기본 계약 | [x] P | 기존 코드 | lifecycle world selection; battlefield |
| L3-11 | 모달/트리에서 전투 동결·복귀 및 전투 인스턴스 유지 | [x] P | 기존 코드 | lifecycle pause/return; 기존 V5 tests |
| L3-12 | 재시도 시 전투 상태 초기화 및 성장 보존 | [x] P | 기존 코드 | lifecycle retry |
| L3-13 | V1 저장 스키마 유지 및 캠페인 상태 비변경 | [x] P | 기존 코드 | lifecycle campaign does not mutate V1; foundation |
| L3-14 | PC 별도 프로세스 저장 복원·포커스 회귀 최신 소스 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L3-15 | 853×480 실제 touch aim 및 HUD 제외 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L3-16 | 실제 16 ST 전투 화면 연속 관찰 및 플레이 경로 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L4-01 | 요청 키와 시각 보존, 강화 일회 우선 예약 | [x] P | 기존 코드 | quick schedule/spawn; source |
| L4-02 | 예약 수량·입장·만료·미도래 분리 및 상한 미초과 | [x] P | 기존 코드 | quick entry drain/row admission; campaign checkpoint parity |
| L4-03 | 실제 크기·방패 포함 공간 격자 비겹침·경계 이동 | [x] P | 기존 코드 | quick moving formation nine packets; geometry |
| L4-04 | M 동종 연속 블록 및 봄 48% 폭 | [x] P | 기존 코드 | quick formation contract M |
| L4-05 | W 넓은 초기 행 배치 | [x] P | 기존 코드 | quick formation contract W |
| L4-06 | W 실제 구간별 1~3열·좌중우 압박 유지 | [ ] I | 기존 코드 | W 실제 짧은 마지막 행의 여유 폭을 기존 좌우 전개 폭에 분산; 수량/크기/시간 불변. 실행 대기. |
| L4-07 | V 중앙 선두 초기 오프셋 | [x] P | 기존 코드 | quick formation contract V |
| L4-08 | V 중앙 선두 및 진격 중 쐐기 형태 유지 | [ ] I | 기존 코드 | 실제 행 중앙 선두의 front edge/원본 V 오프셋 기준 날개 진격 제한, 교전 후 해제. 실행 대기. |
| L4-09 | L 방패/보호막 우선 전열 | [x] P | 수정 반영 | S10/12 실존 중장 전열 분리 |
| L4-10 | L 실제 이동 중 방패 앞·후방 엄호 유지 | [ ] I | 수정 반영 | S10/12 역할 행 분리와 기존 이동 제약 연동 |
| L4-11 | R 방어→근접→원거리/지원 정렬 | [x] P | 수정 반영 | S10 탐식귀 중열, S15 ID22 전열 |
| L4-12 | R 실제 전열 사망 후 후열 엄호·전진 | [ ] I | 수정 반영 | 수정된 역할 행과 기존 전열 손실/이동 연동 |
| L4-13 | H 방어 전열·측면 보병·중앙 후방 지원 실제 전술 | [ ] I | 수정 반영 | S08/10/12/16 지정 중장 전열, H 전열·지원 중앙 배치 |
| L4-14 | G 초기 65% 폭·12px 간격 | [x] P | 기존 코드 | quick formation contract G |
| L4-15 | G 실제 이동 중 분산 간격 유지 | [ ] I | 기존 코드 | G 스폰/이동의 동일 패킷 12px 실제 간격 제약, 겹침 검사와 BROKEN 개별 이동 유지. 실행 대기. |
| L4-16 | X 중앙 유지군·양측 기동군과 S15 거미 분류 | [x] P | 기존 코드 | LEGION_S15_X 137/137, 23+23+91 |
| L4-17 | S15 X 실제 양측 교차 경로, 비겹침·정지선 | [x] P | 기존 코드 | LEGION_X_CROSS 46/46, safe true; 격리 60초 |
| L4-18 | 나머지 X 구간 및 혼합군단 교차·공격 | [ ] I | 기존 코드 | S11 ID36 실제 X 교차군 분류, 혼합 크기 패킷 공통 횡단 깊이, 실제 반쪽 폭 분할. 이전 S15 46/46은 변경 전 증거; 최신 실행 대기. |
| L4-19 | Z 방어 이중 전열·강화 측면·독립 강화군 초기 분류 | [x] P | 수정 반영 | HP 임계값 대신 지정 중장 분류, 강화 측면 유지 |
| L4-20 | Z 공성 실제 후열 보호/측면 진격·독립 강화군 공격 | [ ] I | 수정 반영 | 수정된 역할 분류와 기존 Z 전술 연동 |
| L4-21 | QUEUED→ADVANCE→ENGAGE 기본 전이 | [x] P | 기존 코드 | quick actual movement and attack; group checks |
| L4-22 | 전열 손실 추적, 50%/전체 전열 붕괴 우선 | [x] P | 기존 코드 | quick Z first/second row and pending front |
| L4-23 | REFORM에서 빈 열 재배정·지원 앞 방패 유지·완료 상태 복귀 | [ ] I | 기존 코드 | 이전 E5BC306B quick LEGION_REFORM_COMPLETE assigned/finished/safe=true, support_x=cover_x=548. 변경 후 신규 역할 이동 연동 재검증 대기. |
| L4-24 | 사망/전멸/종료 인덱스·예약 정리 | [x] P | 기존 코드 | quick cleanup; lifecycle |
| L4-25 | S16 마지막 190명 실제 900초 전 입장 | [ ] O | 수정 반영·입장 미검증 | 사용자 reschedule: 896→743초, 157초 여유. 수량/속도/종료 유지. 실제 입장 성공 미확인. |
| L4-26 | S16 일반 일회900명·강화 일회26명 포함 전체 실제 입장 | [ ] O | 수정 반영·입장 미검증 | 150초 900명, 600초 강화26명, 전체 82시점 앞당김. 전체 실제 입장 미확인. |
| L4-27 | 나머지 S01~15 전 구간 실제 입장 및 누락 사유 | [ ] I | 기존 코드 | 전 ST 공통 실제 열 기준 후열 이동 개선 및 entry_accounting(예약+실제 대기+확정 누락), 이벤트별 종료 대기열 위치·차단 사유, 일반/강화별 입장 전 사망·화면 밖 만료 반영. 기존 S01 증거 외 최신 전 구간 실제 입장 확인 대기. |
| L5-01 | 기본×ST×크기×강화 HP·피해·속도 공식 | [x] P | 기존 코드 | quick species/geometry; source formula |
| L5-02 | 저항 0.7 단회 및 면역 없음 | [x] P | 기존 코드 | quick species 49 resistance |
| L5-03 | 돌격 10/13/23/43 실제 예고/가속 | [x] P | 수정 반영 | ID13 발광·ID23 붉은 예고 표시 연결 |
| L5-04 | 회피 15/17/29/35 및 24 HP50% 가속 | [x] P | 기존 코드 | quick species_tick 49 |
| L5-05 | 방패14/20/30/45 방향별 피해 및 보호막21/22/32/36 비율 | [x] P | 기존 코드 | quick species + geometry/contact |
| L5-06 | 26 자기 회복, 27/40 회복, 39 부여 | [x] P | 기존 코드 | quick species_tick + species |
| L5-07 | 33/34/42/46 국소 오라 비중첩·범위·사망 | [x] P | 기존 코드 | quick grid aura, support phase |
| L5-08 | 원거리 9종 실제 접근→예고→탄→성벽 피해 | [x] P | 수정 반영 | 원거리 적탄 species 전달 및 19/22/44 표시 구분 |
| L5-09 | 49종 각각 정상 틱의 최소 1회 행동 | [x] P | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L5-10 | 49종 실제 normal/enhanced/허용 크기별 조합 행동·지원 상호작용 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L6-01 | 동기 adapter와 요청 ID 중복·시작/종료/잘못된 입력 원자 거부 | [x] P | 기존 코드 | quick world input/event contract |
| L6-02 | 발사 중심·원형 실제 겹침·거대공 크기 유지·상향 방향 | [x] P | 기존 코드 | quick circular launch/skill aim/upgrade |
| L6-03 | 기본포 실제 자동발사·count 및 보조포2/4 독립 발사 | [x] P | 기존 코드 | quick cannon and model |
| L6-04 | 보조포/보호막 실제 Native 표시 | [x] P | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L6-05 | 스윕 충돌, 이동 적탄 상대속도, 남은 시간 처리 | [x] P | 기존 코드 | quick contact/dense/corner/projectile lifetime |
| L6-06 | 요격-성벽 동시 도달·사망 중복·관통 접촉해제 | [x] P | 기존 코드 | quick dense/corner/contact |
| L6-07 | 물리 사건 event_id/ball_id/generation 효과 중복 방지 | [x] P | 기존 코드 | quick same event direct/explosion/children; split regression |
| L6-08 | crit 실제 발사와 계수 연결 | [x] P | 기존 코드 | quick V5 actual cast crit; model |
| L6-09 | size 실제 발사와 거대공 강화 | [x] P | 기존 코드 | quick actual cast size, upgrade |
| L6-10 | knock 실제 넉백 | [x] P | 기존 코드 | quick actual cast knock; _skills effect |
| L6-11 | frag 실제 파편 생성 및 관통 | [x] P | 기존 코드 | quick actual cast frag; event/child tests |
| L6-12 | fire 직접 피해·화상 갱신/틱 | [x] P | 기존 코드 | quick fire coeff, burn refresh/time |
| L6-13 | split 1회/세대 제한·자식 생성 | [x] P | 기존 코드 | quick actual cast split; upgrade world split |
| L6-14 | bomb 충돌/반사 폭발 및 중복 방지 | [x] P | 기존 코드 | quick same event explosion; actual cast |
| L6-15 | pierce 실제 접촉 단위 차감 | [x] P | 기존 코드 | quick continuous overlap; upgrade pierce |
| L6-16 | ice 둔화 강한 효과 유지 | [x] P | 기존 코드 | quick actual cast ice; timed effect |
| L6-17 | frost 장판 범위·갱신 | [x] P | 기존 코드 | quick frost field/stronger |
| L6-18 | firefrag 자식 피해·화상 | [x] P | 기존 코드 | quick fire fragment count/scales |
| L6-19 | field 장판 범위·주기·만료 | [x] P | 기존 코드 | quick area cadence/visible body |
| L6-20 | chainbomb 시간 기반 실제 위치 폭발 | [x] P | 기존 코드 | quick chainbomb scheduled position/deadline |
| L6-21 | icicle 자식·속도·관통/크기/수명 | [x] P | 기존 코드 | quick actual cast icicle and child checks |
| L6-22 | shield 흡수량·활성 반사폭·소진/만료 | [x] P | 기존 코드 | quick actual shield/trajectory; 16% span |
| L6-23 | wallUnlock 성장3초·점유·수명 및 반사 | [x] P | 기존 코드 | quick actual wall reserves area, expiry; actual cast |
| L6-24 | blockade 통과한 적 제외·frontstop 적 이동만 중단 | [x] P | 수정 반영 | 월드 차단선 계약 및 시전 시 이미 통과한 UID 고정 제외 |
| L6-25 | 성벽 방어→흡수→HP, 자동수리/긴급복구 모델 | [x] P | 기존 코드 | V5 model; quick actual damage |
| L6-26 | 전투 강화 실제 효과 및 기본 세션 저장 불변 | [x] P | 기존 코드 | quick upgrade world, model; lifecycle |
| L6-27 | 18개 액티브 모든 유효 추가랭크·조합 실제 월드·화면 전수 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L6-28 | 일반 하단 반사 및 기타 미확정 제품 정책 승인 | [ ] B | 정책 승인 | U01 일반 하단 반사 제거 유지, U02~U17 keep 승인, U18 시간표 reschedule 및 나머지 설정 유지 승인. |
| V5-01 | 39개 노드 ID/유형/좌표·42 AND+11 OR | [x] P | 기존 코드 | design-source v5NodeRows39/edges53 |
| V5-02 | 39개 기본/성장/최대/추가/CD 원문 일치 | [x] P | 기존 코드 | design-source v5NumericRows39 |
| V5-03 | 해금 라운드 및 화염/폭탄/빙결 동시 습득 | [x] P | 기존 코드 | v5-model PASS |
| V5-04 | 구매·환불·선행·대체 주인·stale/중복 거절 | [x] P | 기존 코드 | v5-model PASS |
| V5-05 | 장착·슬롯 4/5,7/8,10/11,13/14·중복·상한·전투 강화 | [x] P | 기존 코드 | v5-model PASS |
| V5-06 | 쿨타임·멈춤·복귀·종료/거절 무소비 모델 | [x] P | 기존 코드 | v5-model PASS |
| V5-07 | 실제 Native V5 노드·구매·환불·장착·슬롯 입력 최신 회귀 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| V5-08 | 그래프 선/노드·상세/줌·팬·포커스 최신 화면 전수 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| V5-09 | 853×480/1024×768/1280×720/1920×1080/2048×1152 실제 화면 육안 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| V5-10 | 기존 테마·번역·자산·V1 모델 회귀 | [x] P | 기존 코드 | verify/foundation/v5-model PASS; 플랫폼 별도 |
| V5-11 | Chromium 데스크톱 실제 조작 및 IndexedDB 최신 소스 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| V5-12 | Chromium 모바일 touch 구매/노드/상세/복귀 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| V5-13 | 모바일 Web 전장 터치 조준·스킬·일시정지·재시도 실제 경로 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L7-01 | 고정 엔진·시드·입력·해시 및 실패 재개/기록 | [x] P | 기존 코드 | verify archive/signature; checkpoint |
| L7-02 | strict/staged S01 전체/재개 결정론 비교 | [x] P | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L7-03 | P0~P3·T0~T7 성장과 738 사례 실행 경로 | [x] P | 기존 코드 | 기존 verify -Acceptance; 정식 실행 별도 |
| L7-04 | 구간별 요청·입장·미입장·피크·HP·첫 타격·무기 피해·요격 | [x] P | 기존 코드 | campaign result and LEGION_TRACE |
| L7-05 | 병종 normal/enhanced 요청·입장·대기·실제 피해·사망/종료 생존시간 | [x] P | 기존 코드 | quick LEGION_MEASUREMENT |
| L7-06 | 병종별 공격·성벽 도달·적탄·요격 및 스킬 반사/요격 계측 연결 | [x] P | 기존 코드 | quick enhanced attack and actual castle attribution; runtime hooks |
| L7-07 | 상세 계측: 강화 이벤트 키·종료 미입장 사유별·지원별·스킬별 전체 집계 검증 | [ ] I | 기존 코드 | 원본 event key별 요청/배치/입장/사망/종료·차단 관측, 지원/오라 실제 계측과 LEGION_EVENT_REPORT 출력. 실행 대기. |
| L7-08 | 스킬별 시전 성공률·접촉/반사/파생/유효 피해 상세 전체 실측 검증 | [ ] I | 기존 코드 | 모델 시전 결과 직접 기록(러너 중복 제거), world 수락/거절, skill_family 파생/접촉/반사/요격/피해/장판/폭발/화상 집계와 LEGION_METRIC_TOTALS 출력. 실행 대기. |
| L7-09 | 성벽 흡수·방어·실제 피해·복구 원시 이벤트 합계 교차 확인 | [ ] I | 기존 코드 | Phase6Model 선택적 실제 피해 report(종료 초기화 전), 방어/흡수/HP/초과/긴급 복구/자동수리 계측. 실행 대기. |
| L7-10 | 500/750/1000/1500 실제 활성 부하 runner 및 CPU/프레임 측정 기존 연결 | [x] P | 기존 코드 | 기존 load runner 및 보존된 측정 |
| L7-11 | Web 실제 부하 FPS/P95/P99·메모리·GPU/CPU·큐/탄 동시 계측 기능 | [ ] I | 기존 코드 | 독립 Web fixture/내보내기/Chromium rAF·엔진 프레임/시뮬레이션·CPU/GPU·메모리·활성/큐/탄 raw JSON 계측 구현. tools/legion_web_load.ps1/.mjs, tests/legion_web_load.gd; -Performance -Export 연결. GPU 미지원 null; 실제 실행 0회. |
| L7-12 | 738전 정식 인수 및 밸런스 목표 판단 | [ ] D | 범위 보류 | 밸런스/성능 실측 및 튜닝 제외 |
| L7-13 | 부하 실측 500/750/1000/1500 및 성능 튜닝 | [ ] D | 범위 보류 | 밸런스/성능 실측 및 튜닝 제외 |
| L8-01 | Godot 4.7.2 import/기동 marker 및 quick/기반/V5/lifecycle 통과 | [x] P | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L8-02 | 현재 Web export 및 PCK 격리 | [x] P | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L8-03 | 최신 Native V5·Foundation 전체 통과 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L8-04 | 최신 Web QA 및 브라우저 콘솔 무오류 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L8-05 | 이전 실패 로그 및 소스별 아카이브 유지 | [x] P | 기존 코드 | build/legion/archive |
| L8-06 | 원문 미확정 시험값 제품 적용 현황·결정서 완료 | [x] P | 수정 반영 | U01 사용자 정책, U10 월드 정의, U13 에셋 상태 갱신 |
| L8-07 | README/architecture 실제 변경 및 재실행 경로 최신화 | [x] P | 수정 반영 | README/architecture/에셋 문서 및 진단 기본값 갱신 |
| L8-08 | 최종 diff/status/UID/import/작업 전 사용자 변경 보호 검토 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L8-09 | 기능 범위의 인수 증거 최종 집계 및 미완료 0 확인 | [ ] O | 실행·인수 보류 | 현재 사용자 지시로 실행하지 않음; 과거 증거 별도 보존 |
| L8-10 | 커밋·푸시·배포 금지 준수 | [x] P | 기존 코드 | 작업 중 uncommitted 유지 |

## 미해결 조건

최신 사용자 결정으로 L2-03/L6-28 정책 차단 해소, L4-25/26 요청 시각 재설계 및 제품 연결 완료. S16 실제 전량 입장은 미검증(기존 실패 기록 보존); L2-07 실제 Web 표시/공개 배포 미확인. 승인 시간표와 D 종료 및 미입장 계측 유지. 구체 요청 시각은 개발 구현 선택이며 새 밸런스 실측값 아님. 게임·엔진·import/export·브라우저·자동 전투·성능 시험 실행 없음. 승인 명세: ARKANOID_LEGION_APPROVED_SCHEDULE_V2_1.md.

## 2026-12-14 — 승인된 기능 전용 통합 실행 및 수정 루프

명령: `& .\tools\verify_legion.ps1 -Full -Export -Resume -DevTarget Implementation -BudgetSeconds 105`. Godot 4.7.2.stable.official.ed1daf0bf. 최종 source 4B6B28F7E676837D8AE6A36413E3EBEF29CC7147AE26E4E3E764CC02BA6E5D7B. build/legion/summary.json: implementation_checks_pass=true, 14/14 그룹 통과, failed/missing/not_run 목록 없음. 승인된 동일 명령의 재개 사용으로 완료.

초기 legion-quick 638개 중 3 실패: 원본과 import 픽셀 불일치(process/fix_alpha_border=true → false, 원본 PNG 그대로), Z 이동/두 전열 입장 실패는 이전 스폰 736초 fixture가 개정 시간표에서 0개 요청을 가져온 오류(두 번째 반복 613초로 변경). 수정 후 640/640 PASS. Native 작은 화면 touch는 제품 Main/ScreenHost와 달리 QA Gallery의 부모 Control이 입력을 소비한 문제(mouse_filter IGNORE 일치) 수정 후 실제 touch aim·HUD 제외 PASS. 이전 Native 구매/중복 클릭/복원 실패는 최신 실행에서 재현되지 않음. 마지막 source에서 foundation 91/91, battlefield 1557/1557, V5 model 1510/1510, legion 640/640, lifecycle 94/94, native V5 2226/2226, native foundation 30/30, Web QA 66/66, import/boot, data, Web export, pack-isolation, strict/staged checkpoint parity 모두 PASS. Web 원본 atlas 로딩 및 브라우저 오류 없음.

범위 구분: 정식 738전, 밸런스·성능 실측, S16 마지막/전체 실제 입장(L4-25/26), S01~15 자연 캠페인 전체 입장, 모든 성장·크기·스킬 조합 및 전체 육안 관찰은 이번 implementation-only 그룹 통과와 별개. summary entry_acceptance_scope=deferred, acceptance/performance=not executed. 공개 배포·커밋·푸시 없음. 체크리스트는 개별 근거가 충분한 항목만 P로 변경; 나머지 부분 범위 유지.

L2-07 로컬 Web 실제 원본 그래픽 로딩 확인으로 기존 개발/결정 111개 모두 코드·정책 반영 및 이 범위의 Web 확인 완료. 공개 배포는 범위 밖이며 L4-25/26 실제 입장 목표는 미검증. 134개 전체 인수 완료를 의미하지 않는다.
