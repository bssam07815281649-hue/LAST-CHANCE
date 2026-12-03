extends Area3D
func _ready():
 add_to_group("hooks")
 var c=CollisionShape3D.new()
 var s=SphereShape3D.new()
 s.radius=6.0
 c.shape=s
 add_child(c)
 var m=MeshInstance3D.new()
 var mesh=SphereMesh.new()
 mesh.radius=.32
 mesh.height=.64
 m.mesh=mesh
 var mat=StandardMaterial3D.new()
 mat.albedo_color=Color("ffc44b")
 mat.emission_enabled=true
 mat.emission=Color("ffc44b")
 m.material_override=mat
 add_child(m)
