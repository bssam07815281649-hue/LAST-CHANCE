extends CharacterBody3D

var target:=Vector3.ZERO
var tether:=false
var length:=0.0
var direction:=Vector2.ZERO
var jump_request:=false
var jumps_used:=0
var swing_exit:=false
var turn_course:=false
var turned:=false
var orbit:=false
var orbit_angle:=0.0
var orbit_radius:=5.0
var orbit_height:=0.0
const RUN_SPEED:=8.5
const GRAVITY:=27.0
const FIRST_JUMP:=9.4
const SECOND_JUMP:=7.8
const SWING_SPEED:=17.0
const AIR_CONTROL:=8.0
var jump_buffer:=0.0
var coyote:=0.0
var avatar:Node3D
var skeleton:Skeleton3D
var hand:BoneAttachment3D
var anim:AnimationPlayer
var line:=MeshInstance3D.new()
var rope_segments:Array[MeshInstance3D]=[]
var landing:=0.0
var flight:=0.0
var ledge:Node3D
var grip:=Vector3.ZERO
var climb_time:=0.0
var roll_time:=0.0
var stagger:=0.0
var grip_lock:=0.0
var was_grounded:=false
var jump_pose:=0.0
var release_pose:=0.0
var grapple_pose:=0.0
var slam_pose:=0.0
var double_jump_used:=false
var swing_time:=0.0
var release_time:=0.0

func _ready():
	var c:=CollisionShape3D.new()
	var cap:=CapsuleShape3D.new()
	cap.radius=.32
	cap.height=1.65
	c.shape=cap
	c.position.y=.83
	add_child(c)
	avatar=preload("res://art/Rogue_Hooded.glb").instantiate()
	add_child(avatar)
	anim=avatar.find_children("*","AnimationPlayer",true,false)[0]
	skeleton=avatar.find_children("*","Skeleton3D",true,false)[0]
	hand=BoneAttachment3D.new()
	skeleton.add_child(hand)
	hand.bone_name="hand.r"
	for node in avatar.find_children("*","MeshInstance3D",true,false):
		if "Knife" in node.name or "Crossbow" in node.name or "Throwable" in node.name: node.hide()
	for name_ in ["Idle","Walking_A","Running_A","Jump_Idle"]:
		anim.get_animation(name_).loop_mode=Animation.LOOP_LINEAR
	var wire:=CylinderMesh.new()
	wire.top_radius=.039
	wire.bottom_radius=.039
	wire.height=1
	wire.radial_segments=6
	line.mesh=wire
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color("#df9f41")
	mat.metallic=.35
	line.material_override=mat
	add_child(line)
	line.top_level=true
	line.hide()
	rope_segments.append(line)
	for i in 7:
		var segment:=MeshInstance3D.new()
		segment.mesh=wire
		segment.material_override=mat
		segment.top_level=true
		add_child(segment)
		segment.hide()
		rope_segments.append(segment)

func chest()->Vector3:
	return global_position+Vector3.UP*1.15

func attach(p:Vector3):
	ledge=null
	target=p
	length=maxf(2.0,chest().distance_to(p))
	velocity.y=maxf(velocity.y,0.0)
	var radial:Vector3=(chest()-target).normalized()
	velocity=velocity.slide(radial)
	if not turn_course: velocity.z=0
	tether=true
	swing_exit=false
	grapple_pose=.42
	swing_time=0.0
	flight=.10
	for segment in rope_segments: segment.show()

func release():
	if orbit:
		velocity=Vector3(sin(orbit_angle),0,-cos(orbit_angle))*orbit_radius*1.65
		velocity.y=4.0
		orbit=false
	if tether:
		var radial:Vector3=(chest()-target).normalized()
		var tangent:=velocity.slide(radial)
		if tangent.length()<.2: tangent=Vector3.RIGHT.slide(radial)
		if tangent.length()>.01:
			var flat_tangent:=Vector3(tangent.x,0,tangent.z)
			if flat_tangent.length()<.2: flat_tangent=Vector3.RIGHT if not turned else Vector3.FORWARD
			var launch_speed:=clampf(tangent.length()*.52,5.5,9.0)
			velocity=flat_tangent.normalized()*launch_speed
			velocity.y=clampf(tangent.y*.08-1.0,-2.0,1.2)
		swing_exit=true
		release_time=.42
		release_pose=.38
	tether=false
	for segment in rope_segments: segment.hide()

func can_grapple()->bool:
	return not tether and not is_on_floor() and double_jump_used

