# Arkanoid Campaign V3 후보 콘텐츠 전개표

**실제 설치 후보의 해시 기반 전개. 정적 예약과 실제 입장·승패는 구분한다. 성능 재검증은 사용자 범위 변경으로 미실시.**

- 설치 후보: `docs/arkanoid_campaign_v3.candidate.json`, SHA-256 `95B103639DBF02F5478A730D380EDD25880D55D8210BD45AAE89C7DFF3CBAA77`, 3,057,220 bytes.
- 생성 입력: 보호 V2 원본 및 V3 설계표, 예시 JSON 미사용.
- 실제 공식 4.7.2 run: `build/campaign_v3/implementation_20261220_014822_117`, schema/behavior, functional opening/boss I 84/0, tactical roles 19/0, timing 117/0, economy, Headless/Native PASS.
- 49종, 16맵, 975 일반 사건, 46 MB, 12 split, 46 최초 학습, 9,420초. F10에는 두 하위 대형을 명시하고 개별 역할 속도·경로는 JSON에 기록.
- 아래 원시 경제 표는 모든 적 처치 가정이며 획득량·승률이 아니다. 이전 후보 전수 관찰/밸런스/성능 근거는 인수 보고서에 별도 보존.

## 맵 개요

| 맵 | 시간(s) | 초기 셀 | V(px/s) | 보스 ID / HP | 보스 I | R / P(s) | 강화 R | cap |
|---|---:|---:|---:|---|---:|---:|---:|---:|
| S01 | 180 | 104 | 2.6 | 3 그림자 인간 / 180 | 24 | 12/15 | 12 | 40 |
| S02 | 240 | 116 | 9.4 | 10 그림자 추적자 / 275 | 28 | 14/15 | 14 | 48 |
| S03 | 300 | 125 | 9.8 | 14 해골 방패병 / 352 | 32 | 16/16 | 16 | 56 |
| S04 | 360 | 133 | 10.4 | 12 뿔 달린 야수 / 462 | 36 | 18/16 | 18 | 64 |
| S05 | 360 | 218 | 10.8 | 17 갈색 악령 / 636 | 50 | 24/16 | 24 | 88 |
| S06 | 480 | 224 | 11.4 | 23 붉은 악마 / 768 | 54 | 28/15 | 28 | 96 |
| S07 | 540 | 231 | 12 | 21 수정 파수꾼 / 912 | 60 | 30/16 | 30 | 104 |
| S08 | 600 | 238 | 12.6 | 24 광폭 야수 / 1196 | 64 | 32/15 | 32 | 112 |
| S09 | 600 | 343 | 13 | 29 암흑 박쥐 / 1378 | 78 | 36/15 | 36 | 128 |
| S10 | 720 | 353 | 13.6 | 31 지하 포식자 / 1736 | 84 | 40/16 | 40 | 144 |
| S11 | 780 | 363 | 14.2 | 36 폭풍 악령 / 2072 | 90 | 44/15 | 44 | 156 |
| S12 | 900 | 373 | 14.8 | 37 중갑 악마 / 2408 | 96 | 48/16 | 48 | 168 |
| S13 | 720 | 668 | 15.2 | 43 암흑 파괴자 / 2828 | 128 | 60/15 | 60 | 208 |
| S14 | 840 | 687 | 15.8 | 45 가시 기사 / 3290 | 140 | 64/16 | 64 | 224 |
| S15 | 900 | 705 | 16.4 | 22 빙결의 군주 / 4080 | 152 | 68/15 | 68 | 240 |
| S16 | 900 | 724 | 17 | 49 심연의 군주 / 4725 | 168 | 76/16 | 76 | 260 |

## 원시 경제 예산

| 맵 | V2 raw | V3 raw | V2 scale | V3 scale | V2 scaled | V3 scaled |
|---|---:|---:|---:|---:|---:|---:|
| S01 | 426 | 942 | 1.2676 | 0.5732 | 539.9976 | 539.9544 |
| S02 | 707 | 1292 | 1.4936 | 0.8173 | 1055.9752 | 1055.9516 |
| S03 | 1022 | 1563 | 1.5656 | 1.0237 | 1600.0432 | 1600.0431 |
| S04 | 1378 | 1909 | 1.5675 | 1.1315 | 2160.0150 | 2160.0335 |
| S05 | 1464 | 2771 | 1.8852 | 0.9960 | 2759.9328 | 2759.9160 |
| S06 | 2687 | 4757 | 1.7864 | 1.0091 | 4800.0568 | 4800.2887 |
| S07 | 3238 | 4561 | 1.9456 | 1.3812 | 6299.8528 | 6299.6532 |
| S08 | 4105 | 4748 | 1.9976 | 1.7271 | 8200.1480 | 8200.2708 |
| S09 | 4179 | 6877 | 2.2015 | 1.3378 | 9200.0685 | 9200.0506 |
| S10 | 6076 | 8104 | 1.9947 | 1.4955 | 12119.7972 | 12119.5320 |
| S11 | 6902 | 10611 | 2.1284 | 1.3844 | 14690.2168 | 14689.8684 |
| S12 | 8480 | 10019 | 2.1580 | 1.8265 | 18299.8400 | 18299.7035 |
| S13 | 7214 | 13288 | 2.1957 | 1.1920 | 15839.7798 | 15839.2960 |
| S14 | 9057 | 19670 | 2.1795 | 1.0035 | 19739.7315 | 19738.8450 |
| S15 | 10118 | 33393 | 2.2386 | 0.6783 | 22650.1548 | 22650.4719 |
| S16 | 12097 | 39990 | 2.0336 | 0.6152 | 24600.4592 | 24601.8480 |

## 개별 전개표

명시 학습·복습·응용·MB·분열·정예와 보스 증원. 나머지 반복 예약 포함 975개 사건은 SHA가 일치하는 후보 JSON의 stages.normal_events에 모두 존재한다. 각 소부대의 role speed_mult, member movement_id, reform_rule도 후보 JSON을 기준으로 한다.

### S01
일반전 16개, 최초 학습 3, MB 1, 분열 0, 정예 0.

-   0s `opening_0000`: F01, opening — left 1.05V/p0 (1/normal×32); center 0.95V/p0 (1/normal×40); right 1.05V/p0 (1/normal×32)
-  34s `learn_0034`: F02, teach — center 0.8V/p0 (1/normal×14, 2/normal×2)
-  48s `review_0048`: F01, repeat — left 1.05V/p0 (1/normal×6, 2/normal×18); right 1.05V/p0 (1/normal×6, 2/normal×18)
-  71s `learn_0071`: F01, teach — center 0.95V/p0 (1/normal×6, 2/normal×8, 3/normal×2)
-  84s `review_0084`: F02, repeat — left 1.15V/p1 (2/normal×16, 3/normal×8); right 1.15V/p1_delayed (2/normal×16, 3/normal×8)
-  90s `application_0090`: F02, repeat — left 1.15V/p1 (2/normal×16, 3/normal×8); center 0.8V/p0 (2/normal×20, 3/normal×10); right 1.15V/p1_delayed (2/normal×16, 3/normal×8)
- 108s `mb_0108`: F09, b — center 0.8V/p0 (3/mb_b×1, 3/normal×3); left 0.9V/p0 (2/normal×8, 3/normal×8); right 0.9V/p0 (2/normal×8, 3/normal×8)
- 보스 최초: boss, initial — left 0.85V/p0 (1/boss_add×8, 2/boss_add×4); right 0.85V/p0 (1/boss_add×8, 2/boss_add×4)
- 보스 반복 15s: boss, regular — left 0.85V/p0 (1/boss_add×4, 2/boss_add×2); right 0.85V/p0 (1/boss_add×4, 2/boss_add×2)
- 보스 강화: boss, enhanced — left 0.85V/p0 (1/boss_add×4, 3/boss_add×2); right 0.85V/p0 (1/boss_add×4, 3/boss_add×2)

