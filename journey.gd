extends Node3D

var ruins:=preload("res://ruins.gd").new()
var hero:=preload("res://character.gd").new()
var cam:=Camera3D.new()
var sun:=DirectionalLight3D.new()
var panel:=PanelContainer.new()
var menu:=VBoxContainer.new()
var hud:=Control.new()
var status:=Label.new()
var marker:=Label.new()
var pad:=preload("res://thumbstick.gd").new()
var fingers:Dictionary={}
var hook_button:Button
var settings:=ConfigFile.new()
var phase:="title"
var checkpoint:=0
var stick_id:=-1
var stick:=Vector2.ZERO
var stick_origin:=Vector2.ZERO
var candidate:=-1
var sound:=AudioStreamPlayer.new()
var ambience:=AudioStreamPlayer.new()
var music:=AudioStreamPlayer.new()
var bursts:=preload("res://bursts.gd").new()
var attached:=-1
var shake:=0.0
var slow:=0.0
var departure_pending:=true
var clock:=0.0
var previous_x:=-5.0
var feedback:=true
var tension:=AudioStreamPlayer.new()
var camera_initialized:=false
var zones:=[Vector3(-4,3.2,7.6),Vector3(-1.5,4.0,11),Vector3(-3.2,3.5,7.8),Vector3(-.5,4.6,12.5),Vector3(-5,3.2,7.4)]
const SPAWNS:=[Vector3(-5,.12,0),Vector3(21,-.20,-1),Vector3(50,-4.65,1)]

func _ready():
	settings.load("user://sundering.cfg")
	add_child(ruins)
	ruins.build()
	add_child(bursts)
	ruins.impact.connect(impact)
	feedback=settings.get_value("options","haptics",true)
	add_child(hero)
	add_child(cam)
	cam.current=true
	cam.fov=61
	cam.keep_aspect=Camera3D.KEEP_WIDTH
	cam.near=.13
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky:=ShaderMaterial.new()
	sky.shader=preload("res://horizon.gdshader")
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#c0d0ce")
	env.ambient_light_energy=.50
	env.fog_enabled=true
	env.fog_light_color=Color("#8b9e9b")
	env.fog_density=.008
	env.fog_sky_affect=.18
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	add_child(sun)
	sun.rotation_degrees=Vector3(-36,-52,0)
	sun.light_color=Color("#ffe3ba")
	sun.light_energy=.98
	sun.directional_shadow_max_distance=47
	sun.shadow_enabled=settings.get_value("options","shadows",true)
	for player in [sound,ambience,music,tension]: add_child(player)
	tension.stream=preload("res://danger.gd").drums()
	tension.volume_db=-42
	tension.play()
	ambience.stream=preload("res://art/wind.ogg")
	music.stream=preload("res://art/score.ogg")
	for player in [ambience,music]:
		player.stream.loop=true
		player.play()
	volume(settings.get_value("options","audio",true))
	make_ui()
	hero.position=SPAWNS[0]
	camera_step(1)
	title()

func impact(at:Vector3):
	bursts.burst(at)
	cue(preload("res://art/fracture.ogg"))
	shake=maxf(shake,.24 if at.distance_to(hero.position)<12 else .10)
	if feedback and OS.has_feature("android"): Input.vibrate_handheld(32)

func write_setting(section:String,key:String,value:Variant):
	settings.set_value(section,key,value)
	settings.save("user://sundering.cfg")

func volume(on:bool):
	AudioServer.set_bus_mute(0,not on)

func cue(stream:AudioStream):
	sound.stream=stream
	sound.play()

func style(bg:Color)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=Color("#af9160")
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left=18
	s.content_margin_right=18
	s.content_margin_top=7
	s.content_margin_bottom=7
	return s

