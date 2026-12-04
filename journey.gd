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
var gesture:="idle"
var touch_started:=0
var last_touch:=Vector2.ZERO
var swipe_up:=0.0
var jump_rearm:=true
var carry_until:=0
var last_run:=1.0
var release_at:=0
var pause_button:Button
var fingers:Dictionary={}
var settings:=ConfigFile.new()
var phase:="title"
var checkpoint:=0
var stage_id:=0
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
var last_grounded:=false
var last_tether:=false
var last_double_jump:=false
var shot_blend:=0.0
var zones:=[Vector3(-5,3.5,9),Vector3(-2,5,14),Vector3(-4,3.8,10),Vector3(2,6,15),Vector3(-5,4,10)]
const SPAWNS:=[Vector3(-5,.12,0),Vector3(21,-.20,0),Vector3(50,-4.65,0)]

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
	env.ambient_light_color=Color("#d5e6ff")
	env.ambient_light_energy=.50
	env.fog_enabled=true
	env.fog_light_color=Color("#a0bed0")
	env.fog_density=.005
	env.fog_sky_affect=.18
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	add_child(sun)
	sun.rotation_degrees=Vector3(-36,-52,0)
	sun.light_color=Color("#ffe3ba")
	sun.light_energy=1.15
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
	pause_button=button("Ⅱ",pause_game,hud)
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
	menu_page("THE SUNDERING / BUILD 2.0.0","LAST CHANCE")
	if settings.has_section_key("journey","checkpoint"):
		button("Continue",func():begin(int(settings.get_value("journey","checkpoint"))),menu)
	button("Stage 1 · Training",func():begin(0),menu)
	button("Stage 2 · Collapse",func():begin(1),menu)
	button("Stage 3 · Temple turn",func():begin(2),menu)
	button("Settings",options,menu)

func begin(id:int):
	stage_id=clampi(id,0,2)
	checkpoint=stage_id
	remove_child(ruins)
	ruins.queue_free()
	ruins=preload("res://ruins.gd").new()
	add_child(ruins)
	ruins.build(stage_id)
	ruins.impact.connect(impact)
	candidate=-1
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
	previous_x=SPAWNS[0].x
	hero.position=SPAWNS[0]
	hero.velocity=Vector3.ZERO
	hero.jump_request=false
	hero.jumps_used=0
	hero.double_jump_used=false
	hero.swing_exit=false
	hero.orbit=false
	hero.turned=false
	hero.turn_course=stage_id==2
	hero.jump_buffer=0
	hero.coyote=0
	hero.jump_pose=0
	hero.release_pose=0
	clear_touch()
	last_run=1.0
	camera_initialized=false
	shot_blend=0
	last_grounded=false
	last_tether=false
	last_double_jump=false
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
	if candidate>=0 and hero.can_grapple():
		attached=candidate
		ruins.used(attached)
		hero.attach(ruins.rings[attached])
		if stage_id==2 and not hero.turned:
			var radial:=hero.position-hero.target
			hero.orbit_radius=maxf(1.5,Vector2(radial.x,radial.z).length())
			hero.orbit_height=hero.position.y
			hero.orbit_angle=atan2(radial.z,radial.x)
			hero.orbit=true
		bursts.burst(hero.target,true)
		cue(preload("res://art/latch.ogg"))
	elif hero.tether: hero.release()

func clear_touch():
	for b in fingers.values():
		if is_instance_valid(b): b.set_pressed_no_signal(false)
	fingers.clear()
	stick_id=-1
	stick=Vector2.ZERO
	gesture="idle"
	carry_until=0
	swipe_up=0
	jump_rearm=true
	release_at=0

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
				fingers[e.index]=b
				b.set_pressed_no_signal(true)
				return
			if phase=="play" and stick_id<0:
				stick_id=e.index
				stick_origin=e.position
				last_touch=e.position
				swipe_up=0
				jump_rearm=true
				touch_started=Time.get_ticks_msec()
				gesture="pending"
				release_at=0
		else:
			if fingers.has(e.index):
				var b:Button=fingers[e.index]
				fingers.erase(e.index)
				if is_instance_valid(b):
					b.set_pressed_no_signal(false)
					if not e.canceled and b.get_global_rect().has_point(e.position): b.pressed.emit()
			if e.index==stick_id:
				if hero.tether:
					let_go()
				stick_id=-1
				if e.canceled:
					stick=Vector2.ZERO
					carry_until=0
				else:
					carry_until=Time.get_ticks_msec()+220
				gesture="idle"
	elif e is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if phase!="play" or e.index!=stick_id: return
		var travel:Vector2=e.position-stick_origin
		var step:Vector2=e.position-last_touch
		last_touch=e.position
		if gesture=="pending" and travel.length()>7: gesture="move"
		if absf(step.x)>2.0 and absf(step.x)>=absf(step.y)*.65:
			last_run=signf(step.x)
			stick.x=last_run*clampf(absf(travel.x)/28.0,.65,1.0)
		if step.y>3:
			swipe_up=0
			jump_rearm=true
		elif step.y<0:
			swipe_up+=-step.y
		if jump_rearm and swipe_up>=23 and not hero.tether:
			hero.jump_request=true
			jump_rearm=false
			swipe_up=0
			gesture="jump"
			if absf(stick.x)<.2: stick.x=last_run
		elif hero.tether:
			stick=Vector2(travel.x,travel.y).limit_length(36)/36.0
		elif gesture=="move" and travel.y>18 and absf(travel.y)>absf(travel.x)*1.5:
			last_run=-1
			stick.x=-1
		stick.y=0 if not hero.tether else stick.y