### S02
일반전 21개, 최초 학습 4, MB 2, 분열 0, 정예 1.

-   0s `opening_0000`: F01, opening — left 1.05V/p0 (2/normal×27, 3/normal×7); center 0.95V/p0 (2/normal×34, 3/normal×10, 4/normal×4); right 1.05V/p0 (2/normal×27, 3/normal×7)
-  12s `review_0012`: F01, repeat — left 1.05V/p0 (2/normal×21, 4/normal×3); right 1.05V/p0 (2/normal×21, 4/normal×3)
-  31s `learn_0031`: F02, teach — center 0.8V/p0 (2/normal×8, 4/normal×6, 5/normal×2)
-  36s `review_0036`: F02, repeat — left 1.15V/p1 (2/normal×21, 4/normal×2, 5/normal×1); right 1.15V/p1_delayed (2/normal×21, 4/normal×2, 5/normal×1)
-  61s `learn_0061`: F01, teach — center 0.95V/p0 (4/normal×6, 5/normal×8, 7/normal×2)
-  72s `review_0072`: F02, repeat — left 1.15V/p1 (2/normal×21, 4/normal×2, 7/normal×1); right 1.15V/p1_delayed (2/normal×21, 4/normal×2, 7/normal×1)
-  97s `learn_0097`: F03, teach — center 0.85V/p3_follow (4/normal×6, 5/normal×8, 10/normal×2)
- 108s `review_0108`: F01, repeat — left 1.05V/p0 (4/normal×2, 5/normal×21, 10/normal×1); right 1.05V/p0 (4/normal×2, 5/normal×21, 10/normal×1)
- 120s `application_0120`: F10, F01, F08, repeat — left 1.4V/p6 (2/normal×12); center 0.95V/p0 (4/normal×10, 5/normal×30); right 1.4V/p6_delayed (2/normal×12)
- 132s `elite_0132`: F09, elite — center 0.8V/march (3/elite×1); left 0.9V/p0 (5/normal×16); right 0.9V/p0 (5/normal×16)
- 155s `mb_0155`: F09, b — center 0.8V/p0 (3/mb_b×1, 4/normal×3); left 0.9V/p0 (4/normal×7, 5/normal×9); right 0.9V/p0 (4/normal×7, 5/normal×9)
- 195s `mb_0195`: F09, a — center 0.8V/p0 (4/normal×3, 10/mb_a×1); left 1.15V/p1 (5/normal×16); right 1.15V/p1_delayed (5/normal×16)
- 보스 최초: boss, initial — left 0.85V/p0 (2/boss_add×4, 4/boss_add×4, 5/boss_add×6); right 0.85V/p0 (2/boss_add×4, 4/boss_add×4, 5/boss_add×6)
- 보스 반복 15s: boss, regular — left 0.85V/p0 (2/boss_add×3, 5/boss_add×3, 10/boss_add×1); right 0.85V/p0 (2/boss_add×3, 5/boss_add×3, 10/boss_add×1)
- 보스 강화: boss, enhanced — left 0.85V/p0 (5/boss_add×4, 10/boss_add×2); right 0.85V/p0 (5/boss_add×4, 10/boss_add×2); center 0.85V/p0 (3/boss_elite×1, 5/boss_add×1)

### S03
일반전 25개, 최초 학습 3, MB 2, 분열 0, 정예 1.

-   0s `opening_0000`: F01, opening — left 1.05V/p0 (4/normal×7, 5/normal×29); center 0.95V/p0 (4/normal×10, 5/normal×39, 8/normal×4); right 1.05V/p0 (4/normal×7, 5/normal×29)
-  12s `review_0012`: F01, repeat — left 1.05V/p0 (5/normal×21, 8/normal×3); right 1.05V/p0 (5/normal×21, 8/normal×3)
-  62s `learn_0062`: F05, teach — center 0.8V/p0 (5/normal×8, 8/normal×6, 14/normal×2)
-  72s `review_0072`: F05, repeat — left 0.8V/p0 (5/normal×21, 14/normal×3); right 0.8V/p0 (5/normal×21, 14/normal×3)
- 119s `mb_0119`: F09, a — center 0.8V/p0 (10/mb_a×1, 14/normal×3); left 1.15V/p1 (5/normal×16); right 1.15V/p1_delayed (5/normal×16)
- 156s `elite_0156`: F09, elite — center 0.8V/march (3/elite×1); left 0.9V/p0 (5/normal×16); right 0.9V/p0 (5/normal×16)
- 171s `learn_0171`: F06, teach — center 0.85V/p0 (5/normal×6, 11/normal×2, 14/normal×8)
- 180s `review_0180`: F06, repeat — left 0.85V/p0 (5/normal×16, 11/normal×5, 14/normal×3); center 0.85V/p0 (5/normal×14, 11/normal×6, 14/normal×10); right 0.85V/p0 (5/normal×16, 11/normal×5, 14/normal×3)
- 201s `application_0201`: F10, F05, F08, repeat — left 1.4V/p6 (2/normal×12); center 0.8V/p0 (5/normal×30, 14/normal×10); right 1.4V/p6_delayed (2/normal×12)
- 250s `mb_0250`: F09, b — center 0.8V/p0 (8/mb_b×1, 14/normal×3); left 0.9V/p0 (5/normal×9, 14/normal×7); right 0.9V/p0 (5/normal×9, 14/normal×7)
- 보스 최초: boss, initial — left 0.85V/p0 (1/boss_add×8, 11/boss_add×4, 14/boss_add×4); right 0.85V/p0 (1/boss_add×8, 11/boss_add×4, 14/boss_add×4)
- 보스 반복 16s: boss, regular — left 0.85V/p0 (1/boss_add×4, 11/boss_add×2, 14/boss_add×2); right 0.85V/p0 (1/boss_add×4, 11/boss_add×2, 14/boss_add×2)
- 보스 강화: boss, enhanced — left 0.85V/p0 (1/boss_add×4, 11/boss_add×3); right 0.85V/p0 (1/boss_add×4, 11/boss_add×3); center 0.85V/p0 (1/boss_add×1, 10/boss_elite×1)

### S04
일반전 33개, 최초 학습 3, MB 2, 분열 0, 정예 1.

