"""blender -b -P heroes.py -- OUT_DIR [courier tower sage]"""
import math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from toy_builder import Hero, both


# ================================================================ small and fast
def courier():
    G, G2, OR, CR, NV, SK, HR = "#1fae7a", "#12805d", "#ff8a1f", "#fff0cf", "#34407e", "#e9a878", "#5a2f8f"
    h = Hero("spark_courier", {
        "Root": (None, (0, 0, 0)), "Pelvis": ("Root", (0, 0, .62)), "Spine": ("Pelvis", (0, 0, .70)), "Chest": ("Spine", (0, 0, .86)),
        "Head": ("Chest", (0, 0, 1.08)), "Hair": ("Head", (0, .12, 1.52)), "Scarf": ("Chest", (0, .16, 1.04)),
        "ArmL": ("Chest", (.23, 0, .98)), "ForearmL": ("ArmL", (.36, .02, .80)), "ArmR": ("Chest", (-.23, 0, .98)), "ForearmR": ("ArmR", (-.36, .02, .80)),
        "LegL": ("Pelvis", (.13, 0, .60)), "ShinL": ("LegL", (.16, -.03, .40)), "LegR": ("Pelvis", (-.13, 0, .60)), "ShinR": ("LegR", (-.16, -.03, .40))})
    h.glow_color = "#38e8ff"
    # huge boots
    h.box("ShinL", CR, (.18, -.08, .045), (.27, .50, .09), .035, mirror=True)
    h.box("ShinL", OR, (.18, -.13, .155), (.24, .36, .17), .08, taper=.86, steps=3, mirror=True)
    h.lathe("ShinL", OR, [(.115, .1), (.125, .2), (.115, .30)], (.175, .04, 0), segs=14, mirror=True)
    h.ring("ShinL", CR, (.175, .04, .31), .112, .036, segs=16, mirror=True)
    h.ball("ShinL", "#38e8ff", (.305, .06, .15), (.022, .07, .07), segs=12, rings=8, glow=True, mirror=True)
    h.ring("ShinL", CR, (.30, .06, .15), .078, .018, (0, 90, 0), segs=14, mirror=True)
    # legs
    h.tube("ShinL", NV, [(.175, .03, .28), (.165, -.02, .40)], [.078, .084], mirror=True)
    h.tube("LegL", NV, [(.165, -.02, .39), (.13, 0, .62)], [.086, .112], mirror=True)
    h.ball("ShinL", OR, (.165, -.09, .405), (.062, .035, .062), segs=12, rings=8, mirror=True)
    h.box("Pelvis", NV, (0, 0, .645), (.38, .29, .17), .07, steps=3)
    # jacket
    h.lathe("Spine", G, [(.205, .64), (.215, .70), (.19, .82), (.225, .95), (.21, 1.03), (.10, 1.08)], squash=.80)
    h.ring("Spine", G2, (0, 0, .665), .205, .032, scale=(1, .8, 1))
    h.box("Spine", CR, (0, -.172, .83), (.07, .04, .32), .015, rot=(-4, 0, 0))
    h.tube("Chest", OR, [(.17, -.02, 1.05), (.12, -.17, .98), (-.02, -.205, .84), (-.17, -.13, .70)], [.028] * 4, 8, flatten=.5)
    h.tube("Chest", OR, [(.17, -.02, 1.05), (.10, .16, .96), (-.06, .18, .82), (-.19, .10, .70)], [.028] * 4, 8, flatten=.5)
    h.box("Spine", "#a8562a", (-.245, .03, .67), (.12, .26, .21), .035)
    h.box("Spine", "#c97236", (-.262, .03, .725), (.12, .28, .10), .03)
    h.ball("Spine", "#ffd84a", (-.325, .03, .68), .024, segs=8, rings=6)
    # scarf
    h.ring("Chest", "#ffd84a", (0, 0, 1.08), .145, .058, rot=(8, 0, 0), scale=(1, .92, 1))
    for s, z in ((1, 1.02), (-1, .93)):
        h.tube("Scarf", "#ffd84a", [(.04 * s, .14, 1.07), (.09 * s, .30, 1.08), (.12 * s, .46, z + .06), (.16 * s, .62, z + .04)], [.05, .07, .08, .055], 8, flatten=.28)
    # arms and big gloves
    h.ball("ArmL", G, (.235, 0, .97), .092, mirror=True)
    h.tube("ArmL", G, [(.235, 0, .97), (.30, .01, .89), (.36, .02, .80)], [.082, .078, .075], mirror=True)
    h.tube("ForearmL", G, [(.36, .02, .80), (.39, -.04, .74), (.41, -.10, .69)], [.076, .078, .085], mirror=True)
    h.ring("ForearmL", CR, (.41, -.10, .69), .082, .030, rot=(-48, 18, 0), segs=14, mirror=True)
    h.ball("ForearmL", OR, (.43, -.17, .63), (.105, .115, .105), mirror=True)
    h.ball("ForearmL", OR, (.355, -.21, .67), (.042, .062, .042), segs=10, rings=8, mirror=True)
    # head
    h.ball("Head", SK, (0, -.01, 1.345), (.30, .275, .275), segs=18, rings=12)
    h.ball("Head", SK, (.295, .01, 1.32), (.045, .055, .07), segs=10, rings=8, mirror=True)
    h.eyes(.112, -.252, 1.33, .092, "#1b8f7a")
    h.ball("Head", "#d98a5e", (0, -.292, 1.268), (.026, .022, .02), segs=10, rings=6)
    h.tube("Head", "#8a3b34", [(-.07, -.258, 1.212), (0, -.277, 1.192), (.08, -.255, 1.225)], [.006, .016, .006], 8)
    h.tube("Head", HR, [(.05, -.283, 1.447), (.11, -.268, 1.472), (.18, -.232, 1.452)], [.012, .02, .010], 8, mirror=True)
    # hair: one big swept shape
    h.ball("Head", HR, (0, .055, 1.42), (.315, .275, .265), segs=16, rings=9)
    for x, r, dx, dz in ((0, .15, 0, .30), (.13, .125, .08, .20), (-.13, .125, -.08, .20), (.20, .11, .13, .04), (-.20, .11, -.13, .04), (0, .14, 0, .06)):
        h.tube("Hair", HR, [(x * .8, -.05, 1.52), (x + dx * .3, .17, 1.60 + dz * .30), (x + dx * .8, .38, 1.56 + dz * .75), (x + dx, .56, 1.52 + dz)], [r * 1.05, r, r * .62, .004], 7)
    h.tube("Hair", "#7a48b8", [(0, -.17, 1.60), (.03, .02, 1.70), (0, .22, 1.76)], [.035, .05, .01], 8)
    # goggles pushed up
    h.ring("Head", "#7a3f22", (0, .02, 1.50), .30, .024, rot=(-14, 0, 0), scale=(1, .92, 1.3), segs=24)
    h.ring("Head", "#ffd84a", (.105, -.262, 1.545), .078, .026, rot=(68, 0, 18), segs=16, mirror=True)
    h.ball("Head", "#38e8ff", (.105, -.262, 1.545), (.074, .03, .074), (-22, 0, 18), 14, 8, glow=True, mirror=True)
    h.build()
    guard = {**both("Arm", -28, -14), **both("Forearm", -62), "Spine": (6, 0, 0), "Head": (-4, 0, 0), **both("Leg", -10, -6), **both("Shin", 16)}
    h.clip("idle_loop", .9, [(0, {**guard, "@Pelvis": (0, 0, 0), "Scarf": (6, 0, 6), "Hair": (0, 0, 0)}),
        (.25, {"Scarf": (-6, 0, 0)}), (.5, {"@Pelvis": (0, 0, -.045), "Spine": (10, 0, 5), **both("Arm", -34, -18), **both("Leg", -20, -7), **both("Shin", 34), "Scarf": (4, 0, -8), "Hair": (4, 0, 0)}),
        (.75, {"Scarf": (10, 0, 0)}), (1, {**guard, "@Pelvis": (0, 0, 0), "Scarf": (6, 0, 6), "Hair": (0, 0, 0)})])
    run = lambda s: {"Spine": (22, 0, 10 * s), "Head": (-16, 0, -8 * s), "LegL": (-62 * s if s > 0 else 42, 0, 0), "LegR": (42 if s > 0 else -62, 0, 0),
        "ShinL": (38 if s > 0 else 62, 0, 0), "ShinR": (62 if s > 0 else 38, 0, 0), "ArmL": (46 if s > 0 else -58, -10, 0), "ArmR": (-58 if s > 0 else 46, 10, 0), **both("Forearm", -80), "@Pelvis": (0, 0, .03), "Scarf": (-14, 0, 8 * s), "Hair": (-8, 0, 0)}
    mid = {"@Pelvis": (0, 0, -.04), "LegL": (-8, 0, 0), "LegR": (-8, 0, 0)}
    h.clip("walk_loop", .46, [(0, run(1)), (.25, {**mid, "ShinR": (84, 0, 0)}), (.5, run(-1)), (.75, {**mid, "ShinL": (84, 0, 0)}), (1, run(1))])
    # a spinning kick
    h.clip("attack", .62, [(0, guard), (.22, {"Pelvis": (0, 0, -50), "@Pelvis": (0, .05, -.10), "Spine": (18, 0, -20), **both("Leg", -34, -8), **both("Shin", 62), "ArmL": (30, -40, 0), "ArmR": (-60, 20, 0)}),
        (.45, {"Pelvis": (-22, 0, 40), "@Pelvis": (0, -.12, .12), "Spine": (-14, 0, 24), "LegR": (-98, 0, 12), "ShinR": (4, 0, 0), "LegL": (14, 0, 0), "ShinL": (18, 0, 0), "ArmL": (40, -60, 0), "ArmR": (50, 60, 0), "Hair": (16, 0, 0), "Scarf": (-24, 0, 20)}),
        (.60, {"LegR": (-92, 0, 6)}), (1, {**guard, "Pelvis": (0, 0, 0), "@Pelvis": (0, 0, 0), "Hair": (0, 0, 0), "Scarf": (6, 0, 6)})])
    # crouch, then burst up with both fists out
    h.clip("cast", .85, [(0, guard), (.35, {"@Pelvis": (0, 0, -.18), "Spine": (34, 0, 0), "Head": (-26, 0, 0), **both("Leg", -58, -10), **both("Shin", 96), **both("Arm", 52, -26), **both("Forearm", -30)}),
        (.55, {"@Pelvis": (0, 0, .26), "Spine": (-20, 0, 0), "Head": (-6, 0, 0), **both("Leg", 16, -14), **both("Shin", 24), **both("Arm", -150, -34), **both("Forearm", -8), "Hair": (22, 0, 0), "Scarf": (-40, 0, 0)}),
        (.75, {"@Pelvis": (0, 0, .16)}), (1, {**guard, "@Pelvis": (0, 0, 0), "Hair": (0, 0, 0), "Scarf": (6, 0, 6)})])
    h.clip("death", .8, [(0, guard), (.25, {"@Pelvis": (0, .08, .10), "Pelvis": (-30, 0, 20), "Head": (-24, 0, 0), **both("Arm", -110, -50), **both("Leg", -50, -10)}),
        (.7, {"@Pelvis": (0, .32, -.42), "Pelvis": (-88, 0, 30), "Head": (-6, 0, 20), **both("Arm", -60, -80), **both("Forearm", -20), **both("Leg", -18, -16), **both("Shin", 30)}), (.82, {"@Pelvis": (0, .32, -.38)}), (1, {"@Pelvis": (0, .32, -.42)})])
    return h


