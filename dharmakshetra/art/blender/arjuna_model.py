"""Arjuna, modelled in Blender 4.0 (run through the Blender MCP). Faces -Y, Z up, metres, 1.35 tall.
Each part gets plain vertex colours and one bone (rigid) or automatic weights (body, dhoti)."""
import bpy, bmesh, math, random
from math import sin, cos, pi, radians
from mathutils import Vector as V, Matrix as M
from mathutils.bvhtree import BVHTree

SKIN=(.62,.39,.25); GOLD=(1.0,.74,.22); DEEP=(.80,.47,.10); BLUE=(.08,.25,.78); NAVY=(.06,.15,.50); SKY=(.16,.42,.98)
HAIR=(.075,.05,.055); WHITE=(.98,.97,.93); GLOW=(.25,.62,1.0); IRIS=(.20,.09,.04); WOOD=(.55,.32,.14); RED=(.75,.12,.10)
MATS={"skin":(0,.6,0),"cloth":(0,.85,0),"gold":(.4,.3,0),"hair":(0,.45,0),"eye":(0,.25,0),"gem":(0,.1,.6),"glow":(0,.3,1.3)}   # metal, rough, emission

def lin(c): return tuple(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c)
def mixc(a,b,t): t=max(0,min(1,t)); return tuple(x+(y-x)*t for x,y in zip(a,b))
def mat(n):
    m=bpy.data.materials.get(n)
    if m: return m
    me,ro,em=MATS[n]; m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=nt.nodes["Principled BSDF"]
    b.inputs["Metallic"].default_value=me; b.inputs["Roughness"].default_value=ro
    vc=nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name="Col"; nt.links.new(vc.outputs[0],b.inputs["Base Color"])
    if em: b.inputs["Emission Color"].default_value=(*lin(GLOW),1); b.inputs["Emission Strength"].default_value=em
    return m
def reset():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for c in (bpy.data.meshes,bpy.data.materials,bpy.data.armatures,bpy.data.actions): 
        for d in list(c): c.remove(d)

def make(name,vs,fs,m,color,bone=None,angle=50):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in vs],[],fs); me.validate(); 
    bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free()
    o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); finish(o,m,color,bone,angle); return o
def finish(o,m,color,bone=None,angle=50):
    me=o.data; me.materials.clear(); me.materials.append(mat(m))
    for p in me.polygons: p.use_smooth=True
    me.use_auto_smooth=True; me.auto_smooth_angle=radians(angle)
    for a in list(me.color_attributes): me.color_attributes.remove(a)
    a=me.color_attributes.new("Col","FLOAT_COLOR","CORNER"); face=isinstance(color,tuple) and color[0]=="face"   # ("face",fn): crisp bands
    for p in me.polygons:
        for i in p.loop_indices:
            co=p.center if face else me.vertices[me.loops[i].vertex_index].co
            c=color[1](co) if face else color(co) if callable(color) else color; a.data[i].color=(*lin(c),1)
    if bone: o["bone"]=bone
    COLOR[o.name]=(m,color,angle)
COLOR={}
# triangle budget per part; anything above it is collapsed with symmetry kept where the part has it
BUDGET=dict(body=1500,fist_l=260,fist_r=260,dhoti=1250,belt=240,collar=130,tassets=400,buckle=60,pauldron_l=170,pauldron_r=170,bracer_l=120,bracer_r=120,
  anklet_l=170,anklet_r=170,plate=330,pendant=60,chest_gem=40,belt_gem=40,knot=60,sash_band=230,cape=330,tail_side=200,pleat=330,head=760,ears=150,nose=70,whites=230,iris=150,
  pupil=100,glints=90,lids=120,kohl=400,mouth=80,cap=300,locks=720,sidelocks=170,kundala=250,mukut=1000,finial=120,crown_leaves=400,crown_gems=330,bow_gold=620,limbs=400,
  fletch_l=150,fletch_r=112,arrow_fletch=48,quiver_l=100,quiver_r=100,quiver_gold_l=290,quiver_gold_r=290)
