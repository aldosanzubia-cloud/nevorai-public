"""Actual CPU Blender renders of V4 old context and V5 GLB-authoring mesh,
same room shell, camera, lighting, floor; preview is not Godot runtime capture."""
import bpy,json,math
from pathlib import Path
from mathutils import Vector
root=Path(__file__).resolve().parents[1]
out=root.parent/'aurora-v5-market-preview';out.mkdir(exist_ok=True)
F=.1747753592
def coords(p):return (p[0],-p[2],p[1])
def orient(obj,p):obj.rotation_euler=(Vector(coords(p))-obj.location).to_track_quat('-Z','Y').to_euler()
def mesh(name,faces,materials):
 verts=[];indices=[]
 for f in faces:
  i=len(verts);verts.extend(coords(p) for p in f);indices.append(tuple(range(i,i+len(f))))
 data=bpy.data.meshes.new(name);data.from_pydata(verts,[],indices);data.update()
 obj=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(obj)
 for material in materials:data.materials.append(material)
 return obj
def mat(name,col,rough=.7):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*col,1)
 bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=rough
 return m
def srgb(v):
 x=v/255.;return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4
def area(name,pos,target,power,color,size):
 light=bpy.data.lights.new(name,type='AREA');light.energy=power;light.color=color;light.shape='DISK';light.size=size
 obj=bpy.data.objects.new(name,light);bpy.context.collection.objects.link(obj);obj.location=coords(pos);orient(obj,target)
bpy.ops.wm.open_mainfile(filepath=str(root/'asset-source/market-interior.blend'))
interior=list(bpy.context.scene.objects)
# Match actual imported room architecture from V4.
bpy.ops.import_scene.gltf(filepath=str(root/'assets/aurora-district.glb'))
shell=bpy.data.objects.get('lumina-market_near')
assert shell is not None,[(o.name,o.type) for o in bpy.context.scene.objects]
shell.location=coords((8.7,F,25.2))
for o in list(bpy.context.scene.objects):
 if o not in interior and o!=shell:
  bpy.data.objects.remove(o,do_unlink=True)
# exact original floor rectangle from source context with original scan.
ctx=json.loads((root/'assets/context.json').read_text())
floor=mesh("Original floor",[ctx[484]['p']], [bpy.data.materials.get('Aurora market wood')])
uv=floor.data.uv_layers.new()
for pol in floor.data.polygons:
 for loop in pol.loop_indices:
  v=floor.data.vertices[floor.data.loops[loop].vertex_index].co
  uv.data[loop].uv=(v.x/1.7,-v.y/1.7)
# Old V4 visual furniture exactly (160 faces including the old luminaires).
old_faces=ctx[485:645];colors=list(dict.fromkeys(tuple(f['c']) for f in old_faces))
old_m=[mat("Legacy_"+str(c),tuple(srgb(v)for v in c),.83)for c in colors]
old=mesh("Original V4 furniture",[f['p']for f in old_faces],old_m)
for i,f in enumerate(old_faces):old.data.polygons[i].material_index=colors.index(tuple(f['c']))
# old geometry surfaces are one-sided in data; render both sides as game does.
for o in [floor,old]:
 for p in o.data.polygons:p.use_smooth=False
# Roof and walls are actual GLB; identical artistic preview illumination on both renders.
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=48;scene.cycles.use_denoising=False
scene.render.resolution_x=720;scene.render.resolution_y=480;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Preview world');scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs['Color'].default_value=(.22,.29,.38,1);scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value=.30
area('Existing warm central lighting',(8.5,2.95,25.30),(9.65,.8,24.3),95,(1,.82,.61),1.65)
area('Window illumination',(5.90,2.3,23.6),(9.5,1.0,24.6),70,(.68,.82,1),1.8)
area('Overhead fill',(10.45,2.91,26.18),(11.2,.8,25.1),45,(.87,.94,1),1.2)
camdat=bpy.data.cameras.new('Comparison camera');camdat.lens=20;camdat.clip_start=.05
cam=bpy.data.objects.new('Comparison camera',camdat);bpy.context.collection.objects.link(cam);cam.location=coords((6.65,1.68,26.93));orient(cam,(10.36,1.20,24.40));scene.camera=cam
scene.view_settings.view_transform='AgX'
for name,show_new in [('V4-original',False),('V5-authored',True)]:
 for o in interior:o.hide_render=not show_new
 old.hide_render=show_new
 scene.render.filepath=str(out/(name+'.png'));bpy.ops.render.render(write_still=True)
 print('RENDERED',name)
