import os

/// SceneRendering's signposter (research BG-1's rule: one signposter file per subsystem), subsystem `com.longroad.app`, category
/// `figure`, for Instruments' os_signpost instrument. It marks each frame of the figure's Metal path (`FigureMetalPlayer`, the DEBUG
/// switch `-DVFigureRenderer metal`; the GPU mesh plan's phase P2): "pose" (the mesh frame from the pose source and its placement)
/// and "encode" (the draw list, the upload and the encoding). A signposter that is not recording costs almost nothing.
enum SceneRenderingSignposts {
    static let figure = OSSignposter(subsystem: "com.longroad.app", category: "figure")
}
