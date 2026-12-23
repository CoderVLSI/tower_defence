"""Six clips, posed in code with two-bone IK and keyed at 30 fps. Blow timings are the game's: arrow leaves at 0.45 s."""
from mathutils import Euler, Quaternion as Q
FPS=30; REST={b[0]:V(b[2]) for b in B}; PAR={b[0]:b[1] for b in B}
def E3(d): return Euler([radians(x) for x in d]).to_matrix().to_4x4()
def ease(t): return t*t*(3-2*t)
def keys(t,ks):
    if t<=ks[0][0]: return V(ks[0][1]) if hasattr(ks[0][1],"__len__") else ks[0][1]
    for (a,x),(b,y) in zip(ks,ks[1:]):
        if t<=b: 
            k=ease((t-a)/(b-a)); return V(x).lerp(V(y),k) if hasattr(x,"__len__") else x+(y-x)*k
    return V(ks[-1][1]) if hasattr(ks[-1][1],"__len__") else ks[-1][1]
class Pose:
    def __init__(s): s.r={};s.m={};s.D={};s.abs={}
    def rot(s,n,x=0,y=0,z=0): s.r[n]=E3((x,y,z))@s.r.get(n,M()); return s
    def get(s,n):
        if n in s.D: return s.D[n]
        if n in s.abs: d=s.abs[n]
        else:
            p=s.get(PAR[n]) if PAR[n] else M(); h=REST[n]; d=p@T(*s.m.get(n,(0,0,0)))@T(*h)@s.r.get(n,M())@T(*-h)
        s.D[n]=d; return d
    def limb(s,a,b,c,goal,pole,turn):
        """bones a,b reach so that joint c lands on goal, bending towards pole; c gets a world turn"""
        P=s.get(PAR[a]); A=P@REST[a]; g=V(goal); l1=(REST[b]-REST[a]).length; l2=(REST[c]-REST[b]).length; d=g-A; L=min(d.length,(l1+l2)*.9985); u=d.normalized(); L=max(L,abs(l1-l2)+.02)
        x=(l1*l1-l2*l2+L*L)/(2*L); h=math.sqrt(max(0,l1*l1-x*x)); p=V(pole); p=(p-u*p.dot(u)).normalized(); K=A+u*x+p*h; G=A+u*L
        def seg(n,frm,to,rf,rt,D0): q=(D0.to_3x3()@(rt-rf)).rotation_difference(to-frm); s.D[n]=T(*frm)@q.to_matrix().to_4x4()@D0.to_3x3().to_4x4()@T(*-rf)
        seg(a,A,K,REST[a],REST[b],P); seg(b,K,G,REST[b],REST[c],s.D[a]); s.D[c]=T(*G)@E3(turn)@T(*-REST[c])
def apply_pose(arm,s,fr):
    for n,p,_,_ in B:
        pb=arm.pose.bones[n]; r=pb.bone.matrix_local; W=s.get(n)@r
        if p: pr=arm.pose.bones[p].bone.matrix_local; L=(s.get(p)@pr).inverted()@W; ba=(pr.inverted()@r).inverted()@L
        else: ba=r.inverted()@W
        l,q,sc=ba.decompose()
        if n in LASTQ and LASTQ[n].dot(q)<0: q=-q
        LASTQ[n]=q; pb.rotation_mode="QUATERNION"; pb.location=l; pb.rotation_quaternion=q; pb.scale=sc
        for k in("location","rotation_quaternion","scale"): pb.keyframe_insert(k,frame=fr)
