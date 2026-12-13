# 군단/V5 요구사항 실행 체크리스트 (단일 기준 목록)

기준: 원본 V2.1 설계·개발 L1~L8 및 V5 구현·개발 명세, 사용자 범위. 2026-12-14. 이전 감사표는 이력으로 보존한다. 이 목록은 원본 요구를 기능별 인수 가능한 단위로 분해한 실행 작업표이며 테스트 건수를 분모로 쓰지 않는다. 49종·80구간·39개 노드처럼 이미 전수 원본 대조한 집합은 한 계약으로 묶고, 서로 다른 기능은 분리했다. 추가로 발견하는 원문 누락은 신규 ID로 추가하고 변경 사유 기록. 기존 ID/분모를 줄이거나 실패를 삭제하지 않는다.

P=증거 범위 완료, I=제품 코드 반영·검증 대기(완료 아님), O=미완료(부분·실패·미실행 포함), B=외부 결정 차단, D=기존 사용자 제외/보류(계측 구현과 실제 튜닝 분리). P는 해당 행의 좁은 계약만 의미한다. 기존 성공 자료와 최신 실행 결과 구분. 최종 현재 소스 회귀 행은 별도이며 실패하면 관련 P를 재개한다. 100%는 in-scope 132개 P일 때만 선언. B는 미완료로 남긴다. D 제외 범위는 사용자 재결정 시 분모에 포함한다.

초기 집계: 전체 134, 완료 95, 미완료 34, 차단 3, 보류 2. 범위 내 완료 95/132 (72.0%). 전체 기획 충족률로 일반화하지 않는다.

마지막 실행 E5BC306BE1EF7DD3E1EA1815DFAE91CFE34E87D4CE7282207171158028CCEDEE (이번 개발 전): quick636/636, lifecycle94, design-source/코어/Web export/PCK/strict·staged parity PASS. Native V5/Native Foundation 실패, Web QA NOT_RUN. 현재 변경 후 실행하지 않았으며 이전 성공을 새 소스의 통과로 인정하지 않는다.

현재 개발 상태: 전체 134, P 97, I 14, O 18, B 3, D 2. I는 실행 전 코드 반영이다. O 18개 중 L4-25/26 두 건은 미해결 입장 목표, 나머지 16건은 최신 실제 실행·화면·최종 diff/인수 중심. 기획 전체 최종 인수율과 구별한다.

## 실행 규칙
- 사용자 최신 지시: 구현 우선. O 중 제품 기능 누락을 먼저 수정하고 I로 표시; 검증 전용 항목은 보류하고 전체 회귀·테스트 추가·캡처 반복을 하지 않는다. B는 독립 작업을 막지 않되 완료 체크하지 않음.
- 제품 파일 변경 시 해당 ID에 I 및 변경 내용을 기록한다. 검증 단계에서 실제 실행/결과/로그를 확인한 후에만 P 판정. 신규 기능과 회귀 증거 분리. 동일 입력 반복 실행은 실패 원인 확인 또는 실제 변경 이후에만 한다. 원본 수치/시간표/V1/기존 사용자 변경 보존.
- 전체 명령은 모든 개발 작업 후 사용자의 검증 지시에 따라 실행. 기존 자료 아카이브 유지. 일반 하단 반사 등 미확정 정책/라이선스 승인 없이 확정하지 않음. 커밋·푸시·배포 금지.

