# 탐정의 제자리 걷기

[한 장의 입력 그림](dlc-detective-walk-white-576.png)을 ComfyUI의 MiniMax H3 첫 프레임과 마지막 프레임에 함께 연결했다. 고정 시점의 흰 배경에서 오른쪽을 향해 두 걸음을 걷는다. 모델이 그린 동작은 [게임용 24컷](../walk-cycle.jpg)에서 볼 수 있다.

## 다시 생성하기

1. 이 폴더의 입력 PNG를 ComfyUI의 `input`에 복사한다. [워크플로](detective-walk.json)를 ComfyUI에서 열고 입력 이미지 이름을 확인한다.
2. MiniMax H3 FL2VA, Qwen3VL 32B, 비디오 VAE, Turbo 8단계 LoRA의 파일명이 로컬 설치와 일치하는지 확인한다. 시드는 26121273, 해상도는 576×576, 초당 24장이다. 영상과 동일한 배치의 PNG 39장을 함께 저장한다.
3. Node.js와 FFmpeg가 있는 환경에서 다음 명령으로 배경을 분리하고 시트를 묶는다. 입력은 PNG 폴더이며 세 번째 인수는 첫 파일 번호다. 예를 들어 `f_00040_.png`부터라면 40을 준다. 출력은 별도 폴더로 지정한다.

```powershell
node pack-walk.cjs "ComfyUI/output/dlc-detective/white1" "walk-output" 1
```

이 도구는 이 탐정과 구도에 맞춰져 있다. 다른 인물이나 구도에서는 눈과 칼라를 보호하는 영역을 다시 지정한다. 새로 생성할 때는 보행 횟수, 첫발, 두 번째 접지, 얼굴과 발의 흔들림을 다시 확인한다.

## 게임에 적용하기

- `walk_full.png`는 7열 6행, 38장이다. 끝의 빈 4칸은 재생하지 않는다. `frames`의 38번은 영상의 마지막 자세를 맞추려고 0번을 복사한 것이다. 시트에서는 이 마지막 중복을 뺐다.
- `walk_cycle.png`는 흰 테두리를 포함한 6열 4행, 24장이다. `walk.json`에 원본 순번과 셀 정보가 있다. 모든 셀은 576×576이며 발 기준점은 (354, 532)다. 수평 위치와 크기는 고정하고 부츠의 바닥만 맞춘다.
- Godot에 넣을 때는 테두리 없는 `walk_ink.png`를 [프로젝트의 walk_cycle.png](../../art/sd/detective/walk_cycle.png)로 복사한다. 필드 캐릭터의 공통 셰이더가 화면에서 약 1px의 흰 외곽선을 한 번 그린다. 인스펙터의 Shader Parameters에서 `outline_px`로 두께를 조절한다.
- [탐정 씬](../../actors/detective.tscn)의 Art → Walk → SpriteFrames에서 0·12번이 각각의 첫 접지다. 64px 이동하면 한 걸음이 된다. 왼쪽은 오른쪽과 같은 순서로 좌우만 반전한다. 그림을 바꾸면 Art의 `walk_soles`와 [검사 기준](../../tests/cast_scale.gd)도 확인한다.