LASTQ={}
LH=(.275,-.080,.424); RH=(-.235,-.030,.330); LT=(0,9,65); LF=(.075,.000,.05); RF=(-.075,.022,.05); FT=(0,0,14)
def frame(c,t):
    s=Pose(); w=2*pi*t; e=lambda p,ph=0:sin(w/p-ph); hips=V((0,0,-.006)); lh,rh,lt,rt=V(LH),V(RH),V(LT),V((0,0,0)); lf,rf=V(LF),V(RF); lft,rft=V((0,0,FT[2])),V((0,0,-FT[2]))
    lp,rp=V((.6,1,-.3)),V((-.6,1,-.3)); cape=[6,8]; side=5; hair=0; pleat=0; lid=0; draw=0; arrow=0; twang=0
    if c=="idle":
        b=e(4); hips+=V((.004*e(4,.6),0,-.004+.004*b)); s.rot("Spine",1.2*b).rot("Chest",-1.8*b,0,1.5*e(4,.8)).rot("Head",1.2*e(4,1.2),1.5*e(4,.3),7*e(4,.5)-7*sin(-.5))
        lh+=V((0,0,.005*b)); rh+=V((0,0,.006*b)); cape=[6+4*e(2,.5),8+7*e(2,1.5)]; side=5+4*e(2,1); hair=2.5*e(2,.9)
        lid=max(keys(t,[(1.30,0),(1.38,1),(1.42,1),(1.52,0)]),keys(t,[(3.10,0),(3.18,1),(3.22,1),(3.32,0)]))
        z=2*pi*0; cape[0]-=4*sin(-.5); cape[1]-=7*sin(-1.5); side-=4*sin(-1); hair-=2.5*sin(-.9); hips.x-=.004*sin(-.6); s.rot("Chest",0,0,-1.5*sin(-.8)); s.rot("Head",-1.2*sin(-1.2),-1.5*sin(-.3),0)
    elif c=="walk":
        T0=1.1; ph=w/T0; st=.078
        def foot(p,base):   # planted half the time, sliding back at a steady speed, then lifted through
            u=(p/(2*pi))%1
            if u<.5: k=u/.5; return V((base[0]*.82,base[1]-st+2*st*k,.05)),V((-14*max(0,1-k*5)+32*max(0,(k-.72)/.28),0,0))
            k=(u-.5)/.5; return V((base[0]*.82,base[1]+st-2*st*ease(k),.05+.050*sin(pi*k)+.012*max(0,1-k*4)*0)),V((32*(1-k)**2-14*k*k+8*sin(pi*k),0,0))
        lf,lft=foot(ph,LF); rf,rft=foot(ph+pi,RF); a=cos(ph); up=cos(2*ph-.9)
        hips+=V((.010*sin(ph),-.006,-.014+.009*-up)); s.rot("Hips",4,2.5*sin(ph),-7*a).rot("Spine",3,0,5*a).rot("Chest",1.5*up,-2*sin(ph),8*a).rot("Head",-6-1.5*up,1.5*sin(ph),-6*a)
        lh+=V((-.01,.030*a,.012*up)); rh+=V((.01,-.062*a,.012*abs(a))); rt=V((-22*a,0,0)); cape=[20+3*up,16+7*cos(2*ph-2)]; side=14+6*sin(ph); hair=6+4*cos(2*ph-1.8); pleat=-13-3*up
    elif c in("attack","cast"):
        C=c=="cast"; L=1.2 if C else 1.0; g=.18 if not C else .30; f=.45 if not C else .72
        k=keys(t,[(0,0),(g,1),(f+.22,1),(L,0)]); d=keys(t,[(g,0),(f-.07,1),(f,1)]) if t<=f else 0; rel=keys(t,[(f,0),(f+.05,1),(f+.20,.6),(L,0)])
        s.rot("Hips",0,0,-22*k).rot("Spine",(-9 if C else 2)*k,0,-16*k).rot("Chest",(-8 if C else 0)*k-3*d+4*rel,0,-22*k).rot("Head",(-13 if C else 1)*k,3*d,58*k)
        hips+=V((0,.012*d-.010*rel,-.022*k)); lift=.028*sin(pi*min(1,t/g)) if t<g else .024*sin(pi*max(0,(t-f-.22)/(L-f-.22)))
        lf=V(LF).lerp(V((.055,-.070,.05)),k)+V((0,0,lift)); rf=V(RF).lerp(V((-.080,.060,.05)),k); lft=V((0,0,14-10*k)); rft=V((0,0,-14-34*k))
        A,H=((-.03,-.245,.625),(-.125,-.060,.500)) if C else ((-.035,-.285,.500),(-.128,-.052,.522)); tilt=-34 if C else 0
        lh=keys(t,[(0,LH),(g,A),(f+.22,A),(L,LH)])+V((0,-.010*rel,-.006*rel)); lt=V(LT).lerp(V((tilt,0,0)),k)+V((7*rel*(L-t),0,0))
        N=V(A)+(V(H)-V(A))*.42+V((-.010,0,0)); rh=keys(t,[(0,RH),(g*.55,(-.17,-.13,.44)),(g,N),(f-.07,H),(f,H),(f+.07,V(H)+V((-.075,.095,.035))),(f+.22,V(H)+V((-.070,.090,.015))),(L,RH)]); rt=V((tilt*.8*k,0,14*d+35*rel))
        rp=V((-.6,1,-.3)).lerp(V((-.7,.8,.45)),k); lp=V((.6,1,-.3)).lerp(V((.9,.2,-.5)),k)
        draw=keys(t,[(g-.05,0),(g,1)]) if t<=f else 0; arrow=keys(t,[(g*.45,0),(g*.8,1)]) if t<=f else 0; twang=(math.exp(-(t-f)*14)*cos((t-f)*95)*.028) if t>f else 0
        lid=.18*d; cape=[6+8*k+12*rel,8+6*k+20*rel*cos(t*9)]; side=5+10*rel; hair=5*k+10*rel*cos((t-f)*12); 
    elif c=="victory":
        p=2*pi*t/.8; j=max(0,sin(p)); q=max(0,-sin(p)); hips+=V((0,0,.050*j-.022*q)); s.rot("Spine",-3-2*j+5*q).rot("Chest",-5-3*j+3*q,0,4*sin(p/2)).rot("Head",-7+4*q,5*sin(p/2),4*sin(p/2))
        lh=V((.255,-.075,.625+.050*j-.030*q)); lt=V((0,-10+5*sin(p/2),64)); lp=V((1,.4,-.6)); rh=V((-.215,-.060,.560+.060*j-.045*q)); rt=V((0,14,0)); rp=V((-1,.5,-.7))
        lf.z+=.042*j; rf.z+=.042*j; lft.x=rft.x=24*j; cape=[8+14*q-3*j,10+22*q-10*j]; side=8+16*q; hair=9*q-5*j; pleat=8*j-6*q
    elif c=="defeat":
        k=keys(t,[(0,0),(.12,-.10),(.60,1),(.74,.94),(.88,1)]); u=max(0,k); hips+=V((0,.010*u,-.100*u-.02*min(0,k)*-1)); 
        s.rot("Spine",16*k).rot("Chest",9*k,0,6*u).rot("Head",24*k,0,-10*u)
        lf=V(LF).lerp(V((.080,-.100,.05)),u)+V((0,0,.03*sin(pi*min(1,u)))); rf=V(RF).lerp(V((-.070,.150,.105)),u); rft=V((62*u,0,-14*(1-u)))
        lh=V(LH).lerp(V((.190,-.170,.412)),u); lt=V(LT).lerp(V((-6,3,40)),u); rh=V(RH).lerp(V((-.030,-.190,.235)),u)+V((0,-.03*sin(pi*min(1,u)),0)); lid=.75*u; cape=[6-14*u,8-10*u]; side=5; hair=-16*u; pleat=-42*u
    s.m["Hips"]=hips
    def ground(p,r):      # a pitched foot pivots on its toes or heel, never through the floor
        a=radians(r.x); reach=.100 if r.x>0 else .050; p.z=max(p.z,.052*cos(a)+reach*abs(sin(a)))
    if c!="defeat": ground(lf,lft); ground(rf,rft)
    s.limb("LeftUpperLeg","LeftLowerLeg","LeftFoot",lf,(.15,-1,0),lft); s.limb("RightUpperLeg","RightLowerLeg","RightFoot",rf,(-.15,-1,0),rft)
    s.limb("LeftUpperArm","LeftLowerArm","LeftHand",lh,lp,lt); s.limb("RightUpperArm","RightLowerArm","RightHand",rh,rp,rt)
    if c=="defeat": s.rot("RightToes",-55*u)
    s.rot("sash",cape[0]).rot("sash2",cape[1]).rot("sash_side",side).rot("hair",hair).rot("pleat",pleat)
    h=REST["lids"]; z=1+(1/LID-1)*lid; s.abs["lids"]=s.get("Head")@T(0,-.024*min(1,lid*4),0)@T(*h)@S3(1,1,z)@T(*-h)
    nock=s.get("RightHand")@V((-.235,-.034,.315)); L0=s.get("LeftHand"); rest=REST["string"]; mid=L0.inverted()@nock
    s.m["string"]=(mid-rest)*draw+V((0,twang,0))
    if arrow>0:
        tip=L0@V((.215,-.030,.315)); dr=(tip-nock).normalized(); s.abs["arrow"]=T(*nock)@V((0,0,1)).rotation_difference(dr).to_matrix().to_4x4()@S3(*[max(.01,arrow)]*3)@ARROW_REST.inverted()
    elif c in("attack","cast") and f<t<L-.12: s.abs["arrow"]=s.get("Chest")@ARROW_REST@S3(.01,.01,.01)@ARROW_REST.inverted()
    return s
