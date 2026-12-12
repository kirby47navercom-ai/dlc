# 탐정의 표정과 대사

대화창의 원화 기준은 [탐정 전신](../../art/hero.png)이다. 파일을 교체하지 않고 이 그림을 참조해 내장 이미지 생성기로 [대화용 흉상 아홉 컷](../../art/dialogue/detective_expressions.png)을 만들었다. 필드의 SD 캐릭터와 ComfyUI 보행 필름은 별도다.

[대화 원화 모음](../../art/dialogue/cast.tres)의 `expressions` 배열에서 아홉 장의 AtlasTexture를 편집한다. 각 칸은 418 × 418이다. 흉상은 어깨 끝의 투명 여백만 걷어내 같은 높이로 맞췄다. 얼굴과 목의 비율을 따로 바꾸지 않는다. 같은 사람이 이어서 말하면 이름표는 그대로 두고 `PaperMotion`에서 고개 각도와 시간을 조절한다.

[첫 사건](../../case/dialogue.tscn), [도시 이야기](../../city/story/Story.tscn), [주홍 균열](../../growth/redaction/archive.tres)의 대사는 한 줄에 한 마디씩 적는다. 탐정 뒤에 `@번호`를 붙이고 화자와 대사는 `|`로 나눈다. 번호를 생략하면 미소다. `탐정@1>3/650`은 미소로 말하다가 650밀리초 뒤 의심하는 표정으로 바뀐다는 뜻이다. 대화가 넘어가면 남은 시간은 취소한다. 증언의 `!` 표시는 그대로 유지한다.

| 번호 | 표정 |
| --- | --- |
| 1 | 미소 |
| 2 | 설명 |
| 3 | 의심 |
| 4 | 놀람 |
| 5 | 웃음 |
| 6 | 윙크 |
| 7 | 토라짐 |
| 8 | 울먹임 |
| 9 | 결의 |

첫 화면에는 모든 표정이 있다. 검열 직후에는 흉상이 감춰진다. 대화지가 돌아오면 미소, 설명, 의심, 놀람, 결의가 보인다. 레벨 6 또는 ‘표정과 반사광’에서 웃음, 윙크, 토라짐, 울먹임까지 돌아온다. ‘표정과 반사광’은 주민에게도 적용된다.

## 이미지 생성에 사용한 원문

```text
Make one professional transparent PNG game sprite atlas. Square format, exactly a 3 by 3 grid of NINE separate high resolution anime BUST portraits. The supplied image is the character reference for our original adult female steampunk detective. Match her closely in EVERY frame: slim mature young adult face, warm brown high ponytail with a dark red bow and one small round brass button, parted wispy fringe and long cheeks locks, bright deep ruby-red eyes, gold-yellow shoulder mantle, brass edging, near-black standing collar, ivory ruffled cravat and a small turquoise brooch. Same high-quality polished delicate dark brown ink, rich velvety luminous cel colors, jewel-like red iris highlights and painted anime hair, soft shadow. She's smart, perceptive, warm and a little funny.
One character per identical square cell. Strict uniform grid at x 1/6, 3/6, 5/6 and y 1/6, 3/6, 5/6, exactly the same FACE SIZE, top of ponytail, eye height, framing, and shoulder width. Each character faces a little to the viewer's right in the same near-front 3/4 angle. Center her face. Very readable CLOSE-UP head and upper shoulders down to the brooch only, no hands. Ponytail arranged along her left side, fully inside the cell. Keep clear transparent gutters between and around all cells, no hair strand touching any other image. Entire crown inside each cell. A neat rounded cutout at the shoulders. Clean transparent background, no white rim, bare cutout silhouettes. No backdrop, panels, borders, frames, cast shadow, lettering, emojis, decoration, labels or text at all.
Exactly nine DISTINCT, immediately readable facial acting beats in this specific order, left to right:
Row 1: (1) self-assured gentle knowing half-smile, mouth closed, direct lively eye contact; (2) attentive explaining a deduction with bright open eyes and a small open talking mouth; (3) narrowed eyes and one raised eyebrow, skeptical suspicious look, displeased frown.
Row 2: (4) startled surprised wide-eyed realization with a round open mouth; (5) delighted laughing with both eyes shut in happy arcs, open happy grin; (6) clever playful conspiratorial wink, one eye shut and one bright red eye open, mischievous grin.
Row 3: (7) flustered embarrassed and slightly pouting with pink cheek blush, glancing aside; (8) earnest and tenderly worried, wet eyes and furrowed brows curving up toward center, small trembling closed mouth; (9) fierce resolve, determined downward eyebrows and mouth open speaking firmly in indignation.
No costume change, no hat or glasses, no background. This needs to work as a uniform visual novel facial expression atlas.
```
