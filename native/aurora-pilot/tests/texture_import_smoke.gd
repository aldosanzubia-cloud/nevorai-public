extends SceneTree
# The test checks actual scene resources, including those extracted from an
# Android-profile pack. Counts are encoded image bytes, not GPU/FPS telemetry.
const V7_SCAN_BYTES:=12320768
const COMPRESSED_SCAN_BYTES:=4019808
const SCAN_COUNT:=14
var textures:Dictionary={}
var visible_triangles:=0
var visible_surfaces:=0
var legacy_visible_triangles:=0
var legacy_visible_surfaces:=0
var plaza:Node3D
var shelter:Node3D
var nursery:Node3D
var travel_hall:Node3D
var facade_relief:Node3D
var roof_identity:Node3D
var horizon_veg:Node3D
var veg_triangles:=0
var veg_surfaces:=0
var facade_triangles:=0
var facade_surfaces:=0
var roof_triangles:=0
var roof_surfaces:=0
var fauna:Node3D
var shuttle:Node3D
var shuttle_triangles:=0
var shuttle_surfaces:=0
var civic_detail:Node3D
var civic_detail_triangles:=0
var civic_detail_surfaces:=0
var transit_furniture:Node3D
var transit_furniture_triangles:=0
var transit_furniture_surfaces:=0
var fauna_triangles:=0
var fauna_surfaces:=0
var velarias_node:Node3D
var velaria_triangles:=0
var velaria_surfaces:=0
var harvest:Node3D
var harvest_triangles:=0
var harvest_surfaces:=0
var hall_triangles:=0
var hall_surfaces:=0
var nursery_visible_triangles:=0
var nursery_visible_surfaces:=0
var nursery_hidden_triangles:=0
var nursery_hidden_surfaces:=0
var shelter_triangles:=0
var shelter_surfaces:=0
var plaza_counts:Dictionary={}
func _initialize():call_deferred("run")
func require(ok:bool,msg:String)->void:
 if not ok:
  push_error(msg);quit(1);assert(ok,msg)