func advance(dt:float):
	var drive:=Vector3(direction.x,0,0)
	if turned and not tether: drive=Vector3(0,0,-direction.x)
	grip_lock=maxf(0,grip_lock-dt)
	if is_instance_valid(ledge):
		var edge:=ledge.to_global(grip)
		if direction.x<-.4 or ledge.global_basis.y.y<.72:
			ledge=null
			grip_lock=.3
		elif jump_request:
			ledge=null
			jump_request=false
			velocity=Vector3(0,7.7,-3.8) if turned else Vector3(3.8,7.7,0)
			jumps_used=1
			climb_time=.32
			grip_lock=.4
		else:
			global_position=edge-(Vector3(0,1.23,-.39) if turned else Vector3(.39,1.23,0))
			velocity=Vector3.ZERO
			if anim.current_animation!="Spellcast_Raise": anim.play("Spellcast_Raise",.1)
			return
	var grounded:=is_on_floor()
	if grounded:
		double_jump_used=false
		if turn_course and position.z<=-6.2 and absf(position.x-13)<2.1:
			turned=true
			swing_exit=false
		elif absf(position.z)<.65: swing_exit=false
		jumps_used=0
		coyote=.12
	else:
		coyote=maxf(0,coyote-dt)
	if jump_request: jump_buffer=.14
	else: jump_buffer=maxf(0,jump_buffer-dt)
	stagger=maxf(0,stagger-dt)
	if grounded and not tether:
		var desired:=drive*(4.5 if stagger>0 else RUN_SPEED)
		var normal:=get_floor_normal()
		if normal.y<.995: desired+=Vector3.DOWN.slide(normal)*15
		velocity.x=move_toward(velocity.x,desired.x,(48.0 if drive.length()>.1 else 28.0)*dt)
		velocity.z=move_toward(velocity.z,desired.z,28*dt)
	else:
		if tether:
			velocity+=drive*6.5*dt
		elif drive.length()>.1 and not swing_exit:
			velocity.x=move_toward(velocity.x,drive.x*RUN_SPEED,AIR_CONTROL*dt)
			if turned: velocity.z=move_toward(velocity.z,drive.z*RUN_SPEED,AIR_CONTROL*dt)
	if not tether and not swing_exit:
		if turned: velocity.x=clampf((13.0-position.x)*12.0,-3.0,3.0)
		else: velocity.z=clampf(-position.z*12.0,-3.0,3.0)
		velocity.y-=GRAVITY*dt*(1.38 if velocity.y<0 and not tether else .92)
	if jump_buffer>0 and not tether and jumps_used<2:
		var first:=grounded or (coyote>0 and jumps_used==0)
		if not first and jumps_used==0: jumps_used=1
		velocity.y=FIRST_JUMP if first else SECOND_JUMP
		if not first: double_jump_used=true
		jump_pose=.22 if first else .32
		if not first: swing_exit=false
		if not swing_exit and absf(drive.x)+absf(drive.z)>.1:
			if turned and absf(velocity.z)<4.5: velocity.z=signf(drive.z)*4.5
			elif not turned and absf(velocity.x)<4.5: velocity.x=signf(drive.x)*4.5
		jumps_used+=1
		jump_buffer=0
		coyote=0
	jump_request=false
	if orbit:
		orbit_angle-=1.65*dt
		orbit_radius=move_toward(orbit_radius,5.0,2.0*dt)
		orbit_height=move_toward(orbit_height,target.y-5.2,2.5*dt)
		var next:=Vector3(target.x+cos(orbit_angle)*orbit_radius,orbit_height,target.z+sin(orbit_angle)*orbit_radius)
		velocity=(next-position)/dt
	elif tether:
		var radial:=chest()-target
		var tangent:=Vector3.RIGHT.slide(radial.normalized())
		velocity+=tangent*direction.x*9.0*dt
		if not turn_course: velocity.z=0
		var delta_pos:=radial+velocity*dt
		if delta_pos.length()>length:
			velocity=(delta_pos.normalized()*length-radial)/dt
	if tether and not orbit:
		velocity=velocity.limit_length(SWING_SPEED)
	elif not tether and not swing_exit:
		velocity.x=clampf(velocity.x,-RUN_SPEED,RUN_SPEED)
		if turned: velocity.z=clampf(velocity.z,-RUN_SPEED,RUN_SPEED)
	var descent:=velocity.y
	move_and_slide()
	if not tether and not is_on_floor() and descent<-.8 and direction.x>.1 and grip_lock<=0:
		var probe:=position+(Vector3(0,1.60,-.49) if turned else Vector3(.49,1.60,0))
		var ray:=PhysicsRayQueryParameters3D.create(probe,probe-Vector3.UP*.92)
		ray.exclude=[get_rid()]
		var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit.normal.y>.82:
			ledge=hit.collider
			grip=ledge.to_local(hit.position)
	if not was_grounded and is_on_floor() and descent < -8:
		roll_time=.34
		slam_pose=.26
	roll_time=maxf(0,roll_time-dt)
	climb_time=maxf(0,climb_time-dt)
	grapple_pose=maxf(0,grapple_pose-dt)
	slam_pose=maxf(0,slam_pose-dt)
	release_time=maxf(0,release_time-dt)
	if swing_exit and release_time<=0:
		swing_exit=false
	if tether: swing_time+=dt
	avatar.rotation.x=TAU*(1-roll_time/.34) if roll_time>0 else -.28*climb_time/.32
	avatar.position.y=sin(PI*roll_time/.34)*.65
	var impact_scale:=1.0-sin(PI*slam_pose/.26)*.10 if slam_pose>0 else 1.0
	avatar.scale=Vector3(1.0+(.08 if slam_pose>0 else 0.0),impact_scale,1.0+(.08 if slam_pose>0 else 0.0))
	var flat:=Vector2(velocity.x,velocity.z)
	if flat.length()>.25:
		avatar.rotation.y=lerp_angle(avatar.rotation.y,atan2(flat.x,flat.y),1-exp(-10*dt))
	jump_pose=maxf(0,jump_pose-dt)
	release_pose=maxf(0,release_pose-dt)
	var clip:="Idle"
	anim.speed_scale=clampf(flat.length()/RUN_SPEED,.85,1.2) if is_on_floor() else 1.0
	if tether:
		clip="Spellcast_Raise" if grapple_pose>0 else "Jump_Idle"
		avatar.rotation.z=lerpf(avatar.rotation.z,clampf(velocity.x*.026,-.45,.45),.13)
		avatar.rotation.x=lerpf(avatar.rotation.x,-.28-clampf(velocity.y*.012,-.12,.16),1-exp(-8*dt))
		avatar.position.y=sin(swing_time*8.0)*.035
		var arm:=skeleton.find_bone("upperarm.r")
		if arm>=0:
				var pose:=skeleton.get_bone_global_pose(arm)
				var local:=skeleton.to_local(target)-pose.origin
				var elbow:=skeleton.find_bone("lowerarm.r")
				var current:=skeleton.get_bone_global_pose(elbow).origin-pose.origin
				if current.length()>.001 and local.length()>.001:
					pose.basis=Basis(Quaternion(current.normalized(),local.normalized()))*pose.basis
					skeleton.set_bone_global_pose_override(arm,pose,.92,true)
		var from:=hand.global_position
		flight=maxf(0,flight-dt)
		var tip:=from.lerp(target,clampf(1-flight/.101,0.0,1.0))
		var rope_to:=tip
		for i in rope_segments.size():
			var a:=from.lerp(rope_to,float(i)/rope_segments.size())
			var b:=from.lerp(rope_to,float(i+1)/rope_segments.size())
			var curve:=sin(PI*(float(i)+.5)/rope_segments.size())*minf(.30,velocity.length()*.012)
			a+=Vector3.DOWN*curve
			b+=Vector3.DOWN*curve
			var axis:=(b-a).normalized()
			var side:=axis.cross(Vector3.FORWARD)
			if side.length()<.01: side=Vector3.RIGHT
			side=side.normalized()
			var segment:=rope_segments[i]
			segment.global_position=(a+b)*.5
			segment.global_basis=Basis(side,axis*maxf(.01,a.distance_to(b)),side.cross(axis))
	else:
		skeleton.clear_bones_global_pose_override()
		avatar.rotation.z=lerpf(avatar.rotation.z,sin(stagger*25)*stagger,.2)
		if not is_on_floor() and roll_time<=0:
			avatar.rotation.x=clampf(-velocity.y*.035,-.32,.32)
			if not is_on_floor():
				clip="Jump_Start" if jump_pose>0 else "Jump_Idle"
				if jumps_used==2 and jump_pose>0: avatar.rotation.x=-.65*sin(PI*jump_pose/.32)
				if release_pose>0:
					clip="Jump_Start"
					avatar.rotation.x=-.38*sin(PI*release_pose/.38)
		elif not was_grounded: landing=.13
		if is_on_floor():
			if landing>0: clip="Jump_Land"
			elif flat.length()>4.2: clip="Running_A"
			elif flat.length()>.4: clip="Walking_A"
	landing=maxf(0,landing-dt)
	was_grounded=is_on_floor()
	if anim.current_animation!=clip: anim.play(clip,.08)
