extends Node3D
func block(p:Vector3,s:Vector3,col:Color):
 var b=StaticBody3D.new()
 add_child(b)
 b.position=p
 var c=CollisionShape3D.new()
 var sh=BoxShape3D.new()
 sh.size=s
 c.shape=sh
 b.add_child(c)
 var m=MeshInstance3D.new()
 var mesh=BoxMesh.new()
 mesh.size=s
 m.mesh=mesh
 var mat=StandardMaterial3D.new()
 mat.albedo_color=col
 m.material_override=mat
 b.add_child(m)
func _ready():
 var env=WorldEnvironment.new()
 var e=Environment.new()
 e.background_mode=Environment.BG_COLOR
 e.background_color=Color("91c8dc")
 e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 e.ambient_light_color=Color.WHITE
 e.ambient_light_energy=.35
 env.environment=e
 add_child(env)
 var sun=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-50,-35,0)
 sun.shadow_enabled=true
 sun.light_energy=.75
 add_child(sun)
 block(Vector3(0,-.5,0),Vector3(5,1,5),Color("72a947"))
 for i in range(1,9):
  var side=1 if i%2 else -1
  var p=Vector3(side*3.0,i*2.6,-i*2.8)
  block(p,Vector3(3,.6,3),Color("b78a58"))
  var hook=preload("res://scenes/grapple_point.tscn").instantiate()
  add_child(hook)
  hook.position=p+Vector3(side*.6,1.9,.7)
 for side in [-1,1]:
  for i in range(8):
   block(Vector3(side*8,i*4,-12),Vector3(3,4.2,32),Color("887b70").lightened(i*.025))
 var player=preload("res://scenes/player.tscn").instantiate()
 add_child(player)
 player.position=Vector3(0,1,0)
