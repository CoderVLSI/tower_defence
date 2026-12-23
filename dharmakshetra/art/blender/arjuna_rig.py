"""Skeleton (same names and joints as the game's humanoids), weights, baked shading."""
B=[("root",None,(0,0,0),(0,0,.1)),("Hips","root",(0,0,.30),(0,0,.35)),("Spine","Hips",(0,0,.35),(0,0,.41)),("Chest","Spine",(0,0,.41),(0,0,.52)),("Neck","Chest",(0,0,.52),(0,0,.56)),("Head","Neck",(0,0,.56),(0,0,.95))]
for n,s in (("Left",1),("Right",-1)):
    q=lambda x,y,z:(s*x,y,z); f="fingers_l" if s>0 else "fingers_r"
    B+=[(n+"Shoulder","Chest",q(.03,0,.49),q(.095,0,.485)),(n+"UpperArm",n+"Shoulder",q(.095,0,.485),q(.165,0,.405)),(n+"LowerArm",n+"UpperArm",q(.165,0,.405),q(.225,-.005,.33)),(n+"Hand",n+"LowerArm",q(.225,-.005,.33),q(.25,-.01,.30)),
        (n+"UpperLeg","Hips",q(.06,0,.29),q(.065,-.006,.17)),(n+"LowerLeg",n+"UpperLeg",q(.065,-.006,.17),q(.07,.01,.05)),(n+"Foot",n+"LowerLeg",q(.07,.01,.05),q(.072,-.07,.02)),(n+"Toes",n+"Foot",q(.072,-.07,.02),q(.073,-.10,.02))]
B+=[("sash","Chest",(-.03,.10,.49),(-.01,.165,.37)),("sash2","sash",(-.01,.165,.37),(.03,.22,.19)),("sash_side","Spine",(.118,.0,.33),(.15,.1,.17)),("pleat","Hips",(0,-.115,.325),(0,-.146,.155)),
    ("hair","Head",(0,.13,.70),(0,.20,.52)),("lids","Head",(0,-.16,.806),(0,-.16,.906)),("string","LeftHand",(.24,.10,.315),(.24,.10,.415)),("arrow","Chest",tuple(ARROW_REST.translation),tuple(ARROW_REST@V((0,0,.1))))]
def smooth(a,b,x): t=max(0,min(1,(x-a)/(b-a))); return t*t*(3-2*t)
def rig():
    ad=bpy.data.armatures.new("skeleton"); arm=bpy.data.objects.new("skeleton",ad); bpy.context.collection.objects.link(arm)
    bpy.ops.object.select_all(action="DESELECT"); arm.select_set(True); bpy.context.view_layer.objects.active=arm; bpy.ops.object.mode_set(mode="EDIT")
    for n,p,h,t in B:
        b=ad.edit_bones.new(n); b.head=h; b.tail=t; b.parent=ad.edit_bones[p] if p else None
    bpy.ops.object.mode_set(mode="OBJECT")
    meshes=[o for o in bpy.data.objects if o.type=="MESH"]
    for v in bpy.data.objects["body"].data.vertices: v.co.z=max(v.co.z,.001)      # flat soles
    def only(names):
        for b in ad.bones: b.use_deform=b.name in names
    sides=lambda *n:[a+b for a in("Left","Right") for b in n]
    sets={"body":["Hips","Spine","Chest","Neck","Head"]+sides("Shoulder","UpperArm","LowerArm","Hand","LowerLeg","Foot","Toes"),"dhoti":["Hips"]+sides("UpperLeg","LowerLeg")}
    for o in meshes:
        k=o.get("auto")
        if k:   # Blender's heat weights
            only(sets[k]); bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); arm.select_set(True); bpy.context.view_layer.objects.active=arm
            bpy.ops.object.parent_set(type="ARMATURE_AUTO"); o.modifiers.clear(); o.parent=None
            bad=sum(1 for v in o.data.vertices if not v.groups); print(o.name,"unweighted",bad)
            bpy.context.view_layer.objects.active=o; bpy.ops.object.vertex_group_limit_total(limit=4); bpy.ops.object.vertex_group_normalize_all(lock_active=False)
            continue
        g={}
        def w(i,**d):
            for n,x in d.items():
                if x>0: g.setdefault(n,o.vertex_groups.get(n) or o.vertex_groups.new(name=n)).add([i],x,"REPLACE")
        for v in o.data.vertices:
            z=v.co.z; i=v.index
            if o.name=="cape": a=smooth(.49,.44,z) if 0 else 1-smooth(.43,.50,z); b=1-smooth(.27,.40,z); w(i,Chest=1-a,sash=a*(1-b),sash2=a*b)
            elif o.name=="tail_side": a=1-smooth(.24,.325,z); w(i,Spine=1-a,sash_side=a)
            elif o.name=="pleat": a=1-smooth(.26,.325,z); w(i,Hips=1-a,pleat=a)
            elif o.name=="locks": a=1-smooth(.58,.74,z); w(i,Head=1-a,hair=a)
            elif o.name=="string": a=1-min(1,abs(z-.315)/.345); w(i,LeftHand=1-a,string=a)
            else: w(i,**{o["bone"]:1})
    only([b[0] for b in B])
    m=join("arjuna",meshes); m.modifiers.clear(); md=m.modifiers.new("Armature","ARMATURE"); md.object=arm; m.parent=arm
    m.data.use_auto_smooth=True; m.data.auto_smooth_angle=radians(48); return arm,m
