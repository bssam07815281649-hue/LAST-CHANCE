extends CharacterBody3D
var hook: Node3D
var aim:=Vector3(0,.5,-1).normalized()
var yaw:=0.0
var pitch:=.45
var rig: Node3D
var cam: Camera3D
var model: Node3D
var rope: MeshInstance3D
var arrow: MeshInstance3D
var label: Label
var touch_move:=Vector2.ZERO
var touch_aim:=Vector2.ZERO
var fingers: Dictionary={}
var launch_force:=16.0
func mesh_node(parent:Node3D,mesh:Mesh,col:Color,glow:bool=false)->MeshInstance3D:
 var m:=MeshInstance3D.new()
 m.mesh=mesh
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=col
 mat.emission_enabled=glow
 mat.emission=col
 m.material_override=mat
 parent.add_child(m)
 return m
func _ready():
 var keys={"move_left":KEY_A,"move_right":KEY_D,"move_up":KEY_W,"move_down":KEY_S,"aim_up":KEY_UP,"aim_down":KEY_DOWN,"grapple":KEY_E,"jump":KEY_SPACE}
 for action in keys:
  if not InputMap.has_action(action): InputMap.add_action(action)
  var ev:=InputEventKey.new()
  ev.physical_keycode=keys[action]
  InputMap.action_add_event(action,ev)
 var c:=CollisionShape3D.new()
 var sh:=CapsuleShape3D.new()
 sh.radius=.35
 sh.height=1.5
 c.shape=sh
 add_child(c)
 model=Node3D.new()
 add_child(model)
 var body:=CapsuleMesh.new()
 body.radius=.35
 body.height=1.5
 mesh_node(model,body,Color("337ab5"))
 var front:=BoxMesh.new()
 front.size=Vector3(.4,.4,.18)
 mesh_node(model,front,Color("f4b64a")).position=Vector3(0,.15,-.33)
 var line:=CylinderMesh.new()
 line.top_radius=.035
 line.bottom_radius=.035
 line.height=1
 rope=mesh_node(self,line,Color("ffe285"),true)
 rope.top_level=true
 var cone:=CylinderMesh.new()
 cone.top_radius=0
 cone.bottom_radius=.18
 cone.height=1.3
 arrow=mesh_node(self,cone,Color("6fffe0"),true)
 arrow.top_level=true
 rig=Node3D.new()
 add_child(rig)
 rig.top_level=true
 rig.global_position=global_position
 rig.rotation_degrees=Vector3(-12,35,0)
 var arm:=SpringArm3D.new()
 arm.spring_length=6.5
 arm.add_excluded_object(get_rid())
 rig.add_child(arm)
 cam=Camera3D.new()
 arm.add_child(cam)
 cam.current=true
 cam.fov=70
 var layer:=CanvasLayer.new()
 add_child(layer)
 label=Label.new()
 layer.add_child(label)
 label.position=Vector2(16,18)
 label.add_theme_font_size_override("font_size",20)
 var help:=Label.new()
 layer.add_child(help)
 help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
 help.offset_top=-90
 help.text="LEFT: move / aim     RIGHT: hold hook\nDrag to aim • Release to launch"
 help.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
func nearest()->Node3D:
 var best:Node3D=null
 var distance:=6.0
 for n in get_tree().get_nodes_in_group("hooks"):
  var d:=global_position.distance_to(n.global_position)
  if d<distance:
   best=n
   distance=d
 return best
func grab():
 if is_instance_valid(hook): return
 hook=nearest()
 if is_instance_valid(hook):
  velocity=Vector3.ZERO
  var direction:Vector3=hook.global_position-global_position
  yaw=atan2(-direction.x,-direction.z)
  pitch=clampf(atan2(direction.y,Vector2(direction.x,direction.z).length()),-.9,1.2)
func release():
 if not is_instance_valid(hook): return
 hook=null
 velocity=aim*launch_force
func _unhandled_input(event):
 if event is InputEventScreenTouch:
  if event.pressed:
   var right:bool=event.position.x>get_viewport().get_visible_rect().size.x*.5
   fingers[event.index]=[right,event.position]
   if right: grab()
  elif fingers.has(event.index):
   if fingers[event.index][0]:
    release()
    touch_aim=Vector2.ZERO
   else: touch_move=Vector2.ZERO
   fingers.erase(event.index)
 elif event is InputEventScreenDrag and fingers.has(event.index):
  var info:Array=fingers[event.index]
  if info[0]:
   yaw-=event.relative.x*.012
   pitch=clampf(pitch-event.relative.y*.012,-1.5,1.5)
  else:
   touch_move=((event.position-info[1])/65.0).limit_length()
func _physics_process(dt):
 if Input.is_action_just_pressed("grapple"): grab()
 if Input.is_action_just_released("grapple"): release()
 if Input.is_action_just_pressed("jump"):
  if is_instance_valid(hook): release()
  elif is_on_floor(): velocity.y=7
 var move:=Input.get_vector("move_left","move_right","move_up","move_down")+touch_move
 move=move.limit_length()
 if is_instance_valid(hook):
  yaw-=move.x*dt*2.5
  pitch=clampf(pitch+(Input.get_axis("aim_down","aim_up")-move.y)*dt*1.8,-1.5,1.5)
  aim=Vector3(-sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch)).normalized()
  var destination:=hook.global_position+Vector3(0,-1.6,0)
  velocity=(destination-global_position)*5.0
  move_and_slide()
  model.quaternion=Quaternion(Vector3.FORWARD,aim)
 else:
  velocity.y-=9.8*dt
  if is_on_floor():
   var direction:=Vector3(move.x,0,move.y).rotated(Vector3.UP,rig.rotation.y)
   velocity.x=direction.x*5
   velocity.z=direction.z*5
   if direction.length()>.1: model.rotation.y=atan2(-direction.x,-direction.z)
  move_and_slide()
 if global_position.y< -12:
  global_position=Vector3(0,1,0)
  velocity=Vector3.ZERO
  hook=null
 rope.visible=is_instance_valid(hook)
 arrow.visible=rope.visible
 if rope.visible:
  var delta:=hook.global_position-global_position
  rope.global_position=global_position+delta*.5
  rope.quaternion=Quaternion(Vector3.UP,delta.normalized())
  rope.scale=Vector3(1,delta.length(),1)
  arrow.global_position=global_position+aim*1.4
  arrow.quaternion=Quaternion(Vector3.UP,aim)
 rig.global_position=rig.global_position.lerp(global_position+Vector3.UP*.7+(aim*.7 if rope.visible else Vector3.ZERO),minf(1,dt*7))
 label.text="AIM & RELEASE" if rope.visible else ("HOOK IN RANGE" if nearest()!=null else "FIND A HOOK")
