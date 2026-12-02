extends Node3D
var hero: Node3D
var camera: Camera3D
var cable: MeshInstance3D
var hud: Label
var anchors: Array[Node3D]=[]
var bases: Array[Vector3]=[]
var modes: Array[int]=[]
var islands: Array[Vector3]=[]
var index:=0
var stage:=1
var phase:=0
var clock:=0.0
var age:=0.0
var start:=Vector3.ZERO
var velocity:=Vector3.ZERO
var target:=Vector3.ZERO
var held:=false
var perfect:=0
var total_time:=0.0
var best_stage:=1
var save_path:="user://island_progress.cfg"
var hazards: Array[Node3D]=[]
var menu:=false
var paused:=false
var flight_duration:=.72
var flight_error:=Vector3.ZERO
var coins:=0
var overlay: PanelContainer
var overlay_title: Label
var overlay_button: Button
var sound_on:=true
var panel: PanelContainer
var status: Label
var progress: ProgressBar
var audio: AudioStreamPlayer
var names: Array[String]=["DIRECT","SWING","ORBIT","FLIP","MOVING","FRAGILE"]
var limbs: Array[Node3D]=[]
var water: MeshInstance3D
var selected:=-1
var colors: Array[Color]=[Color("53ed82"),Color("ffad42"),Color("b784ff"),Color("ff6483"),Color("49d9ff"),Color("ffe15a")]
var world: Node3D
var canyon:=false
var rope_length:=0.0
var last_anchor:=Vector3.ZERO
func shape(parent:Node3D, mesh:Mesh, pos:Vector3, color:Color)->MeshInstance3D:
 var m:=MeshInstance3D.new()
 m.mesh=mesh
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=color
 mat.roughness=.85
 m.material_override=mat
 parent.add_child(m)
 m.position=pos
 return m
func box(parent:Node3D,pos:Vector3,size:Vector3,color:Color)->MeshInstance3D:
 var mesh:=BoxMesh.new()
 mesh.size=size
 return shape(parent,mesh,pos,color)
func ball(parent:Node3D,pos:Vector3,r:float,color:Color)->MeshInstance3D:
 var mesh:=SphereMesh.new()
 mesh.radius=r
 mesh.height=r*2
 mesh.radial_segments=12
 mesh.rings=6
 return shape(parent,mesh,pos,color)
func cylinder(parent:Node3D,pos:Vector3,r:float,h:float,color:Color)->MeshInstance3D:
 var mesh:=CylinderMesh.new()
 mesh.top_radius=r
 mesh.bottom_radius=r*1.08
 mesh.height=h
 mesh.radial_segments=10
 return shape(parent,mesh,pos,color)
func terrain(parent:Node3D,p:Vector3,r:float,seed_id:int):
 var rng:=RandomNumberGenerator.new()
 rng.seed=seed_id+731
 var n:=24
 var radii:=PackedFloat32Array()
 for j in range(n):
  radii.append(r*(1.0+.13*sin(j*TAU/n*3+seed_id)+.08*cos(j*TAU/n*5)))
 var heights: Array[float]=[-17.0-p.y,-8.0,-3.0,-.22,.02,.15]
 var widths: Array[float]=[.86,.94,.88,1.0,1.025,.95]
 var palette: Array[Color]=[Color("9e8270"),Color("a28b79"),Color("ae8c70"),Color("6b9d40"),Color("68ad36")]
 for k in range(5):
  var st:=SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for j in range(n):
   var a:=float(j)*TAU/n
   var b:=float(j+1)*TAU/n
   var v0:=Vector3(cos(a)*radii[j]*widths[k],heights[k],sin(a)*radii[j]*widths[k])
   var v1:=Vector3(cos(b)*radii[(j+1)%n]*widths[k],heights[k],sin(b)*radii[(j+1)%n]*widths[k])
   var v2:=Vector3(cos(a)*radii[j]*widths[k+1],heights[k+1],sin(a)*radii[j]*widths[k+1])
   var v3:=Vector3(cos(b)*radii[(j+1)%n]*widths[k+1],heights[k+1],sin(b)*radii[(j+1)%n]*widths[k+1])
   for v in [v0,v2,v1,v1,v2,v3]:
    st.add_vertex(v)
  st.generate_normals()
  var m:=shape(parent,st.commit(),p,palette[k])
  (m.material_override as StandardMaterial3D).cull_mode=BaseMaterial3D.CULL_DISABLED
 var top:=SurfaceTool.new()
 top.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in range(n):
  var a:=float(j)*TAU/n
  var b:=float(j+1)*TAU/n
  top.add_vertex(Vector3(0,.15,0))
  top.add_vertex(Vector3(cos(a)*radii[j]*.95,.15,sin(a)*radii[j]*.95))
  top.add_vertex(Vector3(cos(b)*radii[(j+1)%n]*.95,.15,sin(b)*radii[(j+1)%n]*.95))
 top.generate_normals()
 var cap:=shape(parent,top.commit(),p,Color("68ad36"))
 (cap.material_override as StandardMaterial3D).cull_mode=BaseMaterial3D.CULL_DISABLED
 for j in range(5):
  var a:=rng.randf_range(0,TAU)
  var rock:=ball(parent,p+Vector3(cos(a)*r*.9,-2.9-p.y*.4,sin(a)*r*.9),rng.randf_range(.6,1.25),Color("a9bbc2"))
  rock.scale=Vector3(1.2,1.5,.8)
  rock.rotation=Vector3(.2,a,.3)
