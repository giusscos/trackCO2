import bpy, math, sys
from mathutils import Vector
argv=sys.argv[sys.argv.index('--')+1:]; names=argv[0].split(','); RES=int(argv[1]); SPP=int(argv[2]); OUT=argv[3]; TEX=OUT+'/../tex'
R=math.radians
def hexc(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(((x/12.92) if x<=0.04045 else ((x+0.055)/1.055)**2.4) for x in c)+(1,)
def mat(h,rough=.32,metal=0,coat=.35):
    m=bpy.data.materials.new('m'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value=hexc(h); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
    if 'Coat Weight' in b.inputs: b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.15
    return m
def fin(o,m,bev=0,seg=6,smooth=True):
    o.data.materials.clear(); o.data.materials.append(m)
    if bev:
        x=o.modifiers.new('b','BEVEL'); x.width=bev; x.segments=seg; x.limit_method='ANGLE'; x.angle_limit=R(40)
    if smooth and hasattr(o.data,'polygons'):
        for p in o.data.polygons: p.use_smooth=True
        if bev: 
            w=o.modifiers.new('w','WEIGHTED_NORMAL'); w.keep_sharp=True
    return o
def box(s,loc,m,bev=.08,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc,rotation=rot); o=bpy.context.object; o.scale=s
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); return fin(o,m,bev)
def cyl(r,d,loc,m,bev=.03,rot=(0,0,0),v=96):
    bpy.ops.mesh.primitive_cylinder_add(radius=r,depth=d,location=loc,rotation=rot,vertices=v); return fin(bpy.context.object,m,bev)
def sph(s,loc,m,rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1,location=loc,rotation=rot,segments=64,ring_count=32); o=bpy.context.object; o.scale=s; return fin(o,m)
def tor(R1,r,loc,m,rot=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=R1,minor_radius=r,location=loc,rotation=rot,major_segments=96,minor_segments=32); return fin(bpy.context.object,m)
def mesh(v,f,m,bev=.05,sm=True):
    me=bpy.data.meshes.new('x'); me.from_pydata(v,[],f); me.update(); o=bpy.data.objects.new('x',me); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active=o; return fin(o,m,bev,smooth=sm)
def tube(pts,r,m):
    c=bpy.data.curves.new('c','CURVE'); c.dimensions='3D'; c.bevel_depth=r; c.bevel_resolution=12; c.resolution_u=32; c.use_fill_caps=True
    s=c.splines.new('BEZIER'); s.bezier_points.add(len(pts)-1)
    for p,q in zip(s.bezier_points,pts): p.co=q; p.handle_left_type=p.handle_right_type='AUTO'
    o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); c.materials.append(m); return o
def text(t,size,ext,loc,rot,m,font):
    c=bpy.data.curves.new('t','FONT'); c.body=t; c.size=size; c.extrude=ext; c.bevel_depth=.012; c.bevel_resolution=3; c.align_x='CENTER'; c.align_y='CENTER'
    c.font=bpy.data.fonts.load(font); o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o); o.location=loc; o.rotation_euler=rot; c.materials.append(m); return o
F='/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf'
GOLD=lambda:mat('#FFB81F',.24,.75,.2)
GOLD2=lambda:mat('#F09A00',.3,.7,.2)
def coin(sym,loc=(0,0,0),rot=(R(90),0,0)):
    a=cyl(1,.24,loc,GOLD(),.07,rot); b=tor(.84,.045,(loc[0],loc[1]-.125,loc[2]),GOLD2(),rot)
    if sym=='B':
        m=GOLD2(); text('B',1.15,.05,(loc[0]+.02,loc[1]-.13,loc[2]-.02),rot,m,F)
        for dx in(-.16,.1):
            for dz in(.47,-.5): box((.1,.12,.2),(loc[0]+dx,loc[1]-.13,loc[2]+dz),m,.02)
    else: text(sym,1.2,.05,(loc[0],loc[1]-.13,loc[2]-.02),rot,GOLD2(),F)