func camera_step(dt:float):
	var p:=hero.position
	var offset:Vector3=zones[0]
	for i in 4:
		var limit:float=[6,19,27,49][i]
		offset=offset.lerp(zones[i+1],smoothstep(limit-2,limit+2,p.x))
	if stage_id==2:
		offset=Vector3(-4,4,9)
		if hero.orbit: offset=Vector3(-3,7,15)
		if hero.turned: offset=Vector3(0,4.5,8.5)
	var focus:=p+ (Vector3(0,1.65,-2) if hero.turned else Vector3(1.35,1.65,0))
	var attention:=p+(Vector3(0,2,-3) if hero.turned else Vector3(3,2,0))
	if hero.tether: attention=hero.target
	if hero.orbit: attention=Vector3(13,1,-9)
	if not hero.orbit and candidate>=0 and candidate<ruins.rings.size():
		attention=ruins.rings[candidate]
	focus=focus.lerp(attention,.35)
	var wide:=smoothstep(43,49,p.x)*(1-smoothstep(59,65,p.x))
	var close:=smoothstep(62,68,p.x)*(1-smoothstep(71,75,p.x))
	offset+=Vector3(8*wide,2*wide,4*wide)
	offset=offset.lerp(Vector3(-6,2.5,6.5),close)
	if not hero.turned: offset.z=maxf(offset.z,absf(attention.x-p.x)*1.05)
	if hero.tether and not hero.orbit:
		offset=offset.lerp(Vector3(-3,5,13),.7)
	elif hero.swing_exit:
		offset=offset.lerp(Vector3(-3.2,3.5,8.2),.72)
	shot_blend=move_toward(shot_blend,1.0 if hero.tether or hero.swing_exit else 0.0,dt*2.5)
	if not hero.turned and not hero.orbit:
		offset=Vector3(-3.5,2.7,6.8).lerp(Vector3(-2.8,4.8,10.8),shot_blend)
		focus=p.lerp(attention,.40*shot_blend)+Vector3(1.0,1.1,0)
	var desired:=p+offset
	var query:=PhysicsRayQueryParameters3D.create(focus,desired)
	query.exclude=[hero.get_rid()]
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty(): desired=hit.position+hit.normal*.26
	cam.position=cam.position.lerp(desired,1-exp(-6*dt)) if camera_initialized else desired
	var speed_fov:=clampf(hero.velocity.length()/18.0,0.0,1.0)
	var cinematic_fov:=lerpf(58.0,70.0,shot_blend)
	cinematic_fov+=speed_fov*4.5
	cam.fov=lerpf(cam.fov,cinematic_fov,1-exp(-4*dt))
	var look:=focus+Vector3(sin(clock*81),cos(clock*72),0)*shake*.5
	if camera_initialized and cam.position.distance_to(look)>.2:
		var goal:=cam.global_transform.looking_at(look,Vector3.UP)
		cam.global_basis=cam.global_basis.slerp(goal.basis,1-exp(-8*dt))
	elif cam.position.distance_to(look)>.2: cam.look_at(look)
	if candidate>=0:
		var local:=cam.to_local(ruins.rings[candidate])
		if local.z<-.1:
			var fit:=rad_to_deg(2*atan(absf(local.x)/(-local.z*.86)))
			cam.fov=maxf(cam.fov,minf(92,fit))
	camera_initialized=true