func tree(p:Vector3,seed_id:int):
 var trunk:=cylinder(world,p+Vector3.UP*3.6,.55,7.2,Color("805c3e"))
 trunk.rotation.z=.12*sin(seed_id)
 for j in range(3):
  var leaf:=ball(world,p+Vector3(sin(j*2.4)*1.1,7.1+j*.65,cos(j*2.4)*1.1),1.9,Color("438e32").lightened(j*.045))
  leaf.scale=Vector3(1.1,1.15,.95)
func _ready():
 var env:=WorldEnvironment.new()
 var e:=Environment.new()
 e.background_mode=Environment.BG_COLOR
 e.background_color=Color("a8e3ef")
 e.fog_enabled=true
 e.fog_light_color=Color("a8e3ef")
 e.fog_density=.003
 e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 e.ambient_light_color=Color("dce8ed")
 e.ambient_light_energy=.30
 env.environment=e
 add_child(env)
 var sun:=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-55,-35,0)
 sun.shadow_enabled=true
 sun.light_energy=.65
 sun.directional_shadow_max_distance=65
 add_child(sun)
 camera=Camera3D.new()
 add_child(camera)
 camera.current=true
 camera.fov=70
 var layer:=CanvasLayer.new()
 add_child(layer)
 hud=Label.new()
 layer.add_child(hud)
 hud.position=Vector2(18,22)
 hud.add_theme_font_size_override("font_size",24)
 hud.visible=false
 panel=PanelContainer.new()
 layer.add_child(panel)
 panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
 panel.offset_left=16
 panel.offset_right=-16
 panel.offset_top=18
 panel.offset_bottom=105
 var style:=StyleBoxFlat.new()
 style.bg_color=Color(.04,.17,.22,.86)
 style.set_corner_radius_all(18)
 panel.add_theme_stylebox_override("panel",style)
 var stack:=VBoxContainer.new()
 panel.add_child(stack)
 status=Label.new()
 status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 status.add_theme_font_size_override("font_size",24)
 stack.add_child(status)
 progress=ProgressBar.new()
 progress.max_value=12
 progress.show_percentage=false
 progress.custom_minimum_size=Vector2(0,12)
 stack.add_child(progress)
 var pause_button:=Button.new()
 pause_button.text="II"
 pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
 pause_button.offset_left=-76
 pause_button.offset_right=-16
 pause_button.offset_top=120
 pause_button.offset_bottom=180
 layer.add_child(pause_button)
 pause_button.pressed.connect(toggle_pause)
 overlay=PanelContainer.new()
 layer.add_child(overlay)
 overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
 overlay.offset_left=-220
 overlay.offset_right=220
 overlay.offset_top=-110
 overlay.offset_bottom=110
 overlay.add_theme_stylebox_override("panel",style)
 var menu_stack:=VBoxContainer.new()
 overlay.add_child(menu_stack)
 overlay_title=Label.new()
 overlay_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 overlay_title.add_theme_font_size_override("font_size",34)
 menu_stack.add_child(overlay_title)
 overlay_button=Button.new()
 overlay_button.custom_minimum_size=Vector2(0,65)
 overlay_button.pressed.connect(menu_action)
 menu_stack.add_child(overlay_button)
 var sound_button:=Button.new()
 sound_button.text="SOUND ON / OFF"
 sound_button.pressed.connect(func(): sound_on=not sound_on)
 menu_stack.add_child(sound_button)
 audio=AudioStreamPlayer.new()
 add_child(audio)
 var cfg:=ConfigFile.new()
 if cfg.load(save_path)==OK:
  stage=int(cfg.get_value("progress","stage",1))
  coins=int(cfg.get_value("progress","coins",0))
 build()
 menu=true
 show_overlay("LAST CHANCE", "PLAY")
