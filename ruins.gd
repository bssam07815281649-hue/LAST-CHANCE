extends Node3D

var batch := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var static_root: Node3D
var fractures: Array = []
var falling_stone: Array = []
signal impact(place:Vector3)
var pillars:Array[Node3D]=[]
var sockets:Array[MeshInstance3D]=[]
var strain:Array[float]=[]
var hazards:Array=[]
var temple:Array=[]
var rings: Array[Vector3] = []
var stone := Color("#a28a70")
var trim := Color("#d6b47a")
var basalt := Color("#526e78")
var moss := Color("#56834c")

func face(a: Vector3,b: Vector3,c: Vector3,col: Color):
	var n := (c-a).cross(b-a).normalized()
	for v in [a,b,c]:
		batch.set_color(col)
		batch.set_normal(n)
		batch.add_vertex(v)

# Revolved masonry profiles share a single draw surface, including flutes and cornices.
func lathe(at: Vector3, profile: Array, sides: int, color: Color, oval:=1.0, flute:=false):
	var turn := PI/4 if sides==4 else 0.0
	for i in sides:
		var a := TAU*i/sides+turn
		var b := TAU*(i+1)/sides+turn
		var u := Vector3(cos(a)*oval,0,sin(a))*(0.93 if flute and i%2 else 1.0)
		var v := Vector3(cos(b)*oval,0,sin(b))*(0.93 if flute and (i+1)%2 else 1.0)
		for j in range(profile.size()-1):
			var p: Vector2=profile[j]
			var q: Vector2=profile[j+1]
			var l := at+Vector3.UP*p.y
			var h := at+Vector3.UP*q.y
			var k := color.darkened(rng.randf_range(0,0.09))
			face(l+u*p.x,l+v*p.x,h+u*q.x,k)
			face(l+v*p.x,h+v*q.x,h+u*q.x,k)

func block(at:Vector3, size:Vector3,col:Color):
	var r := size.z*0.707107
	var bevel := minf(r*0.09,0.09)
	lathe(at,[Vector2(r-bevel,0),Vector2(r,bevel),Vector2(r,size.y-bevel),Vector2(r-bevel,size.y),Vector2(0,size.y)],4,col,size.x/size.z)

func column(at:Vector3,h:float,r:float):
	var cap := at+Vector3.UP*h
	lathe(at,[Vector2(r*1.4,0),Vector2(r*1.4,0.32),Vector2(r*1.23,0.42),Vector2(r*1.23,0.64),Vector2(r,0.8),Vector2(r*.91,h-.8),Vector2(r*1.15,h-.62),Vector2(r*1.15,h-.43),Vector2(r*1.36,h-.3),Vector2(r*1.36,h)],32,stone,1,true)
	block(cap,Vector3(r*3,.48,r*3),trim)
	for y in range(3,int(h)-1,3):
		lathe(at+Vector3.UP*y,[Vector2(r*1.01,0),Vector2(r*1.04,.05),Vector2(r*1.01,.14)],16,basalt)

func collider(at:Vector3,size:Vector3, parent:Node3D):
	var body:=StaticBody3D.new()
	parent.add_child(body)
	var shape:=BoxShape3D.new()
	shape.size=size
	var c:=CollisionShape3D.new()
	c.shape=shape
	body.add_child(c)
	body.position=at+Vector3.UP*size.y*.5

func finish(parent:Node3D, solid:=false):
	var m:=MeshInstance3D.new()
	m.mesh=batch.commit()
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://masonry.gdshader")
	m.material_override=mat
	parent.add_child(m)
	if solid:
		m.create_trimesh_collision()
	batch=SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)

func deck(x1:float,x2:float,z:float,w:float,y:float,weak:=false):
	var origin:=Vector3(x1,y,z)
	var holder:=Node3D.new()
	add_child(holder)
	holder.position=origin
	var length:=x2-x1
	block(Vector3(length/2,-1.05,0),Vector3(length,.85,w),basalt)
	for side in [-1,1]:
		block(Vector3(length/2,-.43,side*(w*.5-.14)),Vector3(length,.28,.32),trim)
	var rows:=ceili(length/1.65)
	for i in rows:
		for j in 4:
			var p:=Vector3((i+.5)*length/rows,-.23,(j-1.5)*w/4)
			block(p,Vector3(length/rows-.035,.23,w/4-.035),stone.lightened(rng.randf_range(0,.16)))
	if x1<9:
		for side in [-1,1]:
			for j in 2:
				var post:=Vector3((j+.4)*length/2,.03,side*(w*.5-.15))
				block(post,Vector3(.77,.21,.75),trim)
				block(post+Vector3.UP*.21,Vector3(.5,.64,.52),basalt)
				if j==0: block(post+Vector3(length*.25,.79,0),Vector3(length*.51,.20,.54),stone)
	collider(Vector3(length/2,-1,0),Vector3(length,1,w),holder)
	finish(holder)
	if weak:
		var crack:=Node3D.new()
		holder.add_child(crack)
		for i in 10:
			var seam_z:float=(i-4.5)*w/10
			block(Vector3(length*.52+sin(i*1.8)*.21,.008,seam_z),Vector3(.19,.025,w*.12),basalt.darkened(.65))
		finish(crack)
		crack.hide()
		fractures.append([holder,origin,0.0,false,crack])

