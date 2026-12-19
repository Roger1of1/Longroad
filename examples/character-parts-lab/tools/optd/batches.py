"""The option D batches (docs/research/2026-11-14-option-d-prototype.md, "What a complete set needs"): what each edit may change,
which rig v2 slots it is cut into, the attachment names, and the clips that show them.

A batch's slots are of two kinds:
- `attachment`: a rig v2 slot drawn over the parts below it (lab/rig.js RIG_SLOTS: eye, mouth, hand_near, ...). Its default image
  is the first PSD's layers it replaces (`layers`, optionally only some rows), composited in PSD order; the edit's new paint is
  separated from her paint under it (the plate) by colour unmixing and drawn where it changed, her default elsewhere.
- `part`: a whole first-PSD part (face, hair) that keeps her outline (her alpha); only the colour of its changed pixels comes from
  the edit. Emitted only when the change is large enough (`min_area`), as `<slot>.<name>`.

Attachment names follow lab/rig.js RIG_SLOTS and docs/ui-artist/parts-v2-spec.md (section 4: eye open/half/closed/up/smile, mouth
smile/yawn/content; P2 mouth.o; P3 "spirit faces such as eye.tired"). A face's preset names the attachment per slot; a slot that
changed and is not in the preset is named after the face (`--name`).
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import make_standins  # noqa: E402  (EYE_SPLIT: where the stand-ins split the features layer into eye and mouth)

FEATURES_TOP = 383                                   # art/parts.json features bbox top (PSD px)
EYE_SPLIT_Y = FEATURES_TOP + make_standins.EYE_SPLIT  # 473: above, the eye slot (brow and eye); below, the mouth

FACES = {
    "status": "ready",
    "what": "six face edits: half-closed eye, closed eye, yawn, surprised, tired, happy",
    # the parts whose regions may change; hair only near the brow (within `hair_near` px of the features and the eye white)
    "allowed": ["features", "eye_hi", "face", "hair"],
    "hair_near": 30,
    "allowed_pad": 14,
    # the features' region (dilated by core_pad); the registration leaves it out, and the whole face (dilated by register_pad):
    # Roger's batch 1 changed the face's outline (a yawn past the profile, a face turned toward the viewer)
    "core": ["features", "eye_hi"],
    "core_pad": 28,
    "register_exclude": ["face", "features", "eye_hi"],
    "register_pad": 16,
    # then the head re-registered on the hair (its outline and paint, away from the features) and blended into the global map
    # over the head: the model redraws a face a few px larger or off its place (Roger's sad and happy)
    "local": {"focus": ["hair"], "core_pad": 10, "blend": ["hair", "face", "features", "eye_hi"], "blend_grow": 16, "blend_soft": 8},
    # eyes and mouths lie inside the face (parts-v2-spec.md section 7.7), within this many px of its alpha
    "within": "face",
    "within_pad": 3,
    "slots": {
        "eye": {"kind": "attachment", "layers": ["eye_hi", "features"], "rows": [None, EYE_SPLIT_Y], "default": "open",
                "zone": 10, "min_area": 8},
        "mouth": {"kind": "attachment", "layers": ["features"], "rows": [EYE_SPLIT_Y, None], "default": "smile",
                  "zone": 12, "min_area": 8},
        "face": {"kind": "part", "part": "face", "min_area": 60},
        # the hair is cut only in the head set (a whole head): in Roger's edits its changes are a redrawn fringe edge
        "hair": {"kind": "part", "part": "hair", "min_area": 60, "features_set": False},
    },
    # --name -> attachment per slot; pair: show the face's slots together in clips that key one of them; map: in the "after"
    # renders, a clip's swap shown as the cut face instead (hands_on_knees' half-closed eye as the tired eye)
    "presets": {
        "half": {"slots": {"eye": "half"}},
        "closed": {"slots": {"eye": "closed"}},
        "yawn": {"slots": {"eye": "closed", "mouth": "yawn"}},
        "surprised": {"slots": {"eye": "wide", "mouth": "o"}, "pair": True},
        "tired": {"slots": {"eye": "tired", "mouth": "tired"}, "pair": True},
        "sad": {"slots": {"eye": "sad", "mouth": "sad"}, "pair": True},
        # batch 5's head turn, cut here as a whole head: the face, hair and features one new image on her head's pivot
        "three_quarter": {"slots": {}, "head": "whole", "head_out": 30},
        "happy": {"slots": {"eye": "smile", "mouth": "laugh"}, "pair": True},
    },
    # the clips that show each face (tools/optd/preview.js): canonical clips from clips/; @hold (the face held through a nod);
    # @blink (open, half, closed, half, open, twice); @walk (the walk at a spirit, lab/rig.js SPIRIT: 0 Go .. 3 Recover, the face
    # held throughout)
    "preview": {
        "half": [{"clip": "@blink"}, {"clip": "@hold"}, {"clip": "scratch_head"}],
        "closed": [{"clip": "@blink"}, {"clip": "@hold"}, {"clip": "stretch"}],
        "yawn": [{"clip": "yawn"}, {"clip": "@hold"}],
        "surprised": [{"clip": "@hold"}, {"clip": "look_up_sky", "map": {"eye": {"up": "wide"}}}],
        "tired": [{"clip": "@walk", "spirit": 3}, {"clip": "@hold"}, {"clip": "hands_on_knees", "map": {"eye": {"half": "tired"}}}],
        "sad": [{"clip": "@walk", "spirit": 3}, {"clip": "@hold"}, {"clip": "hands_on_knees", "map": {"eye": {"half": "sad"}}}],
        "happy": [{"clip": "@walk", "spirit": 0}, {"clip": "@hold"}, {"clip": "cheer"}],
        "three_quarter": [{"clip": "look_around"}, {"clip": "wave"}],
        "*": [{"clip": "@hold"}],
    },
}

# The other batches: cut.py's own cut does not apply to them. Hands came as a sheet of new drawings (hands.py), the arms' hidden
# areas as an edit without them (hidden.py), and the three-quarter head as an edit cut here as a whole head (preset three_quarter).
LATER = {
    "hands": {
        "status": "elsewhere",
        "what": "six hand edits: fist, holding a cup, palm up, scratching, pointing, waving",
        "plan": "Roger sent them as one sheet of new hands on white (batch 2), not as edits: tools/optd/hands.py places each on her "
                "wrist (hand_near.fist, hold, palm_up, scratch, point, open; hand_far.fist, open, scratch). Edits of the boy's "
                "hands would take the eye's cut: slots hand_near and hand_far over the plate of the parts under each hand.",
    },
    "hidden": {
        "status": "elsewhere",
        "what": "three edits that remove a part: without the arms, without the near leg, without the scarf",
        "plan": "tools/optd/hidden.py does the arms (the chest and pelvis under the near arm, batch 2's no-arms edit); the near leg "
                "and the scarf would take the same cut on the far leg's and the torso's stand-ins.",
    },
    "bends": {
        "status": "designed",
        "what": "four edits of rig renders: elbow at 90 degrees, elbow fully bent, seated knee, scarf hanging still",
        "plan": "the reference is a rig render of the posed figure (tools/pose_extremes.js), not the boy: registration against "
                "that render, then the bent limb's region unwarped back into the part's rest frame by the rig's own mesh.",
    },
    "turn": {
        "status": "elsewhere",
        "what": "four head edits: three-quarter, facing the viewer, looking back, three-quarter with the eye closed",
        "plan": "cut with --batch faces as whole heads: the preset three_quarter (batch 2) gives face.three_quarter with the "
                "edit's own outline, re-registered on the hair into her head's rest frame; the others would be presets like it.",
    },
}

BATCHES = {"faces": FACES, **LATER}