| ID | 상태 | 원문 근거 | 완료 조건(작업) | 근거/남은 작업 |
|---|---|---|---|---|
| L1-01 | [x] P | V2.1 개발 §2 / 설계 §5–8 | 49종 기본 데이터와 원문 일치 | design-source: enemyRows49 |
| L1-02 | [x] P | V2.1 개발 §2 / 설계 §5–8 | 49종 행동별 확정 수치와 원문 일치 | design-source: actionRows49; 미확정 돌격 시간 별도 |
| L1-03 | [x] P | V2.1 개발 §2 / 설계 §5–8 | 16 ST 시간·계수·계절·권장 성장·수량 일치 | design-source: stageRows16 |
| L1-04 | [x] P | V2.1 개발 §2 / 설계 §5–8 | 80구간 순서·시간·간격·진형·병력 기호·수량 일치 | design-source: segmentRows80 |
| L1-05 | [x] P | V2.1 개발 §2 / 설계 §5–8 | 950시점 및 91533명·강화3361명 합계 | quick: independent schedule totals |
| L1-06 | [x] P | V2.1 개발 §2 / 설계 §5–8 | 일회/반복 4종 분리, S16 900명/26명 일회, 900초 신규 요청 없음 | quick: S16 180s/720s; stage expanded schedule |
| L1-07 | [x] P | V2.1 개발 §2 / 설계 §5–8 | 구간 시작 경계 ±1틱 및 다중 시각 처리·중복 방지 | quick: ST boundary, expanded schedule, no duplicate/end event |
| L1-08 | [x] P | V2.1 개발 §2 / 설계 §5–8 | ID·크기·행동 필드·수치·구간 오류 거절 | quick: reject invalid species 7종, zero HP, timing gap; catalog |
| L1-09 | [x] P | V2.1 개발 §2 / 설계 §5–8 | T0~T7 36행 원문 성장표 및 테스트 전용 분리 | design-source: tierRows36; pack-isolation |
| L1-10 | [x] P | V2.1 개발 §2 / 설계 §5–8 | JSON 제품 PCK 로드/실행 및 테스트 코드 격리 | summary: web-export, pack-isolation |
| L2-01 | [x] P | V2.1 개발 §3 | LICENSE 및 원본 224×224/49셀·개별 PNG 픽셀 검증 | quick: local atlas; 이전 audit 원본 픽셀 비교 |
| L2-02 | [x] P | V2.1 개발 §3 | 좌표 범위·중복·알파·로컬 시트 경로 검증 | quick: atlas checks |
| L2-03 | [ ] B | V2.1 개발 §3 | 49종 ID/이름과 실제 외형 매핑 확정 | 권위 있는 이름-좌표 자료 또는 사용자 승인 필요 |
| L2-04 | [x] P | V2.1 개발 §3 | 로컬 실제 아틀라스 우선 렌더 | 이전 Native legion_aux_shield_active.png 직접 확인 |
| L2-05 | [ ] O | V2.1 개발 §3 | 49종 각각 크기/방패/피격/강화/예고 표시 실제 캡처 | 49종 일괄 화면 대조 미완 |
| L2-06 | [x] P | V2.1 개발 §3 | 로컬 미포함 및 fallback 경고와 실행 | pack-isolation; 이전 Web fallback log |
| L2-07 | [ ] B | V2.1 개발 §3 | 공개 Web 원본 그래픽 표시 | 라이선스/추출 허용 및 매핑 승인 필요; 공개 PCK 제외 유지 |
| L3-01 | [x] P | V2.1 개발 §4 / 설계 §3 | 계절별 기존 battlefield 단일 원천·stop/launch 파생 | battlefield runner; quick season launch geometry |
| L3-02 | [x] P | V2.1 개발 §4 / 설계 §3 | 4계절×14크기 조합 하단 경계 및 방패 돌출 | quick season size shield stop; battlefield |
| L3-03 | [x] P | V2.1 개발 §4 / 설계 §3 | 실제 월드 좌표와 렌더 투영 왕복 | battlefield 1557; 이전 audit |
| L3-04 | [x] P | V2.1 개발 §4 / 설계 §3 | 세션 stage/world/runtime 소유, 중복 시작 방지 | lifecycle94 |
| L3-05 | [x] P | V2.1 개발 §4 / 설계 §3 | S01 03:00~S16 15:00 정확한 초기 시간 | lifecycle clock resets; quick S01/S16 first timer |
| L3-06 | [x] P | V2.1 개발 §4 / 설계 §3 | 고정 60Hz 단일 전투 owner 및 요청→발사 순서 | quick due troops admitted before automatic fire; lifecycle |
| L3-07 | [x] P | V2.1 개발 §4 / 설계 §3 | D 직전 유효 피해·D 시각 이후 피해 및 입장 차단 | quick deadline/periodic tests; lifecycle cleanup |
| L3-08 | [x] P | V2.1 개발 §4 / 설계 §3 | HP0 패배와 시간 승리, 중복 결과 방지 | lifecycle single automatic result; quick |
| L3-09 | [x] P | V2.1 개발 §4 / 설계 §3 | S01~15 다음 ST/동일 ST 재시도/S16 최종 결과 연결 | lifecycle94; forced deadline fixture, 자연 완주 별도 |
| L3-10 | [x] P | V2.1 개발 §4 / 설계 §3 | 계절 전환 3곳의 월드 선택·UI 좌표 기본 계약 | lifecycle world selection; battlefield |
| L3-11 | [x] P | V2.1 개발 §4 / 설계 §3 | 모달/트리에서 전투 동결·복귀 및 전투 인스턴스 유지 | lifecycle pause/return; 기존 V5 tests |
| L3-12 | [x] P | V2.1 개발 §4 / 설계 §3 | 재시도 시 전투 상태 초기화 및 성장 보존 | lifecycle retry |
| L3-13 | [x] P | V2.1 개발 §4 / 설계 §3 | V1 저장 스키마 유지 및 캠페인 상태 비변경 | lifecycle campaign does not mutate V1; foundation |
| L3-14 | [ ] O | V2.1 개발 §4 / 설계 §3 | PC 별도 프로세스 저장 복원·포커스 회귀 최신 소스 | native-foundation T02 실패; JSON parse 오류 |
| L3-15 | [ ] O | V2.1 개발 §4 / 설계 §3 | 853×480 실제 touch aim 및 HUD 제외 | 신규 Native 검사 실행 미완; native-v5 앞선 V5 클릭 실패 |
| L3-16 | [ ] O | V2.1 개발 §4 / 설계 §3 | 실제 16 ST 전투 화면 연속 관찰 및 플레이 경로 | 자동 deadline fixture는 자연 캠페인 아님 |
| L4-01 | [x] P | V2.1 개발 §5 / 설계 §4 | 요청 키와 시각 보존, 강화 일회 우선 예약 | quick schedule/spawn; source |
| L4-02 | [x] P | V2.1 개발 §5 / 설계 §4 | 예약 수량·입장·만료·미도래 분리 및 상한 미초과 | quick entry drain/row admission; campaign checkpoint parity |
| L4-03 | [x] P | V2.1 개발 §5 / 설계 §4 | 실제 크기·방패 포함 공간 격자 비겹침·경계 이동 | quick moving formation nine packets; geometry |
| L4-04 | [x] P | V2.1 개발 §5 / 설계 §4 | M 동종 연속 블록 및 봄 48% 폭 | quick formation contract M |
| L4-05 | [x] P | V2.1 개발 §5 / 설계 §4 | W 넓은 초기 행 배치 | quick formation contract W |
| L4-06 | [ ] I | V2.1 개발 §5 / 설계 §4 | W 실제 구간별 1~3열·좌중우 압박 유지 | W 실제 짧은 마지막 행의 여유 폭을 기존 좌우 전개 폭에 분산; 수량/크기/시간 불변. 실행 대기. |
| L4-07 | [x] P | V2.1 개발 §5 / 설계 §4 | V 중앙 선두 초기 오프셋 | quick formation contract V |
| L4-08 | [ ] I | V2.1 개발 §5 / 설계 §4 | V 중앙 선두 및 진격 중 쐐기 형태 유지 | 실제 행 중앙 선두의 front edge/원본 V 오프셋 기준 날개 진격 제한, 교전 후 해제. 실행 대기. |
| L4-09 | [x] P | V2.1 개발 §5 / 설계 §4 | L 방패/보호막 우선 전열 | quick formation contract L |
| L4-10 | [ ] I | V2.1 개발 §5 / 설계 §4 | L 실제 이동 중 방패 앞·후방 엄호 유지 | 실제 방어 band의 후방 경계와 GAP으로 후열 전진 제한; 전체 방어 행 손실 추적. 실행 대기. |
| L4-11 | [x] P | V2.1 개발 §5 / 설계 §4 | R 방어→근접→원거리/지원 정렬 | quick formation contract R |
| L4-12 | [ ] I | V2.1 개발 §5 / 설계 §4 | R 실제 전열 사망 후 후열 엄호·전진 | 실제 역할 band 전후 정렬 및 전열 사망 재편 연동. 실행 대기. |
| L4-13 | [ ] I | V2.1 개발 §5 / 설계 §4 | H 방어 전열·측면 보병·중앙 후방 지원 실제 전술 | 중장 보병을 측면 band에 배치하고 방패 중앙/원거리 뒤 지원 이동 제한; S14처럼 보병 없는 roster는 추가하지 않음. 실행 대기. |
| L4-14 | [x] P | V2.1 개발 §5 / 설계 §4 | G 초기 65% 폭·12px 간격 | quick formation contract G |
| L4-15 | [ ] I | V2.1 개발 §5 / 설계 §4 | G 실제 이동 중 분산 간격 유지 | G 스폰/이동의 동일 패킷 12px 실제 간격 제약, 겹침 검사와 BROKEN 개별 이동 유지. 실행 대기. |
| L4-16 | [x] P | V2.1 개발 §5 / 설계 §4 | X 중앙 유지군·양측 기동군과 S15 거미 분류 | LEGION_S15_X 137/137, 23+23+91 |
| L4-17 | [x] P | V2.1 개발 §5 / 설계 §4 | S15 X 실제 양측 교차 경로, 비겹침·정지선 | LEGION_X_CROSS 46/46, safe true; 격리 60초 |
| L4-18 | [ ] I | V2.1 개발 §5 / 설계 §4 | 나머지 X 구간 및 혼합군단 교차·공격 | S11 ID36 실제 X 교차군 분류, 혼합 크기 패킷 공통 횡단 깊이, 실제 반쪽 폭 분할. 이전 S15 46/46은 변경 전 증거; 최신 실행 대기. |
| L4-19 | [x] P | V2.1 개발 §5 / 설계 §4 | Z 방어 이중 전열·강화 측면·독립 강화군 초기 분류 | quick z_product_flank; first/second front |
| L4-20 | [ ] I | V2.1 개발 §5 / 설계 §4 | Z 공성 실제 후열 보호/측면 진격·독립 강화군 공격 | Z 전체 방어 band 생존/예약 및 후열 전진 제약, 혼합 크기 측면 폭 분할. 전체 공성 실제 플레이 검증 대기. |
| L4-21 | [x] P | V2.1 개발 §5 / 설계 §4 | QUEUED→ADVANCE→ENGAGE 기본 전이 | quick actual movement and attack; group checks |
| L4-22 | [x] P | V2.1 개발 §5 / 설계 §4 | 전열 손실 추적, 50%/전체 전열 붕괴 우선 | quick Z first/second row and pending front |
| L4-23 | [ ] I | V2.1 개발 §5 / 설계 §4 | REFORM에서 빈 열 재배정·지원 앞 방패 유지·완료 상태 복귀 | 이전 E5BC306B quick LEGION_REFORM_COMPLETE assigned/finished/safe=true, support_x=cover_x=548. 변경 후 신규 역할 이동 연동 재검증 대기. |
| L4-24 | [x] P | V2.1 개발 §5 / 설계 §4 | 사망/전멸/종료 인덱스·예약 정리 | quick cleanup; lifecycle |
| L4-25 | [ ] O | V2.1 개발 §5 / 설계 §4 | S16 마지막 896초 반복 190명 실제 900초 전 입장 | 입장 실제 미해결. strict-row 격리 무피해·무가속 조건에서 64px 방패45(18.145px/s, 실제 깊이72px + 여유0.5) 다음 동일 열이 비는 데 240틱이 필요; 896~900초 240틱과 동일. 후열 타측 방패로 정체하던 코드 개선 및 실제 미입장 계측 반영. 원본 시간·수량·속도·cap/기존 후보 승격 금지 유지. 정책 대장 참고. |
| L4-26 | [ ] O | V2.1 개발 §5 / 설계 §4 | S16 180초 900명·720초 강화26명 포함 전체 실제 입장 | 900명·강화26명 원본 일회 요청/일회 강화 우선 유지. 실제 열 기반 후열 이동 및 예약/화면 밖 만료·사망·강화별 집계 추가. 전량 입장 목표 미해결·미실행; cap/기존 행렬/전투 영향 검증과 정책 선택 필요. |
| L4-27 | [ ] I | V2.1 개발 §5 / 설계 §4 | 나머지 S01~15 전 구간 실제 입장 및 누락 사유 | 전 ST 공통 실제 열 기준 후열 이동 개선 및 entry_accounting(예약+실제 대기+확정 누락), 이벤트별 종료 대기열 위치·차단 사유, 일반/강화별 입장 전 사망·화면 밖 만료 반영. 기존 S01 증거 외 최신 전 구간 실제 입장 확인 대기. |
| L5-01 | [x] P | V2.1 개발 §6 / 설계 §5 | 기본×ST×크기×강화 HP·피해·속도 공식 | quick species/geometry; source formula |
| L5-02 | [x] P | V2.1 개발 §6 / 설계 §5 | 저항 0.7 단회 및 면역 없음 | quick species 49 resistance |
| L5-03 | [x] P | V2.1 개발 §6 / 설계 §5 | 돌격 10/13/23/43 실제 예고/가속 | quick species_tick 49; 구체 미확정 후보 별도 |
| L5-04 | [x] P | V2.1 개발 §6 / 설계 §5 | 회피 15/17/29/35 및 24 HP50% 가속 | quick species_tick 49 |
| L5-05 | [x] P | V2.1 개발 §6 / 설계 §5 | 방패14/20/30/45 방향별 피해 및 보호막21/22/32/36 비율 | quick species + geometry/contact |
| L5-06 | [x] P | V2.1 개발 §6 / 설계 §5 | 26 자기 회복, 27/40 회복, 39 부여 | quick species_tick + species |
| L5-07 | [x] P | V2.1 개발 §6 / 설계 §5 | 33/34/42/46 국소 오라 비중첩·범위·사망 | quick grid aura, support phase |
| L5-08 | [x] P | V2.1 개발 §6 / 설계 §5 | 원거리 9종 실제 접근→예고→탄→성벽 피해 | quick species_tick; 41 세 발·총1.5배 포함 |
| L5-09 | [x] P | V2.1 개발 §6 / 설계 §5 | 49종 각각 정상 틱의 최소 1회 행동 | LEGION_SPECIES_TICK 49 PASS; isolated no player fire |
| L5-10 | [ ] O | V2.1 개발 §6 / 설계 §5 | 49종 실제 normal/enhanced/허용 크기별 조합 행동·지원 상호작용 | 일부 크기/강화 및 동시 다종 조합 미완 |
| L6-01 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | 동기 adapter와 요청 ID 중복·시작/종료/잘못된 입력 원자 거부 | quick world input/event contract |
| L6-02 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | 발사 중심·원형 실제 겹침·거대공 크기 유지·상향 방향 | quick circular launch/skill aim/upgrade |
| L6-03 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | 기본포 실제 자동발사·count 및 보조포2/4 독립 발사 | quick cannon and model |
| L6-04 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | 보조포/보호막 실제 Native 표시 | 이전 legion_aux_shield_active.png; 최신 플랫폼 확인 별도 |
| L6-05 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | 스윕 충돌, 이동 적탄 상대속도, 남은 시간 처리 | quick contact/dense/corner/projectile lifetime |
| L6-06 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | 요격-성벽 동시 도달·사망 중복·관통 접촉해제 | quick dense/corner/contact |
| L6-07 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | 물리 사건 event_id/ball_id/generation 효과 중복 방지 | quick same event direct/explosion/children; split regression |
| L6-08 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | crit 실제 발사와 계수 연결 | quick V5 actual cast crit; model |
| L6-09 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | size 실제 발사와 거대공 강화 | quick actual cast size, upgrade |
| L6-10 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | knock 실제 넉백 | quick actual cast knock; _skills effect |
| L6-11 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | frag 실제 파편 생성 및 관통 | quick actual cast frag; event/child tests |
| L6-12 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | fire 직접 피해·화상 갱신/틱 | quick fire coeff, burn refresh/time |
| L6-13 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | split 1회/세대 제한·자식 생성 | quick actual cast split; upgrade world split |
| L6-14 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | bomb 충돌/반사 폭발 및 중복 방지 | quick same event explosion; actual cast |
| L6-15 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | pierce 실제 접촉 단위 차감 | quick continuous overlap; upgrade pierce |
| L6-16 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | ice 둔화 강한 효과 유지 | quick actual cast ice; timed effect |
| L6-17 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | frost 장판 범위·갱신 | quick frost field/stronger |
| L6-18 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | firefrag 자식 피해·화상 | quick fire fragment count/scales |
| L6-19 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | field 장판 범위·주기·만료 | quick area cadence/visible body |
| L6-20 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | chainbomb 시간 기반 실제 위치 폭발 | quick chainbomb scheduled position/deadline |
| L6-21 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | icicle 자식·속도·관통/크기/수명 | quick actual cast icicle and child checks |
| L6-22 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | shield 흡수량·활성 반사폭·소진/만료 | quick actual shield/trajectory; 16% span |
| L6-23 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | wallUnlock 성장3초·점유·수명 및 반사 | quick actual wall reserves area, expiry; actual cast |
| L6-24 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | blockade 통과한 적 제외·frontstop 적 이동만 중단 | quick actual cast and skill effects |
| L6-25 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | 성벽 방어→흡수→HP, 자동수리/긴급복구 모델 | V5 model; quick actual damage |
| L6-26 | [x] P | V2.1 개발 §7 / V5 계획 §8–12 | 전투 강화 실제 효과 및 기본 세션 저장 불변 | quick upgrade world, model; lifecycle |
| L6-27 | [ ] O | V2.1 개발 §7 / V5 계획 §8–12 | 18개 액티브 모든 유효 추가랭크·조합 실제 월드·화면 전수 | 대표/개별 fixture PASS, 조합/전 랭크 미완 |
| L6-28 | [ ] B | V2.1 개발 §7 / V5 계획 §8–12 | 일반 하단 반사 및 기타 미확정 제품 정책 승인 | U01~U18; 기획에 없는 수치 임의 확정 금지 |
| V5-01 | [x] P | V5 개발 §4–9 / 계획 §4,8–12 | 39개 노드 ID/유형/좌표·42 AND+11 OR | design-source v5NodeRows39/edges53 |
| V5-02 | [x] P | V5 개발 §4–9 / 계획 §4,8–12 | 39개 기본/성장/최대/추가/CD 원문 일치 | design-source v5NumericRows39 |
| V5-03 | [x] P | V5 개발 §4–9 / 계획 §4,8–12 | 해금 라운드 및 화염/폭탄/빙결 동시 습득 | v5-model PASS |
| V5-04 | [x] P | V5 개발 §4–9 / 계획 §4,8–12 | 구매·환불·선행·대체 주인·stale/중복 거절 | v5-model PASS |
| V5-05 | [x] P | V5 개발 §4–9 / 계획 §4,8–12 | 장착·슬롯 4/5,7/8,10/11,13/14·중복·상한·전투 강화 | v5-model PASS |
| V5-06 | [x] P | V5 개발 §4–9 / 계획 §4,8–12 | 쿨타임·멈춤·복귀·종료/거절 무소비 모델 | v5-model PASS |
| V5-07 | [ ] O | V5 개발 §4–9 / 계획 §4,8–12 | 실제 Native V5 노드·구매·환불·장착·슬롯 입력 최신 회귀 | native-v5 V5 cast original index1 실패 |
| V5-08 | [ ] O | V5 개발 §4–9 / 계획 §4,8–12 | 그래프 선/노드·상세/줌·팬·포커스 최신 화면 전수 | 이전 Native 증거 있음, 최신 native-v5 실패 |
| V5-09 | [ ] O | V5 개발 §4–9 / 계획 §4,8–12 | 853×480/1024×768/1280×720/1920×1080/2048×1152 실제 화면 육안 | 기존 캡처 보존, 최신 화면 전수 미완 |
| V5-10 | [x] P | V5 개발 §4–9 / 계획 §4,8–12 | 기존 테마·번역·자산·V1 모델 회귀 | verify/foundation/v5-model PASS; 플랫폼 별도 |
| V5-11 | [ ] O | V5 개발 §4–9 / 계획 §4,8–12 | Chromium 데스크톱 실제 조작 및 IndexedDB 최신 소스 | web-qa NOT_RUN; Native 선행 실패 |
| V5-12 | [ ] O | V5 개발 §4–9 / 계획 §4,8–12 | Chromium 모바일 touch 구매/노드/상세/복귀 | CDP touch 코드 추가, 실행 미완 |
| V5-13 | [ ] O | V5 개발 §4–9 / 계획 §4,8–12 | 모바일 Web 전장 터치 조준·스킬·일시정지·재시도 실제 경로 | Web 전체 touch 경로 미완 |
| L7-01 | [x] P | V2.1 개발 §8 / 사용자 계측 요구 | 고정 엔진·시드·입력·해시 및 실패 재개/기록 | verify archive/signature; checkpoint |
| L7-02 | [x] P | V2.1 개발 §8 / 사용자 계측 요구 | strict/staged S01 전체/재개 결정론 비교 | summary checkpoint-parity and checkpoint-staged-parity |
| L7-03 | [x] P | V2.1 개발 §8 / 사용자 계측 요구 | P0~P3·T0~T7 성장과 738 사례 실행 경로 | 기존 verify -Acceptance; 정식 실행 별도 |
| L7-04 | [x] P | V2.1 개발 §8 / 사용자 계측 요구 | 구간별 요청·입장·미입장·피크·HP·첫 타격·무기 피해·요격 | campaign result and LEGION_TRACE |
| L7-05 | [x] P | V2.1 개발 §8 / 사용자 계측 요구 | 병종 normal/enhanced 요청·입장·대기·실제 피해·사망/종료 생존시간 | quick LEGION_MEASUREMENT |
| L7-06 | [x] P | V2.1 개발 §8 / 사용자 계측 요구 | 병종별 공격·성벽 도달·적탄·요격 및 스킬 반사/요격 계측 연결 | quick enhanced attack and actual castle attribution; runtime hooks |
| L7-07 | [ ] I | V2.1 개발 §8 / 사용자 계측 요구 | 상세 계측: 강화 이벤트 키·종료 미입장 사유별·지원별·스킬별 전체 집계 검증 | 원본 event key별 요청/배치/입장/사망/종료·차단 관측, 지원/오라 실제 계측과 LEGION_EVENT_REPORT 출력. 실행 대기. |
| L7-08 | [ ] I | V2.1 개발 §8 / 사용자 계측 요구 | 스킬별 시전 성공률·접촉/반사/파생/유효 피해 상세 전체 실측 검증 | 모델 시전 결과 직접 기록(러너 중복 제거), world 수락/거절, skill_family 파생/접촉/반사/요격/피해/장판/폭발/화상 집계와 LEGION_METRIC_TOTALS 출력. 실행 대기. |
| L7-09 | [ ] I | V2.1 개발 §8 / 사용자 계측 요구 | 성벽 흡수·방어·실제 피해·복구 원시 이벤트 합계 교차 확인 | Phase6Model 선택적 실제 피해 report(종료 초기화 전), 방어/흡수/HP/초과/긴급 복구/자동수리 계측. 실행 대기. |
| L7-10 | [x] P | V2.1 개발 §8 / 사용자 계측 요구 | 500/750/1000/1500 실제 활성 부하 runner 및 CPU/프레임 측정 기존 연결 | 기존 load runner 및 보존된 측정 |
| L7-11 | [ ] I | V2.1 개발 §8 / 사용자 계측 요구 | Web 실제 부하 FPS/P95/P99·메모리·GPU/CPU·큐/탄 동시 계측 기능 | 독립 Web fixture/내보내기/Chromium rAF·엔진 프레임/시뮬레이션·CPU/GPU·메모리·활성/큐/탄 raw JSON 계측 구현. tools/legion_web_load.ps1/.mjs, tests/legion_web_load.gd; -Performance -Export 연결. GPU 미지원 null; 실제 실행 0회. |
| L7-12 | [ ] D | V2.1 개발 §8 / 사용자 계측 요구 | 738전 정식 인수 및 밸런스 목표 판단 | 사용자 기존 제외: 밸런스 튜닝; 실행 승인/범위 결정 별도 |
| L7-13 | [ ] D | V2.1 개발 §8 / 사용자 계측 요구 | 부하 실측 500/750/1000/1500 및 성능 튜닝 | 성능 튜닝 제외; 계측 기능은 포함 |
| L8-01 | [x] P | V2.1 개발 §9 / V5 개발 §9 | Godot 4.7.2 import/기동 marker 및 quick/기반/V5/lifecycle 통과 | summary current core ready; quick632 lifecycle94 |
| L8-02 | [x] P | V2.1 개발 §9 / V5 개발 §9 | 현재 Web export 및 PCK 격리 | summary completed web-export/pack-isolation |
| L8-03 | [ ] O | V2.1 개발 §9 / V5 개발 §9 | 최신 Native V5·Foundation 전체 통과 | summary failed native-v5/native-foundation |
| L8-04 | [ ] O | V2.1 개발 §9 / V5 개발 §9 | 최신 Web QA 및 브라우저 콘솔 무오류 | summary web-qa NOT_RUN |
| L8-05 | [x] P | V2.1 개발 §9 / V5 개발 §9 | 이전 실패 로그 및 소스별 아카이브 유지 | build/legion/archive |
| L8-06 | [x] P | V2.1 개발 §9 / V5 개발 §9 | 원문 미확정 시험값 제품 적용 현황·결정서 완료 | docs/ARKANOID_LEGION_POLICY_DECISIONS.md 작성: U01~U18 제품 상태·원문 근거·기존 후보·X 최신 경로·S16 고정 종료 물리 제약·승인 필요 사항 분리. 정책 승인 자체는 B 유지. |
| L8-07 | [x] P | V2.1 개발 §9 / V5 개발 §9 | README/architecture 실제 변경 및 재실행 경로 최신화 | README 및 architecture에 현재 실제 코드 연결/계측 출력/체크리스트/실행 상태 수정. 문서 변경 완료. |
| L8-08 | [ ] O | V2.1 개발 §9 / V5 개발 §9 | 최종 diff/status/UID/import/작업 전 사용자 변경 보호 검토 | 최종 전체 변경 후 검사 |
| L8-09 | [ ] O | V2.1 개발 §9 / V5 개발 §9 | 기능 범위의 인수 증거 최종 집계 및 미완료 0 확인 | 이 목록의 P만 완료; B/O/D 분리 |
| L8-10 | [x] P | V2.1 개발 §9 / V5 개발 §9 | 커밋·푸시·배포 금지 준수 | 작업 중 uncommitted 유지 |