-   0s `opening_0000`: F01, opening — left 1.05V/p0 (5/normal×31, 14/normal×7); center 0.95V/p0 (5/normal×43, 6/normal×4, 14/normal×10); right 1.05V/p0 (5/normal×31, 14/normal×7)
-  16s `learn_0016`: F02, teach — center 0.8V/p0 (5/normal×8, 9/normal×2, 14/normal×6)
-  24s `review_0024`: F05, repeat — left 0.8V/p0 (5/normal×21, 6/normal×1, 14/normal×2); right 0.8V/p0 (5/normal×21, 6/normal×1, 14/normal×2)
-  32s `learn_0032`: F05, teach — center 0.8V/p0 (5/normal×8, 12/normal×2, 14/normal×6)
-  48s `review_0048`: F03, repeat — center 0.85V/p3_follow (5/normal×30, 9/normal×2, 10/normal×4, 14/normal×4)
-  60s `review_0060`: F06, repeat — left 0.85V/p0 (5/normal×17, 11/normal×4, 12/normal×1, 14/normal×2); right 0.85V/p0 (5/normal×17, 11/normal×4, 12/normal×1, 14/normal×2)
-  65s `application_0065`: F10, F05, F08, repeat — left 1.4V/p6 (2/normal×12); center 0.8V/p0 (5/normal×30, 14/normal×10); right 1.4V/p6_delayed (2/normal×12)
- 130s `mb_0130`: F09, b — center 0.8V/p0 (14/mb_b×1, 14/normal×3); left 0.9V/p0 (5/normal×9, 14/normal×7); right 0.9V/p0 (5/normal×9, 14/normal×7)
- 204s `elite_0204`: F09, elite — center 0.8V/march (3/elite×1); left 0.9V/p0 (5/normal×16); right 0.9V/p0 (5/normal×16)
- 235s `application_0235`: F10, F05, F08, repeat — left 1.4V/p6 (2/normal×12); center 0.8V/p0 (5/normal×30, 14/normal×10); right 1.4V/p6_delayed (2/normal×12)
- 270s `mb_0270`: F09, b — center 0.8V/p0 (12/mb_b×1, 14/normal×3); left 0.9V/p0 (5/normal×9, 14/normal×7); right 0.9V/p0 (5/normal×9, 14/normal×7)
- 보스 최초: boss, initial — left 0.85V/p0 (5/boss_add×8, 6/boss_add×6, 9/boss_add×4); right 0.85V/p0 (5/boss_add×8, 6/boss_add×6, 9/boss_add×4)
- 보스 반복 16s: boss, regular — left 0.85V/p0 (5/boss_add×5, 6/boss_add×3, 9/boss_add×1); right 0.85V/p0 (5/boss_add×5, 6/boss_add×3, 9/boss_add×1)
- 보스 강화: boss, enhanced — left 0.85V/p0 (5/boss_add×5, 9/boss_add×3); right 0.85V/p0 (5/boss_add×5, 9/boss_add×3); center 0.85V/p0 (5/boss_add×1, 14/boss_elite×1)

### S05
일반전 36개, 최초 학습 3, MB 2, 분열 1, 정예 2.