def trim():
    for o in [o for o in bpy.data.objects if o.type=="MESH" and o.name in BUDGET]:
        n=sum(len(p.vertices)-2 for p in o.data.polygons)
        if n<=BUDGET[o.name]*1.05: continue
        d=o.modifiers.new("d","DECIMATE"); d.ratio=BUDGET[o.name]/n; d.use_symmetry=o.name in SYM; d.symmetry_axis="X"; apply(o); m,c,a=COLOR[o.name]; finish(o,m,c,o.get("bone"),a)
SYM={"head","ears","whites","iris","pupil","lids","kohl","mouth","sidelocks","plate","crown_leaves","crown_gems","tassets"}
def apply(o,**k):
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active=o
    for mod in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=mod.name)
def join(name,objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.join(); objs[0].name=name; return objs[0]

# ---- shapes: each returns (verts, faces)
def merge(*ss):
    vs=[];fs=[]
    for v,f in ss: b=len(vs); vs+=v; fs+=[tuple(i+b for i in q) for q in f]
    return vs,fs
def xf(s,mx): return [mx@V(v) for v in s[0]],s[1]
def mir(s): return [V((-v[0],v[1],v[2])) for v in s[0]],[tuple(reversed(f)) for f in s[1]]
def both(s): return merge(s,mir(s))
def loft(rings,cap=True,closed=True):
    n=len(rings[0]); vs=[V(p) for r in rings for p in r]; fs=[]
    for i in range(len(rings)-1):
        for j in range(n if closed else n-1): a=i*n+j; b=i*n+(j+1)%n; fs.append((a,b,b+n,a+n))
    if cap and closed: fs.append(tuple(reversed(range(n)))); fs.append(tuple(range((len(rings)-1)*n,len(rings)*n)))
    return vs,fs
def ell(c,r,seg=14,rin=8):
    vs=[V((c[0],c[1],c[2]-r[2]))]; fs=[]
    for i in range(1,rin):
        a=-pi/2+pi*i/rin
        vs+=[V((c[0]+r[0]*cos(a)*cos(2*pi*j/seg),c[1]+r[1]*cos(a)*sin(2*pi*j/seg),c[2]+r[2]*sin(a))) for j in range(seg)]
    vs.append(V((c[0],c[1],c[2]+r[2]))); t=len(vs)-1
    for j in range(seg): k=(j+1)%seg; fs.append((0,1+k,1+j)); fs.append((t,t-seg+j,t-seg+k))
    for i in range(rin-2):
        for j in range(seg): k=(j+1)%seg; a=1+i*seg; fs.append((a+j,a+k,a+k+seg,a+j+seg))
    return vs,fs
def spline(p,n):
    p=[V(q) for q in p]; o=[]
    for i in range(len(p)-1):
        a,b,c,d=p[max(i-1,0)],p[i],p[i+1],p[min(i+2,len(p)-1)]
        for k in range(n): t=k/n; o.append(.5*((2*b)+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return o+[p[-1]]
def lerpl(r,n):
    if not isinstance(r,(list,tuple)): return lambda i,N:r
    return lambda i,N:(lambda x:r[int(x)]+(r[min(int(x)+1,len(r)-1)]-r[int(x)])*(x-int(x)))(i/(N-1)*(len(r)-1))
def tube(pts,r,seg=8,n=1,flat=1,up=(0,0,1)):
    """flat<1 squashes the section along the frame's second axis"""
    P=spline(pts,n) if n>1 else [V(p) for p in pts]; R=lerpl(r,0); N=len(P); rings=[]; prev=None
    for i,p in enumerate(P):
        t=(P[min(i+1,N-1)]-P[max(i-1,0)]).normalized()
        if prev is None: u=V(up); u=(u-t*u.dot(t)); u=u.normalized() if u.length>1e-3 else t.orthogonal().normalized()
        else: u=(prev-t*prev.dot(t)).normalized()
        prev=u; w=t.cross(u); q=max(R(i,N),1e-4)
        rings.append([p+u*q*cos(2*pi*j/seg)+w*q*flat*sin(2*pi*j/seg) for j in range(seg)])
    return loft(rings)
def lathe(prof,seg=24,c=(0,0),sq=1,wave=None):
    return loft([[V((c[0]+r*(wave(a,z) if wave else 1)*cos(a),c[1]+sq*r*(wave(a,z) if wave else 1)*sin(a),z)) for a in [2*pi*j/seg for j in range(seg)]] for r,z in prof])
def torus(R,r,seg=18,rin=6,sq=1):
    vs=[];fs=[]
    for i in range(seg):
        a=2*pi*i/seg
        for j in range(rin): b=2*pi*j/rin; vs.append(V(((R+r*cos(b))*cos(a),sq*(R+r*cos(b))*sin(a),r*sin(b))))
    for i in range(seg):
        for j in range(rin): fs.append((i*rin+j,((i+1)%seg)*rin+j,((i+1)%seg)*rin+(j+1)%rin,i*rin+(j+1)%rin))
    return vs,fs
def leaf(outline,d=.012):
    """domed plate in the XZ plane facing -Y, with a stepped rim"""
    n=len(outline); c=V((sum(p[0] for p in outline)/n,0,sum(p[1] for p in outline)/n)); O=[V((p[0],0,p[1])) for p in outline]
    r=[[q+V((0,d*.6,0)) for q in O],[q+V((0,-d*.5,0)) for q in O],[c+(q-c)*.80+V((0,-d*.9,0)) for q in O],[c+(q-c)*.72+V((0,-d*.35,0)) for q in O],[c+(q-c)*.30+V((0,-d*1.1,0)) for q in O]]
    return loft(r)
OGEE=[(0,0),(.6,0),(.85,.16),(.98,.36),(.80,.60),(.42,.76),(0,1.25),(-.42,.76),(-.80,.60),(-.98,.36),(-.85,.16),(-.6,0)]
def ogee(w,h,d=.012): return leaf([(x*w,z*h/1.25) for x,z in OGEE],d)
def ribbon(pts,w,th=.010,n=3,ripple=0,seg=6,side=(1,0,0)):
    """cloth strip along pts, widths w, with a soft wave across it"""
    P=spline(pts,n); W=lerpl(w,0); N=len(P); rings=[]; 
    for i,p in enumerate(P):
        t=(P[min(i+1,N-1)]-P[max(i-1,0)]).normalized(); s=(V(side)-t*V(side).dot(t)).normalized(); nn=t.cross(s); q=W(i,N)/2
        f=lambda k:s*(q*k)+nn*(ripple*(i/(N-1))*sin(k*2.6+i*.5))
        a=[p+f(-1+2*k/seg)+nn*th/2 for k in range(seg+1)]; b=[p+f(1-2*k/seg)-nn*th/2 for k in range(seg+1)]; rings.append(a+b)
    return loft(rings)
def R(axis,deg): return M.Rotation(radians(deg),4,axis)
def T(x,y,z): return M.Translation((x,y,z))
def S3(x,y,z): return M.Diagonal((x,y,z,1))

def organic(name,shapes,voxel,tris,m,color,it=6):
    o=make(name,*merge(*shapes),m,color); r=o.modifiers.new("r","REMESH"); r.mode="VOXEL"; r.voxel_size=voxel
    s=o.modifiers.new("s","CORRECTIVE_SMOOTH" if 0 else "SMOOTH"); s.factor=.5; s.iterations=it
    apply(o); n=sum(len(p.vertices)-2 for p in o.data.polygons)
    d=o.modifiers.new("d","DECIMATE"); d.ratio=min(1,tris/n); d.use_symmetry=True; d.symmetry_axis="X"; apply(o); finish(o,m,color); return o

def ringz(z,r,s=.8,n=20): return [(r*cos(2*pi*i/n),s*r*sin(2*pi*i/n),z) for i in range(n)]

def body():
    skin=lambda c:mixc(SKIN,(.50,.28,.17),(.14-c.z)*3) 
    torso=loft([ringz(z,r) for z,r in [(.27,.085),(.33,.090),(.41,.114),(.47,.108),(.505,.078),(.54,.050),(.60,.048)]])
    arm=tube([(.05,0,.475),(.10,0,.474),(.135,0,.440),(.165,0,.402),(.198,-.003,.365),(.225,-.005,.33)],[.05,.053,.045,.036,.040,.029],14,2)
    foot=merge(tube([(.07,.008,.16),(.07,.008,.10),(.07,.010,.045)],[.040,.036,.031],12),tube([(.07,.030,.030),(.071,-.02,.034),(.073,-.065,.028),(.074,-.088,.024)],[.030,.036,.041,.026],12,2,.8))
    o=organic("body",[torso,both(arm),both(foot)],.0085,2500,"skin",skin); o["auto"]="body"
    # fists: four finger rolls and a thumb around a vertical grip
    def fist():
        g=V((.240,-.010,.315)); s=[ell(g+V((-.016,.008,.002)),(.024,.030,.036),12,7)]
        for k in range(4):
            z=-.0255+.017*k; a=[2.7,3.5,4.4,5.3,6.1,6.9]
            s.append(tube([g+V((.026*cos(q),.026*sin(q),z)) for q in a],[.010,.0115,.0115,.0115,.0105,.008],6))
        s.append(tube([g+V(q) for q in [(-.022,-.008,.022),(-.010,-.030,.030),(.012,-.030,.026)]],[.012,.012,.009],6,2)); return merge(*s)
    make("fist_l",*fist(),"skin",SKIN,"LeftHand"); make("fist_r",*mir(fist()),"skin",SKIN,"RightHand")

def dhoti():
    # hips blending into two bloused legs, gathered above the ankle; real folds come from the ring wave
    def leg():
        rs=[]
        for z,r,x,y in [(.285,.066,.052,0),(.25,.078,.058,-.002),(.21,.084,.064,-.004),(.17,.080,.067,-.003),(.135,.066,.069,.002),(.112,.046,.070,.006),(.100,.041,.070,.006)]:
            rs.append([(x+r*(1+.055*sin(7*a+z*25))*cos(a),y+r*(1+.055*sin(7*a+z*25))*sin(a),z) for a in [2*pi*j/42 for j in range(42)]])
        return loft(rs)
    hip=loft([ringz(z,r,.88,28) for z,r in [(.215,.095),(.235,.122),(.27,.128),(.31,.110),(.345,.100)]])
    col=lambda c:mixc(GOLD,BLUE,(c.z-.117)*90) if c.z<.13 else mixc(BLUE,(.13,.36,.92),(c.z-.16)*4)
    o=organic("dhoti",[hip,both(leg())],.007,2300,"cloth",col,3); o["auto"]="dhoti"
    # pleated front fall with a gold hem
    P=spline([(0,-.112,.325),(0,-.136,.28),(0,-.146,.22),(0,-.146,.155)],3); rs=[]
    for i,p in enumerate(P):
        t=i/(len(P)-1); w=.030+.024*t; z=[(-1+2*k/12) for k in range(13)]
        fr=[p+V((w*k,-(.004+.006*t)*(1 if j%2 else -1)+.030*t*k*k,0)) for j,k in enumerate(z)]
        rs.append(fr+[q+V((0,.009,0)) for q in reversed(fr)])
    make("pleat",*loft(rs),"cloth",("face",lambda c:GOLD if c.z<.176 else SKY),"pleat",35)

def armour():
    # breastplate with a rolled edge, a raised collar and leaf tassets round the hips
    n=28
    def plate(z,r): return [(r*cos(a),.86*r*sin(a)*(1.05 if sin(a)<0 else 1),z) for a in [2*pi*j/n for j in range(n)]]
    make("plate",*loft([plate(z,r) for z,r in [(.334,.101),(.338,.106),(.36,.107),(.40,.122),(.44,.129),(.470,.125),(.492,.108),(.500,.094)]]),"gold",
         lambda c:mixc(GOLD,DEEP,.55*max(0,1-abs(c.z-.352)/.012)),"Chest")
    s=[xf(torus(.107,.013,24,6,.90),T(0,0,.330)),xf(torus(.110,.008,24,6,.90),T(0,0,.352)),xf(torus(.086,.012,20,6,.9),T(0,-.004,.503)@R("X",10))]
    make("belt",*merge(*s[:2]),"gold",GOLD,"Spine"); make("collar",*s[2],"gold",GOLD,"Chest")
    t=[]
    for k in range(10):
        a=-90+36*k
        if k==0: continue
        t.append(xf(ogee(.032,.085,.010),R("Z",a+90)@T(0,-.112 if abs(cos(radians(a)))<.5 else -.118,.322)@R("X",-17)@S3(1,1,-1)))
    make("tassets",*merge(*t),"gold",lambda c:mixc(GOLD,DEEP,(.27-c.z)*10),"Hips")
    make("buckle",*xf(ell((0,0,0),(.030,.012,.024),14,8),T(0,-.108,.336)),"gold",GOLD,"Spine")
    # pauldrons: two overlapping domes with a rim
    def dome(r,z0,mx): return xf(lathe([(r,z0),(r*1.04,z0+.006),(r*.99,z0+.014),(r*.86,r*.52),(r*.55,r*.82),(.002,r*.96)],16),mx)
    p=merge(dome(.060,0,T(.106,0,.470)@R("Y",38)),dome(.048,0,T(.128,0,.452)@R("Y",46)))
    make("pauldron_l",*p,"gold",GOLD,"LeftUpperArm"); make("pauldron_r",*mir(p),"gold",GOLD,"RightUpperArm")
    # bracers, armlets, anklets
    d=(V((.225,-.005,.33))-V((.165,0,.405))).normalized(); q=V((0,0,1)).rotation_difference(d).to_matrix().to_4x4()
    b=xf(lathe([(.034,-.024),(.041,-.022),(.041,-.014),(.036,-.010),(.034,.010),(.039,.014),(.039,.022),(.032,.024)],14),T(.203,-.003,.357)@q)
    make("bracer_l",*b,"gold",GOLD,"LeftLowerArm"); make("bracer_r",*mir(b),"gold",GOLD,"RightLowerArm")
    k=merge(xf(torus(.041,.009,16,6),T(.070,.007,.098)),*[ell((.070+.049*cos(a),.007+.049*sin(a),.090),(.008,.008,.009),6,4) for a in [2*pi*i/8 for i in range(8)]])
    make("anklet_l",*k,"gold",GOLD,"LeftLowerLeg"); make("anklet_r",*mir(k),"gold",GOLD,"RightLowerLeg")
    # pendant and necklace of beads
    bd=[ell((.074*sin(a),-.082-.048*cos(a)**2,.492-.050*cos(a)),(.0098,.0098,.0098),5,3) for a in [(-1.25+2.5*i/12) for i in range(13)]]
    make("beads",*merge(*bd),"eye",WHITE,"Chest"); make("pendant",*xf(ogee(.024,.044,.010),T(0,-.142,.436)@S3(1,1,-1)),"gold",GOLD,"Chest")
    make("chest_gem",*ell((0,-.153,.420),(.012,.008,.013),10,6),"gem",GLOW,"Chest"); make("belt_gem",*ell((0,-.119,.336),(.016,.008,.014),10,6),"gem",GLOW,"Spine")

def sash():
    P=[(-.085,.060,.500),(-.112,-.020,.512),(-.088,-.092,.478),(-.040,-.131,.430),(.025,-.134,.385),(.082,-.098,.350),(.118,-.022,.330)]
    trim=lambda c:SKY
    make("sash_band",*ribbon(P,[.050,.056,.056,.054,.050,.044,.036],.012,3,0,4,(.45,.0,.9)),"cloth",trim,"Chest")
    make("knot",*merge(ell((.122,-.012,.328),(.022,.026,.024),10,7)),"cloth",SKY,"Spine")
    a=ribbon([(.118,.004,.330),(.132,.045,.290),(.140,.080,.225),(.150,.105,.150)],[.030,.050,.066,.078],.009,4,.012,6,(.6,.8,0))
    b=ribbon([(-.050,.088,.497),(-.030,.128,.450),(-.010,.165,.370),(.010,.190,.280),(.030,.220,.190)],[.060,.090,.115,.135,.150],.009,4,.016,8)
    hem=lambda z:("face",lambda c:GOLD if c.z<z else mixc(SKY,BLUE,(.42-c.z)*3))
    make("tail_side",*a,"cloth",hem(.176),"sash_side"); o=make("cape",*b,"cloth",hem(.222)); o["chain"]="sash"

def head():
    C=V((0,0,.745)); vs,fs=ell((0,0,0),(1,1,1),36,22); out=[]
    for v in vs:
        x,y,z=v; r=V((x*.200,y*.186,z*.196)); lo=max(0,-z)
        r.x*=1+.050*math.exp(-((z+.28)/.28)**2)-.16*lo**3; r.y-=.012*lo*max(0,-y); r.z*=1-.05*lo
        out.append(C+r)
    ck=[V((s*.118,-.150,.690)) for s in (-1,1)]
    col=lambda c:mixc(SKIN,(.74,.37,.27),.22*max(0,1-min((c-k).length for k in ck)/.050))
    h=make("head",out,fs,"skin",col,"Head"); bv=BVHTree.FromObject(h,bpy.context.evaluated_depsgraph_get())
    def f(x,z,off=0):
        p,n,_,_=bv.ray_cast(V((x,-1,z)),V((0,1,0))); return p+n*off
    ear=merge(ell((.202,.012,.728),(.020,.032,.044),10,8),ell((.212,.004,.728),(.010,.018,.028),8,6))
    make("ears",*both(ear),"skin",mixc(SKIN,(.7,.33,.25),.25),"Head")
    make("nose",*merge(ell(f(0,.706)+V((0,.004,0)),(.021,.020,.017),12,8)),"skin",mixc(SKIN,(.78,.40,.28),.35),"Head")
    # eyes: white, iris, pupil, two glints, kohl-lined lids
    E=f(.076,.752); w=xf(ell((0,0,0),(.045,.017,.049),18,10),T(*(E+V((0,.004,0))))@R("Z",22))
    make("whites",*both(w),"eye",WHITE,"Head")
    I=E+V((-.004,-.0095,-.002)); make("iris",*both(xf(ell((0,0,0),(.031,.009,.037),16,8),T(*I)@R("Z",16))),"eye",lambda c:mixc((.42,.20,.08),IRIS,(c.z-.735)*40),"Head")
    make("pupil",*both(xf(ell((0,0,0),(.020,.0075,.027),12,6),T(*(I+V((0,-.0045,.002))))@R("Z",16))),"eye",(.02,.01,.01),"Head")
    gl=merge(*[ell((s*I.x+.011,I.y-.0125,I.z+.018),(.0100,.004,.0115),8,6) for s in (-1,1)],*[ell((s*I.x-.012,I.y-.0105,I.z-.017),(.0055,.003,.006),6,4) for s in (-1,1)])
    make("glints",*gl,"eye",(1,1,1),"Head")
    def on(pts,off): return [f(x,z,off) for x,z in pts]
    lash=merge(tube(on([(.030,.768),(.045,.796),(.076,.808),(.107,.796),(.124,.768)],.006),[.003,.0060,.0072,.0068,.002],6,3),
               tube(on([(.040,.722),(.074,.699),(.106,.712)],.004),[.001,.0026,.001],5,3))
    brow=tube(on([(.026,.812),(.058,.830),(.100,.846),(.146,.832)],.006),[.0135,.0165,.0145,.004],7,3,.7)
    make("kohl",*both(merge(lash,brow)),"hair",HAIR,"Head")
    make("mouth",*tube(on([(-.044,.668),(-.032,.660),(0,.656),(.032,.662),(.050,.676)],.001),[.003,.0045,.0055,.005,.003],6,4),"hair",(.30,.09,.07),"Head")
    make("tilak",*xf(leaf([(x*.009,z*.052) for x,z in [(0,0),(.7,.12),(1,.4),(.8,.75),(0,1.1),(-.8,.75),(-1,.4),(-.7,.12)]],.005),T(*f(0,.806,.002))@R("X",-20)),"gold",GOLD,"Head")
    # lids close by stretching their bone, used by the blink
    lid=xf(ell((0,0,0),(.050,.0205,.057),14,8),T(*(E+V((0,-.0055,0))))@R("Z",20)); lid=[V((v[0],v[1]+.022,.806+(v[2]-.806)*LID)) for v in lid[0]],lid[1]; make("lids",*both(lid),"skin",mixc(SKIN,(.45,.25,.15),.35),"lids")

def hair():
    vs,fs=ell((0,.022,.765),(.212,.200,.205),28,14)
    o=make("cap",vs,fs,"hair",HAIR); bm=bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(0,-.070,.80),plane_no=(0,-1,-.55),clear_outer=True)
    bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary]); bm.to_mesh(o.data); bm.free(); finish(o,"hair",HAIR,"Head")
    sheen=lambda c:mixc(HAIR,(.20,.13,.12),.8*max(0,1-abs(c.z-.70)/.05))
    L=[]
    for k in range(7):
        a=-78+26*k; s=sin(radians(a)); c=cos(radians(a)); ln=.055+.030*c
        L.append(tube([(.175*s,.022+.165*c,.80),(.200*s,.030+.182*c,.71),(.165*s,.030+.170*c,.62),(.150*s,.035+.185*c,.565),(.165*s,.040+.215*c,.62-ln)],[.034,.044,.042,.030,.004],8,3,.75,(c,-s,0)))
    make("locks",*merge(*L),"hair",sheen,"hair")
    side=tube([(.176,-.056,.830),(.194,-.060,.770),(.190,-.054,.735),(.192,-.056,.705)],[.018,.019,.014,.003],7,3,.7,(1,0,0))
    make("sidelocks",*both(side),"hair",sheen,"Head")
    e=merge(xf(torus(.026,.0085,16,6),T(.222,.002,.662)@R("Y",90)),ell((.216,.004,.690),(.011,.011,.011),8,6),ell((.222,.002,.630),(.010,.010,.013),8,6))
    make("kundala",*both(e),"gold",GOLD,"Head")