# ================================================================ huge
def tower():
    ST, S2, S3, RF, RF2, WD, IR, MS, GL = "#9db4d6", "#7f98c0", "#b9cbe4", "#d8412f", "#ef6a45", "#9a5a2c", "#4b4f73", "#6fb544", "#ffc23d"
    h = Hero("castle_titan", {
        "Root": (None, (0, 0, 0)), "Pelvis": ("Root", (0, 0, .62)), "Spine": ("Pelvis", (0, 0, .80)), "Chest": ("Spine", (0, 0, 1.15)), "Head": ("Chest", (0, -.05, 1.78)),
        "ArmL": ("Chest", (.60, 0, 1.55)), "ForearmL": ("ArmL", (.74, 0, 1.12)), "ArmR": ("Chest", (-.60, 0, 1.55)), "ForearmR": ("ArmR", (-.74, 0, 1.12)),
        "LegL": ("Pelvis", (.29, 0, .60)), "ShinL": ("LegL", (.31, 0, .34)), "LegR": ("Pelvis", (-.29, 0, .60)), "ShinR": ("LegR", (-.31, 0, .34))})
    h.glow_color = GL
    rnd = random.Random(7)
    # feet and legs
    h.box("ShinL", S2, (.32, -.06, .13), (.46, .60, .26), .07, taper=.88, mirror=True)
    for x in (-.13, 0, .13): h.box("ShinL", S3, (.32 + x, -.345, .085), (.115, .12, .14), .035, mirror=True)
    h.box("ShinL", ST, (.32, .01, .34), (.38, .40, .24), .07, mirror=True)
    h.box("LegL", S2, (.30, .01, .56), (.36, .38, .26), .08, mirror=True)
    # body: a keep that gets wider toward the top
    h.box("Pelvis", S2, (0, 0, .72), (.80, .60, .26), .09)
    h.box("Spine", IR, (0, 0, .86), (.86, .66, .10), .03)
    h.box("Chest", ST, (0, 0, 1.24), (.88, .68, .80), .10, taper=1.24, steps=3)
    for y, z, w in ((-1, 1.52, 1), (1, 1.50, 1), (1, 1.20, 1), (1, .98, 1), (-1, 1.02, 0), (-1, 1.30, 0)):
        for i in range(5):
            x = -.40 + i * .20 + rnd.uniform(-.03, .03)
            if (y < 0 and w == 0 and abs(x) < .27) or rnd.random() < .22: continue
            d = .34 + (z - .84) * .102
            h.box("Chest", rnd.choice([S2, S3, S3]), (x, y * (d + .006), z), (.17, .05, .105), .022, rot=(5.5 * -y, 0, 0), steps=1)
    # door in the belly
    arch = lambda w, hh, b: [(-w, b), (w, b)] + [(math.cos(a) * w, hh + math.sin(a) * w) for a in [math.pi * i / 10 for i in range(11)]]
    h.plate("Chest", S3, arch(.25, 1.22, .90), .10, (0, -.372, 0), rot=(0, 0, 0), bevel=.02)
    h.plate("Chest", WD, arch(.195, 1.22, .90), .10, (0, -.400, 0), bevel=.012)
    for x in (-.10, 0, .10): h.box("Chest", "#7a431f", (x, -.452, 1.10), (.012, .01, .42), 0)
    for z in (1.00, 1.24): h.box("Chest", IR, (0, -.452, z), (.36, .025, .055), .010, steps=1)
    h.ring("Chest", GL, (.10, -.475, 1.12), .034, .012, rot=(90, 0, 0), segs=12)
    # parapet
    h.box("Chest", S2, (0, 0, 1.69), (1.18, .92, .13), .04)
    for x in (-.50, -.25, .25, .50):
        for y in (-.39, .39): h.box("Chest", S3, (x, y, 1.80), (.15, .13, .15), .03)
    for s in (-1, 1): h.box("Chest", S3, (.52 * s, 0, 1.80), (.13, .17, .15), .03)
    # head: small watch tower with a red roof
    h.lathe("Head", ST, [(.27, 1.72), (.265, 1.86), (.27, 2.02), (.30, 2.10)], (0, -.06, 0), segs=16)
    h.box("Head", IR, (.108, -.300, 1.955), (.125, .07, .165), .035, (0, 0, 20), mirror=True)
    h.box("Head", GL, (.112, -.322, 1.95), (.085, .06, .115), .025, (0, 0, 20), glow=True, mirror=True)
    h.box("Head", S3, (.115, -.335, 2.055), (.19, .08, .05), .02, (0, 14, 20), mirror=True)
    h.box("Head", S3, (0, -.325, 1.80), (.30, .12, .085), .035)
    h.lathe("Head", RF, [(.40, 2.08), (.385, 2.13), (.24, 2.32), (.10, 2.50), (.012, 2.64)], (0, -.06, 0), segs=16, smooth=2)
    h.lathe("Head", RF2, [(.41, 2.075), (.415, 2.115), (.36, 2.17)], (0, -.06, 0), segs=16, smooth=1)
    h.ring("Head", RF2, (0, -.06, 2.33), .235, .022, segs=16)
    h.ball("Head", GL, (0, -.06, 2.655), .038, segs=10, rings=8)
    # shoulder turrets
    h.lathe("ArmL", S2, [(.17, 1.36), (.255, 1.46), (.26, 1.68)], (.64, 0, 0), segs=16, smooth=1, mirror=True)
    h.lathe("ArmL", RF, [(.30, 1.68), (.29, 1.72), (.15, 1.86), (.01, 1.97)], (.64, 0, 0), segs=16, smooth=2, mirror=True)
    h.box("ArmL", IR, (.70, -.245, 1.58), (.075, .05, .12), .02, (0, 0, 14), mirror=True)
    # arms and giant fists
    h.box("ArmL", ST, (.70, 0, 1.27), (.27, .28, .36), .07, (0, -14, 0), mirror=True)
    h.box("ForearmL", ST, (.77, -.03, .99), (.33, .35, .36), .08, (0, -6, 0), taper=.86, mirror=True)
    h.box("ForearmL", IR, (.78, -.03, .86), (.37, .39, .085), .025, (0, -6, 0), mirror=True)
    h.box("ForearmL", S2, (.79, -.05, .64), (.44, .46, .40), .11, (0, -4, 0), steps=3, mirror=True)
    for i in range(3): h.box("ForearmL", S3, (.79, -.19 + i * .14, .475), (.40, .12, .12), .04, mirror=True)
    h.box("ForearmL", S3, (.575, -.20, .66), (.12, .16, .24), .045, mirror=True)
    # moss
    for b, p, r in (("Chest", (.36, -.40, 1.755), (.20, .10, .05)), ("Chest", (.46, -.425, 1.66), (.09, .05, .11)), ("Chest", (-.45, .30, 1.755), (.18, .16, .05)), ("ArmR", (-.72, -.16, 1.70), (.15, .13, .05)),
                    ("ShinR", (-.40, -.24, .255), (.14, .12, .035)), ("ForearmL", (.86, -.16, .83), (.13, .12, .05))):
        h.ball(b, MS, p, r, segs=12, rings=8)
    h.resize(.90)
    h.build()
    base = {**both("Arm", -8, -5), **both("Forearm", -12), "Spine": (4, 0, 0)}
    h.clip("idle_loop", 1.8, [(0, {**base, "@Chest": (0, 0, 0), "Head": (0, 0, -7)}), (.5, {"Spine": (7, 0, 0), "@Chest": (0, 0, .035), **both("Arm", -12, -9), "Head": (3, 0, 7)}), (1, {**base, "@Chest": (0, 0, 0), "Head": (0, 0, -7)})])
    st = lambda s: {"Pelvis": (0, 5 * s, 8 * s), "Spine": (9, -3 * s, -10 * s), "LegL": (-30 * s, 0, 0), "LegR": (30 * s, 0, 0), "ShinL": (10 if s > 0 else 20, 0, 0), "ShinR": (20 if s > 0 else 10, 0, 0), "ArmL": (28 * s, -8, 0), "ArmR": (-28 * s, 8, 0), "@Pelvis": (0, 0, -.03), "Head": (-6, 0, 0)}
    h.clip("walk_loop", .9, [(0, st(1)), (.25, {"@Pelvis": (0, 0, .05), "LegL": (0, 0, 0), "LegR": (-10, 0, 0), "ShinR": (34, 0, 0)}), (.5, st(-1)), (.75, {"@Pelvis": (0, 0, .05), "LegR": (0, 0, 0), "LegL": (-10, 0, 0), "ShinL": (34, 0, 0)}), (1, st(1))])
    # both fists up, then down on the ground
    h.clip("attack", .75, [(0, base), (.36, {"Spine": (-16, 0, 0), "Head": (10, 0, 0), **both("Arm", -158, -8), **both("Forearm", -26), **both("Leg", 6), "@Pelvis": (0, .05, .02)}),
        (.52, {"Spine": (36, 0, 0), "Head": (-22, 0, 0), **both("Arm", -66, 6), **both("Forearm", -8), "@Pelvis": (0, -.10, -.07), **both("Leg", -16), **both("Shin", 24)}), (.66, {"Spine": (33, 0, 0)}),
        (1, {**base, "Head": (0, 0, 0), "@Pelvis": (0, 0, 0), **both("Leg", 0), **both("Shin", 0)})])
    # arms wide, chest open, then a stomp
    h.clip("cast", 1.0, [(0, base), (.35, {"Spine": (-14, 0, 0), "Head": (-16, 0, 0), **both("Arm", -40, -78), **both("Forearm", -70), "LegR": (-46, 0, 0), "ShinR": (50, 0, 0), "@Pelvis": (.10, 0, .04), "Pelvis": (0, 6, 0)}),
        (.52, {"Spine": (20, 0, 0), "Head": (-14, 0, 0), **both("Arm", -20, -50), **both("Forearm", -30), "LegR": (-8, 0, 0), "ShinR": (8, 0, 0), "@Pelvis": (0, 0, -.06), "Pelvis": (0, 0, 0)}), (.72, {"Spine": (15, 0, 0)}),
        (1, {**base, "Head": (0, 0, 0), "@Pelvis": (0, 0, 0), "LegR": (0, 0, 0), "ShinR": (0, 0, 0)})])
    # knees first, then the tower falls forward
    h.clip("death", 1.1, [(0, base), (.22, {"Spine": (-14, 0, 6), **both("Arm", -30, -34), "Head": (-14, 0, 10)}), (.45, {"@Pelvis": (0, .05, -.26), **both("Leg", -40, -8), **both("Shin", 92), "Spine": (10, 0, 0), **both("Arm", 10, -20)}),
        (.8, {"Pelvis": (84, 0, 0), "@Pelvis": (0, -.10, -.20), **both("Leg", 8, -8), **both("Shin", 4), "Spine": (4, 0, 0), "Head": (-20, 0, 20), **both("Arm", -100, -46)}), (.88, {"@Pelvis": (0, -.10, -.15)}), (1, {"@Pelvis": (0, -.10, -.20)})])
    return h


