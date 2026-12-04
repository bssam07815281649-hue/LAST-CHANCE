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
	finish(holder,true)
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

func build():
	rng.seed=47391
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	deck(-10,-3,0,6,0,true)
	deck(-3,3,0,6,0,true)
	deck(3,9,0,6,0,true)
	deck(18,28,0,4.5,-.35,true)
	deck(46,55,0,4.5,-4.8)
	deck(55,61,0,4.5,-4.8,true)
	deck(61,67,0,4.5,-4.8,true)
	deck(67,69,0,4.5,-4.8,true)
	deck(72,79,0,5,-4.8)
	# The gallery sheds a shaft and its capstones into the ravine.
	for i in 7:
		var pivot:=Node3D.new()
		add_child(pivot)
		var rest:=Vector3(59+i*.38,-4.8,-3.55)
		pivot.position=rest
		if i==0:
			column(Vector3.ZERO,7.3,.82)
			collider(Vector3(0,0,0),Vector3(1.15,7.3,1.15),pivot)
		else:
			rest.y+=6.9+rng.randf_range(.1,.6)
			pivot.position=rest
			crag(Vector3.ZERO,.45,rng.randf_range(.38,.77),stone)
		finish(pivot,true)
		falling_stone.append([pivot,rest,0.0,i])
	for x in [-8,2,21,26,49,53,70,77]:
		for z in [-1.8,1.8]:
			column(Vector3(x,-23,z),18.0 if x>40 else 21.9,1.0)
	for x in [-6,2,26,50,72,77]:
		column(Vector3(x,-4.8 if x>40 else -1,-3.8),7.6,0.62)
		if x>=72: column(Vector3(x,-4.8,4.2),7.6,.62)
	for x in [-2,74.5]:
		block(Vector3(x,3.2 if x>40 else 7,-3.8),Vector3(9,1.0,2.2),stone)
	finish(self,true)
	for x in [13,33,41]:
		var z:float=-.8 if x!=41 else .8
		var y:float=4.8 if x!=33 else 5.3
		var pivot:=Node3D.new()
		add_child(pivot)
		pivot.position=Vector3(x,-23,-5.2)
		pillars.append(pivot)
		strain.append(-1)
		column(Vector3.ZERO,y+23,.88)
		block(Vector3(0,y+23.3,(z+5.2)*.5),Vector3(1.7,.7,z+6.2),basalt)
		finish(pivot)
		rings.append(Vector3(x,y-.48,z))
	# A vaulted aqueduct crosses the far ravine, beyond the playable causeway.
	for span in 7:
		var sx:float=span*10.0-14
		var span_root:=Node3D.new()
		add_child(span_root)
		for layer in 3:
			block(Vector3(sx,3+layer*.48,-19),Vector3(3.6-layer*.2,.48,3.8-layer*.16),basalt)
		column(Vector3(sx,-18,-19),21,1.35)
		arch(Vector3(sx+5,4.3,-19),5.0,1.5)
		block(Vector3(sx+5,9.95,-19),Vector3(10.1,.58,3.8),stone)
		if span%3!=1:
			block(Vector3(sx+2,10.54,-19),Vector3(3.9,.52,.7),trim)
		finish(span_root,true)
		temple.append([span_root,sx,0.0])
	for i in 4:
		var rock:=Node3D.new()
		add_child(rock)
		var at:=Vector3(30+i*4.2,10+i%2,-.9 if i%2==0 else 1.35)
		rock.position=at
		crag(Vector3.ZERO,.67,1.05,stone)
		finish(rock,true)
		hazards.append([rock,at,0.0])
	for i in 45:
		var x:=rng.randf_range(-110,160)
		var z:=rng.randf_range(-96,-22)
		crag(Vector3(x,-41,z),rng.randf_range(8,22),rng.randf_range(28,59),basalt.lerp(moss,rng.randf()))
	for i in 180:
		var x:=rng.randf_range(-40,110)
		var z:=rng.randf_range(-38,12)
		var h:=rng.randf_range(2.5,8)
		var p:=Vector3(x,-18+rng.randf_range(-2,2),z)
		lathe(p,[Vector2(.18,0),Vector2(.12,h*.7)],5,stone)
		for j in 3:
			lathe(p+Vector3.UP*(h*(.2+j*.19)),[Vector2(h*(.28-j*.05),0),Vector2(0,h*.45)],7,Color("#38784b"))
	finish(self)
	for p in rings:
		var ring:=MeshInstance3D.new()
		var t:=TorusMesh.new()
		t.inner_radius=.32
		t.outer_radius=.46
		t.rings=20
		t.ring_segments=8
		ring.mesh=t
		ring.rotation.x=PI*.5
		ring.position=p
		var metal:=StandardMaterial3D.new()
		metal.albedo_color=Color("#ffd173")
		metal.metallic=.55
		ring.material_override=metal
		var pivot:=pillars[sockets.size()]
		pivot.add_child(ring)
		ring.global_position=p
		sockets.append(ring)

func used(i:int):
	if strain[i]<0: strain[i]=0.0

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
		if x<h[1].x-10.5 and h[2]==0: continue
		h[2]=minf(3,h[2]+dt)
		h[0].position=h[1]+Vector3(0,-13*h[2]*h[2],0)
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
		if not f[3] and x>=f[1].x+.25 and x<f[1].x+9 and near_surface:
			f[3]=true
			f[4].show()
			impact.emit(pos)
			sound=true
		if f[3]:
			f[2]=minf(3,f[2]+dt)
			var t:float=maxf(0,f[2]-(1.55 if f[1].x==19 else .78))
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