func show_overlay(title_text:String,button_text:String):
 overlay_title.text=title_text
 overlay_button.text=button_text
 overlay.visible=true
func menu_action():
 if menu:
  menu=false
 elif phase==5:
  stage+=1
  var cfg:=ConfigFile.new()
  cfg.set_value("progress","stage",stage)
  cfg.set_value("progress","coins",coins)
  cfg.save(save_path)
  build()
 elif phase==4:
  build()
 paused=false
 overlay.visible=false
func toggle_pause():
 if menu: return
 paused=not paused
 if paused: show_overlay("PAUSED","RESUME")
 else: overlay.visible=false
func beep(freq:float):
 if not sound_on: return
 var wav:=AudioStreamWAV.new()
 wav.format=AudioStreamWAV.FORMAT_16_BITS
 wav.mix_rate=22050
 var data:=PackedByteArray()
 data.resize(4400)
 for i in range(2200):
  var sample:=int(sin(i*TAU*freq/22050.0)*7000*(1.0-i/2200.0))
  data.encode_s16(i*2,sample)
 wav.data=data
 audio.stream=wav
 audio.play()
func build():
 canyon=stage%3==0
 if is_instance_valid(world):
  remove_child(world)
  world.queue_free()
 world=Node3D.new()
 add_child(world)
 hazards.clear()
 limbs.clear()
 perfect=0
 total_time=0
 anchors.clear()
 bases.clear()
 modes.clear()
 islands.clear()
 index=0
 selected=-1
 phase=0
 age=0
 held=false
 paused=false
 water=box(world,Vector3(0,-17,-100),Vector3(220,.4,300),Color("26c7df"))
 var shader:=Shader.new()
 shader.code="""shader_type spatial;
 render_mode cull_disabled;
 varying vec3 wp;
 void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
 void fragment(){
 vec2 p=wp.xz*.65;
 float a=sin(p.x*2.1+sin(p.y*1.7+TIME*.6)*1.8);
 float b=sin(p.y*2.4+sin(p.x*1.3-TIME*.45)*1.5);
 float foam=pow(1.0-abs(a*b),15.0);
 float waves=sin(p.x*.6+p.y*.7+TIME*.8)*.5+.5;
 ALBEDO=mix(vec3(.015,.27,.48),vec3(.035,.53,.66),waves)+foam*.07;
 ROUGHNESS=.38;
 }"""
 var wm:=ShaderMaterial.new()
 wm.shader=shader
 water.material_override=wm
 for j in range(15):
  var mountain:=CylinderMesh.new()
  mountain.top_radius=0.0
  mountain.bottom_radius=10.0+float(j%4)*3.0
  mountain.height=18.0+float(j%5)*4.0
  mountain.radial_segments=5
  shape(world,mountain,Vector3(-65+float(j%2)*130,2,-float(j)*14),Color("65b7cb"))
 if canyon:
  build_canyon()
 else:
  build_islands()
 build_hero()
