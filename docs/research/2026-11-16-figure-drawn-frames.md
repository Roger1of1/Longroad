# Drawn frames for the figure: how comparable projects make AI frame-by-frame character animation

16 November 2026, branch `claude/v3-frames-docs` (from `claude/product-v3` at `d91eee25`). This is the research behind
[D-UI-21](../specs/ui-design-decisions.md) (the figure as drawn frames, AI-made imagery allowed for the figure's animation, a
prototype first). It records seven research notes of the same day and follows the lead's synthesis for the owner, which was
written in Chinese; its structure, conclusions and decision table are the lead's accepted reading. **Nothing was generated,
measured or built for this document.** Every number below is either a source's own figure or an estimate, and says which.
Many primary pages could not be opened from the research sessions; where a claim rests on a search-engine summary, it says so.

Evidence labels used throughout, as the notes gave them: *vendor documentation*, *vendor marketing*, *third-party guide or
reseller*, *practitioner report*, *SEO comparison*, *secondary press*, *research paper*, and *search summary only* where the
page itself could not be read.

## 1. The question and the answer

The owner asked three things on 16 November 2026: can the illustrator's original painting be the character reference, can an
AI model produce the animation from it, and can Dreamina fill in the images that are missing (other angles, in-betweens). He
also asked how comparable projects do this.

The answer, in four parts:

