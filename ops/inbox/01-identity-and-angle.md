# 01: does the image model hold her style? (G0 identity check, G1 one other angle)

Do this as soon as step 00 is done (signed in, the page's facts recorded). It does not wait for the lead.

**Upload:** only `ops/kit/character-sheet.png`: the illustrator's own painting of the child (walking, side view, facing
right) on white. She has agreed to this use.

**Settings:** the newest Seedream image model the page offers; ratio 1:1; the highest resolution the account's plan
includes without extra cost; everything else as the page defaults. Keep the generations private if the page offers the
choice. If the page asks what the reference image is for, choose the option that keeps both the character and the style,
and write down which options exist.

**Budget:** at most 6 presses of the generate button for this whole file. Stop a test as soon as it passes.

## G0, the identity check (up to 3 tries)

Try 1, prompt verbatim:

> Keep the character of the reference image exactly: a small child with short brown hair, a large black oval eye, a pink
> blush on the cheek, a red scarf whose tail hangs down behind the back, a soft yellow coat with wide round sleeves, brown
> trousers and dark grey shoes. Change only the pose: the child now stands still and relaxed, arms hanging by the sides,
> feet together on the ground. Strict side view, facing right, whole body in frame, the same size as in the reference. The
> same hand-painted watercolour picture-book illustration: soft flat watercolour washes with gentle paper grain, a thin
> dark-brown hand-drawn outline, the same colours and proportions. Not 3D, not a photo, not anime, no glossy shading.
> Plain pure white background, no cast shadow, no ground, no text, no border, no watermark.

Look at every image at full size and write in the log, in plain words: is it the same child (the face's shape, the hair,
the eye, the blush, the scarf and its tail, the coat's round sleeve, the trousers, the shoes)? is it the same paint (soft
washes with grain, a thin brown line, no gloss, nothing three-dimensional)? is it standing, in strict side view facing
right, whole body in frame, on plain white? Save the best image of the try, the file as downloaded and not a screenshot,
as `ops/out/G0-a.png`, and a contact sheet of all the images of the try as `ops/out/G0-a-all.jpg`.

If try 1 passes on all three questions, G0 is done. If not, try 2 (`G0-b`) with this prompt, which says the same in
Chinese (reports say this model family follows Chinese well):

> 保持参考图中的角色完全不变：短棕发、黑色大椭圆眼睛、脸颊腮红、身后垂着尾巴的红围巾、黄色宽圆袖外套、棕色裤子、深灰色鞋子。只改变姿势：孩子站立不动、放松，双臂自然下垂，双脚并拢站在地上。严格侧面，面向右侧，全身入画，大小与参考图一致。保持同样的手绘水彩绘本插画风格：柔和的水彩平涂、淡淡的纸张纹理、细的深棕色手绘线条，颜色和比例不变。不要3D，不要照片，不要动漫风，不要高光质感。纯白背景，无投影，无地面，无文字，无边框，无水印。

Try 3 (`G0-c`) only if both fail: the better of the two prompts with the reference's strength or fidelity setting raised,
if the page has one; say what you changed.

If no try passes, stop this file there, say so plainly in `ops/STATUS.md` with what goes wrong (a different face? a
glossy or 3D look? anime? the wrong view?), and do not run G1.

## G1, one other angle (up to 2 tries; for the owner to look at, nothing depends on it)

Reference: `ops/kit/character-sheet.png` alone (not a G0 result). Prompt verbatim:

> The same character as the reference image, in the same hand-painted watercolour picture-book style, with the same
> colours, proportions and thin dark-brown outline. Change only the viewing angle: the child stands still, seen in
> three-quarter front view, the body and the head turned halfway toward the viewer, still facing toward the right; both
> eyes visible; the red scarf's tail hangs behind the far shoulder. Whole body in frame. Not 3D, not a photo, not anime.
> Plain pure white background, no cast shadow, no ground, no text, no border, no watermark.

Save the best image as `ops/out/G1-a.png` (a second try as `G1-b.png`), and write in the log what the model invented
that the painting does not show (the far side of the face, the scarf's knot, the coat's front) and whether it still looks
like her child.

## Then

Commit and push as `ops/README.md` says, with the log. Go on to the next inbox file if there is one; else check in as
the README says.