-   0s `opening_0000`: F03, opening — left 1.05V/p0 (5/normal×55, 10/normal×3, 14/normal×10); center 0.95V/p0 (5/normal×64, 10/normal×2, 13/normal×4, 14/normal×12); right 1.05V/p0 (5/normal×55, 10/normal×3, 14/normal×10)
-  10s `review_0010`: F03, repeat — left 0.85V/p3_follow (5/normal×30, 13/normal×1, 14/normal×2); right 0.85V/p3_follow (5/normal×30, 13/normal×1, 14/normal×2)
-  51s `learn_0051`: F08, teach — center 0.9V/p0 (5/normal×14, 15/normal×2)
-  60s `review_0060`: F03, repeat — left 0.85V/p3_follow (13/normal×1, 14/normal×2, 15/normal×30); right 0.85V/p3_follow (13/normal×1, 14/normal×2, 15/normal×30)
- 109s `learn_0109`: F04, teach — center 0.8V/p0 (14/normal×6, 15/normal×8, 17/normal×2)
- 120s `review_0120`: F08, repeat — center 0.9V/p0 (15/normal×38, 17/normal×2)
- 140s `application_0140`: F10, F05, F08, repeat — left 1.4V/p6 (17/normal×18); center 0.8V/p0 (14/normal×12, 15/normal×36); right 1.4V/p6_delayed (17/normal×18)
- 170s `mb_0170`: F09, b — center 0.8V/p0 (12/mb_b×1, 14/normal×3); left 0.9V/p0 (14/normal×10, 15/normal×12); right 0.9V/p0 (14/normal×10, 15/normal×12)
- 180s `elite_0180`: F09, elite — center 0.8V/march (3/elite×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 225s `split_0225`: F09, split — center 0.8V/evade_cfa41c36e134 (17/split_parent×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 240s `elite_0240`: F09, elite — center 0.8V/march (10/elite×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 290s `mb_0290`: F09, a — center 0.8V/p0 (14/normal×3, 17/mb_a×1); left 1.15V/p1 (15/normal×22); right 1.15V/p1_delayed (15/normal×22)
- 보스 최초: boss, initial — left 0.85V/p0 (2/boss_add×10, 13/boss_add×5, 15/boss_add×10); right 0.85V/p0 (2/boss_add×10, 13/boss_add×5, 15/boss_add×10)
- 보스 반복 16s: boss, regular — left 0.85V/p0 (2/boss_add×4, 13/boss_add×3, 15/boss_add×5); right 0.85V/p0 (2/boss_add×4, 13/boss_add×3, 15/boss_add×5)
- 보스 강화: boss, enhanced — left 0.85V/p0 (2/boss_add×4, 15/boss_add×7); right 0.85V/p0 (2/boss_add×4, 15/boss_add×7); center 0.85V/p0 (12/boss_elite×1, 15/boss_add×1)

### S06
일반전 50개, 최초 학습 3, MB 3, 분열 1, 정예 2.

-   0s `opening_0000`: F01, opening — left 1.05V/p0 (14/normal×10, 15/normal×60); center 0.95V/p0 (14/normal×12, 15/normal×68, 18/normal×4); right 1.05V/p0 (14/normal×10, 15/normal×60)
-  10s `review_0010`: F06, repeat — left 0.85V/p0 (11/normal×5, 14/normal×3, 15/normal×25); right 0.85V/p0 (11/normal×5, 14/normal×3, 15/normal×25)
-  70s `learn_0070`: F06, teach — center 0.85V/p0 (11/normal×3, 14/normal×8, 15/normal×3, 16/normal×2)
-  80s `review_0080`: F02, repeat — left 1.15V/p1 (16/normal×2, 17/normal×28, 18/normal×3); right 1.15V/p1_delayed (16/normal×2, 17/normal×28, 18/normal×3)
- 115s `mb_0115`: F09, b — center 0.8V/p0 (12/mb_b×1, 14/normal×3); left 0.9V/p0 (14/normal×10, 15/normal×12); right 0.9V/p0 (14/normal×10, 15/normal×12)
- 155s `learn_0155`: F03, teach — center 0.85V/p3_follow (13/normal×2, 15/normal×8, 18/normal×4, 23/normal×2)
- 160s `review_0160`: F02, repeat — left 1.15V/p1 (17/normal×30, 18/normal×3); right 1.15V/p1_delayed (17/normal×30, 18/normal×3)
- 190s `application_0190`: F10, F05, F08, repeat — left 1.4V/p6 (17/normal×18); center 0.8V/p0 (14/normal×12, 15/normal×36); right 1.4V/p6_delayed (17/normal×18)
- 220s `elite_0220`: F09, elite — center 0.8V/march (3/elite×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 255s `mb_0255`: F09, a — center 0.8V/p0 (14/normal×3, 17/mb_a×1); left 1.15V/p1 (15/normal×22); right 1.15V/p1_delayed (15/normal×22)
- 264s `split_0264`: F09, split — center 0.8V/march (23/split_parent×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 310s `elite_0310`: F09, elite — center 0.8V/march (10/elite×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 320s `application_0320`: F10, F05, F08, repeat — left 1.4V/p6 (17/normal×18); center 0.8V/p0 (14/normal×12, 15/normal×36); right 1.4V/p6_delayed (17/normal×18)
- 390s `mb_0390`: F09, a — center 0.8V/p0 (14/normal×3, 23/mb_a×1); left 1.15V/p1 (15/normal×22); right 1.15V/p1_delayed (15/normal×22)
- 보스 최초: boss, initial — left 0.85V/p0 (2/boss_add×14, 16/boss_add×7, 18/boss_add×6); right 0.85V/p0 (2/boss_add×14, 16/boss_add×7, 18/boss_add×6)
- 보스 반복 15s: boss, regular — left 0.85V/p0 (2/boss_add×8, 13/boss_add×2, 16/boss_add×4); right 0.85V/p0 (2/boss_add×8, 13/boss_add×2, 16/boss_add×4)
- 보스 강화: boss, enhanced — left 0.85V/p0 (2/boss_add×8, 16/boss_add×5); right 0.85V/p0 (2/boss_add×8, 16/boss_add×5); center 0.85V/p0 (2/boss_add×1, 12/boss_elite×1)

### S07
일반전 56개, 최초 학습 3, MB 3, 분열 1, 정예 2.

-   0s `opening_0000`: F06, opening — left 1.05V/p0 (15/normal×30, 16/normal×10, 18/normal×32); center 0.8V/p0 (15/normal×36, 16/normal×8, 18/normal×39, 19/normal×4); right 1.05V/p0 (15/normal×30, 16/normal×10, 18/normal×32)
-  10s `review_0010`: F06, repeat — left 0.85V/p0 (14/normal×3, 15/normal×24, 19/normal×6); right 0.85V/p0 (14/normal×3, 15/normal×24, 19/normal×6)
-  68s `learn_0068`: F05, teach — center 0.8V/p0 (14/normal×6, 15/normal×8, 21/normal×2)
-  80s `review_0080`: F01, repeat — left 1.05V/p0 (15/normal×30, 21/normal×3); right 1.05V/p0 (15/normal×30, 21/normal×3)
- 100s `mb_0100`: F09, b — center 0.8V/p0 (14/mb_b×1, 21/normal×3); left 0.9V/p0 (15/normal×12, 21/normal×10); right 0.9V/p0 (15/normal×12, 21/normal×10)
- 135s `learn_0135`: F07, teach — center 0.8V/p0 (15/normal×8, 21/normal×6, 26/normal×2)
- 140s `review_0140`: F01, repeat — center 0.95V/p0 (15/normal×36, 21/normal×10, 26/normal×2)
- 185s `application_0185`: F10, F05, F08, repeat — left 1.4V/p6 (17/normal×18); center 0.8V/p0 (15/normal×36, 21/normal×12); right 1.4V/p6_delayed (17/normal×18)
- 230s `elite_0230`: F09, elite — center 0.8V/march (3/elite×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 260s `mb_0260`: F09, d — center 0.8V/p0 (19/mb_d×1, 21/normal×3); left 0.9V/p0 (15/normal×12, 21/normal×10); right 0.9V/p0 (15/normal×12, 21/normal×10)
- 297s `split_0297`: F09, split — center 0.8V/march (23/split_parent×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 350s `elite_0350`: F09, elite — center 0.8V/march (10/elite×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 360s `application_0360`: F10, F05, F08, repeat — left 1.4V/p6 (17/normal×18); center 0.8V/p0 (15/normal×36, 21/normal×12); right 1.4V/p6_delayed (17/normal×18)
- 435s `mb_0435`: F09, c — center 0.8V/p0 (21/normal×3, 26/mb_c×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 보스 최초: boss, initial — left 0.85V/p0 (5/boss_add×18, 19/boss_add×6, 21/boss_add×6); right 0.85V/p0 (5/boss_add×18, 19/boss_add×6, 21/boss_add×6)
- 보스 반복 16s: boss, regular — left 0.85V/p0 (5/boss_add×9, 19/boss_add×3, 21/boss_add×3); right 0.85V/p0 (5/boss_add×9, 19/boss_add×3, 21/boss_add×3)
- 보스 강화: boss, enhanced — left 0.85V/p0 (5/boss_add×10, 21/boss_add×3, 26/boss_add×2); right 0.85V/p0 (5/boss_add×10, 21/boss_add×3, 26/boss_add×2)

### S08
일반전 60개, 최초 학습 3, MB 3, 분열 1, 정예 2.

-   0s `opening_0000`: F05, opening — left 1.05V/p0 (15/normal×40, 21/normal×34); center 0.8V/p0 (15/normal×48, 20/normal×4, 21/normal×38); right 1.05V/p0 (15/normal×40, 21/normal×34)
-  10s `review_0010`: F05, repeat — left 0.8V/p0 (15/normal×30, 21/normal×3); right 0.8V/p0 (15/normal×30, 21/normal×3)
-  32s `learn_0032`: F01, teach — center 0.95V/p0 (15/normal×8, 21/normal×6, 25/normal×2)
-  40s `review_0040`: F03, repeat — left 0.85V/p3_follow (15/normal×30, 23/normal×1, 25/normal×2); right 0.85V/p3_follow (15/normal×30, 23/normal×1, 25/normal×2)
- 120s `mb_0120`: F09, a — center 0.8V/p0 (21/normal×3, 23/mb_a×1); left 1.15V/p1 (15/normal×22); right 1.15V/p1_delayed (15/normal×22)
- 170s `learn_0170`: F07, teach — center 0.8V/p0 (15/normal×6, 21/normal×8, 27/normal×2)
- 180s `review_0180`: F03, repeat — left 0.85V/p3_follow (15/normal×28, 23/normal×1, 25/normal×2, 27/normal×2); right 0.85V/p3_follow (15/normal×28, 23/normal×1, 25/normal×2, 27/normal×2)
- 200s `application_0200`: F10, F05, F08, repeat — left 1.4V/p6 (17/normal×18); center 0.8V/p0 (15/normal×36, 21/normal×12); right 1.4V/p6_delayed (17/normal×18)
- 280s `elite_0280`: F09, elite — center 0.8V/march (3/elite×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 285s `mb_0285`: F09, c — center 0.8V/p0 (21/normal×3, 27/mb_c×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 330s `split_0330`: F09, split — center 0.8V/march (25/split_parent×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 380s `application_0380`: F10, F05, F08, repeat — left 1.4V/p6 (17/normal×18); center 0.8V/p0 (15/normal×36, 21/normal×12); right 1.4V/p6_delayed (17/normal×18)
- 400s `elite_0400`: F09, elite — center 0.8V/march (10/elite×1); left 0.9V/p0 (15/normal×22); right 0.9V/p0 (15/normal×22)
- 490s `mb_0490`: F09, b — center 0.8V/p0 (21/mb_b×1, 21/normal×3); left 0.9V/p0 (15/normal×12, 21/normal×10); right 0.9V/p0 (15/normal×12, 21/normal×10)
- 보스 최초: boss, initial — left 0.85V/p0 (2/boss_add×17, 20/boss_add×8, 25/boss_add×6, 27/boss_add×1); right 0.85V/p0 (2/boss_add×17, 20/boss_add×8, 25/boss_add×6, 27/boss_add×1)
- 보스 반복 15s: boss, regular — left 0.85V/p0 (2/boss_add×10, 20/boss_add×4, 25/boss_add×2); right 0.85V/p0 (2/boss_add×10, 20/boss_add×4, 25/boss_add×2)
- 보스 강화: boss, enhanced — left 0.85V/p0 (2/boss_add×10, 20/boss_add×5, 27/boss_add×1); right 0.85V/p0 (2/boss_add×10, 20/boss_add×5, 27/boss_add×1)

### S09
일반전 62개, 최초 학습 3, MB 3, 분열 1, 정예 3.

-   0s `opening_0000`: F05, opening — left 1.05V/p0 (15/normal×65, 25/normal×46); center 0.8V/p0 (15/normal×70, 25/normal×47, 28/normal×4); right 1.05V/p0 (15/normal×65, 25/normal×46)
-  10s `review_0010`: F08, repeat — left 1.4V/p6 (17/normal×36); right 1.4V/p6_delayed (17/normal×36)
-  42s `learn_0042`: F08, teach — center 0.9V/p0 (15/normal×14, 29/normal×2)
-  50s `review_0050`: F06, repeat — center 0.85V/p0 (19/normal×7, 21/normal×12, 29/normal×37)
- 118s `learn_0118`: F05, teach — center 0.8V/p0 (21/normal×6, 29/normal×8, 30/normal×2)
- 130s `review_0130`: F04, repeat — left 1.25V/p2 (29/normal×33, 30/normal×3); right 1.25V/p2 (29/normal×33, 30/normal×3)
- 145s `application_0145`: F10, F05, F08, repeat — left 1.4V/p6 (29/normal×24); center 0.8V/p0 (29/normal×42, 30/normal×14); right 1.4V/p6_delayed (29/normal×24)
- 170s `mb_0170`: F09, a — center 0.8V/p0 (24/mb_a×1, 30/normal×3); left 1.15V/p1 (29/normal×28); right 1.15V/p1_delayed (29/normal×28)
- 250s `elite_0250`: F09, elite — center 0.8V/march (17/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 325s `mb_0325`: F09, a — center 0.8V/p0 (17/mb_a×1, 30/normal×3); left 1.15V/p1 (29/normal×28); right 1.15V/p1_delayed (29/normal×28)
- 330s `split_0330`: F09, split — center 0.8V/evade_6035c3fdca63 (29/split_parent×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 340s `elite_0340`: F09, elite — center 0.8V/march (23/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 370s `application_0370`: F10, F05, F08, repeat — left 1.4V/p6 (29/normal×24); center 0.8V/p0 (29/normal×42, 30/normal×14); right 1.4V/p6_delayed (29/normal×24)
- 430s `elite_0430`: F09, elite — center 0.8V/march (21/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 485s `mb_0485`: F09, a — center 0.8V/p0 (29/mb_a×1, 30/normal×3); left 1.15V/p1 (29/normal×28); right 1.15V/p1_delayed (29/normal×28)
- 보스 최초: boss, initial — left 0.85V/p0 (28/boss_add×8, 29/boss_add×22, 30/boss_add×9); right 0.85V/p0 (28/boss_add×8, 29/boss_add×22, 30/boss_add×9)
- 보스 반복 15s: boss, regular — left 0.85V/p0 (28/boss_add×3, 29/boss_add×12, 30/boss_add×3); right 0.85V/p0 (28/boss_add×3, 29/boss_add×12, 30/boss_add×3)
- 보스 강화: boss, enhanced — left 0.85V/p0 (29/boss_add×12, 30/boss_add×5); right 0.85V/p0 (29/boss_add×12, 30/boss_add×5); center 0.85V/p0 (24/boss_elite×1, 29/boss_add×1)

### S10
일반전 73개, 최초 학습 3, MB 3, 분열 1, 정예 3.

-   0s `opening_0000`: F05, opening — left 1.05V/p0 (29/normal×65, 30/normal×49); center 0.8V/p0 (29/normal×70, 30/normal×51, 31/normal×4); right 1.05V/p0 (29/normal×65, 30/normal×49)
-  10s `review_0010`: F05, repeat — left 0.8V/p0 (29/normal×39, 30/normal×3); right 0.8V/p0 (29/normal×39, 30/normal×3)
- 113s `learn_0113`: F05, teach — center 0.8V/p0 (29/normal×8, 30/normal×6, 32/normal×2)
- 120s `review_0120`: F06, repeat — left 0.85V/p0 (19/normal×7, 29/normal×32, 32/normal×3); right 0.85V/p0 (19/normal×7, 29/normal×32, 32/normal×3)
- 160s `mb_0160`: F09, a — center 0.8V/p0 (24/mb_a×1, 32/normal×3); left 1.15V/p1 (29/normal×28); right 1.15V/p1_delayed (29/normal×28)
- 203s `learn_0203`: F07, teach — center 0.8V/p0 (29/normal×6, 32/normal×8, 33/normal×2)
- 210s `review_0210`: F07, repeat — center 0.8V/p0 (29/normal×40, 32/normal×14, 33/normal×2)
- 235s `application_0235`: F10, F05, F08, repeat — left 1.4V/p6 (29/normal×24); center 0.8V/p0 (29/normal×42, 32/normal×14); right 1.4V/p6_delayed (29/normal×24)
- 290s `elite_0290`: F09, elite — center 0.8V/march (17/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 310s `mb_0310`: F09, b — center 0.8V/p0 (31/mb_b×1, 32/normal×3); left 0.9V/p0 (29/normal×15, 32/normal×13); right 0.9V/p0 (29/normal×15, 32/normal×13)
- 396s `split_0396`: F09, split — center 0.8V/evade_6035c3fdca63 (29/split_parent×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 410s `elite_0410`: F09, elite — center 0.8V/march (23/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 455s `application_0455`: F10, F05, F08, repeat — left 1.4V/p6 (29/normal×24); center 0.8V/p0 (29/normal×42, 32/normal×14); right 1.4V/p6_delayed (29/normal×24)
- 510s `elite_0510`: F09, elite — center 0.8V/march (21/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 560s `mb_0560`: F09, c — center 0.8V/p0 (32/normal×3, 33/mb_c×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 보스 최초: boss, initial — left 0.85V/p0 (2/boss_add×21, 31/boss_add×7, 32/boss_add×13, 33/boss_add×1); right 0.85V/p0 (2/boss_add×21, 31/boss_add×7, 32/boss_add×13, 33/boss_add×1)
- 보스 반복 16s: boss, regular — left 0.85V/p0 (2/boss_add×12, 31/boss_add×2, 32/boss_add×6); right 0.85V/p0 (2/boss_add×12, 31/boss_add×2, 32/boss_add×6)
- 보스 강화: boss, enhanced — left 0.85V/p0 (2/boss_add×12, 32/boss_add×7, 33/boss_add×1); right 0.85V/p0 (2/boss_add×12, 32/boss_add×7, 33/boss_add×1)

### S11
일반전 80개, 최초 학습 3, MB 3, 분열 1, 정예 3.

-   0s `opening_0000`: F08, opening — left 1.4V/p6 (29/normal×114); center 0.95V/p0 (29/normal×131, 35/normal×4); right 1.4V/p6_delayed (29/normal×114)
-  10s `review_0010`: F08, repeat — left 1.4V/p6 (35/normal×36); right 1.4V/p6_delayed (35/normal×36)
- 103s `learn_0103`: F04, teach — center 0.8V/p0 (29/normal×8, 32/normal×6, 36/normal×2)
- 110s `review_0110`: F04, repeat — center 0.8V/p0 (29/normal×36, 32/normal×10, 36/normal×2)
- 140s `mb_0140`: F09, a — center 0.8V/p0 (29/mb_a×1, 36/normal×3); left 1.15V/p1 (29/normal×28); right 1.15V/p1_delayed (29/normal×28)
- 200s `learn_0200`: F07, teach — center 0.8V/p0 (29/normal×6, 34/normal×2, 36/normal×8)
- 210s `review_0210`: F04, repeat — center 0.8V/p0 (29/normal×34, 32/normal×12, 34/normal×2)
- 235s `application_0235`: F10, F05, F08, repeat — left 1.4V/p6 (36/normal×24); center 0.8V/p0 (29/normal×42, 36/normal×14); right 1.4V/p6_delayed (36/normal×24)
- 320s `elite_0320`: F09, elite — center 0.8V/march (17/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 345s `mb_0345`: F09, c — center 0.8V/p0 (34/mb_c×1, 36/normal×3); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 429s `split_0429`: F09, split — center 0.8V/march (36/split_parent×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 440s `elite_0440`: F09, elite — center 0.8V/march (23/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 495s `application_0495`: F10, F05, F08, repeat — left 1.4V/p6 (36/normal×24); center 0.8V/p0 (29/normal×42, 36/normal×14); right 1.4V/p6_delayed (36/normal×24)
- 550s `elite_0550`: F09, elite — center 0.8V/march (21/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 620s `mb_0620`: F09, b — center 0.8V/p0 (21/mb_b×1, 36/normal×3); left 0.9V/p0 (29/normal×15, 36/normal×13); right 0.9V/p0 (29/normal×15, 36/normal×13)
- 보스 최초: boss, initial — left 0.85V/p0 (2/boss_add×16, 34/boss_add×1, 35/boss_add×16, 36/boss_add×12); right 0.85V/p0 (2/boss_add×16, 34/boss_add×1, 35/boss_add×16, 36/boss_add×12)
- 보스 반복 15s: boss, regular — left 0.85V/p0 (2/boss_add×7, 35/boss_add×9, 36/boss_add×6); right 0.85V/p0 (2/boss_add×7, 35/boss_add×9, 36/boss_add×6)
- 보스 강화: boss, enhanced — left 0.85V/p0 (2/boss_add×12, 34/boss_add×1, 35/boss_add×9); right 0.85V/p0 (2/boss_add×12, 34/boss_add×1, 35/boss_add×9)

### S12
일반전 93개, 최초 학습 3, MB 4, 분열 1, 정예 3.

-   0s `opening_0000`: F06, opening — left 1.05V/p0 (19/normal×26, 29/normal×52, 32/normal×43); center 0.8V/p0 (19/normal×24, 29/normal×56, 32/normal×47, 38/normal×4); right 1.05V/p0 (19/normal×26, 29/normal×52, 32/normal×43)
-  10s `review_0010`: F06, repeat — left 0.85V/p0 (29/normal×31, 36/normal×3, 38/normal×8); right 0.85V/p0 (29/normal×31, 36/normal×3, 38/normal×8)
- 101s `learn_0101`: F07, teach — center 0.8V/p0 (29/normal×6, 36/normal×8, 39/normal×2)
- 110s `review_0110`: F07, repeat — center 0.8V/p0 (29/normal×40, 36/normal×14, 39/normal×2)
- 155s `mb_0155`: F09, b — center 0.8V/p0 (31/mb_b×1, 36/normal×3); left 0.9V/p0 (29/normal×15, 36/normal×13); right 0.9V/p0 (29/normal×15, 36/normal×13)
- 182s `learn_0182`: F07, teach — center 0.8V/p0 (29/normal×6, 36/normal×8, 40/normal×2)
- 190s `review_0190`: F06, repeat — left 0.85V/p0 (29/normal×31, 36/normal×3, 38/normal×6, 40/normal×2); right 0.85V/p0 (29/normal×31, 36/normal×3, 38/normal×6, 40/normal×2)
- 220s `application_0220`: F10, F05, F08, repeat — left 1.4V/p6 (36/normal×24); center 0.8V/p0 (29/normal×42, 36/normal×14); right 1.4V/p6_delayed (36/normal×24)
- 345s `mb_0345`: F09, c — center 0.8V/p0 (36/normal×3, 39/mb_c×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 360s `elite_0360`: F09, elite — center 0.8V/march (17/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 490s `elite_0490`: F09, elite — center 0.8V/march (23/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 495s `split_0495`: F09, split — center 0.8V/march (36/split_parent×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 500s `mb_0500`: F09, d — center 0.8V/p0 (36/normal×3, 38/mb_d×1); left 0.9V/p0 (29/normal×15, 36/normal×13); right 0.9V/p0 (29/normal×15, 36/normal×13)
- 570s `application_0570`: F10, F05, F08, repeat — left 1.4V/p6 (36/normal×24); center 0.8V/p0 (29/normal×42, 36/normal×14); right 1.4V/p6_delayed (36/normal×24)
- 640s `elite_0640`: F09, elite — center 0.8V/march (21/elite×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 745s `mb_0745`: F09, c — center 0.8V/p0 (36/normal×3, 40/mb_c×1); left 0.9V/p0 (29/normal×28); right 0.9V/p0 (29/normal×28)
- 보스 최초: boss, initial — left 0.85V/p0 (5/boss_add×24, 28/boss_add×10, 38/boss_add×12, 39/boss_add×1, 40/boss_add×1); right 0.85V/p0 (5/boss_add×24, 28/boss_add×10, 38/boss_add×12, 39/boss_add×1, 40/boss_add×1)
- 보스 반복 16s: boss, regular — left 0.85V/p0 (5/boss_add×14, 28/boss_add×6, 38/boss_add×4); right 0.85V/p0 (5/boss_add×14, 28/boss_add×6, 38/boss_add×4)
- 보스 강화: boss, enhanced — left 0.85V/p0 (5/boss_add×14, 28/boss_add×8, 39/boss_add×1, 40/boss_add×1); right 0.85V/p0 (5/boss_add×14, 28/boss_add×8, 39/boss_add×1, 40/boss_add×1)

### S13
일반전 79개, 최초 학습 3, MB 3, 분열 1, 정예 4.

-   0s `opening_0000`: F06, opening — left 1.05V/p0 (29/normal×72, 32/normal×107, 38/normal×36); center 0.8V/p0 (29/normal×80, 32/normal×118, 38/normal×36, 41/normal×4); right 1.05V/p0 (29/normal×72, 32/normal×107, 38/normal×36)
-   9s `review_0009`: F06, repeat — left 0.85V/p0 (29/normal×44, 36/normal×3, 41/normal×10); right 0.85V/p0 (29/normal×44, 36/normal×3, 41/normal×10)
- 141s `learn_0141`: F03, teach — center 0.85V/p3_follow (24/normal×2, 29/normal×8, 32/normal×4, 43/normal×2)
- 153s `review_0153`: F08, repeat — center 0.9V/p0 (29/normal×70, 43/normal×2)
- 170s `mb_0170`: F09, b — center 0.8V/p0 (36/normal×3, 37/mb_b×1); left 0.9V/p0 (29/normal×20, 36/normal×18); right 0.9V/p0 (29/normal×20, 36/normal×18)
- 238s `learn_0238`: F07, teach — center 0.8V/p0 (29/normal×6, 36/normal×8, 42/normal×2)
- 243s `review_0243`: F08, repeat — center 0.9V/p0 (29/normal×70, 42/normal×2)
- 270s `application_0270`: F10, F05, F08, repeat — left 1.4V/p6 (36/normal×34); center 0.8V/p0 (29/normal×60, 36/normal×20); right 1.4V/p6_delayed (36/normal×34)
- 279s `elite_0279`: F09, elite — center 0.8V/march (29/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 340s `mb_0340`: F09, c — center 0.8V/p0 (36/normal×3, 42/mb_c×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 360s `elite_0360`: F09, elite — center 0.8V/march (31/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 396s `split_0396`: F09, split — center 0.8V/march (43/split_parent×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 441s `elite_0441`: F09, elite — center 0.8V/march (36/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 470s `application_0470`: F10, F05, F08, repeat — left 1.4V/p6 (36/normal×34); center 0.8V/p0 (29/normal×60, 36/normal×20); right 1.4V/p6_delayed (36/normal×34)
- 522s `elite_0522`: F09, elite — center 0.8V/march (37/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 580s `mb_0580`: F09, a — center 0.8V/p0 (36/normal×3, 43/mb_a×1); left 1.15V/p1 (29/normal×38); right 1.15V/p1_delayed (29/normal×38)
- 보스 최초: boss, initial — left 0.85V/p0 (29/boss_add×34, 41/boss_add×18, 42/boss_add×2, 43/boss_add×10); right 0.85V/p0 (29/boss_add×34, 41/boss_add×18, 42/boss_add×2, 43/boss_add×10)
- 보스 반복 15s: boss, regular — left 0.85V/p0 (29/boss_add×18, 41/boss_add×6, 43/boss_add×6); right 0.85V/p0 (29/boss_add×18, 41/boss_add×6, 43/boss_add×6)
- 보스 강화: boss, enhanced — left 0.85V/p0 (29/boss_add×18, 41/boss_add×4, 42/boss_add×1, 43/boss_add×7); right 0.85V/p0 (29/boss_add×18, 41/boss_add×4, 42/boss_add×1, 43/boss_add×7)

### S14
일반전 93개, 최초 학습 3, MB 4, 분열 1, 정예 4.

-   0s `opening_0000`: F05, opening — left 1.05V/p0 (29/normal×126, 32/normal×94); center 0.8V/p0 (29/normal×140, 32/normal×103, 45/normal×4); right 1.05V/p0 (29/normal×126, 32/normal×94)
-   9s `review_0009`: F05, repeat — left 0.8V/p0 (29/normal×54, 45/normal×3); right 0.8V/p0 (29/normal×54, 45/normal×3)
-  95s `learn_0095`: F06, teach — center 0.85V/p0 (29/normal×3, 41/normal×3, 44/normal×2, 45/normal×8)
- 108s `review_0108`: F07, repeat — left 0.8V/p0 (29/normal×52, 44/normal×2, 45/normal×3); right 0.8V/p0 (29/normal×52, 44/normal×2, 45/normal×3)
- 170s `mb_0170`: F09, b — center 0.8V/p0 (37/mb_b×1, 45/normal×3); left 0.9V/p0 (29/normal×20, 45/normal×18); right 0.9V/p0 (29/normal×20, 45/normal×18)
- 214s `learn_0214`: F07, teach — center 0.8V/p0 (29/normal×6, 45/normal×8, 46/normal×2)
- 225s `review_0225`: F06, repeat — center 0.85V/p0 (29/normal×49, 44/normal×9, 45/normal×20, 46/normal×2)
- 245s `application_0245`: F10, F05, F08, repeat — left 1.4V/p6 (36/normal×34); center 0.8V/p0 (29/normal×60, 45/normal×20); right 1.4V/p6_delayed (36/normal×34)
- 315s `elite_0315`: F09, elite — center 0.8V/march (29/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 350s `mb_0350`: F09, d — center 0.8V/p0 (44/mb_d×1, 45/normal×3); left 0.9V/p0 (29/normal×20, 45/normal×18); right 0.9V/p0 (29/normal×20, 45/normal×18)
- 414s `elite_0414`: F09, elite — center 0.8V/march (31/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 462s `split_0462`: F09, split — center 0.8V/march (45/split_parent×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 510s `application_0510`: F10, F05, F08, repeat — left 1.4V/p6 (36/normal×34); center 0.8V/p0 (29/normal×60, 45/normal×20); right 1.4V/p6_delayed (36/normal×34)
- 522s `elite_0522`: F09, elite — center 0.8V/march (36/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 535s `mb_0535`: F09, c — center 0.8V/p0 (45/normal×3, 46/mb_c×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 621s `elite_0621`: F09, elite — center 0.8V/march (37/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 700s `mb_0700`: F09, b — center 0.8V/p0 (45/mb_b×1, 45/normal×3); left 0.9V/p0 (29/normal×20, 45/normal×18); right 0.9V/p0 (29/normal×20, 45/normal×18)
- 보스 최초: boss, initial — left 0.85V/p0 (29/boss_add×38, 44/boss_add×14, 45/boss_add×16, 46/boss_add×2); right 0.85V/p0 (29/boss_add×38, 44/boss_add×14, 45/boss_add×16, 46/boss_add×2)
- 보스 반복 16s: boss, regular — left 0.85V/p0 (29/boss_add×18, 44/boss_add×5, 45/boss_add×9); right 0.85V/p0 (29/boss_add×18, 44/boss_add×5, 45/boss_add×9)
- 보스 강화: boss, enhanced — left 0.85V/p0 (29/boss_add×19, 44/boss_add×4, 45/boss_add×8, 46/boss_add×1); right 0.85V/p0 (29/boss_add×19, 44/boss_add×4, 45/boss_add×8, 46/boss_add×1)

### S15
일반전 99개, 최초 학습 3, MB 4, 분열 1, 정예 4.

-   0s `opening_0000`: F02, opening — left 1.15V/p1 (29/normal×172, 45/normal×54); center 0.8V/p0 (29/normal×189, 45/normal×60, 48/normal×4); right 1.15V/p1_delayed (29/normal×172, 45/normal×54)
-   9s `review_0009`: F08, repeat — left 1.4V/p6 (48/normal×51); right 1.4V/p6_delayed (48/normal×51)
- 140s `learn_0140`: F06, teach — center 0.85V/p0 (22/normal×2, 29/normal×3, 44/normal×3, 45/normal×8)
- 153s `review_0153`: F07, repeat — center 0.8V/p0 (22/normal×2, 29/normal×58, 45/normal×20)
- 170s `mb_0170`: F09, a — center 0.8V/p0 (43/mb_a×1, 45/normal×3); left 1.15V/p1 (29/normal×38); right 1.15V/p1_delayed (29/normal×38)
- 286s `learn_0286`: F06, teach — center 0.85V/p0 (29/normal×3, 44/normal×3, 45/normal×8, 47/normal×2)
- 297s `review_0297`: F06, repeat — center 0.85V/p0 (29/normal×49, 45/normal×20, 47/normal×11)
- 320s `application_0320`: F10, F05, F08, repeat — left 1.4V/p6 (48/normal×34); center 0.8V/p0 (29/normal×60, 45/normal×20); right 1.4V/p6_delayed (48/normal×34)
- 342s `elite_0342`: F09, elite — center 0.8V/march (29/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 390s `mb_0390`: F09, d — center 0.8V/p0 (45/normal×3, 47/mb_d×1); left 0.9V/p0 (29/normal×20, 45/normal×18); right 0.9V/p0 (29/normal×20, 45/normal×18)
- 441s `elite_0441`: F09, elite — center 0.8V/march (31/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 495s `split_0495`: F09, split — center 0.8V/march (48/split_parent×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 549s `elite_0549`: F09, elite — center 0.8V/march (36/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 555s `application_0555`: F10, F05, F08, repeat — left 1.4V/p6 (48/normal×34); center 0.8V/p0 (29/normal×60, 45/normal×20); right 1.4V/p6_delayed (48/normal×34)
- 585s `mb_0585`: F09, b — center 0.8V/p0 (45/mb_b×1, 45/normal×3); left 0.9V/p0 (29/normal×20, 45/normal×18); right 0.9V/p0 (29/normal×20, 45/normal×18)
- 657s `elite_0657`: F09, elite — center 0.8V/march (37/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 760s `mb_0760`: F09, c — center 0.8V/p0 (40/mb_c×1, 45/normal×3); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 보스 최초: boss, initial — left 0.85V/p0 (29/boss_add×40, 40/boss_add×2, 47/boss_add×20, 48/boss_add×14); right 0.85V/p0 (29/boss_add×40, 40/boss_add×2, 47/boss_add×20, 48/boss_add×14)
- 보스 반복 15s: boss, regular — left 0.85V/p0 (29/boss_add×20, 47/boss_add×6, 48/boss_add×8); right 0.85V/p0 (29/boss_add×20, 47/boss_add×6, 48/boss_add×8)
- 보스 강화: boss, enhanced — left 0.85V/p0 (29/boss_add×20, 40/boss_add×1, 47/boss_add×5, 48/boss_add×8); right 0.85V/p0 (29/boss_add×20, 40/boss_add×1, 47/boss_add×5, 48/boss_add×8)

### S16
일반전 99개, 최초 학습 0, MB 4, 분열 1, 정예 4.

-   0s `opening_0000`: F05, F08, opening — left 1.4V/p6 (48/normal×228); center 0.8V/p0 (29/normal×140, 48/normal×128); right 1.4V/p6_delayed (48/normal×228)
- 120s `application_0120`: F10, F05, F08, repeat — left 1.4V/p6 (48/normal×34); center 0.8V/p0 (29/normal×60, 45/normal×20); right 1.4V/p6_delayed (48/normal×34)
- 200s `mb_0200`: F09, a — center 0.8V/p0 (29/mb_a×1, 45/normal×3); left 1.15V/p1 (29/normal×38); right 1.15V/p1_delayed (29/normal×38)
- 270s `application_0270`: F10, F05, F08, repeat — left 1.4V/p6 (48/normal×34); center 0.8V/p0 (29/normal×60, 45/normal×20); right 1.4V/p6_delayed (48/normal×34)
- 333s `elite_0333`: F09, elite — center 0.8V/march (29/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 370s `mb_0370`: F09, b — center 0.8V/p0 (37/mb_b×1, 45/normal×3); left 0.9V/p0 (29/normal×20, 45/normal×18); right 0.9V/p0 (29/normal×20, 45/normal×18)
- 432s `elite_0432`: F09, elite — center 0.8V/march (31/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 465s `application_0465`: F10, F05, F08, repeat — left 1.4V/p6 (48/normal×34); center 0.8V/p0 (29/normal×60, 45/normal×20); right 1.4V/p6_delayed (48/normal×34)
- 495s `split_0495`: F09, split — center 0.8V/march (48/split_parent×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 550s `mb_0550`: F09, c — center 0.8V/p0 (42/mb_c×1, 45/normal×3); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 558s `elite_0558`: F09, elite — center 0.8V/march (36/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 615s `application_0615`: F10, F05, F08, repeat — left 1.4V/p6 (48/normal×34); center 0.8V/p0 (29/normal×60, 45/normal×20); right 1.4V/p6_delayed (48/normal×34)
- 657s `elite_0657`: F09, elite — center 0.8V/march (37/elite×1); left 0.9V/p0 (29/normal×38); right 0.9V/p0 (29/normal×38)
- 740s `mb_0740`: F09, d — center 0.8V/p0 (44/mb_d×1, 45/normal×3); left 0.9V/p0 (29/normal×20, 45/normal×18); right 0.9V/p0 (29/normal×20, 45/normal×18)
- 780s `application_0780`: F10, F05, F08, repeat — left 1.4V/p6 (48/normal×34); center 0.8V/p0 (29/normal×60, 45/normal×20); right 1.4V/p6_delayed (48/normal×34)
- 보스 최초: boss, initial — left 0.85V/p0 (29/boss_add×44, 40/boss_add×2, 41/boss_add×18, 42/boss_add×2, 45/boss_add×18); right 0.85V/p0 (29/boss_add×44, 40/boss_add×2, 41/boss_add×18, 42/boss_add×2, 45/boss_add×18)
- 보스 반복 16s: boss, regular — left 0.85V/p0 (29/boss_add×22, 41/boss_add×4, 43/boss_add×4, 45/boss_add×8); right 0.85V/p0 (29/boss_add×22, 41/boss_add×4, 43/boss_add×4, 45/boss_add×8)
- 보스 강화: boss, enhanced — left 0.85V/p0 (29/boss_add×22, 40/boss_add×1, 41/boss_add×3, 42/boss_add×1, 43/boss_add×3, 45/boss_add×8); right 0.85V/p0 (29/boss_add×22, 40/boss_add×1, 41/boss_add×3, 42/boss_add×1, 43/boss_add×3, 45/boss_add×8)