func crag(at:Vector3,r:float,h:float,col:Color):
	var ringset: Array=[]
	var ns:=13
	var widths: Array=[]
	for i in ns: widths.append(rng.randf_range(.73,1.18))
	for layer in 5:
		var verts: Array[Vector3]=[]
		for i in ns:
			var angle:=TAU*i/ns
			var radius:float=r*widths[i]*[1.28,1.12,.99,.94,.65][layer]
			verts.append(at+Vector3(cos(angle)*radius,h*layer/4+rng.randf_range(-.08,.08)*h,sin(angle)*radius*.67))
		ringset.append(verts)
	for j in 4:
		for i in ns:
			var k:=(i+1)%ns
			var shade:=col.lightened(j*.025)
			face(ringset[j][i],ringset[j][k],ringset[j+1][i],shade)
			face(ringset[j][k],ringset[j+1][k],ringset[j+1][i],shade)

func arch(at:Vector3,r:float,depth:float):
	for i in 17:
		var a:=PI*i/17.0+.005
		var b:=PI*(i+1)/17.0-.005
		var verts:Array[Vector3]=[]
		for z in [-depth,depth]:
			for polar in [Vector2(a,r),Vector2(b,r),Vector2(b,r+.78),Vector2(a,r+.78)]:
				verts.append(at+Vector3(cos(polar.x)*polar.y,sin(polar.x)*polar.y,z))
		for quad in [[0,1,2,3],[7,6,5,4],[0,4,5,1],[3,2,6,7],[1,5,6,2],[0,3,7,4]]:
			face(verts[quad[0]],verts[quad[1]],verts[quad[2]],stone)
			face(verts[quad[0]],verts[quad[2]],verts[quad[3]],stone)

var stage_id:=0