def blob(parts,m,vox=.045,smooth=14,cut=None):
    """Spheres and boxes melted into one soft shape."""
    bpy.ops.object.select_all(action='DESELECT'); os_=[]
    for p in parts:
        if p[0]=='s': bpy.ops.mesh.primitive_uv_sphere_add(radius=1,location=p[2],segments=48,ring_count=24)
        else: bpy.ops.mesh.primitive_cube_add(size=1,location=p[2])
        o=bpy.context.object; o.scale=p[1]; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); os_.append(o)
    for o in os_: o.select_set(True)
    bpy.ops.object.join(); o=bpy.context.object; fin(o,m)
    r=o.modifiers.new('r','REMESH'); r.mode='VOXEL'; r.voxel_size=vox; r.use_smooth_shade=True
    x=o.modifiers.new('s','SMOOTH'); x.factor=.5; x.iterations=smooth
    return o
def eyes(xs,y,z,r=.2,look=(.0,.0)):
    w=mat('#FFFFFF',.15); k=mat('#0B0B0D',.12)
    for x in xs:
        sph((r*1.22,r*.42,r*1.22),(x,y+.03,z),k); sph((r,r*.46,r),(x,y-.02,z),w)
        sph((r*.5,r*.3,r*.5),(x+look[0]*r,y-r*.36,z+look[1]*r),k); sph((r*.14,r*.1,r*.14),(x+look[0]*r-r*.16,y-r*.64,z+look[1]*r+r*.2),w)
def cloud(m):
    blob([('s',(.98,.78,.98),(-.12,0,1.42)),('s',(.72,.66,.72),(-1.02,0,.78)),('s',(.78,.68,.78),(.86,0,.94)),('s',(.7,.66,.62),(1.12,0,.68)),('s',(1.55,.66,.52),(.05,0,.56)),('s',(.55,.55,.5),(-.95,0,.52)),('s',(.55,.55,.5),(1.05,0,.52)),('s',(.6,.6,.6),(-.4,0,.62)),('s',(.6,.6,.6),(.5,0,.62))],m)