### 구현만 진행한 변경 기록 — 2026-12-14

- 신규 진형 정책 결정: W 기존 폭 내 균등 여유폭, V 기존 48px 후보 오프셋을 실제 선두 진행에 연동, L/R/H/Z 선행 band의 실제 후방 경계와 기존 GAP, H 중장 측면, X ID36/48 기동군 및 최대 실재 몸체 기반 공동 깊이 트랙·반쪽 폭, G 원문 12px 간격. 원본 병력·속도·공격·시간표·승패 기준 불변. 세부 기하 경로는 이번 구현 선택이며 승인된 밸런스 수치가 아니다. 이전 감사 U08 사인 진폭 경로는 현 소스 설명이 아니므로 이 기록으로 대체한다.
- L4-25/26/27: S16 896초 요청과 900초 종료, 190마리 반복 roster 및 900마리 일회는 그대로 유지. 실제 전량 입장을 해결하지 않았으며 기존 후보(admit_free_slots/lane_rows/staging/entry_drain)를 무승인 채택하지 않았다. 입장 기록 구현을 입장 성공으로 바꾸지 않는다.
- 기존 체크포인트 직렬화 필드 및 캠페인 리포트 출력 연결만 수정. 테스트 assertion 추가/실행, Godot 기동, Web export, Native/Web QA 수행 없음. 원본 데이터·V1·LICENSE·공개 PCK 정책 변경 없음. 차단 3개 그대로. commit/push/deploy 없음.

