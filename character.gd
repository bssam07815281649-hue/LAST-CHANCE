extends CharacterBody3D

var target:=Vector3.ZERO
var tether:=false
var length:=0.0
var direction:=Vector2.ZERO
var jump_request:=false
var avatar:Node3D
var skeleton:Skeleton3D
var hand:BoneAttachment3D
var anim:AnimationPlayer
var line:=MeshInstance3D.new()
var landing:=0.0
var flight:=0.0
var was_grounded:=false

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

func chest()->Vector3:
	return global_position+Vector3.UP*1.15

func attach(p:Vector3):
	target=p
	length=maxf(1.6,chest().distance_to(p))
	tether=true
	flight=.10
	line.show()

func release():
	tether=false
	line.hide()

func advance(dt:float):
	var drive:=Vector3(direction.x,0,direction.y)
	var grounded:=is_on_floor()
	var speed:=drive.length()
	if grounded and not tether:
		var desired:=drive*8.4
		velocity.x=move_toward(velocity.x,desired.x,33*dt)
		velocity.z=move_toward(velocity.z,desired.z,33*dt)
	else:
		velocity+=drive*(12.0 if tether else 5.5)*dt
	velocity.y-=20*dt
	if jump_request and grounded:
		velocity.y=8.3
	jump_request=false
	if tether:
		var delta_pos:=chest()+velocity*dt-target
		if delta_pos.length()>length:
			velocity=(target+delta_pos.normalized()*length-chest())/dt
	move_and_slide()
	var flat:=Vector2(velocity.x,velocity.z)
	if flat.length()>.25:
		avatar.rotation.y=lerp_angle(avatar.rotation.y,atan2(flat.x,flat.y),1-exp(-10*dt))
	var clip:="Idle"
	if tether:
		clip="Jump_Idle"
		avatar.rotation.z=lerpf(avatar.rotation.z,clampf(velocity.x*.026,-.45,.45),.13)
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
		var dist:=from.distance_to(target)
		flight=maxf(0,flight-dt)
		var tip:=from.lerp(target,1-flight/.101)
		line.global_position=(from+tip)*.5
		var axis:=(target-from).normalized()
		var side:=axis.cross(Vector3.FORWARD)
		if side.length()<.01: side=Vector3.RIGHT
		side=side.normalized()
		line.global_basis=Basis(side,axis*maxf(.01,dist*(1-flight/.101)),side.cross(axis))
	else:
		skeleton.clear_bones_global_pose_override()
		avatar.rotation.z=lerpf(avatar.rotation.z,0,.2)
		if not is_on_floor(): clip="Jump_Start" if velocity.y>2 else "Jump_Idle"
		elif not was_grounded: landing=.13
		if is_on_floor():
			if landing>0: clip="Jump_Land"
			elif flat.length()>4.2: clip="Running_A"
			elif flat.length()>.4: clip="Walking_A"
	landing=maxf(0,landing-dt)
	was_grounded=is_on_floor()
	if anim.current_animation!=clip: anim.play(clip,.12)
