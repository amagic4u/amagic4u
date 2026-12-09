# 3D 모델 출처 및 라이선스 (STEP 2)

| 파일 | 상태 | 출처 | 라이선스 |
|---|---|---|---|
| `BLADE_blockout_v0.glb` | **임시 블록아웃 (TEMPORARY_BLOCKOUT)**. 최종 아트 아님 | 이 저장소의 `tools/make-blade-glb.ts` 가 `src/blade/rig.ts`, `src/blade/clips.ts`, `src/game/moves.ts` 데이터만으로 생성. 외부 모델·텍스처·애니메이션 사용 없음 | 저장소 자체 산출물 (제3자 권리 없음) |

- GLB 내부 표식: `asset.extras.assetStatus = "TEMPORARY_BLOCKOUT"`, `finalArt = false`
- 재생성: `node --experimental-strip-types tools/make-blade-glb.ts` (결정적 출력, 같은 입력이면 같은 SHA-256)
- STEP 1의 테스트 모델(Fox, Avocado)은 STEP 2 빌드에서 사용하지 않는다. STEP 1 디렉터리에는 그대로 보존.
