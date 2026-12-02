"""Per-loop settings, in pixels relative to the loop's origin (build.json originPx), x right, y down.

LOOPCFG (measurement):
  scarf_box: where the scarf (collar and tail) can be in any frame; the colour test runs only inside it.
  not_scarf: boxes inside scarf_box that are never scarf (the head's red parts: cheeks, mouth, lips).
  track_box / track_fit: the crop torsotrack.py and finetrack.py fit the torso in (neck, collar and upper back); the
  turn's centre is the crop's centre.

ZONECFG (the fix, fix.py):
  master: the frame whose scarf every frame takes (0 for all seven).
  r: footprint dilation (px). tau: static loops only, the level (premultiplied RGBA, 0..255) above which a frame
  differs from the master near the scarf; near: how far from the scarf's paint that is looked for; seed: the level that
  marks the scarf's own moving paint; island: smallest part kept. air / air_gap: moving loops only, how far the zone
  reaches into the air round the tail, and how far it keeps from the body's paint. margin: growth after closing.
  feather: the weight's ramp (px), inside the zone. keep: polygons (about the origin) the zone never enters.
  junction / junction_radius / lobe_box (the yawns): where the tail's outline meets the kept collar's lobe; within
  the radius the carried master is moved by the lobe's own shift (lobetrack.py, measured in lobe_box) instead of
  the torso's, fading to the torso's with a cosine.
"""
LOOPCFG = {
    'seated': dict(scarf_box=(-300, -20, -320, -170), not_scarf=[(-75, 40, -400, -300)],
                   track_box=(-175, -15, -320, -120), track_fit=(-125, -30, -300, -150)),
    'seatedYawn': dict(scarf_box=(-290, -20, -300, -150), not_scarf=[(-80, 40, -420, -285)],
                       track_box=(-185, -20, -310, -120), track_fit=(-140, -45, -285, -150)),
    'knees': dict(scarf_box=(-140, 110, -345, -200), not_scarf=[(95, 200, -345, -150)],
                  track_box=(-80, 110, -310, -150), track_fit=(-50, 60, -235, -170)),
    'stand': dict(scarf_box=(-150, 70, -505, -280), not_scarf=[],
                  track_box=(-100, 60, -510, -280), track_fit=(-45, 30, -495, -330)),
    'standYawn': dict(scarf_box=(-140, 60, -500, -280), not_scarf=[],
                      track_box=(-110, 50, -510, -260), track_fit=(-50, 15, -490, -300)),
    'middle-seat': dict(scarf_box=(-215, -40, -345, -80), not_scarf=[],
                        track_box=(-170, 0, -360, -80), track_fit=(-110, -30, -340, -140)),
    'middle-stand2': dict(scarf_box=(-120, 70, -610, -360), not_scarf=[],
                          track_box=(-80, 60, -620, -340), track_fit=(-30, 40, -600, -360)),
}

ZONECFG = {
    'seated': dict(master=0, r=3, tau=8, near=14, seed=32, island=30, margin=2, feather=2, keep=[]),
    'knees': dict(master=0, r=3, tau=8, near=14, seed=32, island=30, margin=2, feather=2, keep=[]),
    'stand': dict(master=0, r=3, tau=8, near=14, seed=32, island=30, margin=2, feather=2, keep=[]),
    'middle-seat': dict(master=0, r=3, tau=8, near=14, seed=32, island=30, margin=2, feather=2, keep=[]),
    'middle-stand2': dict(master=0, r=3, tau=8, near=14, seed=32, island=30, margin=2, feather=2, keep=[]),
    # The yawns: the collar and the head move with the breath on their own (more than the torso's rigid fit), so the
    # zone stops at the collar's lower outline, where the collar hides the tail's root (traced on frame 0 at 9-10x),
    # and keeps out of the air beside the collar.
    'seatedYawn': dict(master=0, r=2, air=10, air_gap=4, tau=None, margin=1, feather=3,
                       junction=(-142, -249), junction_radius=20, lobe_box=(-152, -126, -272, -236), keep=[
        [(-175, -340), (-175, -252), (-144, -252), (-142, -250), (-141.5, -244), (-141.5, -238), (-140, -234.5),
         (-135, -232), (-131, -232.5), (-127, -234.5), (-124, -236.5), (-121, -238.5), (-110, -236), (0, -232),
         (0, -340)]]),
    'standYawn': dict(master=0, r=2, air=10, air_gap=4, tau=None, margin=1, feather=3,
                      junction=(-71, -437), junction_radius=20, lobe_box=(-86, -46, -462, -426), keep=[
        [(-110, -560), (-110, -440), (-71, -440), (-70.5, -437), (-66, -432), (-62, -428), (-60, -426.5),
         (-57, -428), (-52, -432), (-47, -436), (-44, -439), (-41, -442), (-38, -447), (60, -447), (60, -560)]]),
}