func build_islands():
 for i in range(13):
  var x:=sin(i*1.7+stage*.3)*2.2 if i>0 else 0.0
  var p:=Vector3(x,float(i%3)*.7,-i*19.0)
  islands.append(p)
  for side in [-1,1]:
   var flank:=p+Vector3(side*10.0,-1.0,1.5)
   terrain(world,flank,5.5,i*31+side+stage*17)
   tree(flank+Vector3(side*1.5,.15,0),i*3+side)
  if i%2==0:
   var fall:=box(world,p+Vector3(4.5,-7.5,-2.0),Vector3(1.5,15.0,.22),Color("39bde9"))
   (fall.material_override as StandardMaterial3D).roughness=.3
  terrain(world,p,6.0+float(i%4)*.35,i+stage*17)
 
  for j in range(5):
   var q:=p+Vector3(3.1*cos(j*.65),.45,3.1*sin(j*.65))
   cylinder(world,q,.12,.85,Color("98643d"))
  for j in range(3):
   var q:=p+Vector3(-1.7+j*.65,.27,1.8)
   ball(world,q,.16,Color("ffe36a"))
  if i%3==0:
   for j in range(5):
    box(world,p+Vector3(0,.2,-2.5-j*.42),Vector3(1.8,.15,.38),Color("c18b50"))
  for j in range(3):
   tree(p+Vector3(-4.0+sin(j*2.0+i)*.7,.15,-2.8+j*2.0),i*3+j)
  for j in range(3):
   var flower:=ball(world,p+Vector3(2.0+j*.25,.25,1.5+sin(j)*.4),.12,Color("ffcb58"))
   flower.scale.y=.6
  if i==12:
   cylinder(world,p+Vector3(0,1.5,0),.07,3,Color.WHITE)
   box(world,p+Vector3(.5,2.7,0),Vector3(1,.6,.08),Color("ffce45"))
   continue
  var next_x:=sin((i+1)*1.7+stage*.3)*2.2
  var a:=Vector3((x+next_x)*.5,p.y+5.0,p.z-9.5)
  var node:=Node3D.new()
  world.add_child(node)
  node.position=a
  anchors.append(node)
  bases.append(a)
  var kind:=(i+stage-1)%6
  modes.append(kind)
  var ring:=TorusMesh.new()
  ring.inner_radius=.32
  ring.outer_radius=.55
  var r:=shape(node,ring,Vector3.ZERO,colors[kind])
  r.rotation_degrees.x=90
  var mat:=r.material_override as StandardMaterial3D
  mat.emission_enabled=true
  mat.emission=colors[kind]
  mat.emission_energy_multiplier=.4
  ball(node,Vector3.ZERO,.18,Color.WHITE)
  if i%3==2:
   var hazard:=Node3D.new()
   world.add_child(hazard)
   hazard.position=p+Vector3(0,1.4,-2.5)
   for j in range(4):
    var blade:=box(hazard,Vector3.ZERO,Vector3(.18,.22,3.4),Color("e45b49"))
    blade.rotation.y=j*PI/4
   hazards.append(hazard)
  if kind==4:
   box(world,a,Vector3(4,.12,.12),Color("648998"))
func build_hero():
 hero=Node3D.new()
 world.add_child(hero)
 hero.position=islands[0]+Vector3.UP*.8
 ball(hero,Vector3(0,.65,0),.28,Color("ffd3a0"))
 box(hero,Vector3(0,.16,0),Vector3(.46,.65,.3),Color("285c91"))
 for side in [-1,1]:
  limbs.append(box(hero,Vector3(side*.16,-.38,0),Vector3(.18,.48,.2),Color("263e55")))
  limbs.append(box(hero,Vector3(side*.34,.15,0),Vector3(.16,.55,.17),Color("ffd3a0")))
 box(hero,Vector3(0,.2,.24),Vector3(.42,.52,.22),Color("ef5547"))
 box(hero,Vector3(.37,.22,-.18),Vector3(.22,.22,.48),Color("344d78"))
 cable=cylinder(world,Vector3.ZERO,.035,1,Color("49d9ff"))
 cable.visible=false
 camera.position=hero.position+(Vector3(0,0.3,5.8) if canyon else Vector3(0.65,1.65,3.8))
 aim_camera()
func aim_camera():
 if canyon:
  camera.look_at(hero.position+Vector3(0,3.8,-3.5))
 else:
  camera.look_at(hero.position+Vector3(0,.65,-6))
