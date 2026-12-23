"""Rebuilds arjuna.glb:  blender -b --python art/blender/build.py -- [out.glb]
A Blender-made alternative to art/units/arjuna.pipe (Bob): same height, bone names, clips and timings. The game still uses Bob's.
Through the Blender MCP, run the same three files with execute_blender_code. Made with Blender 4.0."""
import bpy, os, sys
D = os.path.dirname(os.path.abspath(__file__))
for f in ("model", "rig", "anim"): exec(compile(open(f"{D}/arjuna_{f}.py").read(), f, "exec"), globals())
build_all(); arm, m = rig(); bake(m); animate(arm)
a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
export(os.path.abspath(a[0]) if a else D + "/arjuna.glb")