def crown():
    y=.008; fl=lambda a,z:1+(.030*abs(cos(6*a)) if .945<z<1.165 else 0)
    prof=[(.186,.852),(.204,.852),(.212,.862),(.212,.872),(.203,.880),(.203,.912),(.211,.918),(.211,.928),(.200,.936),(.176,.944),(.172,.952),(.168,.985),(.152,1.012),(.158,1.018),(.158,1.028),(.148,1.034),(.138,1.040),(.132,1.066),(.112,1.090),(.117,1.096),(.117,1.105),(.106,1.110),(.098,1.116),(.090,1.138),(.068,1.160),(.072,1.166),(.072,1.174),(.050,1.182),(.034,1.198),(.026,1.206)]
    prof=[(q*(1-.16*max(0,min(1,(z-.94)/.20))),z) for q,z in prof]
    low=lambda z:z if z<.94 else .94+(z-.94)*.84      # same height as his Bob twin
    prof=[(q,low(z)) for q,z in prof]; fin=[(r,low(z)) for r,z in [(.024,1.196),(.036,1.212),(.040,1.226),(.030,1.244),(.014,1.254),(.019,1.262),(.019,1.270),(.010,1.284),(.001,1.335)]]
    make("mukut",*lathe(prof,36,(0,y),.95,fl),"gold",("face",lambda c:mixc(GOLD,DEEP,.85) if any(low(a)<c.z<low(b) for a,b in ((.878,.914),(.940,.950),(1.031,1.038),(1.108,1.113))) else GOLD),"Head",40)
    make("finial",*lathe(fin,14,(0,y)),"gold",GOLD,"Head")
    bd=[ell((.208*cos(a),y+.198*sin(a),.896),(.0098,.0098,.0098),5,3) for a in [2*pi*(i+.5)/22 for i in range(22)]]
    make("crown_pearls",*merge(*bd),"eye",WHITE,"Head")
    pl=[];gm=[]
    for a,w,h in [(0,.066,.185),(42,.048,.130),(-42,.048,.130),(78,.036,.095),(-78,.036,.095)]:
        mx=T(0,y,0)@R("Z",a)@T(0,-(.206 if abs(a)<60 else .214),.866)@R("X",-11); pl.append(xf(ogee(w,h,.018),mx))
        gm.append(xf(ell((0,-.020,h*.36),(w*.36,.013,w*.50),12,8),mx))
        if a==0: gm.append(xf(ell((0,-.016,h*.68),(.009,.007,.012),8,6),mx))
    make("crown_leaves",*merge(*pl),"gold",GOLD,"Head"); make("crown_gems",*merge(*gm),"gem",(.15,.45,1.0),"Head")