func build_canyon():
 for side in [-1,1]:
  for j in range(15):
   var rock:=box(world,Vector3(side*(5.8+.35*sin(j*2.3)),j*5.2-3,-5),Vector3(4.2,5.6,18),Color("857d78").lightened(float(j%3)*.045))
   rock.rotation.z=sin(j*1.7)*.045
   for k in range(3):
    var facet:=ball(world,Vector3(side*4.1,j*5.2-2+k*1.4,-9+k*4),1.25,Color("a49a88"))
    facet.scale=Vector3(.65,1.7,1.4)
   if j%2==0:
    box(world,Vector3(side*4.0,j*5.2+.1,-8),Vector3(1.2,.3,3.0),Color("68ad36"))
    for k in range(4):
     ball(world,Vector3(side*3.7,j*5.2-.4-k*.42,-8),.24,Color("438e32"))
  tree(Vector3(side*5.5,73,-6),side+30)
 box(world,Vector3(0,-.3,0),Vector3(7,.6,7),Color("68ad36"))
 box(world,Vector3(0,33,-12),Vector3(2.0,68,.3),Color("39bde9"))
 for i in range(13):
  var side:=1 if i%2==1 else -1
  var p:=Vector3(side*2.5,float(i)*5.4,-3.0+sin(i*.8)*.8) if i>0 else Vector3.ZERO
  islands.append(p)
  if i>0:
   box(world,p-Vector3(0,.25,0),Vector3(2.8,.5,3.2),Color("9e693c"))
   for j in range(5):
    box(world,p+Vector3(0,.03,-1.2+j*.6),Vector3(2.8,.15,.55),Color("c18b50"))
  if i==12:
   cylinder(world,p+Vector3.UP*1.5,.07,3,Color.WHITE)
   box(world,p+Vector3(.5,2.7,0),Vector3(1,.6,.08),Color("ffce45"))
   continue
  var next_side:=1 if i%2==0 else -1
  var a:=Vector3(next_side*3.6,float(i+1)*5.4+3.0,-3.8)
  var node:=Node3D.new()
  world.add_child(node)
  node.position=a
  anchors.append(node)
  bases.append(a)
  var kind:=i%6
  modes.append(kind)
  var ring:=TorusMesh.new()
  ring.inner_radius=.28
  ring.outer_radius=.52
  var r:=shape(node,ring,Vector3.ZERO,colors[kind])
  r.rotation_degrees.x=90
  ball(node,Vector3.ZERO,.18,Color("49d9ff"))
func _unhandled_input(event):
 if paused or menu: return
 if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
  if event.pressed:
   if phase==4:
    build()
    return
   if phase==5:
    stage+=1
    build()
    return
   if phase==0 or (phase==3 and canyon):
    attach()
  else:
   held=false
   if phase==2:
    launch()
func attach():
 if index>=anchors.size(): return
 selected=index
 if canyon:
  if phase==3 and selected+1<anchors.size() and hero.position.y>islands[index+1].y+1.0:
   selected+=1
  if hero.position.distance_to(anchors[selected].position)>12.0: return
  rope_length=hero.position.distance_to(anchors[selected].position)
  last_anchor=anchors[selected].position
  if phase==0: velocity=Vector3(0,2,-2)
  held=true
  clock=0
  phase=2
  beep(480)
  return
 beep(480)
 held=true
 start=hero.position
 clock=0
 phase=1
func launch():
 if selected<0: return
 if canyon:
  phase=3
  clock=0
  cable.visible=false
  beep(720)
  return
 var k:=modes[selected]
 flight_error=Vector3.ZERO
 flight_duration=1.0
 if phase==2 and k in [1,2,3,4]:
  var timing:=sin(clock*3.0) if k!=4 else sin(age*1.7)
  if timing<-.35:
   phase=4
   cable.visible=false
   return
  if timing>.75:
   perfect+=1
   coins+=2
  flight_error=Vector3((1.0-timing)*1.5,0,(1.0-timing)*1.1)
  flight_duration=.95+timing*.20
 start=hero.position
 target=islands[selected+1]+Vector3.UP*.8
 if canyon:
  flight_duration=1.0
  flight_error*=.25
 clock=0
 beep(720)
 phase=3
 cable.visible=false
