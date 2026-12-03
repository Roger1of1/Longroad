// The drawn figure on sloped ground (3 December 2026; Roger, 2 December 2026: "人在坐着和走路的时候跟地面的接触要自然一点", on the four
// slopes of D-UI-24). The drawn frames stand on level ground; on a slope this function bends each frame's low body to it, as
// a SwiftUI distortion (SceneRendering's `SceneStandOnSlope`, with the clip's arguments from `SceneSlopeContact`, measured by
// tools/widget-bake/ground_contact.py). Its twin, line for line, is `stand_on_slope` there, and
// tools/drawn-home/tests/test_ground_contact.py warps the real frames with it and checks every contact stays on the slope.
//
// In the app target, so Xcode compiles it into the app's default shader library (`ShaderLibrary.default`, which
// App/Home/Scene/DrawnHome.swift hands to the frames). Release leaves it out (project.yml): Release draws no drawn frames.
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The ramp's shape on u (0 above the ramp, 1 at its foot) and its derivative; linear when `linear`, else a smoothstep.
static inline float2 rampShape(float u, bool linear) {
    if (u <= 0.0f) return float2(0.0f, 0.0f);
    if (u >= 1.0f) return float2(1.0f, 0.0f);
    if (linear) return float2(u, 1.0f);
    return float2(u * u * (3.0f - 2.0f * u), 6.0f * u * (1.0f - u));
}

// The shear's weight w at x (from the anchor) and h (height over the drawn ground, up), and dw/dh.
// ramp: (h0, h1, linear, 0): w is 0 at height h0 and 1 at h1 and below.
// legs: (x0, x1, h0, h1), a seat's legs: w is 1 ahead of x1 and below h1, the larger of the two weights counts; x1 <= x0: none.
static inline float2 slopeWeight(float x, float h, float4 ramp, float4 legs) {
    float2 s = rampShape((ramp.x - h) / (ramp.x - ramp.y), ramp.z > 0.5f);
    float2 w = float2(s.x, -s.y / (ramp.x - ramp.y));
    if (legs.y > legs.x) {
        float wx = rampShape((x - legs.x) / (legs.y - legs.x), false).x;
        float2 wy = rampShape((legs.z - h) / (legs.z - legs.w), false);
        if (wx * wy.x > w.x) {
            w = float2(wx * wy.x, -wx * wy.y / (legs.z - legs.w));
        }
    }
    return w;
}

// For each pixel of the view (points, y down), the point of the drawing to show. anchor: where the shear is zero (the origin
// under the hip, or a seat's contact), on the drawn ground. slope: (tan of the shear, the lean into the climb in radians, where
// the slope ends behind and ahead of the anchor in the drawing's x): the low body is lifted by tan x w on the slope, and past
// its ends by the lean's tangent, which keeps the soles on the level ground there while the body leans. ramp, legs: the weight,
// in points.
//
// Undo the lean (a turn about the anchor), then the shear, by Newton's method on y: a fixed-point loop left the child's seat
// 16-20 px wrong at 18 degrees after six steps, and a shear defined from the destination with no loop folds it.
[[ stitchable ]] float2 standOnSlope(float2 position, float2 anchor, float4 slope, float4 ramp, float4 legs) {
    float c = cos(slope.y);
    float s = sin(slope.y);
    float2 d = position - anchor;
    float2 q = anchor + float2(d.x * c + d.y * s, -d.x * s + d.y * c);
    float x = q.x - anchor.x;
    float xc = clamp(x, slope.z, slope.w);
    float k = slope.x * xc + (s / c) * (x - xc);
    float y = q.y + k * slopeWeight(x, anchor.y - q.y, ramp, legs).x;
    for (int i = 0; i < 5; i++) {
        float2 w = slopeWeight(x, anchor.y - y, ramp, legs);
        float f = y - k * w.x - q.y;
        float df = 1.0f + k * w.y;
        df = (fabs(df) < 0.2f) ? (df < 0.0f ? -0.2f : 0.2f) : df;
        y -= f / df;
    }
    return float2(q.x, y);
}