def bake(m,strength=.62,floor=.5):
    """ambient occlusion from Cycles, multiplied into the vertex colours"""
    sc=bpy.context.scene; sc.render.engine="CYCLES"; sc.cycles.samples=96; sc.world.light_settings.distance=.22
    me=m.data; a=me.color_attributes.new("AO","FLOAT_COLOR","CORNER"); me.color_attributes.active_color=a
    bpy.ops.object.select_all(action="DESELECT"); m.select_set(True); bpy.context.view_layer.objects.active=m
    bpy.ops.object.bake(type="AO",target="VERTEX_COLORS")
    a=me.color_attributes["AO"]; c=me.color_attributes["Col"]; n=len(me.vertices); s=[0]*n; k=[0]*n
    for l in me.loops: s[l.vertex_index]+=a.data[l.index].color[0]; k[l.vertex_index]+=1
    s=[x/y for x,y in zip(s,k)]; k=[1]*n; nb=[[] for _ in range(n)]
    for e in me.edges: i,j=e.vertices; nb[i].append(j); nb[j].append(i)
    for _ in range(3):      # vertices buried inside another part would leak black: take their neighbours' shade
        s=[x if x>.04 or not nb[i] else max(x,sum(s[j] for j in nb[i])/len(nb[i])) for i,x in enumerate(s)]
    s=[.6*x+.4*sum(s[j] for j in nb[i])/max(1,len(nb[i])) for i,x in enumerate(s)]; s=[min(1,x/.85) for x in s]
    glow={i for i,x in enumerate(me.materials) if x.name in("glow","gem","eye")}
    for p in me.polygons:
        q=strength*(.35 if p.material_index in glow else 1)
        for l in p.loop_indices:
            i=me.loops[l].vertex_index; f=max(floor,1-q*(1-s[i]/k[i])); x=c.data[l].color
            c.data[l].color=(x[0]*f,x[1]*f**1.12,x[2]*f**1.15,1)      # shade falls towards warm
    me.color_attributes.remove(me.color_attributes["AO"]); me.color_attributes.active_color=me.color_attributes["Col"]; me.color_attributes.render_color_index=0
    # 8-bit vertex colours are too coarse for near-black hair: carry the darkness in the material instead
    F=lin((.26,.19,.18)); hm=bpy.data.materials["hair"]; hb=hm.node_tree.nodes["Principled BSDF"].inputs["Base Color"]
    for l in list(hm.node_tree.links): 
        if l.to_socket==hb: hm.node_tree.links.remove(l)
    hb.default_value=(*F,1); hi=list(me.materials).index(hm)
    for p in me.polygons:
        if p.material_index==hi:
            for l in p.loop_indices: x=c.data[l].color; c.data[l].color=(*[min(1,x[i]/F[i]) for i in range(3)],1)
    print("ao mean",sum(s)/sum(k))