### 잔여 개발 묶음 반영 — 2026-12-14

- L4-25/26/27: 실제 선행 역할 band 중 x 점유가 겹치고 앞에 있는 개체만 후열의 진격 제약으로 사용. 다른 측면의 방패/중장에 의해 전 폭이 정체되는 문제 완화. 원본 수량·시간·속도·공격·종료 및 시험 cap/기존 입장 후보 기본값 유지. 모든 ST 입장 통계에 실제 오프스크린 종료 만료/입장 전 사망/강화/미도래를 분리하고 source event key별 종료 큐 위치·사유를 기록. 이전 admitted 기준 expired의 의미는 유지, entry_accounting.missed가 총 실제 미입장 손실. 전량 입장 문제 L4-25/26은 여전히 O, 가짜 해결로 처리하지 않음.
- L7-11: 실제 브라우저 독립 Web 부하 측정 기능과 별도 로컬 PCK 생성/통합 -Performance 연결, 4개 활성 규모, raw 프레임/브라우저 rAF/GPU/CPU/메모리/큐/탄. 공개 빌드·라이선스 정책 불변. 캡처/구문/빌드/실행/성능 숫자 미확인.
- L8-06: 정책 대장 작성 완료. 미확정 승인(B) 및 S16 입장 목표 해결은 별개. 고정 종료에서 격리 동일 열의 물리 이동 시간 계산 근거 기록.
- 이번에는 사용자 개발 우선 지시에 따라 Godot/Native/Web/회귀 명령 실행 없음. 체크포인트 필드 및 기존 보고 연결 외 신규 assertion/화면 검사는 추가하지 않았다. Web 측정 기능 자체는 로컬 측정 전용 산출물이다. 커밋/푸시/배포 없음.