CLIPS=dict(idle=4.0,walk=1.1,attack=1.0,cast=1.2,victory=1.6,defeat=1.0)
def animate(arm):
    bpy.context.scene.render.fps=FPS; arm.animation_data_create()
    for c,L in CLIPS.items():
        LASTQ.clear(); a=bpy.data.actions.new(c); a.use_fake_user=True; arm.animation_data.action=a
        for i in range(round(L*FPS)+1): apply_pose(arm,frame(c,i/FPS),i)
        for fc in a.fcurves:
            for k in fc.keyframe_points: k.interpolation="LINEAR"
    arm.animation_data.action=None
    for a in list(bpy.data.actions): tr=arm.animation_data.nla_tracks.new(); tr.name=a.name; tr.strips.new(a.name,0,a); tr.mute=True
def export(path):
    for o in list(bpy.data.objects):
        if o.type in("CAMERA","LIGHT"): bpy.data.objects.remove(o)
    for b in bpy.data.objects["skeleton"].pose.bones: b.matrix_basis=M()
    bpy.ops.export_scene.gltf(filepath=path,export_format="GLB",export_yup=True,export_apply=False,export_animations=True,export_animation_mode="ACTIONS",export_force_sampling=True,export_optimize_animation_size=True,
        export_texcoords=False,export_normals=True,export_colors=True,export_skins=True,export_influence_nb=4,export_morph=False,export_cameras=False,export_lights=False,export_def_bones=False)