func _physics_process(dt:float):
	if phase!="play": return
	if release_at>0 and Time.get_ticks_msec()>=release_at:
		release_at=0
		let_go()
	if stick_id>=0 and gesture=="pending" and Time.get_ticks_msec()-touch_started>=230 and candidate>=0:
		hook()
		gesture="hook" if hero.tether else "move"
	if stick_id<0 and Time.get_ticks_msec()>=carry_until:
		stick=stick.move_toward(Vector2.ZERO,dt*9)
	hero.direction=stick
	clock+=dt
	shake=move_toward(shake,0,dt*.8)
	slow=maxf(0,slow-dt)
	Engine.time_scale=.88 if slow>0 else 1.0
	if hero.direction.length()>.08 or hero.jump_request or hero.tether: departure_pending=false
	ruins.collapse(hero.position,hero.is_on_floor() and not departure_pending,dt)
	if hero.tether and attached>=0:
		hero.target=ruins.rings[attached]
		if ruins.strain[attached]>=1.75: hero.release()
	var before_y:float=hero.velocity.y
	hero.advance(dt)
	if hero.is_on_floor() and not last_grounded and before_y < -3.0:
		bursts.burst(hero.position)
		shake=maxf(shake,.09 if before_y > -8.0 else .18)
		if before_y < -8.0: slow=.08
	if last_tether and not hero.tether:
		bursts.burst(hero.chest(),true)
		shake=maxf(shake,.13)
		slow=.12
	if hero.double_jump_used and not last_double_jump:
		bursts.burst(hero.chest(),true)
		shake=maxf(shake,.08)
	last_grounded=hero.is_on_floor()
	last_tether=hero.tether
	last_double_jump=hero.double_jump_used
	for h in ruins.hazards:
		if h[2]>0 and h[0].position.distance_to(hero.chest())<1.18 and hero.stagger<=0:
			hero.velocity.x-=2.5
			hero.stagger=.48
			impact(hero.chest())
	var x:=hero.position.x
	candidate=-1
	var best:=-INF
	for i in ruins.rings.size():
		var p:=ruins.rings[i]
		var v:=p-hero.chest()
		if (stage_id==2 and hero.turned) or ruins.strain[i]>=1.75 or v.length()>(10.5 if stage_id==2 else 14.0) or (hero.tether and i==attached): continue
		if not hero.can_grapple(): continue
		var aim:=Vector3(hero.direction.x,0,hero.direction.y)
		if aim.length()<.2: aim=Vector3.RIGHT
		var score:=v.normalized().dot(aim)-v.length()*.045
		if stage_id!=2 and v.dot(aim)<-1.0: continue
		if score>best:
			best=score
			candidate=i
	ruins.highlight_anchor(candidate,hero.can_grapple(),attached)
	if (previous_x<8 and x>=8) or (previous_x<68 and x>=68): slow=.20
	previous_x=x
	var danger:=hero.tether or (x>1 and x<72)
	tension.volume_db=move_toward(tension.volume_db,-4 if danger else -42,dt*30)
	music.volume_db=move_toward(music.volume_db,2.0 if danger else -8.0,dt*9)
	music.pitch_scale=move_toward(music.pitch_scale,1.12 if danger else .96,dt*.35)
	ambience.volume_db=clampf(-9-hero.velocity.y*.65,-12,3)
	
	if hero.position.y < -13: respawn()
	camera_step(dt)
	status.text=["STAGE 1 · TRAINING","STAGE 2 · COLLAPSE","STAGE 3 · CIRCULAR TURN"][stage_id]+" · 2.0.1"
	if stage_id==2 and hero.orbit:
		var tangent:=Vector3(sin(hero.orbit_angle),0,-cos(hero.orbit_angle))
		var toward:=Vector3(13,hero.position.y,-9)-hero.position
		status.text+="\nRELEASE NOW" if tangent.dot(toward.normalized())>.92 else "\nHold · wait for the bridge"
	elif stage_id==2 and hero.turned: status.text+="\nFollow the new path"
	elif hero.double_jump_used and not hero.tether: status.text+="\nTouch a glowing anchor to grapple"
	elif x<8: status.text+="\nDrag to run · Swipe up twice, then touch to hook"
	elif hero.tether: status.text+="\nDrag to swing · Lift to release"
	if is_instance_valid(hero.ledge): status.text="HOLDING THE LEDGE · Jump to climb"
	elif stage_id==0 and x>56: status.text="FINAL TERRACE · Keep moving"
	elif stage_id==1 and ((x>=20 and x<25) or (x>=41 and x<46)): status.text="STONE IS GIVING WAY · Run and jump"
	elif hero.tether and ruins.strain[attached]>1: status.text="ANCHOR BREAKING · Transfer or release"
	marker.visible=candidate>=0
	if candidate>=0:
		var p:=ruins.rings[candidate]
		marker.visible=not cam.is_position_behind(p)
		var screen_point:=cam.unproject_position(p)
		var bounds:=get_viewport().get_visible_rect().size
		marker.position=Vector2(clampf(screen_point.x-12,12,bounds.x-36),clampf(screen_point.y-22,100,bounds.y-45))
	if hero.is_on_floor() and ((stage_id<2 and x>(69 if stage_id==0 else 55)) or (stage_id==2 and hero.turned and hero.position.z< -21)):
		Engine.time_scale=1
		phase="end"
		menu_page("THE EASTERN SANCTUARY","Passage cleared")
		if stage_id<2: button("Next stage",func():begin(stage_id+1),menu)
		button("Play again",func():begin(stage_id),menu)
		button("Main menu",title,menu)

func _exit_tree():
	Engine.time_scale=1
	for player in [sound,ambience,music,tension]: player.stop()
