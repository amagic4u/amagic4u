# STEP 2.5 — 변경 파일, SHA-256 전후, 보존 확인

기준점: 커밋 `cd0e0ae` (STEP 2). 이 표는 커밋 직전 작업 트리 기준으로 생성.

## 1. 보존 확인 (`git diff --quiet cd0e0ae -- <경로>`, 미추적 파일 포함 확인)

| 대상 | 경로 | 결과 |
|---|---|---|
| STEP 0 문서 | `docs/step0` | 무변경 |
| STEP 1 문서 | `docs/step1` | 무변경 |
| STEP 2 문서 | `docs/step2` | 무변경 |
| STEP 1 프로젝트 전체 | `step1-tech-spike` | 무변경 |
| 기존 단위 테스트 (combat) | `step2-blade/tests/unit/combat.test.ts` | 무변경 |
| 기존 단위 테스트 (blade-anim) | `step2-blade/tests/unit/blade-anim.test.ts` | 무변경 |
| STEP 2 E2E 스크립트 | `step2-blade/tests/e2e/run-e2e-step2.cjs` | 무변경 |
| STEP 2 E2E 결과 | `step2-blade/tests/e2e/results/step2` | 무변경 |
| 블록아웃 모델 | `step2-blade/public/assets/models/BLADE_blockout_v0.glb` | 무변경 |
| 리그·클립·FK (contract.ts 신규만 추가) | `step2-blade/src/blade` | 무변경 |
| 기술 프레임 데이터 | `step2-blade/src/game/moves.ts` | 무변경 |
| 애니메이션 적용·전환 | `step2-blade/src/render/blade.ts` | 무변경 |
| 기존 단위 테스트 파일 12개 전체 | `step2-blade/tests/unit/*` (cd0e0ae 기준) | 무변경 |

## 2. 변경·신규 파일 SHA-256