func button(label:String,action:Callable,parent:Control)->Button:
	var b:=Button.new()
	b.text=label
	b.custom_minimum_size.y=56 if parent!=menu else 48
	b.toggle_mode=true
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal",style(Color("#192422e8")))
	b.add_theme_stylebox_override("hover",style(Color("#344039")))
	b.add_theme_stylebox_override("pressed",style(Color("#66583c")))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func make_ui():
	var canvas:=CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	status.offset_left=18
	status.offset_right=-90
	status.offset_top=20
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_constant_override("outline_size",5)
	hud.add_child(marker)
	marker.text="◇"
	marker.modulate=Color("#ffe4a0")
	marker.add_theme_font_size_override("font_size",30)
	marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var actions:=VBoxContainer.new()
	actions.add_theme_constant_override("separation",10)
	hud.add_child(actions)
	actions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	actions.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	actions.grow_vertical=Control.GROW_DIRECTION_BEGIN
	actions.offset_left=-158
	actions.offset_right=-18
	actions.offset_top=-218
	actions.offset_bottom=-24
	button("JUMP",func():hero.jump_request=true,actions)
	hook_button=button("HOOK",hook,actions)
	button("LET GO",let_go,actions)
	var pause_button:=button("Ⅱ",pause_game,hud)
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_button.position+=Vector2(-65,15)
	canvas.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal=Control.GROW_DIRECTION_BOTH
	panel.grow_vertical=Control.GROW_DIRECTION_BOTH
	panel.offset_left=-220
	panel.offset_right=220
	panel.custom_minimum_size.x=0
	panel.add_theme_stylebox_override("panel",style(Color("#15201eeb")))
	panel.add_child(menu)
	menu.add_theme_constant_override("separation",9)

func menu_page(kicker:String,heading:String):
	tension.volume_db=-42
	slow=0
	Engine.time_scale=1
	clear_touch()
	for c in menu.get_children():
		menu.remove_child(c)
		c.queue_free()
	hud.hide()
	panel.show()
	var k:=Label.new()
	k.text=kicker
	k.modulate=Color("#dbbc80")
	menu.add_child(k)
	var h:=Label.new()
	h.text=heading
	h.add_theme_font_size_override("font_size",35)
	h.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu.add_child(h)

func title():
	phase="title"
	menu_page("THE SUNDERING     /     CHAPTER I","LAST CHANCE")
	if settings.has_section_key("journey","checkpoint"):
		button("Continue",func():begin(int(settings.get_value("journey","checkpoint"))),menu)
	button("New journey",func():begin(0),menu)
	button("Settings",options,menu)

func begin(id:int):
	checkpoint=clampi(id,0,2)
	write_setting("journey","checkpoint",checkpoint)
	respawn()
	resume()

func respawn():
	ruins.reset_bridge()
	hero.release()
	attached=-1
	hero.ledge=null
	hero.grip_lock=0
	hero.was_grounded=false
	hero.stagger=0
	hero.roll_time=0
	hero.climb_time=0
	slow=0
	shake=0
	Engine.time_scale=1
	departure_pending=true
	previous_x=SPAWNS[checkpoint].x
	hero.position=SPAWNS[checkpoint]
	hero.velocity=Vector3.ZERO
	hero.jump_request=false
	camera_initialized=false
	camera_step(1)

func resume():
	phase="play"
	panel.hide()
	hud.show()

func pause_game():
	if phase!="play": return
	phase="pause"
	Engine.time_scale=1
	menu_page("CHAPTER I","Paused")
	button("Resume",resume,menu)
	button("Return to checkpoint",func():respawn();resume(),menu)
	button("Settings",options,menu)
	button("Main menu",title,menu)

func options():
	menu_page("PREFERENCES","Settings")
	button("Shadows   "+("On" if sun.shadow_enabled else "Off"),func():
		sun.shadow_enabled=not sun.shadow_enabled
		write_setting("options","shadows",sun.shadow_enabled)
		options(),menu)
	button("Sound   "+("Off" if AudioServer.is_bus_mute(0) else "On"),func():
		var on:=AudioServer.is_bus_mute(0)
		volume(on)
		write_setting("options","audio",on)
		options(),menu)
	button("Vibration   "+("On" if feedback else "Off"),func():
		feedback=not feedback
		write_setting("options","haptics",feedback)
		options(),menu)
	button("Back",func():
		if phase=="pause":
			phase="play"
			pause_game()
		else: title(),menu)