func _physics_process(dt):
 if menu: return
 if paused:
  status.text="PAUSED"
  return
 age+=dt
 if phase<4: total_time+=dt
 for h in hazards:
  h.rotate_y(dt*(1.5+stage*.08))
 if phase==4:
  if not overlay.visible: show_overlay("TRY AGAIN","RETRY")
  hero.position.y-=dt*5
  hero.rotate_z(dt*2)
 for i in range(anchors.size()):
  if modes[i]==4:
   anchors[i].position=bases[i]+Vector3(sin(age*1.7)*1.8,0,0)
 if phase==1:
  clock+=dt
  var a:=anchors[selected].position
  hero.position=start.lerp(a+Vector3(0,-2,1),smoothstep(0,1,clock/.42))
  if clock>=.42:
   phase=2
   clock=0
   if not held: launch()
 elif phase==2 and canyon:
  clock+=dt
  var a:=anchors[selected].position
  var radial:Vector3=(hero.position-a).normalized()
  var pull:Vector3=(a-hero.position).normalized()
  rope_length=maxf(2.1,rope_length-dt*4.5)
  velocity+=Vector3(0,-9.8,0)*dt
  velocity+=pull*dt*9.0
  velocity-=radial*velocity.dot(radial)
  var tangent:Vector3=Vector3.UP-radial*radial.dot(Vector3.UP)
  velocity+=tangent*dt*15.0
  velocity=velocity.limit_length(15.0)
  hero.position+=velocity*dt
  var offset:Vector3=hero.position-a
  hero.position=a+offset.normalized()*rope_length
  last_anchor=a
  if not held: launch()
 elif phase==2:
  clock+=dt
  var a:=anchors[selected].position
  var k:=modes[selected]
  var t:=clock*3.0
  match k:
   0: hero.position=a+Vector3(0,-1.3,-clock*2)
   1: hero.position=a+Vector3(0,-2.5*cos(sin(t)*1.15),2.5*sin(sin(t)*1.15))
   2: hero.position=a+Vector3(2.4*sin(t),-1.5,2.4*cos(t))
   3: hero.position=a+Vector3(0,-2.4*cos(t),2.4*sin(t))
   4: hero.position=a+Vector3(0,-2,0)
   5: hero.position=a+Vector3(0,-2,0)
  if k==5 and clock>1.15:
   phase=4
   cable.visible=false
  elif clock>2.5 or (k==0 and clock>.25):
   launch()
 elif phase==3 and canyon:
  clock+=dt
  var previous_y:float=hero.position.y
  velocity.y-=9.8*dt
  hero.position+=velocity*dt
  for j in range(index+1,islands.size()):
   var p:Vector3=islands[j]+Vector3.UP*.8
   if velocity.y<=0 and previous_y>=p.y and hero.position.y<=p.y and absf(hero.position.x-p.x)<1.35 and absf(hero.position.z-p.z)<1.5:
    hero.position=p
    velocity=Vector3.ZERO
    coins+=j-index
    index=j
    phase=5 if index>=anchors.size() else 0
    beep(920)
    break
  if phase==3 and (hero.position.y<islands[index].y-7 or absf(hero.position.x)>4.0 or clock>8):
   phase=4
 elif phase==3:
  clock+=dt
  var t:=clampf(clock/flight_duration,0,1)
  hero.position=start.lerp(target+flight_error,t)+Vector3.UP*sin(t*PI)*2.1
  if t>=1:
   if hero.position.distance_to(target)>3.2:
    phase=4
    return
   beep(920)
   coins+=1
   index=selected+1
   phase=5 if index>=anchors.size() else 0
 for j in range(limbs.size()):
  limbs[j].rotation.x=sin(age*12+j*PI*.5)*.18 if phase==0 else -.6 if j%2==1 else .35
 if phase==3:
  for h in hazards:
   if hero.position.distance_to(h.position)<1.0:
    phase=4
    break
 if phase==1 or phase==2:
  var a:=anchors[selected].position
  var b:=hero.position+Vector3(.37,.22,-.38)
  cable.visible=true
  cable.position=(a+b)*.5
  cable.scale=Vector3(1,a.distance_to(b),1)
  cable.quaternion=Quaternion(Vector3.UP,(a-b).normalized())
 var desired:=hero.position+Vector3(0.0,0.3,5.8) if canyon else hero.position+Vector3(0.65,1.65,3.8)
 camera.position=camera.position.lerp(desired,minf(1,dt*5))
 aim_camera()
 if phase==5 and not overlay.visible: show_overlay("STAGE COMPLETE!","NEXT STAGE")
 progress.value=index
 status.text="STAGE %02d   |   %d / 12   |   %d" % [stage,index,coins]
 if phase==0:
  status.text+="\n"+names[modes[index]]+"  •  HOLD"
 elif phase==2:
  status.text+="\nRELEASE  •  "+names[modes[selected]]
 elif phase==3 and canyon:
  status.text+="\nTAP TO GRAPPLE AGAIN"
 elif phase==4:
  status.text+="\nMISSED  •  TAP TO RETRY"
 elif phase==5:
  status.text+="\nCOMPLETE  •  TAP FOR NEXT"
 hud.text="ISLAND HOOK   %02d\n%d / 12" % [stage,index]
 if phase==0: hud.text+="\nTAP TO GRAPPLE"
 if phase==4: hud.text+="\nMISSED! TAP TO RETRY"
 if phase==5: hud.text+="\nCOMPLETE! TAP FOR NEXT"