1. **The original as identity and style reference is the common starting point.** Every pipeline, tool guide and Chinese
   practitioner write-up found starts from one clean still of the character. ByteDance's own Seedance prompt guide goes further:
   a single-person image is the preferred character reference, not a three-view sheet
   ([Volcengine Ark Seedance 2.0 prompt guide](https://docs.volcengine.com/docs/82379/2222480), vendor documentation). The
   illustrator's side-view painting is therefore already the right reference; there is no need to have an AI assemble a
   turnaround first.
2. **The action should come from the team's rig, not from the model's own invention.** The failures practitioners record are
   the model drifting, changing the face, or returning an almost still clip when left to invent the motion (section 3). The
   rig can render any action as a blocking video and as key poses, which is exactly the input the motion-transfer tools and the
   first/last-frame modes take. The division of labour the lead accepted is: the original decides *what the figure looks
   like*, the rig decides *how it moves*, and the model only *repaints each frame in her watercolour*.
3. **The model repaints frames.** Dreamina can be one of the main tools: Seedream to repaint the rig's key poses in her style,
   Seedance's first/last-frame mode to fill between two pinned key poses, and its Omni reference mode to follow the rig's
   blocking video. Three conditions apply: the illustrator's agreement before anything of hers is uploaded (the owner reported
   it on 16 November 2026; section 7), a paid plan or the API for anything shipped (free output is watermarked and
   non-commercial), and a dated copy of the terms in force.
4. **Nothing comparable has been published for a painterly character, so a prototype decides.** No shipped project was found
   that drives a video or image model from a 2D rig to repaint an illustrator's character frame by frame and publishes frame
   counts, reject rates or clean-up hours, and nobody has tested any of these tools on a watercolour or picture-book figure
   (section 9). The prototype in section 8 is there to measure, not to copy.

## 2. The pipelines and the tools (November 2026)

### The six-step sprite pipeline

Every documented pipeline follows the same chain: (1) a clean still of the character on a flat key colour; (2) an image-to-video
clip, with the still as the first frame and often the same still or a key pose as the last; (3) frame extraction with ffmpeg;
(4) chroma keying or matting, with spill clean-up; (5) loop detection or trimming; (6) packing into a strip or atlas, with a
validation preview.

The most detailed open specification, sprite-gen's "Pipeline B: Video to Sprite", turns the common failures into automatic
rejection gates: residual key colour, the subject touching the frame edge, body turns during a walk, uneven steps and popping
loop seams. It reads the clip's real frame rate from the file rather than assuming one (its examples are 24 fps, 3 s, 480p), pads
the still to a per-state canvas so a side-view stride does not hit the edge, and appends fixed "hold" sentences to the prompt so
the character stays in place ([sprite-gen](https://github.com/aldegad/sprite-gen/blob/main/docs/video-pipeline.md), practitioner,
open source). Sprite-Pipeline packs frames into transparent 256×256 cells and keeps the source canvas so scale and spacing stay
consistent, and defaults to 24 frames ([Sprite-Pipeline](https://github.com/LayrKits/Sprite-Pipeline), practitioner, open source).
A packing pitfall worth keeping: anchor frames to the feet or baseline, not the centre, or the feet float when the sprite's height
changes ([DEV Community](https://dev.to/fancy39_9841cbc02f99f729c/why-optimized-gifs-turn-into-haunted-sprite-sheets-and-4-tiny-canvas-fixes-for-2d-game-devs-3960),
practitioner).

The Chinese practice is the same: a green key `#00FF00` written into the prompt, a fixed camera, `ffmpeg -vf fps=12`, matting,
alignment and an atlas ([zengrong blog](https://blog.zengrong.net/post/ai-2d-sprite-animation/);
[CSDN Godot tutorial](https://blog.csdn.net/weixin_29009669/article/details/167109794); practitioner, search summary only). Authors
agree that frames still need hand correction and that "一致性是人物精灵最难的地方" (consistency is the hardest part of character
sprites) ([Zhihu question](https://www.zhihu.com/question/637122227), practitioner, search summary only). A solo developer puts it
plainly: pure text-to-video "morphs the character" and is useless for sprites; a reference image has to anchor the pose
([DEV Community](https://dev.to/1213181051/i-got-tired-of-drawing-24-frames-for-every-run-cycle-so-i-built-an-ai-tool-to-generate-2d-sprite-3oig),
practitioner).

The variants differ in where the motion comes from: (a) first frame plus a motion prompt, the simplest and the one that drifts;
(b) first and last frame on the same key pose, for loops; (c) chaining, the last frame of one clip as the first of the next;
(d) motion from a driving video. The rig can feed (d) with its blocking video and (b) and (c) with its key poses (the notes'
inference).

### The tools, split by whether they can follow a driving video

The split that matters for this team is whether a tool can follow a driving video (and so take the rig's blocking render), or
only takes first and last frame images and invents the motion between them.

| Tool | What drives it | Follows a driving video | Alpha output | Limits and risks | Evidence |
|---|---|---|---|---|---|
| Dreamina / 即梦 Seedance 2.0, 2.5, 2.5 Flash | Omni reference (images, videos, audio as references, roles given with @-tags); first/last frame is a separate mode | Yes, a reference video in Omni mode | None found | Only first/last-frame mode strictly guarantees the end frames; "@image as first frame" inside Omni reference approximates it | Vendor documentation, search summary only ([BytePlus](https://ai.byteplus.com/ark/region:ap-southeast-1/docs/seedance-2-0)); [Volcengine Ark 2.5 tutorial](https://ark.volcengine.com/region:cn-beijing/docs/seedance-2-5) |
| Kling Motion Control (3.0 / 4.0) | A character image plus a motion video | Yes, built for it | A green-screen background option | Reference 3–30 s; up to 10 s when orientation follows the image; fast or interrupted sections are dropped; non-human subjects may fail | Vendor API documentation ([klingai](https://klingai.com/document-api/api/video/motion-control)); vendor page ([Kling green screen](https://kling.ai/explore/green_screen_bg)) |
| Viggle (Mix) | Character image plus motion video | Yes | The only documented alpha: a separate `alpha_url` mask, or a solid green background | Guidance favours front or three-quarter views; nothing on pure side views; transparent export may be limited to some plans | Vendor documentation, search summary only ([Viggle transparent output](https://docs.viggle.ai/v1/guides/transparent-output.md)) |
| Runway Aleph 2 / Act-Two | Aleph 2 restyles an input video with up to 5 reference keyframes; Act-Two transfers a performance onto a character image | Yes, the rig render as input video | None found | Look driven mainly by the reference image; reseller price about $0.28 a second | Secondary ([Scenario help](https://help.scenario.com/en/articles/runway-aleph-the-essentials/)); reseller ([inference.sh](https://inference.sh/apps/runway/aleph-2)) |
| Luma Ray3 Modify | Input video plus character reference, optional start/end frames | Yes | None found | Input up to 10 s; the character reference "automatically adapts to the visual or artistic style and lighting of your input video", so a rough rig render pulls the look toward rough | Vendor FAQ ([Luma](https://lumalabs.ai/learning-hub/ray3-modify-faqs)) |
| Wan-Animate-2 (Alibaba, Apache-2.0, August 2026) | Reference image plus any driving video, no human skeleton extraction | Yes; in principle the rig render can drive it | None found | Defaults tuned for 8× A800; needs a rented GPU or a hosted API; nobody has tested it with a 2D cut-out rig | Repository ([GitHub](https://github.com/Wan-Video/Wan-Animate-2)) |
| Veo 3.1, Midjourney video, Hailuo, Pika, Sora 2 | First/last frame or a character reference | No | None found | Veo 3.1 scored 6/10 on character consistency in one test; "a stylized anime character may not behave like Google's photoreal examples" | SEO comparison ([Elser.ai](https://www.elser.ai/blog/kling-3-vs-seedance-2-vs-veo-3-1-character-consistency)); [Midjourney docs](https://docs.midjourney.com/docs/video) |
| Ludo.ai, Scenario, Sorceress and other "AI sprite" products | Wrap the video models above, then extract, matte and pack | Ludo takes a reference video and up to 3 keyframes | Most | Aimed at pixel art or clean game art; none advertises watercolour; PixelLab is pixel art only | Vendor pages ([Ludo](https://ludo.ai/compare/best-ai-sprite-generators); [Sorceress](https://sorceress.games/pages/auto-sprite)) |

Notes on the table:

- **Seedance and Kling are the pair to compare.** A Chinese 2026 test found Kling with fewer limb deformations on large motion
  and less drift across shots, and 即梦 smoother on mid-amplitude and stylised shots; both drift slightly in face and costume
  across shots ([eshowai 2026 test](https://www.eshowai.com/index.php/2026/06/18/%E5%8F%AF%E7%81%B5-vs-%E5%8D%B3%E6%A2%A6%EF%BC%9A%E5%9B%BD%E4%BA%A7-ai-%E8%A7%86%E9%A2%91%E5%8F%8C%E9%9B%84%E7%BB%88%E6%9E%81%E5%AF%B9%E5%86%B3%EF%BC%882026-%E5%B9%B4%E5%AE%9E%E6%B5%8B%EF%BC%89/),
  secondary press). English comparisons, all SEO-style with mixed versions, rank Seedance highest for identity and Kling for
  motion and stylised output ([NoviAI](https://www.noviai.ai/video-tips/seedance-2-reivew/);
  [Kapwing](https://www.kapwing.com/resources/seedance-vs-veo-vs-kling-text-to-video-comparison-2026/)). None of these tests used
  2D sprites; they are live action or anime.
- **The Kling durations disagree.** Kling's own page says 3.0 supports clips up to 15 s; third-party guides give 3–30 s of
  reference with up to 10 s of output when orientation follows the image and up to 30 s when it follows the video
  ([DreamDrive](https://www.dreamdrive.ai/learn/kling/kling-motion-control-guide/), third-party guide). The official API
  document gives the 30 s and 10 s limits ([klingai](https://klingai.com/document-api/api/video/motion-control)). Kling 4.0
  allows 30 s single generations; whether Motion Control's rules changed is unstated
  ([Sohu](https://www.sohu.com/a/1090253056_121123989), secondary press).
- **The "follows image orientation" mode (≤ 10 s) is the one that keeps the illustrator's side view** while borrowing the motion
  (the Chinese notes' inference).
- **The sprite products add packaging, not capability**: frame extraction, alpha, atlas JSON. For a watercolour look the team
  would have to evaluate the underlying model, not the wrapper (the notes' inference). One indie developer reports generating a
  video, screenshotting frames one at a time, removing backgrounds and discarding bad outputs by hand
  ([Ludo.ai indie spotlight](https://ludo.ai/blog/indie-spotlight-bullet-girl-zombie-defense), practitioner).

### Dreamina: Seedream and Seedance

Dreamina (CapCut; 即梦 in mainland China) offers Seedance 2.0 (with Fast and Mini variants), Seedance 2.5 (since mid-2026; the
launch date is reported as 23 June, 31 July or August) and, from 15 November 2026, Seedance 2.5 Flash. The same models are on
BytePlus ModelArk and Volcengine Ark (model id `dreamina-seedance-2-0-260128` and others).

**The two modes answer different needs.**

- *First/last frame* pins the clip's ends to two images. The official BytePlus documentation says "If you need to strictly
  ensure that the first and last frames are consistent with the specified images, please always use image-to-video (first and
  last frame) feature" ([BytePlus docs](https://ai.byteplus.com/ark/region:ap-southeast-1/docs/seedance-2-0), vendor
  documentation, search summary only). It is also the cheaper mode, from about 30 credits a clip on 即梦
  ([CSDN Omni reference guide](https://blog.csdn.net/u014177256/article/details/158013628), practitioner, search summary only).
  With the same image at both ends it makes a loop, which Chinese tutorials use to give a still a "呼吸感" (breathing feel)
  ([Zhihu tutorial](https://zhuanlan.zhihu.com/p/2004623893273519265), practitioner, search summary only).
- *Omni reference* (全能参考) takes images, up to three videos and up to three audio files, each given a role with `@图片N` /
  `@视频N` tags. Chinese practitioners treat it as the way to drive a custom character from a reference video ("用自定义的角色和
  场景，1:1还原参考视频里的动作与神态", reproduce the reference video's motion and expression with your own character and scene)
  ([woshipm](https://www.woshipm.com/ai/6347536.html), practitioner). A reference video guides motion and style; it is not a
  frame-accurate pose lock, and first/last-frame inputs are always images, never videos
  ([ClipDance](https://clipdance.ai/blog/seedance-2-reference-video-rejected), third-party guide). Naming an image "as first
  frame" inside Omni reference is, in the official document's words, an approximation.

The notes disagree on whether the modes can be mixed: several third-party guides say first-frame and Omni-reference inputs
cannot be combined in one generation ([Magic Hour](https://magichour.ai/blog/seedance-20-reference-guide);
[ClipDance](https://clipdance.ai/blog/seedance-2-reference-video-rejected)), while the official document describes the @-tag
approximation. Both can be true: tags inside Omni mode are soft guidance, and hard frames need the separate mode.

So the rig's two outputs map onto the two modes: key poses (repainted first) go to first/last frame, which pins the ends and
leaves the model only the in-betweens; the blocking video goes to Omni reference, after which the team checks whether the ends
land on the key poses. Long actions can be split into short first/last segments between consecutive key poses (the notes'
inference).

**Specifications, where the sources disagree.**

- Seedance 2.0 references: 9 images, 3 videos and 3 audio files, 4–15 s
  ([XiaoHu guide](https://best.xiaohu.ai/en/article/dreamina-seedance-25-guide/)); the total cap is given as 12 files
  ([NxCode](https://www.nxcode.io/resources/news/seedance-2-0-api-guide-pricing-setup-2026)) or 15
  ([suno.bi](https://suno.bi/seedance-api-pricing)).
- Seedance 2.5: 4–30 s, up to 50 references (30 images, 10 videos, 10 audio)
  ([Dreamina launch page](https://dreamina.capcut.com/resource/seedance-2-5-launch)). Resolution: the API and most launch specs
  list 480p and 720p; Dreamina's launch page claims 4K up to 30 s; one guide says 4K is still to come
  ([fxroom](https://fxroom.ai/blog/what-is-seedance-2-5)).
- Seedance 2.5 Flash (15 November 2026): 4–30 s, capped at 720p, up to 20 references
  ([Apiyi](https://help.apiyi.com/en/seedance-2-5-flash-speed-720p-reference-specs-en.html)).
- Output frame rate: 24 fps is commonly assumed and was not confirmed by any source.
- 智能多帧 (smart multi-frame), launched around August 2025: up to 10 keyframe images joined into one continuous shot, each
  segment 1–6 s recommended; the total is given as 54 s in one article and 45 s in another
  ([AITOP100](https://www.aitop100.cn/infomation/details/28553.html), secondary press, pre-2026). It fits the rig's key poses
  well, but the sources are from 2025 and contradict each other; whether it exists for Seedance 2.x was not established.
- 动作模仿 (motion imitation), launched 5 March 2025 under the digital-human entry, drives one character image from a reference
  video of up to 30 s with no keyframes; it was designed for human figures
  ([Tencent News](https://news.qq.com/rain/a/20250305A09D5000), secondary press, pre-2026).
- Realistic human faces cannot be uploaded, even as motion reference ("暂不支持上传写实真人脸部素材")
  ([CSDN guide](https://blog.csdn.net/u014177256/article/details/158013628)). A rig render of a non-photoreal figure should not
  trip this filter (the notes' inference).

**Seedream** (the image model) was not researched in its own right: its reference-image count and its behaviour when repainting
a key pose faithfully in a style are unconfirmed. The recipe for repainting a key pose from two references comes from other
image editors (section 3).

### Costs as reported

- Dreamina international, credits a second at 720p: Seedance 2.0 is 17, 2.0 Fast 8, 2.0 Mini 5, Seedance 2.5 37
  ([Dreamina pricing page](https://dreamina.capcut.com/seedance/seedance-2-5-pricing-2026), via third parties). One
  international guide quotes Seedance 2.0 at 8 credits a second ([RAR](https://rar.design/posts/seedance-2-0-dreamina-international-guide)),
  possibly the Fast figure.
- Free US accounts get about 120 credits a day, about 7 s of Seedance 2.0. Free downloads are watermarked and non-commercial;
  paid plans list watermark removal. One source cites a Basic plan of 1,575 credits a month
  ([Activepieces](https://www.activepieces.com/blog/dreamina-pricing-2026-plans-credits-and-costs)).
- 即梦 (mainland): first/last frame from about 30 积分 (credits) a clip; Omni reference with a 15 s video reference close to 200 积分
  ([CSDN guide](https://blog.csdn.net/u014177256/article/details/158013628)).
- API: one guide gives about $0.15 a second at 720p for Seedance 2.0. Billing may add reference-video input seconds to the
  output ("input + output duration"), and sources disagree between token, resource-pack and per-second billing
  ([EvoLink](https://evolink.ai/zh/seedance-2-0); [GMI docs](https://docs.gmicloud.ai/model-quickstarts/video/seedance-2-0-260128)).
  The official ModelArk rate card could not be read.
- An estimate for a full set, from the reported rates and not a quote: a dozen actions × three bodies × a few takes is about
  36–100 clips of 4–8 s; at 17 credits a second that is about 2,500–14,000 credits, and roughly double on Seedance 2.5. That
  exceeds a Basic plan in one month.

## 3. Consistency

### What goes wrong

The failures are recorded consistently across sources: the character slowly changes, worst with pure text-to-video
([DEV Community](https://dev.to/1213181051/i-got-tired-of-drawing-24-frames-for-every-run-cycle-so-i-built-an-ai-tool-to-generate-2d-sprite-3oig));
the model ignores the motion prompt and returns an almost still clip
([LayrKits](https://x.com/LayrKits/article/2050277473116619240), practitioner, search summary only); later frames drift and need a
human clean-up pass ([gamedevaihub](https://gamedevaihub.com/best-ai-sprite-sheet-generators/)); the camera quietly pushes in or
pulls out, so the character changes size ([zengrong](https://blog.zengrong.net/post/ai-2d-sprite-animation/)); face and costume
shift slightly between shots, in Kling and 即梦 alike
  ([eshowai](https://www.eshowai.com/index.php/2026/06/18/%E5%8F%AF%E7%81%B5-vs-%E5%8D%B3%E6%A2%A6%EF%BC%9A%E5%9B%BD%E4%BA%A7-ai-%E8%A7%86%E9%A2%91%E5%8F%8C%E9%9B%84%E7%BB%88%E6%9E%81%E5%AF%B9%E5%86%B3%EF%BC%882026-%E5%B9%B4%E5%AE%9E%E6%B5%8B%EF%BC%89/)).

One point matters most for this figure, and it comes from ByteDance's own prompt guide: if the reference image leans realistic
and the prompt does not stress the style, the output slides toward live-action realism; the more precise approach is
"先把参考图转换为目标风格，再进行生视频" (convert the reference to the target style first, then generate the video); and the
character reference should be a single-person image, not a three-view sheet
([Volcengine Ark Seedance 2.0 prompt guide](https://docs.volcengine.com/docs/82379/2222480), vendor documentation).

### Watercolour boiling and a static paper layer

Watercolour is harder than the published examples. A model repaints the paper grain and the wet edges on every frame, and
neighbouring frames' textures do not line up, so the figure appears to boil. Nobody has tested this in AI video. The only
concrete evidence is from texture-effect developers: a paper-texture movie effect flickers because the texture is regenerated
each frame, and the fix is to make the texture temporally consistent
([Synthetik](https://synthetik.com/eliminating-flicker-in-a-paper-texture-movie-processing-effect/), practitioner). A short-film
case study adds that interpolation warps a texture in motion and makes it pulse
([EG digital library](https://diglib.eg.org/bitstreams/eaf4ea20-95dc-4d5a-a691-76250a3b5967/download), research paper, search
summary only).

The transferable remedy is to keep the paper grain as one static full-screen layer that never moves with the figure, and let the
generated frames carry shape and broad wash only (the notes' inference; untested on generated video). One AI watercolour guide
warns the other way, that conversion should model the medium and not just add a paper overlay
([Magic Eraser](https://magiceraser.live/en/blog/how-to-create-watercolor-effect-with-ai), marketing). The prototype should
compare the two.

### Keyframe propagation: EbSynth driven by the rig render

The most reliable method for this case, in the notes' ordering, is to repaint only the keys and propagate their look over a guide
video. EbSynth ("Stylizing Video by Example", SIGGRAPH 2019) does this with guided patch-based synthesis, not a neural network,
so it copies the painted strokes it is given rather than inventing texture, and cannot drift toward a generic AI look
([project page](https://dcgi.fel.cvut.cz/home/sykorad/ebsynth.html), research paper, not re-fetched). The open-source command
line has a CPU backend; Ezsynth wraps a precompiled library for CPU and CUDA
([Ezsynth](https://github.com/Trentonom0r3/Ezsynth), open source). Driving it with a 3D render is documented: paint stylised keys,
apply them to a quick untextured render ([ProVideo Coalition](https://www.provideocoalition.com/create-the-undone-look-using-ebsynth/)).

Its weakness is content no key shows: it has no 3D knowledge, so a far arm coming into view or a turn cannot be styled correctly
([CG Channel](https://www.cgchannel.com/?p=105639)). The cure is more keys at those moments. The rig can render each part on its
own layer with an alpha mask (body, near arm, far arm, near leg, far leg, head, scarf), and running EbSynth per layer removes the
classic failure of near and far limbs crossing, since a part never occludes itself. That is the notes' inference; no source
documents EbSynth driven by a 2D cut-out rig, and no source gives a CPU time per frame (a one-hour local test settles it).

### Repainting only masked regions: "From Rigging to Waving"

The closest published research to the team's plan is "From Rigging to Waving: 3D-Guided Diffusion for Natural Animation of
Hand-Drawn Characters" (Zhou, Qu, Lam, Fu; ACM Transactions on Graphics 44(6), December 2025). It retargets a skeletal animation
onto a hand-drawn character, renders coarse frames for geometric consistency, then lets a domain-adapted diffusion model refine
only user-masked regions, especially secondary motion such as hair
([arXiv 2509.06573](https://arxiv.org/html/2509.06573v1); [ACM TOG record](https://ubffm.hds.hebis.de/EdsRecord/edb%252C189827934);
research paper, search summary only: the paper body could not be read).

For Longroad this suggests a lower-risk variant than repainting whole frames: keep the cut-out render of the illustrator's own
painted parts, and let a model repaint only the joints, the cloth folds, the body's contact with the ground in a seat, the hair or
the scarf. Texture would then stay still everywhere else (the notes' inference).

### First/last-frame loops and chaining

- **Loops**: the same image as first and last frame gives a looping clip
  ([Zhihu tutorial](https://zhuanlan.zhihu.com/p/2004623893273519265)); one caution in the same summaries is that such loops
  may barely move.
- **Chaining**: the last frame of one clip becomes the first of the next, so sitting down, resting and rising join up
  ([Atlas Cloud](https://www.atlascloud.ai/blog/tips/veo-3.1-length-limit-max-duration-guide), described for Veo 3.1).

No source documents whether a fixed seed keeps separate clips consistent, for Seedance or Kling.

### Why the anime in-betweening models do not fit

The dedicated in-betweening models (ToonCrafter, ToonComposer, AniSora, AniDoc, MangaNinja, LayerAnimate) were all trained and
demonstrated on anime line art and flat colour; none is shown on watercolour or picture-book painting, and they need 10 to 57 GB
of GPU memory ([ToonCrafter](https://github.com/ToonCrafter/ToonCrafter); [ToonComposer](https://github.com/TencentARC/ToonComposer)).
The line-art-driven ones assume ink outlines, which this figure does not have; feeding them a rig-rendered outline would most
likely give "anime colouring of our outlines", not watercolour (the notes' inference).

Models driven by a human skeleton also fail on this figure's proportions: Animate-X reports that pose-driven methods fail most on
characters with disproportionately large heads, where a human skeleton distorts identity
([Animate-X](https://arxiv.org/html/2410.10306v2), research paper). In a pure side view both arms project onto the same line, so
near and far limbs swap easily; a part-ID render (near arm red, far arm blue) could disambiguate them (inference, untested).
Wan-Animate-2 (paper dated 6 August 2026, released 7 August, Apache-2.0) removes the skeleton extraction and takes any driving
video, which is why it is the open baseline in the table above ([GitHub](https://github.com/Wan-Video/Wan-Animate-2)).

### Repainting a key pose from two references

For repainting the rig's key poses, the community recipe for GPT Image 2 and FLUX.2 is: the pose image first, the character
second; change only the pose, keep identity, proportions, style, camera and lighting
([OpenAI community thread](https://community.openai.com/t/developing-sprite-sheets-with-gpt-image-2/1379831), practitioner,
search summary only). One author found a neutral 3D-mannequin pose image works better than a stylised one
([dredyson](https://dredyson.com/?p=87763), a single practitioner anecdote). For the rig this suggests rendering the key pose as a
flat grey silhouette, so the model takes the pose from it and the texture only from her painting (the notes' inference). Nothing
here was tested on a watercolour style or on cleaning up a cut-out rig frame, and each key repainted this way is an independent
drawing: consistency between neighbouring frames still needs the propagation and hold techniques of this section.

### The tricks in order of reliability

The consistency notes rank them, for this case: (1) repaint only keys and propagate (EbSynth); (2) drive every frame from the
exact rig render so the geometry never drifts; (3) animate on twos or threes and hold drawings, which is standard in hand-drawn
animation and lets residual boiling read as hand-drawn life (no source quantifies this for AI frames); (4) post-process: pull each
frame's colours back to the painting's palette, then deflicker lightly. Deflicker filters average neighbouring frames and will
soften watercolour granulation, so use them sparingly ([markaicode](https://www.markaicode.com/fix-ai-video-flickering-temporal-inconsistencies/)).
Most of the practitioner sources for (3) and (4) date from 2023.

### The rulers a rig makes possible

The rig knows where every pixel should be, so the checks can be stricter than published practice. Research measures flicker as
warping error between successive frames, using estimated optical flow; it is non-zero even for ground truth and a blurry video can
score well, so it is paired with a quality measure ([Lai et al., ECCV 2018](https://ar5iv.arxiv.org/html/1808.00449)). With the
rig the motion is exact, not estimated. The suggested rulers on every frame: silhouette overlap (IoU)
against the rig's mask, rejecting below about 0.9; the same per part, from a part-ID render, to catch swapped near and far limbs;
the difference between neighbouring held drawings (LPIPS), to catch boiling; the colour distance of the masked figure to the
painting (mean Lab ΔE), to catch palette drift; optionally a feature similarity to the painting (DINO), to watch identity drift.
The thresholds are the notes' suggestions, not sourced; the prototype sets them.

## 4. Other angles, and the alternatives to full frame generation

### Turnarounds are drafts for the artist, one view at a time

Every major image editor now offers "one image → turnaround": Qwen-Image-Edit with multi-angle LoRAs, Nano Banana, Seedream 4.5,
GPT Image 2 and many wrappers. No independent benchmark of their consistency was found, and none for painterly art; the "95%
consistency" figures that circulate name no verifiable benchmark
([SelfieLab](https://selfielabstudio.com/blog/nano-banana-pro-ultimate-character-consistency-guide-20260217), low-quality source).
A pure side view is the hardest starting point: the other half of the face, the scarf's tail and the hair's parting must all be
invented. One documented failure replaced a creature's antennae with rabbit ears ([Flick](https://flick.art/blog/nano-banana-pro-guide)).

The practice that works is to generate one view at a time, use the approved view as the reference for the next, and explicitly
accept or reject each hidden detail that first appears in a new view
([Nerdbot](https://nerdbot.com/2026/09/24/using-nano-banana-to-build-an-original-character-sheet-that-stays-consistent/),
practitioner). Chinese tutorials say the same: generate each view separately and assemble the sheet only after each is approved,
with "保持……不变，只改变……" (keep … unchanged, change only …) phrasing ([cnblogs](https://www.cnblogs.com/jeecg158/p/23251237)).
So the strong form of the owner's idea, "AI fills the matrix", is not supported; the weak form is: AI drafts a missing view, the
illustrator corrects it, and the corrected view is used.

### 2D-to-3D

Image-to-3D (Hunyuan3D, Trellis 2, Tripo, Rodin, Meshy) now gives a plausible full figure with a believable back from one image
([lilting.ch comparison](https://lilting.ch/en/articles/ai-3d-generation-tools-comparison)), and Tripo and Meshy offer one-click
rigging. Nobody was found getting a convincing hand-painted watercolour look this way. The "3D that reads as 2D" successes took
large, specialised effort: Guilty Gear Xrd used 400–600 bones per character and hand-keyed limited animation
([Game Watch](https://game.watch.impress.co.jp/docs/news/20150307_691725.html)); Dead Cells works because pixel art removes most
detail anyway ([80.lv](https://80.lv/articles/case-study-dead-cells-character-art-pipeline)). Watercolour is the least forgiving
case, the team has no 3D artist and no local GPU, and a neural restyle pass to recover the paint would bring back the frame
consistency problems. At most, a 3D proxy is a pose and perspective reference.

### What rigs do

Professional 2D animation does not get turns out of one drawing either. Live2D's standard head angle runs from −30 to 30, and the
documentation says to widen it for larger rotations, with every part needing its own shape at each extreme
([Live2D standard parameters](https://docs.live2d.com/en/cubism-editor-manual/standard-parameter-list/)). Spine and Toon Boom draw
a separate head or body per view and swap it inside the action
([Toon Boom swapping drawings](https://docs.toonboom.com/help/harmony-21/premium/cut-out-animation/about-swap-drawing.html)), and
hide the swap behind a blink, a smear or an anticipation
([Game Developer](https://gamedeveloper.com/design/tips-to-create-funny-and-juicy-character-animations-with-spine-basics)). For a
side-view figure about 150 pt tall, viewers notice the timing and squash of a swap more than the exact geometry of the
three-quarter drawing (the notes' inference). A side view plus one three-quarter head, mirrored, is far cheaper than a full set of
angles.

The most credible 2026 AI advance here is See-through, which splits one image into 19 part layers and completes the hidden
regions ([arXiv 2602.03749](https://arxiv.org/abs/2602.03749v1), research paper; trained on anime). The illustrator has already
separated the figure into layers, so splitting is not needed; what would help is completing the hidden parts, such as the body
under the arm in a seat. A general image editor with a mask can do that, followed by her touch-up (the notes' inference).

### The matrix, and how productions keep it small

Production tools are built to cut the matrix: one rig per body with shared or retargeted actions, a small fixed set of angles
mirrored for the other direction, swaps of single parts rather than whole frames. Live2D's own example shows how fast drawn
angles multiply: "3 ways x 3 ways x 3 ways = 27 ways" of keyforms
([Live2D XY tutorial](https://docs.live2d.com/en/cubism-editor-tutorials/xy/)). The industry answer for small mobile characters is
a rig with a few drawn swaps; pure frame-by-frame is for teams with dedicated animators
([SitePoint](https://www.sitepoint.com/2d-animation-tutorial-using-spine-mobile-apps/)).

A matrix filled entirely by AI would multiply the documented consistency failures by the number of cells, and each cell would
still need the artist's review, so review time rather than generation becomes the bottleneck (the notes' inference). The
compromise that follows: most actions stay rigged; only the poses the rig cannot do well (the seat, a turn) are replaced by
repainted whole frames. Breathing, blinking, the scarf and the hair stay procedural overlays. No hybrid production was found that
publicly documents AI replacement frames for hard poses on top of a rig.

## 5. Transparent frames

### Background colour for this palette

The figure has a yellow coat, a red scarf, pale skin, brown hair and grey shoes. The matting notes reason: magenta conflicts with
the red scarf and warm skin shadows; white eats into pale skin and the near-white dry-brush halo of a watercolour edge; mid grey
overlaps the grey shoes and shadow washes; green sits closer to the yellow coat than blue does; blue is furthest from every colour
at once. Their recommendation is to try blue and green on one clip and measure the minimum distance between key and figure
colours (an estimate, not sourced).

**The notes disagree here.** The pipelines note and the Chinese-practice note both infer the opposite for watercolour: a colour
absent from the figure such as magenta, not green. The lead's synthesis follows the matting note (blue and green, measured);
the prototype's first clip settles it.

The keying rules themselves are sourced: generate on a flat key colour the sprite does not share; flood inward from the four
frame edges rather than thresholding the whole frame, or matching colours inside the figure are removed too; and sample the key
from each frame's border, because the background of AI video drifts across the frame and over time
([LoopSprite guide](https://loopsprite.com/extract/guide-remove-green-background), vendor guide). A contact shadow under the feet
is connected to the figure and survives a border flood; the rig knows the ground line, so cut below it.

### Generators with alpha

Few generators output transparency. Viggle documents a separate alpha mask (search summary only). The open Wan-Alpha and
Wan-Alpha-I2V models generate RGBA video directly but need a large GPU, and their authors report background artefacts in some
scenes ([Wan-Alpha-I2V](https://huggingface.co/htdong/Wan-Alpha-I2V)). No commercial cloud video model with transparent export
was confirmed. The practical path is a commercial model on a plain background, then matting offline; Wan-Alpha-I2V is worth one
comparison clip.

### Matting models and their licences

| Model | Licence | Note | Source |
|---|---|---|---|
| ToonOut | Weights MIT, dataset CC-BY 4.0 | BiRefNet fine-tuned on 1,228 anime images; pixel accuracy on its test set 95.3% → 99.5% | [model card](https://huggingface.co/joelseytre/toonout); [arXiv 2509.06839](https://arxiv.org/html/2509.06839v1) |
| RMBG-2.0 | Non-commercial when self-hosted; the hosted API includes a commercial licence | Trained on objects and people | [RMBG-2.0](https://huggingface.co/briaai/rmbg-2.0) |
| MatAnyone 2 | NTU S-Lab License 1.0, non-commercial | Temporally stable video matting | [project](https://pq-yang.github.io/projects/MatAnyone2) |
| Robust Video Matting | GPL-3.0 | Designed for human video | [RVM](https://github.com/PeterL1n/RobustVideoMatting) |

All published speeds are GPU figures. On a flat key background, the best quality is usually a hybrid: use the model's mask only as
a rough prior and take the final soft alpha from the colour key, which keeps the watercolour's translucency better than a
segmentation mask (the notes' inference).

### A CPU recipe

The matting note's own engineering, not sourced; it runs without a GPU. (1) Estimate the key colour per frame as the median of a
10 px border strip. (2) Measure distance in a chroma plane (CbCr or a\*b\*), so the model's shading of the background does not
count. (3) Take a soft alpha as a smoothstep between two distances (start near 10% and 25% of the maximum, tuned on the scarf and
hair), counting as background only what is connected to the border. (4) Despill where alpha is below 1 (for blue,
B′ = min(B, max(R, G))), and decontaminate edges by solving C = αF + (1 − α)K for F. (5) Use the rig's silhouette, dilated by
8–16 px, as a trimap, which removes floor shadows and background blotches; drop small alpha islands. (6) Keep straight and
premultiplied alpha apart; mixing them causes most fringes on iOS. Each frame should take milliseconds on a CPU (an estimate).
4:2:0 chroma subsampling in the delivered clip halves the chroma resolution at the key edge, so ask the service for the
highest-quality export it allows. NumPy and Pillow are needed for a prototype; they are tools, not app dependencies.

### Registration

Compute one scale per clip from a stable feature (the rig's known height), never per frame, or the figure breathes in size.
Translate each frame so the planted foot sits on the ground line, from the rig's foot joints, with x anchored to the hip and
smoothed. Remove only the low-frequency camera drift that generated video adds. Trim each frame to its alpha bounds and store the
offset. These are the notes' engineering; no production write-up of AI-video-to-sprite registration with numbers was found.
Shipped hand-drawn games pack frames by character and by animation
([Unity: Bye Sweet Carole](https://unity.com/blog/bye-sweet-carole-animation-fluidity-player-inputs)).

## 6. Delivery on iOS with first-party frameworks

### The options

The simplest robust option is **one HEIC image per frame, decoded on demand and drawn into the existing Canvas from a frame index
derived from the scene's timeline**: frame-exact, able to pause, hold and scrub, a single render loop, and memory the app controls.
The alternatives, as the notes weigh them:

- HEVC with alpha is the smallest on disk and plays through AVPlayer from iOS 13
  ([WWDC19 506](https://developer.apple.com/videos/play/wwdc2019/506/)), but seeking to an arbitrary frame decodes from the
  previous keyframe, and transparency failures are reported
  ([Apple forums 690948](https://developer.apple.com/forums/thread/690948)). FFmpeg on Linux cannot encode or decode it reliably
  ([ffmpeg ticket 9088](https://trac.ffmpeg.org/ticket/9088)); the dependable encoder is `hevc_videotoolbox` on a Mac, which fits
  the existing Mac round.
- SpriteKit works but adds a second render loop, and its texture cache gives the developer little control
  ([SKTexture docs](https://developer.apple.com/documentation/spritekit/sktexture)).
- ImageIO's animated-image API is for fire-and-forget playback, not for a state machine.

### 15 or 10 drawings a second, not 12

Under the 30 frames a second cap, **30 / 12 = 2.5**: each drawing would show alternately for two and three display frames
(67 and 100 ms), a visible judder in slow motion. The notes therefore recommend 15 drawings a second (each held two frames) for
sitting down and rising, and 10 (each held three) for the breathing at rest. A 24 fps source clip is sampled on every second
frame for 12; for 15 or 10 the sampling has to be read from the clip's real frame rate, as sprite-gen does. D-UI-21's method
proposed "about 12 drawings a second"; this is the one place where the research recommends a change to it (decision 4 below).

### Sizes: what is measured and what is an estimate

**Nothing here is measured.** The table is the notes' arithmetic for a 450 × 500 frame (225,000 px), untrimmed, and must be
replaced by a measurement on 50 real frames.

| Format | Per frame | 1,000 frames | 5,000 frames |
|---|---|---|---|
| Decoded in memory (RGBA8) | 900 KB | 0.9 GB | 4.5 GB |
| PNG-32 (watercolour noise compresses poorly) | 150–300 KB | 150–300 MB | 0.75–1.5 GB |
| ASTC 6×6 (GPU-compressed texture) | about 100 KB | 100 MB | 500 MB |
| HEIC lossy with alpha | 15–40 KB | 15–40 MB | 75–200 MB |
| HEVC with alpha video (short GOP) | about 5–20 KB | 5–20 MB | 25–100 MB |

Three bodies × twelve actions is about 1,500–2,500 frames; at 20–30 KB per HEIC frame that is 30–75 MB, and trimming transparent
margins typically saves 30–50%. That fits in the app bundle. In memory, decoding only the current action and the next transition
is enough: a 5 s action at 12 drawings a second is 60 frames, 54 MB decoded; a sliding window of 6–12 frames ahead needs 5–11 MB.
Decode time for a 450 × 500 HEIC is estimated in single-digit milliseconds on recent iPhones; no measurement on iOS 26 devices was
found.

### Background Assets

200 MB is the download size that triggers the cellular alert, and asset packs count toward it
([Apple forums 845723](https://developer.apple.com/forums/thread/845723), an Apple engineer). Only above that would the frames need
Background Assets, whose Apple-hosted packs require iOS 26 ([Apple forums: Background Assets](https://developer.apple.com/forums/tags/background-assets)).
On-demand resources are deprecated as of iOS 27
([App Store Connect help](https://developer.apple.com/help/app-store-connect/reference/on-demand-resources-size-limits/)). Users
report pack downloads failing on iOS 26.4–26.6; Apple has not confirmed it.

### Widgets

Widgets do not play frame clips. Widget extensions are killed above about 30 MB of memory
([Apple forums 713561](https://developer.apple.com/forums/thread/713561)), and the community reports a cap on a widget image's area
of about 718,000 to 836,000 pixels ([Apple forums 773785](https://developer.apple.com/forums/thread/773785)); Apple documents
neither. A still per state, exported at the widget's display size (450 × 500 is 225,000 px), is well inside both. The widget must
not decode the animation's frames itself.

## 7. Legal and platform

**This section is research, not legal advice.** Many clauses below come from search-engine extracts of pages that could not be
opened; read the live text and keep a dated PDF before relying on any of them.

**The illustrator's agreement.** The owner reported on 16 November 2026 that the illustrator has agreed to her originals being used
as the reference (D-UI-21). Whether to put that agreement in writing is the owner's decision; the findings below are why the lead
recommended a short written note.

### The illustrator's rights without a written agreement

- **Mainland China.** For a commissioned work, where the contract is silent or there is none, copyright belongs to the creator
  (Copyright Law 2020, Art. 19; Art. 17 in the 2010 text) ([WIPO Lex](https://www.wipo.int/wipolex/zh/text/198977), statute text,
  not re-fetched; the article number should be checked against the official text). The commissioning party may then use the work
  free of charge for the specific purpose of the commission
  ([Supreme People's Court interpretation, Art. 12](https://zh.wikisource.org/zh-hans/%E6%9C%80%E9%AB%98%E4%BA%BA%E6%B0%91%E6%B3%95%E9%99%A2%E5%85%B3%E4%BA%8E%E5%AE%A1%E7%90%86%E8%91%97%E4%BD%9C%E6%9D%83%E6%B0%91%E4%BA%8B%E7%BA%A0%E7%BA%B7%E6%A1%88%E4%BB%B6%E9%80%82%E7%94%A8%E6%B3%95%E5%BE%8B%E8%8B%A5%E5%B9%B2%E9%97%AE%E9%A2%98%E7%9A%84%E8%A7%A3%E9%87%8A)).
  The rights of revision (修改权) and integrity (保护作品完整权) cannot be assigned, and integrity is the one AI repainting is most
  likely to engage.
- **United States.** A commission is a work made for hire only in nine categories and with a signed writing; otherwise the author
  owns it ([17 U.S.C. §101](https://www.law.cornell.edu/uscode/text/17/101)). New poses of her character in her rendering are
  plausibly derivative works, an exclusive right of the owner ([17 U.S.C. §106](https://www.law.cornell.edu/uscode/text/17/106)).
  Handing over commissioned work can imply a nonexclusive licence for the purpose it was made for (*Effects Associates v. Cohen*,
  summarised from general knowledge, not a fetched opinion).
- **EU.** No EU source was fetched. In outline only, from general knowledge: no work-made-for-hire rule for commissions; rights stay
  with the author unless transferred, with form rules varying by member state; strong, inalienable moral rights in France and
  Germany. Confirm with a member-state source if EU distribution matters.

The inference across all three: informal handover most likely gives at best a non-exclusive right to use those paintings in the
app. It does not clearly cover uploading them to an AI service, producing new derivative frames, or altering her work in ways she
might object to. Illustrator bodies say AI uses need explicit, informed and ideally paid consent
([LBB Online on the Association of Illustrators](https://lbbonline.com/news/association-of-illustrators-issues-around-ai-have-alarmed-creatives-everywhere)).

### What a written permission should cover

A one-page note, in Chinese and English, as the legal notes outline it:

1. the artworks, and that she is their sole author;
2. reproducing and adapting them; uploading them as references to named AI services, knowing those services take a licence over
   uploads; making new frames of the character in her style; use in the app, its widgets, App Store screenshots and previews and
   marketing, worldwide including mainland China;
3. exclusive or not; duration, revocation and what survives; whether it passes to a successor or buyer of the app;
4. the credit line; her right to review frames before they ship; no integrity objection against frames she has approved, as far as
   the law allows (in China a consent, since moral rights cannot be assigned);
5. no training of a LoRA or fine-tune on her work unless agreed separately; her choice on whether uploads may be used for training;
6. a fee or revenue share, even nominal;
7. ownership of the team's own contributions (blocking, edits);
8. whether she may show the work in her portfolio;
9. governing law.

### The generator's terms, as far as they could be read

- **Dreamina** (terms last updated 22 January 2026, search extract only): the user owns inputs and outputs "if you comply with
  these Terms", and grants the company, its affiliates and **other Platform users** a "perpetual, irrevocable, worldwide,
  non-exclusive, transferrable, no-charge, royalty-free, and sub-licensable right and licence to use your Assets for the purpose
  of providing the Services" ([Dreamina Terms of Service](https://dreamina.capcut.com/clause/dreamina-terms-of-service)). An upload
  cannot be taken back. Commercial use is "subject to additional terms… (if permitted)", so the base terms do not clearly grant it;
  claims that paid plans include commercial rights come from secondary sources.
- **即梦** (cached copy about 448 days old; the current version is unverified): IP in inputs and outputs belongs to the user to the
  extent the law allows; the licence back explicitly includes optimising products and models, with an opt-out by feedback or by
  email to jimeng.ai@bytedance.com ([即梦 user agreement](https://lf9-cdn-tos.draftstatic.com/obj/ies-hotsoon-draft/vco/17620dba-f821-4a18-85f9-b8b11f73304a.html)).
  Secondary sources disagree on whether membership includes commercial use.
- **The enterprise API** (BytePlus ModelArk / Volcengine Ark) is a separate contract; secondary sources say customer data is not
  used for training without authorisation, and access to the visual models needs approval
  ([Kingy.ai](https://kingy.ai/news/byteplus-review-seedance-2-0-turns-byteplus-into-a-serious-ai-video-platform/)).

### Copyright in the generated frames

In the United States, prompts alone are not enough and purely AI output is not protected; human expression perceptible in the
output (her character, the team's blocking) and human selection, arrangement and edits remain protectable
([Copyright Office](https://www.copyright.gov/ai/), report of 29 January 2025, not fetched directly). *Thaler v. Perlmutter* is
final since the Supreme Court denied certiorari on 2 March 2026 ([SCOTUSblog](https://www.scotusblog.com/cases/thaler-v-perlmutter/)).
Chinese courts are split, with a trend since 2025 toward requiring evidence of creative control; in a Beijing Internet Court case
of September 2025 the claimant lost for want of a generation record
([China IP Law Update](https://chinaiplawupdate.com/2025/09/beijing-internet-court-requires-evidence-of-creative-effort-to-claim-copyright-protection-in-ai-generated-images/)).
The EU position is unsettled and no decision was found. Either way, the team should keep in version control the rig sources, the
references used, every prompt and parameter, rejected outputs, and before-and-after files for each hand edit.

### Labelling rules and who they bind

- **China**: the AI-generated content labelling measures (《人工智能生成合成内容标识办法》) apply from 1 September 2025 with the
  mandatory standard GB 45438-2025 ([CAC notice](https://www.cac.gov.cn/2025-03/14/c_1743654684782215.htm)). The labelling duty
  falls mainly on the generation service (即梦, Dreamina) and on dissemination and app-distribution platforms, not on an app that
  ships pre-made frames as assets (the notes' inference; the exact wording of Art. 4 and Art. 7 was not retrieved). Art. 10 forbids
  anyone to maliciously remove, alter or conceal labels: do not scrub a platform's watermark or implicit metadata; get unwatermarked
  output legitimately through a paid plan and keep the metadata. Dreamina international may not be subject to the Chinese measures.
- **EU**: AI Act Art. 50 applies from 2 August 2026. The marking duty is the generator's; the deployer's disclosure duty covers
  deep fakes, content that "resembles existing persons, objects, places, entities or events and would falsely appear to a person
  to be authentic or truthful". A stylised watercolour figure of an invented child very likely falls outside it
  ([AI Act Art. 50](https://artificialintelligenceact.eu/article/50/), statute text, not re-fetched).
- **United States**: no state labelling law found applies to static art assets in an app.

### The App Store's position

No App Store guideline or App Store Connect field was found that requires declaring AI-generated art assets; Apple's AI rules
target apps that generate content. The rule that applies is **5.2**: an app may include only content the developer created or has
a licence to use, and Apple may ask for proof ([App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/#intellectual-property),
guideline text, not re-fetched). The written permission and the saved terms would be that proof. The app's privacy position is
unaffected: generation happens offline, outside the app.

### Reputational record

Backlash is documented where AI art was undisclosed or contradicted a "no AI" claim. *Clair Obscur: Expedition 33* had affirmed no
generative AI, shipped AI placeholder textures, and the Indie Game Awards rescinded its Game of the Year in December 2025
([Malay Mail](https://www.malaymail.com/news/tech-gadgets/2025/12/21/indie-game-awards-rescinds-honours-from-clair-obscur-expedition-33-for-genai-use/202718)).
The lesson the lead draws: a false claim does far more damage than disclosed use. The art direction asks for craft with no AI look,
so the app should not call the frames "all hand-painted"; a credit along the lines of "Character and original paintings: the
illustrator; animation frames generated with AI from her artwork and edited by the team" keeps both true. No case was found of an
app praised for an artist-approved, credited AI pipeline.

## 8. The prototype the research recommends

One sequence: **the child sits down on the ground (about 1.5 s), rests with a light breath (a loop of about 2 s), and rises
(about 1.5 s)**, side view facing right, one body first. Sitting down is the motion the rig does worst: the body meets the ground,
the legs fold, a hand takes the weight, and which part covers which changes. All three routes take the same blocking and are
scored with the same rulers (section 3), then judged by eye by the owner and the illustrator, which is the gate that matters most.

**Route A: repainted keys propagated over the rig render; no external service after the keys.** The rig renders the action with
her painted parts. At each extreme (starting down, hips touching, settled, starting up, upright) one key is repainted by the
illustrator or by an AI repaint she approves. EbSynth propagates the keys part by part over the rig render; then the palette is
locked and drawings held on twos. Its texture is her real brushwork; its weakness is a part coming newly into view, which needs an
extra key. It can start at once.

**Route B: Dreamina.** First Seedream repaints the five key poses in watercolour with her painting as reference (pose image first,
character second, the pose as a grey silhouette; section 3). Then each pair of neighbouring keys becomes one first/last-frame
segment, so both ends are pinned and the model only fills the middle; the resting loop uses one image as both ends. As a
comparison, an Omni-reference pass: `@图片1` her painting, `@视频1` the blocking video, to see whether the clip lands on the key
poses by itself. The blocking video should be rendered with her coloured parts, not a grey model, because a reference video pulls
the look toward itself (Luma states this for its own tool; that Seedance behaves alike is an inference). The lead's draft prompt,
following the official guide's structure, given verbatim with a gloss:

```
@图片1 是角色：水彩手绘侧面小孩，保持脸、发型、黄外套、红围巾、比例完全不变。
@视频1 只提供动作和节奏，不提供画风。
动作：孩子慢慢坐到地上，双手撑地，坐稳后轻轻呼吸。动作写慢、连续。
画面：固定机位，画面稳定，无晃动，侧身面向右侧，全身在画面内，纯蓝色背景，无地面，无阴影，均匀柔光。
风格：水彩插画，湿画法，颜料晕染，纸张纹理，淡彩，清透感。不要 3D 渲染，不要写实照片。
不要生成水印，不要生成 Logo，不要字幕。不变形，不僵硬。
```

Gloss: image 1 is the character, a hand-painted watercolour child in side view; keep the face, hair, yellow coat, red scarf and
proportions exactly. Video 1 supplies only the motion and rhythm, not the style. Action: the child slowly sits on the ground, both
hands on the ground, settles and breathes lightly; slow and continuous. Frame: fixed camera, stable, no shake, side-on facing
right, the whole body in frame, solid blue background, no floor, no shadow, even soft light. Style: watercolour illustration,
wet-on-wet, pigment bloom, paper texture, light wash, translucency; no 3D rendering, no realistic photo. No watermark, no logo, no
subtitles; no deformation, not stiff. The wording draws on the official guide
([Volcengine Ark](https://docs.volcengine.com/docs/82379/2222480)), Chinese practitioners' fixed-camera and stability phrases
([Zhihu prompt formula](https://zhuanlan.zhihu.com/p/2005428746417640272)) and their watercolour vocabulary
([aigc.cn](https://www.aigc.cn/99503.html)). One of those practitioners advises dropping negative prompts entirely, while the
official guide allows "不要生成水印" (do not generate a watermark); the prototype can try both.

**Route C, the control: Kling Motion Control or Viggle.** The painting and the blocking video go in directly, with orientation
following the image, to see whether the pure side view holds. If Viggle's alpha mask is as documented, it removes the keying step.
If there is room, one run of Wan-Animate-2 on a rented GPU gives an open baseline.

**Cost.** Route B at about 5 s a segment and four takes each is roughly 60 s of video: about 1,000 credits on Seedance 2.0, about
2,200 on 2.5, which a month of an entry paid plan roughly covers (an estimate from the reported rates). The kept frames are sampled
at 15 a second, stored as HEIC, and played by a frame player in the existing Canvas, on a phone.

**What is measured.** Not "can the AI move", but how many looks and corrections one second of animation needs before the owner and
the illustrator accept it.

### The decisions it puts to the owner

Where the owner does not answer, the recommendation stands.

| # | Decision | Recommendation |
|---|---|---|
| 1 | The illustrator's agreement in writing before anything of hers is uploaded | The owner reported her agreement on 16 November 2026. A short written note is recommended before any upload to Dreamina, 即梦, Kling or Viggle, since an upload cannot be withdrawn; writing it is the owner's decision (D-UI-21) |
| 2 | 即梦, Dreamina international, or the enterprise API | One paid membership for the prototype; assess the Volcengine Ark or BytePlus API before production, whose data terms are cleaner |
| 3 | Prototype all three routes (A local, B Dreamina, C Kling or Viggle) | Yes; A needs no external service and can start now |
| 4 | Playback rate | 15 drawings a second for actions, 10 for the breathing at rest; not 12 (a change from D-UI-21's "about 12") |
| 5 | A static full-screen paper layer, with no paper grain in the generated frames | Yes; compare with and without in the prototype |
| 6 | Turns and front views | No full turnaround for now; later, one three-quarter head, drafted by AI and corrected by the illustrator |
| 7 | What the app says publicly | Credit the illustrator, say truthfully that AI took part, never "all hand-painted" |
| 8 | Budget ceiling | One month of an entry paid plan for the prototype; decide the production budget on its results |

A second, less obvious conclusion of the lead's synthesis: **the frames most like hers will probably come from the route where the
model moves least.** Repainting only masked regions, repainting only keys and propagating them, and a paper layer that does not
move all reduce the model's chances to reinvent the texture. If route A and the masked repaint already pass on the sit-down, most
actions need no whole-frame generation at all, and Dreamina is kept for the few moments the rig cannot do.

## 9. What is thin

**Nothing comparable is published.** No shipped case was found of a rig render driving a video model to repaint a painter's
character frame by frame, and no frame counts, reject rates or clean-up hours from any named production; the nearest is an indie
developer's account of heavy hand clean-up ([Ludo.ai indie spotlight](https://ludo.ai/blog/indie-spotlight-bullet-girl-zombie-defense)).
Developer posts on GameRes, 游戏葡萄 (a Chinese games-industry site), indienova and TapTap did not surface in searches, nor did
Reddit threads (r/aigamedev, r/gamedev).

**Nobody has tested** watercolour or picture-book style in Seedance, Kling, Viggle, the turnaround models or the matting models;
a pure side-view sprite in Viggle or Kling Motion Control; a sit-down or stand-up action in any AI sprite source (the examples are
walk, attack and idle); EbSynth driven by a 2D cut-out rig; Wan-Animate-2 driven by a 2D cut-out rig render. Every statement here
about watercolour boiling is carried over from paper-texture effects, not observed in AI video.

**Resting on search summaries only**, because the primary pages could not be opened from the research sessions: the BytePlus and
Dreamina official documentation and terms; the current 即梦 user agreement; the Viggle documentation; most Zhihu and CSDN articles
and the zengrong blog; the arXiv paper bodies, including "From Rigging to Waving"; ebsynth.com; the Esoteric (Spine) blog; the
OpenAI community forum; the US Copyright Office report text; the PRC Copyright Law text. Their numbers and clause wording should be
checked on the page, and the terms saved as dated PDFs, before use.

**Where the sources disagree**: Seedance 2.5's resolution (720p against 4K) and reference caps; Seedance 2.0's total reference cap
(12 or 15); Kling Motion Control's maximum length (15 s, or 10 s and 30 s by mode); 智能多帧's total (54 s or 45 s); Seedance's
output frame rate (24 fps assumed, unconfirmed); the official API prices; whether Seedance's modes can be mixed in one generation;
the background colour for this palette (blue or green against magenta, section 5); whether 即梦 membership includes commercial use;
Viggle's commercial terms (third-party FAQ against Viggle's own pages).

**The researchers' inferences**, not findings: the per-part EbSynth runs; part-ID colours to stop limb swaps; the grey-silhouette
key pose; the static paper layer; the masked-repaint variant for Longroad; the rulers' thresholds (IoU 0.9 and the rest); that
Seedance's reference video pulls the style as Luma's does; that the 即梦 face filter will not block a rig render; that the Chinese
labelling measures do not bind an app shipping assets; the whole CPU keying recipe.

**Estimates, not measurements**: every size in section 6, every CPU speed, every credit total and the prototype's cost. The first
50 real frames replace them.

**Legal**: research, not legal advice. The EU part is general knowledge only. Articles 4 and 7 of the Chinese labelling measures
were not retrieved, and the Chinese copyright article number was not checked against the official text.

## 10. Sources

Every claim above carries its link inline, as the research notes gave it; nothing is cited that the notes or the lead's synthesis
do not cite. The evidence labels are the notes' own (see the top of this document). The research behind it was seven notes of
16 November 2026 (pipelines and tools; consistency techniques; other angles and alternatives; matting and iOS delivery; legal and
platform; Chinese-language practice; uncovered tools and cases), each stating what it could not fetch: the BytePlus, Dreamina,
CapCut, Viggle documentation, arXiv, EbSynth, Spine-blog and OpenAI-forum hosts were blocked from one or more sessions, and the
Chinese-language pass could fetch no pages at all, so all its findings come from search summaries.

The primary documents most worth reading in full before production, all cited above: the BytePlus Seedance 2.0 documentation
([BytePlus](https://ai.byteplus.com/ark/region:ap-southeast-1/docs/seedance-2-0)), the Volcengine Ark Seedance 2.0 prompt guide
([Volcengine](https://docs.volcengine.com/docs/82379/2222480)), the Dreamina terms
([Dreamina](https://dreamina.capcut.com/clause/dreamina-terms-of-service)), the Kling Motion Control API document
([klingai](https://klingai.com/document-api/api/video/motion-control)), the Viggle transparent-output guide
([Viggle](https://docs.viggle.ai/v1/guides/transparent-output.md)), "From Rigging to Waving"
([arXiv 2509.06573](https://arxiv.org/html/2509.06573v1)) and Apple's guideline 5.2
([App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/#intellectual-property)).