func let_go():
	if phase=="play": hero.release()

func hook():
	if phase!="play": return
	if candidate>=0:
		attached=candidate
		ruins.used(attached)
		hero.attach(ruins.rings[attached])
		bursts.burst(hero.target,true)
		cue(preload("res://art/latch.ogg"))
	elif hero.tether: hero.release()

func clear_touch():
	for b in fingers.values():
		if is_instance_valid(b): b.set_pressed_no_signal(false)
	fingers.clear()
	stick_id=-1
	stick=Vector2.ZERO
	pad.show_input(Vector2.ZERO,stick,false)

func _notification(what:int):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		clear_touch()
		if phase=="play": pause_game()

func _input(e:InputEvent):
	if e is InputEventMouse or e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		if e.pressed and not e.canceled:
			var surface:Control=hud if phase=="play" else menu
			for child in surface.find_children("*","Button",true,false):
				var b:=child as Button
				if b.disabled or not b.is_visible_in_tree() or not b.get_global_rect().has_point(e.position): continue
				if fingers.values().has(b): return
				fingers[e.index]=b
				b.set_pressed_no_signal(true)
				if surface==hud: b.pressed.emit()
				return
			var bounds:=get_viewport().get_visible_rect().size
			if phase=="play" and stick_id<0 and e.position.x<bounds.x*.52 and e.position.y>=bounds.y*.43:
				stick_id=e.index
				stick_origin=e.position
				pad.show_input(stick_origin,Vector2.ZERO,true)
		else:
			if fingers.has(e.index):
				var b:Button=fingers[e.index]
				fingers.erase(e.index)
				if is_instance_valid(b):
					b.set_pressed_no_signal(false)
					if not e.canceled and menu.is_ancestor_of(b) and b.get_global_rect().has_point(e.position): b.pressed.emit()
			if e.index==stick_id:
				stick_id=-1
				stick=Vector2.ZERO
				pad.show_input(Vector2.ZERO,stick,false)
	elif e is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if e.index==stick_id:
			var travel:Vector2=(e.position-stick_origin)/pad.RADIUS
			stick=travel.normalized()*clampf((travel.length()-.12)/.88,0,1)
			pad.show_input(stick_origin,stick,true)

func camera_step(dt:float):
	var p:=hero.position
	var offset:Vector3=zones[0]
	for i in 4:
		var limit:float=[6,19,27,49][i]
		offset=offset.lerp(zones[i+1],smoothstep(limit-2,limit+2,p.x))
	var focus:=p+Vector3(1.35,1.65,0)
	var attention:=p+Vector3(3,2,0)
	if hero.tether: attention=hero.target
	if candidate>=0 and candidate<ruins.rings.size():
		attention=ruins.rings[candidate]
	focus=focus.lerp(attention,.35)
	var wide:=smoothstep(43,49,p.x)*(1-smoothstep(59,65,p.x))
	var close:=smoothstep(62,68,p.x)*(1-smoothstep(71,75,p.x))
	offset+=Vector3(8*wide,2*wide,4*wide)
	offset=offset.lerp(Vector3(-6,2.5,6.5),close)
	offset.z=maxf(offset.z,absf(attention.x-p.x)*1.05)
	var desired:=p+offset
	var query:=PhysicsRayQueryParameters3D.create(focus,desired)
	query.exclude=[hero.get_rid()]
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty(): desired=hit.position+hit.normal*.26
	cam.position=cam.position.lerp(desired,1-exp(-6*dt)) if camera_initialized else desired
	cam.fov=lerpf(cam.fov,55.0 if slow>0 else 61.0,1-exp(-7*dt))
	cam.look_at(focus+Vector3(sin(clock*81),cos(clock*72),0)*shake*.5)
	if candidate>=0:
		var local:=cam.to_local(ruins.rings[candidate])
		if local.z<-.1:
			var fit:=rad_to_deg(2*atan(absf(local.x)/(-local.z*.86)))
			cam.fov=maxf(cam.fov,minf(92,fit))
	camera_initialized=true

