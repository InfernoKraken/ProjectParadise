extends RefCounted

const View := preload("res://world/terrain_camera_view.gd")

# Cache artwork geometry and bounds, but project sort anchors with the same
# current camera calculation as moving actors. Translating a cached screen Y can
# round an exact depth tie to either side of an actor as the camera pans.
# The draw callback returns the world-space sort anchor used for its root.
# Rendering/culling never disables gameplay or collision.
static func update(entry:Dictionary,camera:Camera3D,enabled:bool,geometry_key:Array,screen_origin:Vector2,pixels_per_unit:float,draw:Callable)->bool:
	var root:Node2D=entry.sort_root
	if not enabled:
		root.visible=false
		return false
	var visual:Sprite2D=root.get_node("Visual")
	var overhang:=maxf(float(entry.get("static_overhang",0)),float(entry.get("light_strength",0)) if entry.get("light_source",false) else 0.0)
	var key:Array=geometry_key+[entry.get("placement",entry.get("position")),entry.get("visual_center"),entry.get("height"),entry.get("size"),entry.get("wall_size"),entry.get("sort_offset_y",0),entry.get("wall_scale_x",1),visual.texture,visual.region_rect,root.rotation,root.scale,overhang,visual.offset,visual.centered,visual.region_enabled,visual.flip_h,visual.flip_v]
	if entry.get("projection_key",[])!=key:
		var sort_world: Vector3 = draw.call()
		var box:Rect2=root.transform*visual.transform*visual.get_rect()
		box=box.grow(overhang*pixels_per_unit)
		entry["projection_key"]=key
		entry["projection_sort_world"]=sort_world
		entry["projection_bounds"]=Rect2(box.position-screen_origin,box.size)
		entry["projection_rebuilds"]=int(entry.get("projection_rebuilds",0))+1
	var viewport:=Rect2(Vector2.ZERO,camera.get_viewport().get_visible_rect().size).grow(View.PRELOAD_MARGIN_PIXELS)
	return pan(entry,camera,viewport,screen_origin)


static func pan(entry: Dictionary, camera: Camera3D, viewport: Rect2, screen_origin: Vector2) -> bool:
	var root: Node2D = entry.sort_root
	var bounds: Rect2 = entry.projection_bounds
	bounds.position += screen_origin
	var visible := viewport.intersects(bounds, true)
	if root.visible != visible:
		root.visible = visible
	if root.visible:
		var position:=camera.unproject_position(entry.projection_sort_world)
		if root.position!=position:root.position=position
	return root.visible