func build(level:int=0):
	stage_id=level
	rng.seed=47391+level
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	if level==0:
		deck(-10,8,0,5.5,0)
		deck(15,28,0,5.5,0)
		deck(35,48,0,5.5,0)
		deck(55,72,0,5.5,0)
	elif level==1:
		deck(-10,8,0,4.5,0)
		deck(15,20,0,5,1.0)
		deck(20,25,0,5,1.0,true)
		deck(32,38,0,5,-1.2)
		deck(41,46,0,5,-.2,true)
		deck(49,58,0,5,.5)
	else:
		deck(-10,8,0,4.5,0)
		var landing:=Node3D.new()
		add_child(landing)
		landing.position=Vector3(13,0,-6)
		landing.rotation.y=PI/2
		block(Vector3(9,-1.0,0),Vector3(18,.75,4.5),basalt)
		for i in 12:
			for j in 4:
				block(Vector3((i+.5)*1.5,-.25,(j-1.5)*1.125),Vector3(1.46,.25,1.08),stone.lightened(rng.randf_range(0,.12)))
		finish(landing)
		collider(Vector3(9,-1,0),Vector3(18,1,4.5),landing)
	var anchors:Array[Vector3]=[Vector3(11.5,8.2,0),Vector3(31.5,8.2,0)]
	if level==0: anchors.append(Vector3(51.5,8.2,0))
	if level==1: anchors=[Vector3(11.5,8.0,0),Vector3(28.5,8.0,0)]
	if level==2:
		anchors=[Vector3(8,7.0,-5)]
		for x in [-8,-2,4]:
			for z in [-3.6,3.6]:
				column(Vector3(x,-8,z),13,.65)
			block(Vector3(x,5.5,0),Vector3(1.6,.65,8.4),trim)
		for z in [-10,-15,-20]:
			for x in [9.5,16.5]:
				column(Vector3(x,-8,z),13,.65)
			block(Vector3(13,5.5,z),Vector3(8.4,.65,1.6),trim)
		for z in [-10,-15,-20]:
			block(Vector3(13,-8,z),Vector3(5.0,7.3,2.0),basalt)
		finish(self,true)
	# Continuous architectural foundations beneath the playable terraces.
	if level<2:
		var spans:Array=[Vector2(-10,8),Vector2(15,28),Vector2(35,48),Vector2(55,72)] if level==0 else [Vector2(-10,8),Vector2(15,25),Vector2(32,38),Vector2(41,46),Vector2(49,58)]
		for span in spans:
			var mid:float=(span.x+span.y)*.5
			var width:float=span.y-span.x
			block(Vector3(mid,-12,0),Vector3(width-1,10,6.8),basalt)
			for x in [span.x+1.5,span.y-1.5]:
				column(Vector3(x,-12,-3.3),17,.85)
			arch(Vector3(mid,2,-3.3),minf(4.0,width*.35),.65)
			block(Vector3(mid,7,-3.3),Vector3(width,.65,2.0),trim)
		finish(self)
		for x in [-7,1,16,23,33,42]:
			column(Vector3(x,-9,-3.8),14,.7)
			block(Vector3(x,5,-3.8),Vector3(2.4,.55,2.4),trim)
		for x in [-4,19,37]:
			arch(Vector3(x,2.8,-4.5),3.0,.45)
		finish(self)
	if level==1:
		for x in [18.0,23.0,35.0,44.0]:
			var debris:=Node3D.new()
			add_child(debris)
			debris.position=Vector3(x,6,-.9)
			block(Vector3.ZERO,Vector3(1.1,1.5,1.2),stone)
			finish(debris)
			hazards.append([debris,debris.position,0.0])
	# Rock masses join the masonry foundations to the canyon landscape.
	var islands:Array=[Vector2(-3,9),Vector2(21,7),Vector2(41,7),Vector2(63,9)] if level==0 else ([Vector2(-3,9),Vector2(20,6),Vector2(35,4),Vector2(44,3),Vector2(54,5)] if level==1 else [Vector2(-3,9)])
	for island in islands:
		crag(Vector3(island.x,-23,-2.8),island.y,21.0,basalt)
		crag(Vector3(island.x,-22,-8),island.y*.85,24.0,moss.lerp(stone,.6))
	if level==2:
		for z in [-10,-18,-24]:
			crag(Vector3(13,-23,z),5.5,21.0,basalt)
		for z in [-9,-17,-23]:
			arch(Vector3(13,5.8,z),3.1,.65)
		block(Vector3(13,9.5,-17),Vector3(9,.6,18),trim)
	finish(self)
	for p in anchors:
		var pivot:=Node3D.new()
		add_child(pivot)
		var side_z:float=p.z-5.2 if level<2 else p.z
		pivot.position=Vector3(p.x,-8,side_z)
		pillars.append(pivot)
		strain.append(-1)
		column(Vector3.ZERO,p.y+8.5,.55)
		if level<2:
			block(Vector3(0,p.y+8.5,2.6),Vector3(1.2,.45,6.0),trim)
		finish(pivot,true)
		rings.append(p)
		var ring:=MeshInstance3D.new()
		var t:=TorusMesh.new()
		t.inner_radius=.32
		t.outer_radius=.46
		t.rings=20
		t.ring_segments=8
		ring.mesh=t
		ring.rotation.x=PI*.5
		var metal:=StandardMaterial3D.new()
		metal.albedo_color=Color("#ffd173")
		metal.metallic=.55
		ring.material_override=metal
		pivot.add_child(ring)
		ring.global_position=p
		sockets.append(ring)
	for i in 65:
		crag(Vector3(rng.randf_range(-40,65),-24,rng.randf_range(-90,-15)),rng.randf_range(3,9),rng.randf_range(12,29),basalt.lerp(moss,rng.randf()))
	finish(self)
	# Forest canopy below the traversal lane, using inexpensive primitive meshes.
	for i in 70:
		var x:=rng.randf_range(-25,75)
		var z:=rng.randf_range(-45,-10)
		var y:=rng.randf_range(-18,-12)
		var trunk:=MeshInstance3D.new()
		var cylinder:=CylinderMesh.new()
		cylinder.top_radius=.16
		cylinder.bottom_radius=.35
		cylinder.height=4.0
		trunk.mesh=cylinder
		var bark:=StandardMaterial3D.new()
		bark.albedo_color=Color("#66503c")
		trunk.material_override=bark
		add_child(trunk)
		trunk.position=Vector3(x,y,z)
		var crown:=MeshInstance3D.new()
		var cone:=CylinderMesh.new()
		cone.top_radius=0.0
		cone.bottom_radius=2.1
		cone.height=5.0
		cone.radial_segments=7
		crown.mesh=cone
		var leaves:=StandardMaterial3D.new()
		leaves.albedo_color=moss.darkened(rng.randf_range(0,.3))
		crown.material_override=leaves
		add_child(crown)
		crown.position=Vector3(x,y+3.5,z)