def build(n):
    W=lambda:mat('#FFFFFF',.35); K=lambda:mat('#1B1F2A',.45)
    if n in('emi','emi-up'):
        cloud(mat('#E6EAF2',.45,0,.2)); eyes((-.36,.36),-.74,.98,.24,(.0,-.02) if n=='emi' else (.18,.3)); return (R(84),0,R(-10)),1
    if n=='emi-grey':
        cloud(mat('#7C8088',.45,0,.25)); eyes((-.36,.36),-.74,.98,.24,(.12,-.25)); return (R(84),0,R(12)),1
    if n=='tree':
        g=mat('#35B558',.42,0,.25); t=mat('#8A4A22',.5)
        bpy.ops.mesh.primitive_cone_add(radius1=.42,radius2=.27,depth=1.7,location=(0,0,.75),vertices=64); fin(bpy.context.object,t,.05)
        P=[('s',(1.0,.85,.95),(0,0,2.35))]+[('s',(.56,.6,.56),(1.0*math.cos(a),0,2.35+.88*math.sin(a))) for a in [i*math.pi/4+.2 for i in range(8)]]
        blob(P,g,.05,8); eyes((-.36,.36),-.84,2.35,.24,(-.1,.05)); return (R(84),0,R(-8)),1
    if n=='earth':
        m=mat('#2F7BFF',.3,0,.5); nt=m.node_tree; b=nt.nodes['Principled BSDF']
        co=nt.nodes.new('ShaderNodeTexCoord'); mp=nt.nodes.new('ShaderNodeMapping'); im=nt.nodes.new('ShaderNodeTexImage'); im.image=bpy.data.images.load(TEX+'/land.png'); im.image.colorspace_settings.name='Non-Color'
        mp.inputs['Rotation'].default_value=(R(90),0,0); mp.inputs['Scale'].default_value=(.5/1.3,.5/1.3,.5/1.3); mp.inputs['Location'].default_value=(.5,.5,0)
        mix=nt.nodes.new('ShaderNodeMix'); mix.data_type='RGBA'; mix.inputs['A'].default_value=hexc('#2F8BFF'); mix.inputs['B'].default_value=hexc('#3DBE5C')
        L=nt.links.new; L(co.outputs['Object'],mp.inputs['Vector']); L(mp.outputs['Vector'],im.inputs['Vector']); L(im.outputs['Color'],mix.inputs['Factor']); L(mix.outputs['Result'],b.inputs['Base Color'])
        bu=nt.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=.6; bu.inputs['Distance'].default_value=.06; L(im.outputs['Color'],bu.inputs['Height']); L(bu.outputs['Normal'],b.inputs['Normal'])
        bpy.ops.mesh.primitive_uv_sphere_add(radius=1.3,segments=128,ring_count=64); fin(bpy.context.object,m)
        eyes((-.36,.36),-1.23,.08,.25,(.1,.1)); return (R(86),0,R(-6)),1
    if n=='train':
        c=mat('#FF4D3D',.22,0,.7); w=W(); gl=mat('#16202E',.08); g=mat('#C9D2DE',.3,.4)
        box((4.6,1.5,1.62),(0,0,1.15),w,.3); box((4.62,1.53,.42),(0,0,.68),c,.12)
        box((3.5,1.56,.56),(.35,0,1.42),gl,.12)
        for x in(-.75,.35,1.45): box((.12,1.6,.6),(x,0,1.42),w,.02)
        box((.2,1.12,.74),(-2.27,0,1.4),gl,.1); box((3.6,.8,.16),(.2,0,2.0),g,.06)
        for y in(-.5,.5): sph((.08,.15,.11),(-2.33,y,.72),mat('#FFF3C4',.1))
        for x in(-1.5,-.85,.85,1.5): cyl(.27,1.3,(x,0,.28),K(),.05,(R(90),0,0))
        box((5.6,.12,.1),(0,-.5,-.04),g,.03); box((5.6,.12,.1),(0,.5,-.04),g,.03)
        for x in(-2.3,-1.4,-.5,.4,1.3,2.2): box((.26,1.7,.1),(x,0,-.13),mat('#9A6A43',.5),.03)
        return (R(74),0,R(-36)),1
    if n=='bike':
        k=K(); f=mat('#FF7A1A',.22,0,.7); s=mat('#DDE3EA',.2,.7); A=(-1.25,0,.8); B=(1.25,0,.8); C=(-.12,0,.72); D_=(-.45,0,1.75); E=(.85,0,1.85)
        for c in(A,B):
            tor(.74,.095,c,k,(R(90),0,0)); cyl(.1,.2,c,s,.02,(R(90),0,0))
            for i in range(6): o=cyl(.014,1.4,c,s,0,(0,i*R(30),0),12)
        def bar(p,q,r=.065,m=f):
            v=Vector(q)-Vector(p); o=cyl(r,v.length,tuple((Vector(p)+Vector(q))/2),m,0,(0,0,0),32); o.rotation_euler=v.to_track_quat('Z','Y').to_euler()
        bar(A,C); bar(A,D_,.05); bar(C,D_); bar(C,E); bar(D_,E); bar(E,B); bar(D_,(-.55,0,2.08),.045,s); bar(E,(.76,0,2.2),.05,s)
        for p in(C,D_,E): sph((.085,)*3,p,f)
        sph((.36,.15,.09),(-.58,0,2.12),k); tube([(.98,-.5,2.18),(.86,-.42,2.24),(.76,0,2.24),(.86,.42,2.24),(.98,.5,2.18)],.045,k)
        cyl(.2,.07,(C[0],-.1,C[2]),s,.02,(R(90),0,0)); bar((C[0],-.15,C[2]),(C[0]+.25,-.15,C[2]-.3),.035,s); box((.24,.2,.07),(C[0]+.27,-.24,C[2]-.32),k,.02)
        return (R(82),0,R(-22)),1
    if n=='pin':
        r=mat('#FF3B30',.2,0,.7); blob([('s',(.95,.95,.95),(0,0,2.1))]+[('s',(.93-.0445*i,)*3,(0,0,2.0-.095*i)) for i in range(20)],r,.04,6)
        sph((.4,.3,.4),(0,-.78,2.1),W()); return (R(78),0,R(16)),1
    if n=='burger':
        bun=mat('#F0A03C',.4,0,.3); se=mat('#FFF1CF',.4); 
        cyl(1.34,.42,(0,0,.25),bun,.17)
        cyl(1.36,.36,(0,0,.64),mat('#6B3418',.7,0,.05),.14)
        o=box((2.35,2.35,.09),(0,0,.88),mat('#FFC42E',.3),.03,(0,0,R(38)))
        import random; random.seed(4); N=96; v=[(0,0,1.02)]; 
        for i in range(N):
            a=2*math.pi*i/N; q=1.45+.09*math.sin(a*11); v.append((q*math.cos(a),q*math.sin(a),1.0+.1*math.sin(a*14)))
        mesh(v,[(0,i+1,(i+1)%N+1) for i in range(N)],mat('#58C44A',.4),0).modifiers.new('s','SOLIDIFY').thickness=.1
        cyl(1.25,.2,(0,0,1.18),mat('#F2402F',.25),.09)
        top=sph((1.42,1.42,1.0),(0,0,1.3),bun)
        for q in top.data.vertices:
            if q.co.z<0: q.co.z*=.06
        for i in range(34):
            a=random.uniform(0,6.283); t=random.uniform(.08,1.0); x,y,z=1.42*math.sin(t)*math.cos(a),1.42*math.sin(t)*math.sin(a),1.3+1.0*math.cos(t)
            sph((.085,.05,.04),(x,y,z),se,(0,t*math.cos(a),random.uniform(0,3)))
        return (R(72),0,R(20)),1
    if n=='carrot':
        o=mat('#FF8A1F',.35,0,.4); l=mat('#3DBE5C',.4)
        blob([('s',(q,q,.3),(0,0,z)) for q,z in [(.1+.47*(i/22)**.75,.1+i*.1) for i in range(23)]],o,.035,5)
        for z,q in((2.05,.555),(1.5,.47),(.95,.35)): tube([(q*math.cos(a),q*math.sin(a),z) for a in(-2.4,-1.9,-1.4)],.02,mat('#D9660A',.5))
        for x,y,h in((0,0,1.0),(-.28,.05,.8),(.28,.05,.82)): blob([('s',(.13,.13,h/2),(x*1.1,y,2.5+h/2)),('s',(.22,.16,.24),(x*1.5,y,2.55+h))],l,.035,4)
        return (R(80),R(0),R(10)),1
    if n=='weight':
        k=mat('#2B2F3A',.35,.2,.4); sph((1.25,1.1,1.12),(0,0,1.05),k); cyl(.8,.3,(0,0,.08),k,.08)
        tube([(-.62,0,1.75),(-.78,0,2.35),(-.45,0,2.82),(0,0,2.92),(.45,0,2.82),(.78,0,2.35),(.62,0,1.75)],.2,k)
        w=mat('#FFFFFF',.3); text('CO',.74,.05,(-.16,-1.1,1.1),(R(90),0,0),w,F); text('2',.44,.05,(.46,-1.07,.88),(R(90),0,R(6)),w,F); return (R(80),0,R(-14)),1
    if n=='bars':
        for x,h,c in((-1.25,1.5,'#58B4FF'),(0,3.0,'#FF9F2E'),(1.25,2.1,'#D95BFF')): box((.92,.92,h),(x,0,h/2),mat(c,.25,0,.6),.3)
        return (R(72),0,R(-28)),1
    if n=='bulb':
        y=mat('#FFD43B',.12,0,.9); g=mat('#C9D2DE',.25,.7); blob([('s',(1,1,1),(0,0,2.3)),('s',(.72,.72,.6),(0,0,1.6)),('s',(.55,.55,.5),(0,0,1.25))],y,.045,8)
        for z in(.92,.7,.48): tor(.42,.115,(0,0,z),g)
        cyl(.4,.6,(0,0,.7),g,.05); sph((.26,.26,.2),(0,0,.32),K()); eyes((-.32,.32),-.93,2.25,.2,(.1,.15)); return (R(82),0,R(12)),1
    if n=='flag':
        cyl(.07,3.6,(-1.1,0,1.8),mat('#DDE3EA',.2,.6),.02); sph((.13,.13,.13),(-1.1,0,3.65),mat('#FFC93C',.2,.6)); v=[];N=28
        for i in range(N+1):
            x=-1.05+2.3*i/N; y=.16*math.sin(i/N*6.5)
            v+=[(x,y,2.05+.05*math.sin(i/N*6)),(x,y,3.45+.05*math.sin(i/N*6))]
        mesh(v,[(2*i,2*i+2,2*i+3,2*i+1) for i in range(N)],mat('#2F6BFF',.35),0).modifiers.new('s','SOLIDIFY').thickness=.07
        for i in range(12):
            a=i*math.pi/6; x=.1+.42*math.sin(a); u=(x+1.05)/2.3; sph((.065,.03,.065),(x,.16*math.sin(u*6.5)-.06,2.77+.42*math.cos(a)),mat('#FFD43B',.3))
        return (R(82),0,R(14)),1