func run():
 var m=load("res://main.tscn").instantiate()
 root.add_child(m)
 for i in range(30):await physics_frame
 plaza=m.plaza_life
 shelter=m.plaza_shelter
 nursery=m.nursery
 travel_hall=m.travel_hall
 facade_relief=m.world.get_node_or_null("AuroraFacadeReliefV71")
 roof_identity=m.world.get_node_or_null("AuroraRoofIdentityV71")
 horizon_veg=m.world.get_node_or_null("AuroraHorizonVegetation")
 require(is_instance_valid(horizon_veg) and horizon_veg.sectors.size()==3 and horizon_veg.near_total_triangles<=1500,"horizon vegetation mounted within near cap")
 require(is_instance_valid(facade_relief) and is_instance_valid(roof_identity) and facade_relief.mounted and roof_identity.mounted,"V71 original market and clinic facade and roof mounted")
 velarias_node=m.world.get_node_or_null("VelariaMeadow")
 require(is_instance_valid(velarias_node) and m.velarias.size()==2,"two original velarias")
 harvest=m.harvest_house
 require(is_instance_valid(harvest) and harvest.enabled and m.harvest_staff.size()==2,"actual physical harvest house and workers")
 fauna=m.fauna
 civic_detail=m.world.get_node_or_null("AuroraCivicFacadeDetail")
 require(is_instance_valid(civic_detail) and civic_detail.mounted,"actual central civic facade detail mounted")
 transit_furniture=m.world.get_node_or_null("AuroraTransitFurniture")
 require(is_instance_valid(transit_furniture) and transit_furniture.mounted and transit_furniture.near_triangles<=1200 and transit_furniture.far_triangles<=600 and transit_furniture.surface_count<=3,"AG-061 R3 transit furniture mounted within cap")
 shuttle=m.shuttle
 require(is_instance_valid(shuttle) and shuttle.enabled,"V73 civil shuttle candidate visible")
 require(is_instance_valid(fauna) and m.luxids.size()==2,"V70 two real meadow lúxidos")
 require(is_instance_valid(travel_hall) and travel_hall.enabled and m.travel_staff.size()==2,"V69 actual hall and two staff")
 require(is_instance_valid(nursery) and nursery.enabled and not nursery.watered and nursery.wet_art.is_visible_in_tree()==false and nursery.dry_art.is_visible_in_tree(),"V65 exact initial dry nursery and hidden watered variant")
 require(is_instance_valid(shelter) and shelter.enabled,"V62 actual twin rain shelter")
 require(is_instance_valid(plaza) and plaza.members.size()==2 and plaza.get_child_count()==2,"V58 exact two civilian bodies")
 for npc in plaza.members:
  require(npc.art.loaded and npc.art.selected_triangles==1360 and npc.art.surfaces==2,"V58 selected original far rig budget")
  plaza_counts[npc.name]=[0,0]
 inspect(m)
 for npc in plaza.members:require(plaza_counts[npc.name]==[1360,2],"V58 actual visible far index geometry of "+npc.name)
 require(shelter_triangles==912 and shelter_surfaces==2 and shelter_triangles==shelter.triangles and shelter_surfaces==shelter.surfaces,"V62 actual new shelter geometry separately measured")
 require(nursery_visible_triangles==964 and nursery_visible_surfaces==3 and nursery_hidden_triangles==464 and nursery_hidden_surfaces==1,"V65 independently measured dry-visible budget and exclusively hidden wet variant")
 require(nursery.triangles==nursery_visible_triangles+nursery_hidden_triangles and nursery.surfaces==nursery_visible_surfaces+nursery_hidden_surfaces and nursery.triangles==1428 and nursery.surfaces==4,"V65 complete dry/wet geometry budget")
 var fauna_art_triangles:=0
 var fauna_art_surfaces:=0
 for animal in m.luxids:
  fauna_art_triangles+=int(animal.art.triangles);fauna_art_surfaces+=int(animal.art.surfaces)
 var fauna_discs:=0
 for disc in fauna.get_node("FaunaContact").get_children():
  if disc.is_visible_in_tree():fauna_discs+=1
 require(fauna_art_triangles<=4800 and fauna_art_surfaces==14 and fauna_discs<=2 and fauna_triangles==fauna_art_triangles+36*fauna_discs and fauna_surfaces==fauna_art_surfaces+fauna_discs,"V70 separately bounded visible animal geometry")
 var bird_tris:=0
 for bird in m.velarias:
  bird_tris+=int(bird.art.triangles)
  require(bird.art.triangles==1468 and bird.art.surfaces==4,"exact original velaria per-individual geometry")
 require(velaria_triangles==bird_tris and bird_tris==2936 and velaria_surfaces==8,"separately bounded original velaria anatomy")
 var harvest_people_tris:=0
 var harvest_people_surfs:=0
 for worker in m.harvest_staff:
  require(worker.art.loaded and worker.art.selected_triangles==1360 and worker.art.surfaces==2,"harvest far staff original rig budget")
  harvest_people_tris+=worker.art.selected_triangles;harvest_people_surfs+=worker.art.surfaces
 var harvest_discs:=0
 for disc in harvest.get_node("HarvestStaffContact").get_children():
  if disc.is_visible_in_tree():harvest_discs+=1
 require(harvest.triangles==882 and harvest.surfaces==3 and harvest.collider_count==17 and harvest_discs<=2 and harvest_triangles==882+harvest_people_tris+36*harvest_discs and harvest_surfaces==3+harvest_people_surfs+harvest_discs,"harvest house geometry and staff separately exact")
 require(facade_triangles==730 and facade_surfaces==5 and facade_triangles==facade_relief.triangles and facade_surfaces==facade_relief.surfaces,"V71 separately measured facade budget")
 require(roof_triangles==822 and roof_surfaces==4 and roof_triangles==roof_identity.triangles and roof_surfaces==roof_identity.surfaces,"V71 separately measured roof budget")
 require(veg_triangles<=1500 and veg_surfaces<=3 and veg_triangles==horizon_veg.active_triangles and veg_surfaces==horizon_veg.active_surfaces,"separately bounded horizon vegetation geometry")
 var vegetation_report:Dictionary=horizon_veg.get_budget_report()
 require(vegetation_report.plants==27 and vegetation_report.near_total_triangles==1448 and vegetation_report.far_total_triangles==684 and vegetation_report.sectors==3,"exact vetted PR66 LODs and plant count separate from close facades")
 require(transit_furniture_triangles<=1200 and transit_furniture_surfaces<=3 and transit_furniture_triangles==transit_furniture.active_triangles and transit_furniture_surfaces==transit_furniture.active_surfaces,"separately bounded transit furniture geometry")
 require(hall_triangles==travel_hall.triangles+2720 and hall_surfaces==travel_hall.surfaces+4,"V69 actual additive hall and two far staff budgets")
 require(civic_detail_triangles==1510 and civic_detail_surfaces==4 and civic_detail.triangles==2190 and civic_detail.primary_triangles==1510 and civic_detail.fine_triangles==680 and civic_detail.surfaces==6 and not civic_detail.bank_fine.visible and not civic_detail.hall_fine.visible,"exact civic close detail budget and default far LOD")
 require(shuttle_triangles==shuttle.art.triangles and shuttle_triangles<1600 and shuttle_surfaces==6 and shuttle_surfaces==shuttle.art.surfaces,"V73 original bounded shuttle geometry measured independently")
 require(visible_triangles-nursery_visible_triangles-hall_triangles-fauna_triangles-facade_triangles-roof_triangles-shuttle_triangles-veg_triangles-civic_detail_triangles-velaria_triangles-harvest_triangles-transit_furniture_triangles==legacy_visible_triangles+2720+shelter_triangles and visible_surfaces-nursery_visible_surfaces-hall_surfaces-fauna_surfaces-facade_surfaces-roof_surfaces-shuttle_surfaces-veg_surfaces-civic_detail_surfaces-velaria_surfaces-harvest_surfaces-transit_furniture_surfaces==legacy_visible_surfaces+4+shelter_surfaces,"V64 exact legacy plus two far civilians and V62 shelter retained; V65 independent additive subtree only")
 require(textures.size()==SCAN_COUNT,"14 exact live scan material maps")
 var size:=0
 for tex in textures.values():
  var img:Image=tex.get_image()
  require(img!=null and img.is_compressed(),"VRAM encoding in live texture "+str(tex.resource_path))
  require(img.get_mipmap_count()==(10 if tex.get_width()==1024 else 9),"full mip chain, native source dimensions "+str(tex.resource_path))
  require(tex.get_width()==512 or tex.get_width()==1024,"same full-resolution sources")
  size+=img.get_data_size()
 require(size==COMPRESSED_SCAN_BYTES and size*3<V7_SCAN_BYTES,"actual encoded payload ~67.4% lower")
 # V72 adds four textures outside res://assets/scans; preserve the exact
 # legacy 14-map budget above and verify new visual resources separately.
 var suit:MeshInstance3D=m.body_visual.find_child("Mesh_0",true,false)
 var pack:MeshInstance3D=m.body_visual.find_child("Original_V138_pack",true,false)
 require(is_instance_valid(suit) and is_instance_valid(pack) and suit.mesh.resource_path=="res://assets/hero/body-v72.res" and pack.mesh.resource_path=="res://assets/hero/pack-v72.res","V72 actual hero-only outfit resources")
 require(suit.mesh.get_surface_count()==1 and pack.mesh.get_surface_count()==1,"V72 still one body and one backpack surface")
 require(suit.mesh.surface_get_array_len(0)==7951 and pack.mesh.surface_get_array_len(0)==488 and suit.mesh.surface_get_array_index_len(0)==29298 and pack.mesh.surface_get_array_index_len(0)==432,"V72 chart vertices only, original triangle counts")
 var suit_near:Dictionary={}
 var pack_near:Dictionary={}
 for idx in suit.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:suit_near[idx]=true
 for idx in pack.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]:pack_near[idx]=true
 require(suit_near.size()==7017 and pack_near.size()==432,"V72 near chart vertex increase 2132; backpack same")
 var sm:StandardMaterial3D=suit.get_active_material(0)
 var pm:StandardMaterial3D=pack.get_active_material(0)
 var atlas_bytes:=0
 var atlas_paths:Array[String]=[]
 for tex:Texture2D in [sm.albedo_texture,sm.normal_texture,sm.roughness_texture]:
  var image:=tex.get_image()
  require(tex.resource_path.begins_with("res://assets/hero/atlas-v72-") and tex.get_width()==1024 and tex.get_height()==512 and image.is_compressed() and image.has_mipmaps(),"V72 compressed 1024x512 atlas mip chain")
  atlas_bytes+=image.get_data_size();atlas_paths.append(tex.resource_path)
 require(atlas_paths.size()==3 and atlas_paths[0]!=atlas_paths[1] and atlas_paths[0]!=atlas_paths[2] and atlas_paths[1]!=atlas_paths[2],"three exact independent maps")
 require(pm.albedo_texture==sm.albedo_texture and pm.normal_texture==sm.normal_texture and pm.roughness_texture==sm.roughness_texture,"shared suit/backpack texture resources")
 var earth_material:StandardMaterial3D=m.world.get_node("OriginalWorldContext/Context_earth_1_0").get_active_material(0)
 var macro_tex:Texture2D=earth_material.detail_albedo
 require(is_instance_valid(macro_tex) and macro_tex.resource_path=="res://assets/terrain/aurora-earth-macro-v72.png" and macro_tex.get_width()==512 and macro_tex.get_height()==512,"V72 actual earth macro")
 var macro_img:=macro_tex.get_image()
 require(macro_img.is_compressed() and macro_img.has_mipmaps(),"V72 macro compressed mip chain")
 print("V72 separate runtime texture bytes:",atlas_bytes," atlas, ",macro_img.get_data_size()," macro; old 14 scans unchanged")
 require(atlas_bytes==1398176 and macro_img.get_data_size()==174776,"V72 exact compressed image payload excluding .ctex container headers")

 require(textures.has("res://assets/scans/asphalt_02-soft-color.jpg") and not textures.has("res://assets/scans/asphalt_02-color.jpg"),"only active asphalt albedo replaced, original source remains archived")
 var contacts=m.world.get_node("ContactShadows")
 var visible_discs:=0
 for disc in contacts.get_children():
  if disc.is_visible_in_tree():visible_discs+=1
 require(contacts.triangles==36 and contacts.get_child_count()==7 and visible_discs<=7,"bounded V13 contact discs")
 var selected:int=m.emergency.selected_triangles
 require(m.emergency.art_loaded and m.emergency.mid_valid and m.emergency.model_triangles==10698 and m.emergency.mid_triangles==5348 and m.emergency.model_surfaces==3,"Nara exact authored close/mid resource budgets")
 require(selected in [10698,5348],"Nara selected rig index list")
 # Nara art adds three textures separately, not to legacy 14 scans, V72
 # hero/terrain maps, or city/fauna additive categories.
 require(m.emergency.medicalwear_loaded and m.emergency.near_meshes.size()==3 and m.emergency.mid_meshes.size()==3,"Nara three isolated resources")
 var nara_maps:Dictionary={}
 for i in range(3):
  var nara_mat:StandardMaterial3D=m.emergency.near_meshes[i].surface_get_material(0)
  require(m.emergency.near_meshes[i].resource_path.begins_with("res://assets/nara/") and nara_mat==m.emergency.mid_meshes[i].surface_get_material(0),"Nara exact near/mid art resource")
  for map:Texture2D in [nara_mat.albedo_texture,nara_mat.normal_texture,nara_mat.roughness_texture]:
   require(map.resource_path.begins_with("res://assets/nara/atlas-medical-") and map.get_width()==1024 and map.get_height()==512 and map.get_image().is_compressed() and map.get_image().has_mipmaps(),"Nara native compressed shared atlas")
   nara_maps[map.resource_path]=map.get_image().get_data_size()
 var nara_bytes:=0
 for bytes in nara_maps.values():nara_bytes+=int(bytes)
 require(nara_maps.size()==3 and nara_bytes==1398176,"Nara independent exact encoded atlas bytes")
 print("Nara separate runtime texture payload:",nara_bytes," bytes; three maps, no additional surfaces")

 var crown=m.north_canopy
 require(is_instance_valid(crown) and crown.twig_triangles==192 and crown.near_triangles==96 and crown.far_triangles==48,"bounded north canopy authored LOD")
 var leaf_selected:int=crown.near_triangles if crown.foliage.mesh==crown.near_mesh else crown.far_triangles
 var van=m.emergency.ambulance
 require(is_instance_valid(van) and van.enabled and van.model_triangles==1110 and van.model_surfaces==9,"V34 original compact ambulance budget")
 require(van.art.far_triangles==838 and van.art.selected_triangles in [1110,838] and van.art.selected_triangles==(838 if van.art.far_active else 1110),"V40 explicit shared eight-segment far wheel mesh")
 var finish=m.bank.branch_host.get_node("BankInteriorFinish")
 require(finish.triangles==172 and finish.surfaces==4,"V36 flush bank surface budget")
 var hall=m.city_hall.municipal_hall
 require(hall.floor_triangles==205 and hall.structure_triangles==546 and hall.surfaces==4 and hall.colliders==23,"V37 exact municipal hall budget")
 var lamps=m.street_lamps
 require(is_instance_valid(lamps) and lamps.triangles==864 and lamps.surfaces==2 and m.world.get_node("OriginalWorldContext").removed_street_lamp_faces==84,"V41 original four lamps replaced by two batched surfaces")
 var station=m.police_station
 var foundation=m.police_foundation
 require(is_instance_valid(station) and station.triangles_near==3354 and station.triangles_far==2578 and station.selected_triangles in [3354,2578] and station.surface_count==9,"V50 original station plus bounded Alba crown")
 require(is_instance_valid(foundation) and foundation.triangles==312 and foundation.surfaces==2 and foundation.collider_count==9,"V44 exact foundation geometry")
 var guard=m.police_officer
 require(is_instance_valid(guard) and guard.officer_art.loaded and guard.officer_art.triangle_levels==[10554,5670,2834,1360] and guard.officer_triangles==1360 and guard.officer_art.surfaces==2,"V45 officer far selected resource budget")
 var rover=m.rover
 require(is_instance_valid(rover) and rover.art.near_triangles==1678 and rover.art.far_triangles==734 and rover.art.selected_triangles==734 and rover.art.surfaces==5,"V48 exact civil rover shared far budget")
 var observatory:Node3D=m.observatory
 require(is_instance_valid(observatory) and observatory.triangles==1168+70 and observatory.surfaces==3 and observatory.collider_count==11,"V51 exact observatory geometry plus V55 70 collector triangles")
 var observer=m.weather_observer
 require(is_instance_valid(observer) and observer.observer_art.loaded and observer.observer_art.triangle_levels==[10554,5670,2834,1360] and observer.observer_triangles==1360 and observer.observer_art.surfaces==2,"V53 Cira exact far selected resource budget")
 require(legacy_visible_triangles==observer.observer_triangles+observatory.triangles+rover.art.selected_triangles+guard.officer_triangles+station.selected_triangles+foundation.triangles+864-172+148+272+751+15+finish.triangles+van.art.selected_triangles+408+34204+104+visible_discs*36+(selected-332)+1000+124+144+772+588+96+48+288+110+288+1268+72+m.city_hall.officer_triangles+220-12+192+leaf_selected+108+108+m.bank.banker_triangles and legacy_visible_surfaces==observer.observer_art.surfaces+observatory.surfaces+rover.art.surfaces+guard.officer_art.surfaces+station.surface_count+foundation.surfaces+2+5+9+4+finish.surfaces+van.model_surfaces+156+6+visible_discs-13+5+9+34+1+1+4+2+3+1+1+m.city_hall.officer_art.surfaces+2+2+1+1+m.bank.banker_art.surfaces,"V17 exact base, V18 stone surface split, four V20 cache meshes two V22 facade batches two V23 entrance batches, V24 crossing layer, V43 horizon 1268 triangle delta, and City Hall desk (72 tris/1 surf) + Elena Solis (selected civic LOD/2 surfs), V29 planter/root net220/2 surfaces, V30 replaces twelve old card triangles with 192 twigs and selected leaf LOD/2 surfaces; V31 Banco de Aurora 216 tris/2 surfaces + Mateo selected civic LOD/2 surfaces; V34 original ambulance and V40 selected wheel LOD separately checked; V35 landmark adds 408 triangles in same surfaces; V36 bank finish 172 triangles / 4 surfaces; V37 hall 751 triangles / 4 surfaces and 15 net clipped context triangles; V38 door 272 triangles / 9 surfaces; V39 clinic door 148 triangles / 5 surfaces; V41 lamps net692 triangles / 2 surfaces; V51 original observatory 1168 triangles + V55 collectors 70 triangles / 3 surfaces; V53 Cira far 1360 triangles / 2 surfaces; grass separate")
 var event_triangles:=0
 var event_surfaces:=0
 var event_visible_nodes:=0
 for event_mesh in m.meteorite.find_children("*","MeshInstance3D",true,false):
  if not event_mesh.is_visible_in_tree():continue
  event_visible_nodes+=1
  for i in range(event_mesh.mesh.get_surface_count()):
   event_surfaces+=1
   var arr:Array=event_mesh.mesh.surface_get_arrays(i)
   var idx=arr[Mesh.ARRAY_INDEX]
   event_triangles+=int((idx.size() if idx!=null and idx.size()>0 else arr[Mesh.ARRAY_VERTEX].size())/3)
 require(m.meteorite.phase=="idle" and event_triangles==96 and event_surfaces==1 and event_visible_nodes==1,"only idle marker contributes geometry; no visible event effect yet")
 var grasses=m.world.get_node("AuroraGrassTufts")
 var grass_instances:=0
 for b in grasses.batches:grass_instances+=b.multimesh.visible_instance_count
 require(grasses.batches.size()==5 and grass_instances>=40 and grass_instances<=140 and grasses.triangle_count==4,"Equilibrado grass bounded instancing cap (not actual on-screen culling)")
 require(m.get_node("LuminaSlice/AuroraClinicArt").triangles==410 and m.emergency.marker_triangles==144,"V12 unchanged clinic and rendezvous geometry")
 print("Close civic facade separately measured ",civic_detail_triangles," triangles / ",civic_detail_surfaces," surfaces; fine hidden at spawn.")
 print("Velarias separately measured ",velaria_triangles," / ",velaria_surfaces,"; harvest ",harvest_triangles," / ",harvest_surfaces)
 print("Horizon vegetation separately measured ",veg_triangles," triangles / ",veg_surfaces," surfaces.")
 print("Transit furniture separately measured ",transit_furniture_triangles," triangles / ",transit_furniture_surfaces," surfaces.")
 print("V71 facade separately measured ",facade_triangles," triangles / ",facade_surfaces," surfaces; roofs ",roof_triangles," / ",roof_surfaces,"; existing sky material cloud texture adds no geometry.")
 print("V70 fauna separately measured ",fauna_triangles," triangles / ",fauna_surfaces," surfaces, including projected contacts.")
 print("V58 legacy MeshInstance geometry ",legacy_visible_triangles," triangles / ",legacy_visible_surfaces," surfaces; complete including plaza ",visible_triangles," / ",visible_surfaces,"; grass cap ",grass_instances*grasses.triangle_count," instanced base triangles; no GPU raster claim")
 var ctx:Node=m.get_node("LuminaSlice/OriginalWorldContext")
 require(ctx.get_child_count()==15,"all original material batches retained")
 var earth=ctx.get_node("Context_earth_1_0")
 var soil:Texture2D=earth.get_active_material(0).albedo_texture
 var soil_img:Image=soil.get_image()
 require(soil.resource_path=="res://assets/terrain/aurora-earth-layers-v15.png" and soil.get_width()==1024 and soil.get_height()==1024 and soil_img.is_compressed() and soil_img.get_mipmap_count()==10 and soil_img.get_data_size()==699064,"one original compressed V15 ground blend, full mips")
 print("Soil encoded image bytes: ",soil_img.get_data_size())
 var soil_mat:StandardMaterial3D=earth.get_active_material(0)
 var orm:Image=soil_mat.roughness_texture.get_image()
 require(orm.is_compressed() and orm.get_width()==128 and orm.get_mipmap_count()==7 and orm.get_data_size()==10936 and soil_mat.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN and soil_mat.metallic==0.0,"roughness only sampled from green")
 print("Soil ORM encoded bytes: ",orm.get_data_size())
 require(earth.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==1233 and earth.mesh.get_surface_count()==1,"earth geometry exact except twenty replaced planter faces and six net triangles from V37 municipal hall ground clip")
 m.weather.apply_phase(0.0)
 var roughness_targets={"asphalt":.90,"plain_asphalt":.90,"marketpaving":.80,"paving":.80,"earth":.95,"concretewall":.85,"woodfloor":.70}
 var checked_keys:=0
 for child in ctx.get_children():
  var mat:StandardMaterial3D=child.get_active_material(0)
  for key in roughness_targets:
   if str(child.name).begins_with("Context_"+key+"_"):
    require(is_equal_approx(mat.roughness,roughness_targets[key]) and is_equal_approx(mat.metallic,0.0),"dry dielectric "+key)
    checked_keys+=1
    if key in ["asphalt","plain_asphalt","marketpaving","paving","earth"]:
     require(mat.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,"anisotropic horizontal surfaces")
  if mat.normal_enabled:
   require(mat.normal_texture!=null and is_equal_approx(mat.normal_scale,.42 if String(child.name).begins_with("Context_asphalt_") else .65),"normal/detail contract")
  if String(child.name).begins_with("Context_pineCard") or String(child.name).begins_with("Context_leafCard"):
   require(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and is_equal_approx(mat.alpha_scissor_threshold,.35),"unchanged foliage scissor")
 require(checked_keys>=5,"at least five original material targets checked")
 require(m.credits==180 and m.receipts==0 and m.gear.is_empty(),"fresh ledger unchanged")
 print("PASS all 14 scan textures VRAM-compressed and fully mipmapped: %d→%d encoded bytes, exact original dimensions/geometry/PBR contracts retained; no GPU/FPS claim" % [V7_SCAN_BYTES,size])
 m.queue_free()
 quit(0)
