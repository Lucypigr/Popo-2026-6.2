"""Convert selected verified OBJ meshes, never execute third-party code."""
import bpy, sys
from pathlib import Path
src=Path(sys.argv[sys.argv.index('--')+1]); dst=Path(__file__).resolve().parents[1]/'assets/m081'
for out,name,tint in [('stalagmite','cave_stalag1',(0.65,0.66,0.58)),('cave_column','cave_pillar1',(0.63,0.70,0.65)),('crystal','cave_stalag2',(0.20,0.78,0.63))]:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.wm.obj_import(filepath=str(src/(name+'.obj')),forward_axis='NEGATIVE_Z',up_axis='Y')
 obj=bpy.context.selected_objects[0]
 obj.data.materials.clear()
 mat=bpy.data.materials.new(out);mat.use_nodes=True
 bsdf=mat.node_tree.nodes.get('Principled BSDF')
 bsdf.inputs['Base Color'].default_value=(*tint,1);bsdf.inputs['Roughness'].default_value=.72 if out=='crystal' else .92
 tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(src/'texture_15.png'),check_existing=True)
 mix=mat.node_tree.nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1;mix.inputs[2].default_value=(*tint,1)
 mat.node_tree.links.new(tex.outputs['Color'],mix.inputs[1]);mat.node_tree.links.new(mix.outputs[0],bsdf.inputs['Base Color'])
 obj.data.materials.append(mat)
 if out=='crystal':
  # Adapt actual second stalagmite mesh into a faceted crystal by retaining
  # its silhouette and triangulation with original mineral material.
  for p in obj.data.polygons:p.use_smooth=False
 bpy.ops.export_scene.gltf(filepath=str(dst/(out+'.glb')),export_format='GLB',use_selection=True,export_animations=False)