s=bpy.context.scene
for n in names:
    bpy.ops.wm.read_factory_settings(use_empty=True); s=bpy.context.scene
    s.render.engine='CYCLES'; pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='METAL'; pr.get_devices(); [setattr(d,'use',True) for d in pr.devices]; s.cycles.device='GPU'
    s.cycles.samples=SPP; s.cycles.use_denoising=True; s.render.film_transparent=True; s.render.resolution_x=s.render.resolution_y=RES; s.view_settings.view_transform='Standard'; s.view_settings.exposure=.38
    w=bpy.data.worlds.new('w'); s.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.9,.94,1,1); w.node_tree.nodes['Background'].inputs[1].default_value=.55
    (rx,ry,rz),z=build(n)
    e=bpy.data.objects.new('e',None); bpy.context.collection.objects.link(e)
    for o in list(s.objects):
        if o is not e and o.type in('MESH','CURVE','FONT'): o.parent=e
    e.rotation_euler=(0,ry,rz); bpy.context.view_layer.update()
    dg=bpy.context.evaluated_depsgraph_get(); P=[]
    for o in s.objects:
        if o.type in('MESH','CURVE','FONT'):
            ev=o.evaluated_get(dg); me=ev.to_mesh(); P+=[ev.matrix_world@v.co for v in me.vertices]; ev.to_mesh_clear()
    d=Vector((0,-math.sin(rx),math.cos(rx))); cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); bpy.context.collection.objects.link(cam); s.camera=cam
    cam.rotation_euler=(rx,0,0); M=cam.rotation_euler.to_matrix(); rt=M@Vector((1,0,0)); up=M@Vector((0,1,0))
    xs=[p.dot(rt) for p in P]; ys=[p.dot(up) for p in P]; ds=[p.dot(d) for p in P]; size=max(max(xs)-min(xs),max(ys)-min(ys))*1.06
    ctr=rt*((max(xs)+min(xs))/2)+up*((max(ys)+min(ys))/2)+d*((max(ds)+min(ds))/2)
    cam.data.lens=85; dist=size*85/36*1.05; cam.location=ctr+d*dist
    def area(loc,pw,sz,col):
        l=bpy.data.lights.new('l','AREA'); l.energy=pw*size*size; l.size=sz*size; l.color=col; o=bpy.data.objects.new('l',l); bpy.context.collection.objects.link(o); o.location=ctr+Vector(loc)*size; o.rotation_euler=(ctr-o.location).to_track_quat('-Z','Y').to_euler()
    area((-1.1,-1.2,1.5),24,.9,(1,.97,.92)); area((1.5,-.8,.5),9,1.2,(.9,.95,1)); area((.4,1.4,1.2),16,.8,(1,1,1))
    s.render.filepath=f'{OUT}/{n}.png'; s.render.image_settings.color_mode='RGBA'; bpy.ops.render.render(write_still=True)