func used(i:int):
	pass

func highlight_anchor(index:int, available:bool, attached:int=-1):
	for i in sockets.size():
		var material:=sockets[i].material_override as StandardMaterial3D
		if not is_instance_valid(material): continue
		var active:=i==index and available and i!=attached and strain[i]<1.75
		var broken:=strain[i]>=1.75 or not sockets[i].visible
		material.albedo_color=Color("#fff0a0") if active else (Color("#7d3f35") if broken else Color("#d49a45"))
		material.emission_enabled=active
		material.emission=Color("#ffd45c") if active else Color.BLACK
		material.emission_energy_multiplier=2.6 if active else 0.0
		sockets[i].scale=Vector3.ONE*(1.16+sin(Time.get_ticks_msec()*.006)*.06) if active else Vector3.ONE

func collapse(pos:Vector3,grounded:bool,dt:float)->bool:
	var x:=pos.x
	for i in pillars.size():
		if strain[i]<0: continue
		var old:=strain[i]
		strain[i]=minf(3,strain[i]+dt)
		var age:=maxf(0,strain[i]-.23)
		pillars[i].rotation.z=-minf(.75,age*age*.045)
		rings[i]=sockets[i].global_position
		if old<1.75 and strain[i]>=1.75:
			sockets[i].hide()
			impact.emit(rings[i])
	for h in hazards:
		if x<h[1].x-4.5 and h[2]==0: continue
		if h[2]==0: impact.emit(h[1])
		h[2]=minf(3,h[2]+dt)
		h[0].position=h[1]+Vector3(.7*h[2],-9*h[2]*h[2],0)
		h[0].rotation.z=h[2]*2.8
	for i in temple.size():
		var f:Array=temple[i]
		if x<47+(temple.size()-1-i)*1.1 and f[2]==0: continue
		var old:float=f[2]
		f[2]=minf(3,f[2]+dt)
		f[0].position=Vector3(0,-2.4*f[2]*f[2],f[2]*.3)
		f[0].rotation.x=.055*f[2]
		if old<.4 and f[2]>=.4: impact.emit(Vector3(f[1],7,-19))
	var sound:=false
	for f in fractures:
		var near_surface:=grounded and absf(pos.y-f[1].y)<.6
		if not f[3] and x>=f[1].x+.25 and x<f[1].x+5.5 and near_surface:
			f[3]=true
			f[4].show()
			impact.emit(pos)
			sound=true
		if f[3]:
			f[2]=minf(3,f[2]+dt)
			var t:float=maxf(0,f[2]-1.35)
			if f[2]<1.35: f[0].position=f[1]+Vector3(0,sin(f[2]*65)*.035,0)
			f[0].position=f[1]+Vector3(0,-6*t*t,0)
			f[0].rotation.z=-t*.39
	for f in falling_stone:
		if x>55.5 or f[2]>0.0:
			if f[2]==0 and f[3]==0: sound=true
			f[2]=minf(3,f[2]+dt)
			var t:=maxf(0,float(f[2])-.08*int(f[3]))
			f[0].rotation.z=t*(.86+.07*f[3])
			f[0].position=f[1]+Vector3(-.7*t,-3.3*t*t,-.25*t)
	return sound

func reset_bridge():
	for i in pillars.size():
		pillars[i].rotation=Vector3.ZERO
		sockets[i].show()
		rings[i]=sockets[i].global_position
		strain[i]=-1
	highlight_anchor(-1,false)
	for f in temple:
		f[0].transform=Transform3D.IDENTITY
		f[2]=0.0
	for h in hazards:
		h[0].position=h[1]
		h[0].rotation=Vector3.ZERO
		h[2]=0.0
	for f in falling_stone:
		f[2]=0.0
		f[0].position=f[1]
		f[0].rotation=Vector3.ZERO
	for f in fractures:
		f[2]=0.0
		f[4].hide()
		f[3]=false
		f[0].position=f[1]
		f[0].rotation=Vector3.ZERO