G=lambda y,z:(.24,y-.01,z+.315)
def bow():
    ud=lambda s:merge(s,([V((v[0],v[1],.63-v[2])) for v in s[0]],[tuple(reversed(f)) for f in s[1]]))
    limb=tube([G(-.012,.050),G(-.004,.110),G(.036,.195),G(.086,.265),G(.110,.320)],[.020,.0235,.022,.018,.014],10,4,.62,(1,0,0))
    make("limbs",*ud(limb),"glow",GLOW,"LeftHand")
    grip=tube([G(-.004,-.072),G(-.016,-.045),G(-.010,0),G(-.016,.045),G(-.004,.072)],[.026,.024,.016,.024,.026],10,3)
    tip=tube([G(.108,.312),G(.112,.348),G(.086,.384),G(.046,.386),G(.034,.362)],[.018,.019,.015,.010,.004],8,3)
    cuff=lambda y,z,r:xf(torus(.021,.0075,12,6),T(*G(y,z))@R("X",r))
    make("bow_gold",*merge(grip,ud(merge(tip,cuff(-.002,.115,-22),cuff(.040,.200,-34),cuff(.084,.262,-30)))),"gold",GOLD,"LeftHand")
    make("bow_wrap",*tube([G(-.013,-.030),G(-.010,0),G(-.013,.030)],[.0195,.0185,.0195],8),"cloth",RED,"LeftHand")
    s=tube([G(.110,-.345),G(.110,-.17),G(.110,0),G(.110,.17),G(.110,.345)],.0042,5); o=make("string",*s,"glow",(.8,.92,1),None); o["string"]=1

