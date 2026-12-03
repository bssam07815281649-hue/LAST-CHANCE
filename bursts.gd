extends Node3D

var pool:Array[CPUParticles3D]=[]
var cursor:=0

func _ready():
	for i in 8:
		var puff:=CPUParticles3D.new()
		puff.emitting=false
		puff.one_shot=true
		puff.explosiveness=.94
		puff.amount=26
		puff.lifetime=.68
		puff.local_coords=false
		puff.direction=Vector3.UP
		puff.spread=75
		puff.initial_velocity_min=1.8
		puff.initial_velocity_max=4.8
		puff.gravity=Vector3.DOWN*3
		var flake:=SphereMesh.new()
		flake.radial_segments=5
		flake.rings=2
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		flake.material=mat
		puff.mesh=flake
		var ramp:=Gradient.new()
		ramp.colors=PackedColorArray([Color(.49,.43,.34,.8),Color(.65,.61,.52,0)])
		puff.color_ramp=ramp
		if i>=6:
			puff.lifetime=.24
			puff.scale_amount_min=.03
			puff.scale_amount_max=.07
			ramp.colors=PackedColorArray([Color(1,.92,.44),Color(1,.27,.06,0)])
		else:
			puff.scale_amount_min=.17
			puff.scale_amount_max=.65
		add_child(puff)
		pool.append(puff)

func burst(at:Vector3,spark:=false):
	var p:=pool[6+cursor%2 if spark else cursor%6]
	cursor+=1
	p.global_position=at
	p.restart()
	p.emitting=true