func _physics_process(dt:float):
	if phase!="play": return
	hero.direction=stick
	clock+=dt
	shake=move_toward(shake,0,dt*.8)
	slow=maxf(0,slow-dt)
	Engine.time_scale=.66 if slow>0 else 1.0
	if hero.direction.length()>.08 or hero.jump_request or hero.tether: departure_pending=false
	ruins.collapse(hero.position,hero.is_on_floor() and not departure_pending,dt)
	if hero.tether and attached>=0:
		hero.target=ruins.rings[attached]
		if ruins.strain[attached]>=1.75: hero.release()
	hero.advance(dt)
	for h in ruins.hazards:
		if h[2]>0 and h[0].position.distance_to(hero.chest())<1.18 and hero.stagger<=0:
			hero.velocity.z+=3.4 if hero.position.z>=h[0].position.z else -3.4
			hero.stagger=.48
			impact(hero.chest())
	var x:=hero.position.x
	candidate=-1
	var best:=-INF
	for i in ruins.rings.size():
		var p:=ruins.rings[i]
		var v:=p-hero.chest()
		if ruins.strain[i]>=1.75 or v.length()>13 or (hero.tether and i==attached): continue
		var aim:=Vector3(hero.direction.x,0,hero.direction.y)
		if aim.length()<.2: aim=Vector3.RIGHT
		var score:=v.normalized().dot(aim)-v.length()*.027
		if hero.tether and v.dot(aim)<0: continue
		if score>best:
			best=score
			candidate=i
	if (previous_x<8 and x>=8) or (previous_x<68 and x>=68): slow=.20
	previous_x=x
	var danger:=hero.tether or (x>1 and x<72)
	tension.volume_db=move_toward(tension.volume_db,-4 if danger else -42,dt*30)
	music.volume_db=move_toward(music.volume_db,2.0 if danger else -8.0,dt*9)
	music.pitch_scale=move_toward(music.pitch_scale,1.12 if danger else .96,dt*.35)
	ambience.volume_db=clampf(-9-hero.velocity.y*.65,-12,3)
	if hero.is_on_floor():
		var next:=2 if x>=48 else (1 if x>=20 else 0)
		if next>checkpoint:
			checkpoint=next
			write_setting("journey","checkpoint",checkpoint)
	if hero.position.y < -13: respawn()
	camera_step(dt)
	status.text=["THE WEST CAUSEWAY","THE BROKEN SPAN","THE FALLING GALLERY"][checkpoint]
	if x<8: status.text+="\nRun to the edge · Jump, then hook the brass ring"
	elif hero.tether: status.text+="\nSteer to swing · Hook to transfer · Let go to launch"
	if is_instance_valid(hero.ledge): status.text="HOLDING THE LEDGE · Jump to climb"
	elif x>64 and x<71: status.text="LAST SPAN · Jump the breach"
	elif x>=19 and x<28: status.text="STONE IS GIVING WAY · Run and jump"
	elif hero.tether and ruins.strain[attached]>1: status.text="ANCHOR BREAKING · Transfer or release"
	hook_button.text="TRANSFER" if hero.tether and candidate>=0 else "HOOK"
	marker.visible=candidate>=0
	if candidate>=0:
		var p:=ruins.rings[candidate]
		marker.visible=not cam.is_position_behind(p)
		var screen_point:=cam.unproject_position(p)
		var bounds:=get_viewport().get_visible_rect().size
		marker.position=Vector2(clampf(screen_point.x-12,12,bounds.x-36),clampf(screen_point.y-22,100,bounds.y-235))
	if x>75 and hero.is_on_floor():
		Engine.time_scale=1
		phase="end"
		menu_page("THE EASTERN SANCTUARY","Passage cleared")
		button("Play again",func():begin(0),menu)
		button("Main menu",title,menu)

func _exit_tree():
	Engine.time_scale=1
	for player in [sound,ambience,music,tension]: player.stop()