| 구분 | 파일 | 변경 전 (cd0e0ae) | 변경 후 |
|---|---|---|---|
| 수정 | `step2-blade/README.md` | `de4b2fe0dd2975cdbfbff49f215a04e738ad5efd92e1e1bc516a174b935757e0` | `2b8b53ca0b45f6c2314f4a13994a8968af6b0a72692cbdc41327b77b5a93fe53` |
| 수정 | `step2-blade/index.html` | `698c195f78c4b289c78fc84615d8c8b08dca71b1a8b99dc5626f9ce3d31bc60b` | `499100c4ad4b2a424641c4f56ac79df451809fe88668ee155d7c611b5138b5cb` |
| 수정 | `step2-blade/src/game/combat.ts` | `1e16d8ce1623ef3a3ec8ba3150d2c618cd4686f1bd540f809a8ee04e0441924a` | `d2b2a7893824ce3d6ba2334777f0322444af43bf2803be296b45d12ffcc52d76` |
| 수정 | `step2-blade/src/main.ts` | `7d745794e3cffcbd24f011f41fd5b448bb72bc94c0cecf4fc4ce1db358264541` | `a767f09b84612a397d9e089423a2714de36b669e31864de381506737573b44e6` |
| 수정 | `step2-blade/src/verify/bladeManual.ts` | `e60c03ac745cc3d0241713280644eb6c257c9789f2bb72fca39bff84ebcc8403` | `f69ac641fc15eaaaae6d50c6de223efefc708309ec4158c2b0f8320a8627dfb5` |
| 수정 | `step2-blade/src/verify/combatScenarios.ts` | `e5a8f6b70953d69d91cecccaf0443c2e1f05f8ba056086aef6ba2b8bcf460220` | `5d9dfaee4c3b5f1b4e03b3e254680b6115e32e4bcdf302942f63cc15d519fe34` |
| 수정 | `step2-blade/src/verify/panel.ts` | `6d356f5b1d2ef4e761fd521886e783e065d1539f68a14ea7a2d084b26a5580bf` | `e70cf17e9453045832e43c4a1d6bd13e307901e210afb5a23bb481eb02f41921` |
| 신규 | `docs/step2.5/00-step2.5-report.md` | `(신규)` | `68d371e216943cbf3b5b4247eaef00092d4d00e5e97a1d564881cc217f3e7470` |
| 신규 | `docs/step2.5/01-i24-analysis.md` | `(신규)` | `311c4004a128e7d20cf436b2babedf92f3b516318f0eb363205039c7bd2039e4` |
| 신규 | `docs/step2.5/02-android-device-results.md` | `(신규)` | `4530b6597113dc53a2ecc9a084e466d01193c89d573df796f7f7189024549454` |
| 신규 | `docs/step2.5/03-blade-model-contract.md` | `(신규)` | `265e0f7ee064bb911e5c932fb5e6180f18446c41d04137e305481fd3999e8d55` |
| 신규 | `docs/step2.5/04-visual-direction.md` | `(신규)` | `6a5d8b61aae64c6d2d9a46d39d3510914be4089ef679418a4704ddc7d5905acc` |
| 신규 | `docs/step2.5/evidence/i24-diagnose-after.json` | `(신규)` | `7854568e06e1b7cf19ee36e6084cf9f87c36088cb5911ad96995bb7cd386bef4` |
| 신규 | `docs/step2.5/evidence/i24-diagnose-before-cd0e0ae.json` | `(신규)` | `a06a22c126d79b1042784c0cfa16be5049f8674ba14acfaed450115a09faa0f1` |
| 신규 | `docs/step2.5/evidence/trace-60hz-before-after.sha256.txt` | `(신규)` | `e19c2cd368b337fc42e84c839e15caa18b5bb04df63dc678d3d91b695a66bdf4` |
| 신규 | `step2-blade/src/blade/contract.ts` | `(신규)` | `a840bcb52b37ec9379d6f909a9e9fc8a96f90f08ea75de281251413eb6ac0a02` |
| 신규 | `step2-blade/src/verify/deviceChecks.ts` | `(신규)` | `ad21c4ad52705943341f6321c5939436f73cb7ad467e96a658ecf1572b2f18a9` |
| 신규 | `step2-blade/tests/device-results/android-2026-12-03-w0kes84r01oxl42308p1.json` | `(신규)` | `0cb9f89e96ec70f3758d10e21950a5bb996bbbfa92114910c0348b4476c144a8` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/layout-640x269-emulated.png` | `(신규)` | `92b78031eb8ba5166200000a15269e0f4596919f67e699145e0b739b6fcc1b2e` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/layout-640x317-emulated.png` | `(신규)` | `a10e282d8272a6f1caf3cb5b05dadc4d9ff05b826545e1ed82e3e078d6f705e2` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/pc-attack.png` | `(신규)` | `90965d23397fca1427aad95f11d9e801b11474b447bad2cd042cced0dc4d6302` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/pc-report.json` | `(신규)` | `cd607c01b0ded7c268436203669ca1172a8ab80d5fa606d44ad4b30777beaacb` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/pc-storm.png` | `(신규)` | `56a50f9bfd969c96700aafef76945979fb9c71c4f598fda165b0a72899b77c42` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/pixel7-emulated-after-storm.png` | `(신규)` | `702a30fc82bdcbeb9eaba06e37a5720d9fe750cc35a8258c3a860b3916f6ac63` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/pixel7-emulated-landscape.png` | `(신규)` | `485a028508e3c3d4e4ef6f25c33e1a3e247858c1a2d428865cc69273e28bae25` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/pixel7-emulated-portrait.png` | `(신규)` | `632bf8fa978d6e153f6487aa3b35719301d88a289d2d726e47e1f601b2de7e09` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/pixel7-emulated-verify-panel.png` | `(신규)` | `f66ebb3735c747078452915fd56692d03ed2cae2bb223d164d92d9c40414db8f` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/results-run1-without-soak.json` | `(신규)` | `46c86fa4abff5b5a724af13afc2bb3ec06f41c69aa7dd996fae282ce951799af` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/results.json` | `(신규)` | `53bcc2d2609cae7d7a1aece88081f3ff195ddf91fb4997bbc05e294ab2fbb335` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/run-log-with-soak.txt` | `(신규)` | `7b0b35d52d2b6720535ce359adfd1d902cafb86462dd23786b7c450a026201d6` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/visibility-412x892-emulated.png` | `(신규)` | `79d9ac1737bbd16cb2162888e95e2d33ffb57a851f3d2c8b2f5e33f5eda70977` |
| 신규 | `step2-blade/tests/e2e/results/step2.5/visibility-640x269-emulated.png` | `(신규)` | `ea2ef1262c368b9d48a8b3fdeed64f871a264c5de95f61f135aa921fa673028f` |
| 신규 | `step2-blade/tests/e2e/run-e2e-step2_5.cjs` | `(신규)` | `310bee02622c3c3534462645203ba273c49d0411720bb776e78da8cfce9b756b` |
| 신규 | `step2-blade/tests/unit/blade-contract.test.ts` | `(신규)` | `6719e07ef8cd0ff348a39b54d6ca7f2fd4884b8a02da807886cb4db9e63ffadb` |
| 신규 | `step2-blade/tests/unit/i24-tick.test.ts` | `(신규)` | `b9ecf943491cb63cf56120276152cd8c2f635747cb6b14cbeffa482fcc1e27eb` |
| 신규 | `step2-blade/tools/i24-diagnose.ts` | `(신규)` | `58d5523fee4cb1a9eeb3daf096c0c3a41cb4d39c5c45bebad39ec26a1ae55e2c` |
| 신규 | `step2-blade/tools/i24-trace60.ts` | `(신규)` | `fd2984bd1825a8bd2cd5336b53230d4e4fc0ab3b755e0c727923cb332a21fa67` |

## 3. Git diff 통계 (수정 파일, cd0e0ae 대비)

```
 living-core-web/step2-blade/README.md              |  4 ++
 living-core-web/step2-blade/index.html             |  9 +++++
 living-core-web/step2-blade/src/game/combat.ts     | 43 ++++++++++++++++++++--
 living-core-web/step2-blade/src/main.ts            | 43 +++++++++++++++++++++-
 .../step2-blade/src/verify/bladeManual.ts          |  7 ++++
 .../step2-blade/src/verify/combatScenarios.ts      | 32 ++++++++++++++++
 living-core-web/step2-blade/src/verify/panel.ts    | 41 ++++++++++++++++++---
 7 files changed, 168 insertions(+), 11 deletions(-)
```

- 전체 diff: `git diff cd0e0ae -- living-core-web` (신규 파일은 커밋에 포함)
- 커밋 해시: 최종 보고 참조 (이 문서는 커밋에 포함되므로 자기 해시를 담을 수 없음)