# ================================================================ robed and floating
def sage():
    RB, RB2, IN, GD, WH, SK, SN, IC, WD = "#2f8fe0", "#1f5fb4", "#233c86", "#f4b63f", "#f4f8ff", "#a9c9ea", "#ffffff", "#9ff0ff", "#8a5230"
    h = Hero("frost_sage", {
        "Root": (None, (0, 0, 0)), "Pelvis": ("Root", (0, 0, .85)), "Skirt": ("Pelvis", (0, 0, .72)), "Spine": ("Pelvis", (0, 0, .92)), "Chest": ("Spine", (0, 0, 1.08)), "Head": ("Chest", (0, 0, 1.36)), "Hat": ("Head", (0, .12, 1.86)),
        "Beard": ("Head", (0, -.17, 1.40)), "ArmL": ("Chest", (.22, 0, 1.24)), "ForearmL": ("ArmL", (.38, -.04, 1.06)), "ArmR": ("Chest", (-.22, 0, 1.24)), "ForearmR": ("ArmR", (-.38, -.04, 1.06)), "WeaponR": ("ForearmR", (-.48, -.24, 1.00)), "Orbit": ("Root", (0, 0, 1.0))})
    h.glow_color = "#7fe9ff"
    def robe(v):
        k = max(0.0, min(1.0, (.80 - v.z) / .55)); return {"Skirt": k, "Pelvis": 1 - k}
    fold = lambda a, z: 1 + .055 * max(0, (.75 - z) / .6) * math.cos(a * 9)
    h.lathe(robe, RB, [(.30, .10), (.50, .10), (.485, .18), (.40, .40), (.30, .66), (.225, .90), (.235, .98)], squash=.92, segs=27, wave=fold)
    h.lathe(robe, GD, [(.488, .115), (.508, .14), (.482, .20)], squash=.925, segs=27, smooth=1, wave=lambda a, z: fold(a, z) * 1.012)
    h.lathe(robe, IN, [(.05, .02), (.24, .06), (.36, .13)], squash=.92, segs=20, smooth=1)
    # front panel with a snow mark
    panel = lambda z0, z1, w0, w1: [(-w0, z0), (w0, z0), (w1, z1), (-w1, z1)]
    h.plate(robe, WH, panel(-.36, .36, .135, .075), .05, (0, -.350, .58), rot=(-20.5, 0, 0), bevel=.014)
    for a in (0, 60, 120): h.box(robe, RB, (0, -.425, .46), (.025, .02, .17), .006, (-20.5, a, 0), steps=1)
    h.lathe("Spine", RB, [(.23, .88), (.225, 1.0), (.26, 1.16), (.23, 1.30), (.12, 1.36)], squash=.84)
    h.ring("Spine", GD, (0, 0, .945), .232, .036, scale=(1, .90, 1))
    h.box("Spine", GD, (0, -.225, .945), (.13, .06, .12), .03); h.crystal("Spine", IC, (0, -.262, .94), .032, .08, glow=True)
    # fur collar
    for i in range(11):
        a = math.tau * i / 11
        h.ball("Chest", WH, (math.cos(a) * .275, math.sin(a) * .225, 1.285 + .03 * math.sin(a)), (.095, .095, .085), segs=8, rings=5)
    # head
    h.ball("Head", SK, (0, -.03, 1.565), (.275, .245, .255), segs=16, rings=11)
    h.eyes(.106, -.245, 1.605, .084, "#2a7fd0")
    h.ball("Head", "#c8dcf2", (0, -.290, 1.530), (.055, .058, .048), segs=12, rings=8)
    h.tube("Head", SN, [(.035, -.265, 1.700), (.12, -.262, 1.735), (.235, -.18, 1.700)], [.020, .036, .010], 8, mirror=True)
    h.lathe("Beard", SN, [(.012, 0), (.07, .10), (.14, .24), (.19, .38), (.16, .46)], (0, -.155, 1.02), (-14, 0, 0), .62, 16, wave=lambda a, z: 1 + .07 * math.cos(a * 7))
    h.tube("Beard", SN, [(.01, -.300, 1.478), (.10, -.295, 1.455), (.20, -.23, 1.395), (.27, -.21, 1.42)], [.038, .044, .030, .006], 8, mirror=True)
    h.ball("Head", SN, (0, .06, 1.52), (.255, .215, .20), segs=16, rings=10)
    # the hat is a snowy mountain
    h.lathe("Head", RB2, [(.25, -.04), (.40, -.045), (.42, -.015), (.38, .015), (.25, .04)], (0, .085, 1.735), (-20, 0, 0), .92, 22, 2, wave=lambda a, z: 1 + .05 * math.cos(a * 5 + 1) - .30 * max(0, -math.sin(a)) ** 2)
    h.ring("Head", GD, (0, .095, 1.785), .245, .034, rot=(-20, 0, 0), segs=18)
    top = [(0, .085, 1.75), (0, .15, 1.92), (.01, .235, 2.07), (.03, .34, 2.18), (.05, .45, 2.22)]
    h.tube("Hat", RB2, top, [.245, .200, .140, .080, .02], 12)
    h.tube("Hat", SN, [(0, .175, 1.965)] + top[2:4] + [(.053, .465, 2.23)], [.186, .160, .104, .045], 12)
    for i in range(7):
        a = math.tau * i / 7; l = (.10, .16, .08, .14, .11, .17, .09)[i]
        x, y = math.cos(a), math.sin(a)
        h.tube("Hat", SN, [(x * .15, .19 + y * .15, 1.99 + y * .06), (x * .182, .165 + y * .175, 1.95 + y * .06), (x * .20, .14 + y * .20, 1.95 + y * .06 - l)], [.050, .052, .016], 6, smooth=2)
    # wide sleeves and mittens
    h.ball("ArmL", RB, (.225, 0, 1.22), .105, mirror=True)
    h.tube("ArmL", RB, [(.22, 0, 1.23), (.31, -.01, 1.15), (.38, -.04, 1.06)], [.095, .098, .105], 12, mirror=True)
    h.tube("ForearmL", RB, [(.375, -.03, 1.07), (.43, -.12, 1.03), (.475, -.20, 1.00)], [.105, .125, .165], 14, mirror=True)
    h.ring("ForearmL", GD, (.476, -.202, 1.0), .158, .024, rot=(68, 0, 28), segs=18, mirror=True)
    h.ball("ForearmL", IN, (.470, -.192, 1.003), (.145, .145, .145), segs=12, rings=8, mirror=True)
    h.ball("ForearmL", WH, (.50, -.275, .985), (.082, .088, .082), segs=12, rings=8, mirror=True)
    # lantern staff
    h.tube("WeaponR", WD, [(-.50, -.29, .16), (-.495, -.29, .8), (-.505, -.29, 1.50), (-.52, -.28, 1.80), (-.60, -.30, 1.97), (-.74, -.33, 1.98), (-.80, -.34, 1.88)], [.030, .034, .034, .036, .034, .030, .022], 8)
    h.ball("WeaponR", GD, (-.50, -.29, .16), .045, segs=10, rings=8)
    h.ring("WeaponR", GD, (-.505, -.29, 1.50), .038, .016, segs=12)
    h.lathe("WeaponR", GD, [(.02, .30), (.10, .24), (.105, .215)], (-.80, -.34, 1.56), segs=8, smooth=1, flat=True)
    h.lathe("WeaponR", GD, [(.09, 0), (.10, .02), (.08, .045)], (-.80, -.34, 1.56), segs=8, smooth=1, flat=True)
    h.crystal("WeaponR", IC, (-.80, -.34, 1.665), .085, .22, glow=True)
    for x, y in ((.085, 0), (-.085, 0), (0, .085), (0, -.085)): h.tube("WeaponR", GD, [(-.80 + x, -.34 + y, 1.59), (-.80 + x, -.34 + y, 1.79)], [.010, .010], 6, smooth=1)
    # three ice shards that circle
    for i in range(3):
        a = math.tau * i / 3 + .5
        h.crystal("Orbit", IC, (math.cos(a) * .66, math.sin(a) * .60, .62 + .12 * i), .06, .24, (0, 0, 0), glow=True)
    h.build()
    hold = {"ArmL": (-14, -10, 0), "ArmR": (-6, 6, 0)}
    h.clip("idle_loop", 2.4, [(0, {**hold, "@Pelvis": (0, 0, 0), "Skirt": (0, 0, 0), "Orbit": (0, 0, 0), "Hat": (0, 0, 0), "Beard": (0, 0, 0)}), (.25, {"Skirt": (4, 0, 0), "Orbit": (0, 0, 30), "Hat": (5, 0, 0)}),
        (.5, {"@Pelvis": (0, 0, .07), "Skirt": (0, 3, 0), "Orbit": (0, 0, 60), "ArmL": (-24, -20, 0), "Beard": (-4, 0, 0)}), (.75, {"Skirt": (-4, 0, 0), "Orbit": (0, 0, 90), "Hat": (-4, 0, 0)}),
        (1, {**hold, "@Pelvis": (0, 0, 0), "Skirt": (0, 0, 0), "Orbit": (0, 0, 120), "Hat": (0, 0, 0), "Beard": (0, 0, 0)})])
    h.clip("walk_loop", .9, [(0, {**hold, "Pelvis": (12, 0, 0), "Skirt": (16, 0, 0), "Head": (-10, 0, 0), "@Pelvis": (0, 0, .03), "Orbit": (0, 0, 0), "Hat": (-6, 0, 0)}), (.5, {"Skirt": (24, 0, 0), "@Pelvis": (0, 0, .09), "Orbit": (0, 0, 60), "Hat": (-12, 0, 0)}),
        (1, {"Skirt": (16, 0, 0), "@Pelvis": (0, 0, .03), "Orbit": (0, 0, 120), "Hat": (-6, 0, 0)})])
    # the staff swings back, then points
    h.clip("attack", .7, [(0, hold), (.32, {"Spine": (-10, 0, -26), "ArmR": (26, 26, 0), "WeaponR": (-26, 0, 0), "ArmL": (-60, -10, 0), "Skirt": (-8, 0, 0)}),
        (.5, {"Spine": (16, 0, 26), "Head": (-10, 0, -14), "ArmR": (-66, 8, 0), "WeaponR": (74, 0, 0), "ArmL": (20, -40, 0), "Skirt": (14, 0, 0), "@Pelvis": (0, -.10, .02), "Hat": (14, 0, 0)}), (.64, {"WeaponR": (68, 0, 0)}),
        (1, {**hold, "Spine": (0, 0, 0), "Head": (0, 0, 0), "WeaponR": (0, 0, 0), "Skirt": (0, 0, 0), "@Pelvis": (0, 0, 0), "Hat": (0, 0, 0)})])
    h.clip("cast", 1.0, [(0, {**hold, "Orbit": (0, 0, 0)}), (.3, {"@Pelvis": (0, 0, -.05), "Spine": (18, 0, 0), "Orbit": (0, 0, 60)}),
        (.55, {"@Pelvis": (0, 0, .28), "Spine": (-12, 0, 0), "Head": (-10, 0, 0), "ArmL": (-128, -40, 0), "ArmR": (-104, 32, 0), "WeaponR": (84, 0, 0), "Skirt": (-6, 0, 0), "Orbit": (0, 0, 170), "@Orbit": (0, 0, .35), "Beard": (-14, 0, 0)}), (.75, {"@Pelvis": (0, 0, .24), "Orbit": (0, 0, 280)}),
        (1, {**hold, "@Pelvis": (0, 0, 0), "Spine": (0, 0, 0), "Head": (0, 0, 0), "WeaponR": (0, 0, 0), "Skirt": (0, 0, 0), "Orbit": (0, 0, 360), "@Orbit": (0, 0, 0), "Beard": (0, 0, 0)})])
    # the float stops: the robe drops, then falls back
    h.clip("death", 1.0, [(0, {**hold, "@Orbit": (0, 0, 0)}), (.25, {"@Pelvis": (0, 0, .10), "Spine": (-16, 0, 0), "Head": (-18, 0, 0), **both("Arm", -60, -50), "WeaponR": (30, 20, 0)}),
        (.5, {"@Pelvis": (0, .04, -.10), "@Orbit": (0, 0, -.5), "Spine": (12, 0, 0)}), (.82, {"Pelvis": (-86, 0, 14), "@Pelvis": (0, .30, -.50), "Spine": (0, 0, 0), "Head": (8, 0, 0), "Hat": (-20, 0, 0), "@Orbit": (0, 0, -.62), **both("Arm", -50, -70), "WeaponR": (0, 60, 0)}), (.9, {"@Pelvis": (0, .30, -.45)}), (1, {"@Pelvis": (0, .30, -.50)})])
    return h


ALL = {"courier": courier, "tower": tower, "sage": sage}
if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    for n in (a[1:] or ALL):
        h = ALL[n](); h.export(os.path.join(a[0], h.name + ".glb"))