func inspect(node:Node,inside_plaza:=false,citizen:Node=null,inside_shelter:=false,inside_nursery:=false,inside_hall:=false,inside_fauna:=false,inside_facade:=false,inside_roof:=false,inside_shuttle:=false,inside_veg:=false,inside_civic_detail:=false,inside_velarias:=false,inside_harvest:=false,inside_transit_furniture:=false)->void:
 # Still inspect every material throughout the entire scene. Track exact
 # legacy geometry independently of the two new civilian subtrees.
 if node==plaza:inside_plaza=true
 if node==shelter:inside_shelter=true
 if node==nursery:inside_nursery=true
 if node==travel_hall:inside_hall=true
 if node==fauna:inside_fauna=true
 if node==facade_relief:inside_facade=true
 if node==roof_identity:inside_roof=true
 if node==shuttle:inside_shuttle=true
 if node==horizon_veg:inside_veg=true
 if node==civic_detail:inside_civic_detail=true
 if node==velarias_node:inside_velarias=true
 if node==harvest:inside_harvest=true
 if node==transit_furniture:inside_transit_furniture=true
 if inside_plaza and node in plaza.members:citizen=node
 if node is MeshInstance3D and node.mesh!=null:
  for i in range(node.mesh.get_surface_count()):
   var arr:Array=node.mesh.surface_get_arrays(i)
   var tris:=0
   if not arr.is_empty():
    tris=int((arr[Mesh.ARRAY_INDEX].size() if arr[Mesh.ARRAY_INDEX]!=null and arr[Mesh.ARRAY_INDEX].size()>0 else arr[Mesh.ARRAY_VERTEX].size())/3)
   if node.is_visible_in_tree():
    visible_surfaces+=1
    visible_triangles+=tris
    if inside_plaza:
     require(is_instance_valid(citizen),"V58 no additional visible plaza mesh outside the two citizen bodies")
     var counts:Array=plaza_counts[citizen.name]
     counts[0]+=tris
     counts[1]+=1
    elif inside_shelter:
     shelter_triangles+=tris
     shelter_surfaces+=1
    elif inside_nursery:
     require(node!=nursery.wet_art,"wet nursery must not be counted visible before irrigation")
     nursery_visible_triangles+=tris
     nursery_visible_surfaces+=1
    elif inside_facade:
     facade_triangles+=tris;facade_surfaces+=1
    elif inside_roof:
     roof_triangles+=tris;roof_surfaces+=1
    elif inside_fauna:
     fauna_triangles+=tris;fauna_surfaces+=1
    elif inside_shuttle:
     shuttle_triangles+=tris;shuttle_surfaces+=1
    elif inside_civic_detail:
     civic_detail_triangles+=tris;civic_detail_surfaces+=1
    elif inside_veg:
     veg_triangles+=tris;veg_surfaces+=1
    elif inside_velarias:
     velaria_triangles+=tris;velaria_surfaces+=1
    elif inside_harvest:
     harvest_triangles+=tris;harvest_surfaces+=1
    elif inside_transit_furniture:
     transit_furniture_triangles+=tris;transit_furniture_surfaces+=1
    elif inside_hall:
     hall_triangles+=tris;hall_surfaces+=1
    else:
     legacy_visible_triangles+=tris
     legacy_visible_surfaces+=1
   elif inside_nursery:
    require(node==nursery.wet_art,"only wet nursery variant can be hidden")
    nursery_hidden_triangles+=tris
    nursery_hidden_surfaces+=1
   var mat:Material=node.get_active_material(i)
   if mat is StandardMaterial3D:
    for tex in [mat.albedo_texture,mat.roughness_texture,mat.normal_texture,mat.metallic_texture,mat.ao_texture]:
     if tex!=null and tex.resource_path.begins_with("res://assets/scans/"):textures[tex.resource_path]=tex
 for child in node.get_children():inspect(child,inside_plaza,citizen,inside_shelter,inside_nursery,inside_hall,inside_fauna,inside_facade,inside_roof,inside_shuttle,inside_veg,inside_civic_detail,inside_velarias,inside_harvest,inside_transit_furniture)