def arrow_shape(L=.36):   # along +Z from the nock
    f=merge(*[xf(leaf([(0,0),(.020,-.012),(.022,.035),(0,.060)],.0025),R("Z",120*i)@T(0,0,.022)) for i in range(3)])
    return tube([(0,0,0),(0,0,L)],.0055,6),f,lathe([(.004,L-.004),(.016,L),(.013,L+.018),(.001,L+.050)],6)
def quivers():
    for s,b in ((1,"l"),(-1,"r")):
        mx=T(s*.105,.158,.455)@R("Y",s*30)
        make("quiver_"+b,*xf(lathe([(.012,-.200),(.034,-.192),(.038,-.150),(.043,-.02),(.050,.120),(.044,.121),(.040,.070)],16),mx),"cloth",lambda c:NAVY,"Chest")
        g=merge(*[xf(torus(r,.0085,16,6),mx@T(0,0,z)) for r,z in ((.050,.118),(.0455,.030),(.0405,-.095))],xf(lathe([(.002,-.222),(.014,-.212),(.022,-.198),(.036,-.186),(.038,-.172),(.034,-.168)],12),mx))
        make("quiver_gold_"+b,*g,"gold",GOLD,"Chest")
        sh=[];fl=[];
        for i in range(4):
            if s==-1 and i==0: continue
            a=2*pi*i/4+.4; m2=mx@T(.022*cos(a),.022*sin(a),.235+.012*(i%2))@R("X",180+5*sin(a))@R("Y",5*cos(a)); p,q,_=arrow_shape(.17); sh.append(xf(p,m2)); fl.append(xf(q,m2))
        make("shafts_"+b,*merge(*sh),"cloth",WOOD,"Chest"); make("fletch_"+b,*merge(*fl),"cloth",lambda c:WHITE,"Chest")
    # the arrow he draws: rests in the right quiver, lies along its own bone
    p,q,r=arrow_shape(); mx=ARROW_REST
    make("arrow_shaft",*xf(p,mx),"cloth",WOOD,"arrow"); make("arrow_fletch",*xf(q,mx),"cloth",WHITE,"arrow"); make("arrow_head",*xf(r,mx),"glow",GLOW,"arrow")
LID=.06   # lids are modelled open: a thin line under the lash
ARROW_REST=T(-.105,.158,.455)@R("Y",-30)@T(0,0,.235)@R("X",180)

def build_all():
    reset()
    for f in (body,dhoti,armour,sash,head,hair,crown,bow,quivers): f()
    trim()
    n={o.name:sum(len(p.vertices)-2 for p in o.data.polygons) for o in bpy.data.objects if o.type=="MESH"}
    print("tris",sum(n.values())); print(n)
