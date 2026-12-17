import bpy, math
from mathutils import Vector
# Third party file opened with --disable-autoexec; only this project-authored code runs.
for o in list(bpy.data.objects):
 if o.type not in {'ARMATURE','MESH'}: bpy.data.objects.remove(o,do_unlink=True)
mesh=bpy.data.objects['Spider']
mesh.data.materials.clear()
for name,rgb in [('Chitin',(0.085,0.14,0.11)),('Carapace',(0.23,0.32,0.10)),('Legs',(0.15,0.105,0.075))]:
 m=bpy.data.materials.new(name); m.diffuse_color=(*rgb,1); m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*rgb,1);p.inputs['Roughness'].default_value=.82;mesh.data.materials.append(m)
for p in mesh.data.polygons:
 p.material_index=2 if abs(p.center.x)>2.5 else 1 if p.center.y>0.2 else 0
 p.use_smooth=False
arm=bpy.data.objects['Spider_Armature']
arm.animation_data.action=None
# Add short reaction clips authored for this rig. The upstream WALK/IDLE/ATTACK
# remain unmodified. Key the base bone so all eight legs react together.
base=arm.pose.bones['base']
base.rotation_mode='XYZ'
for name,frames in [('HIT',[(1,0.0),(4,-0.22),(9,0.0)]),('DEATH',[(1,0.0),(7,0.55),(18,1.48)])]:
 action=bpy.data.actions.new(name)
 arm.animation_data.action=action
 for frame,angle in frames:
  base.rotation_euler=(angle,0,0)
  base.keyframe_insert(data_path='rotation_euler',frame=frame)
 action.use_fake_user=True
arm.animation_data.action=None
base.rotation_euler=(0,0,0)
# Export only verified downloaded animation actions, not any upstream scripts.
for o in bpy.context.selected_objects: o.select_set(False)
arm.select_set(True);mesh.select_set(True);bpy.context.view_layer.objects.active=arm
bpy.ops.export_scene.gltf(filepath=str(__import__('pathlib').Path(__file__).resolve().parents[1]/'assets/m081/grave_beast.glb'),export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='ACTIONS',export_force_sampling=True)
