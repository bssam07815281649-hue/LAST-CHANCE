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
func _ready():
 var env:=WorldEnvironment.new()
 var e:=Environment.new()
 e.background_mode=Environment.BG_COLOR
 e.background_color=Color("a5e9f4")
 e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 e.ambient_light_color=Color("d8f5ff")
 e.ambient_light_energy=.8
 env.environment=e
 add_child(env)
 var sun:=DirectionalLight3D.new()
 sun.rotation_degrees=Vector3(-55,-35,0)
 sun.shadow_enabled=true
 add_child(sun)
 camera=Camera3D.new()
 add_child(camera)
 camera.current=true
 camera.fov=65
 var layer:=CanvasLayer.new()
 add_child(layer)
 hud=Label.new()
 layer.add_child(hud)
 hud.position=Vector2(18,22)
 hud.add_theme_font_size_override("font_size",24)
 hud.visible=false
 panel=PanelContainer.new()
 layer.add_child(panel)
 panel.position=Vector2(16,18)
 panel.size=Vector2(508,110)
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
 pause_button.position=Vector2(460,150)
 pause_button.size=Vector2(60,60)
 layer.add_child(pause_button)
 pause_button.pressed.connect(toggle_pause)
 overlay=PanelContainer.new()
 layer.add_child(overlay)
 overlay.position=Vector2(35,350)
 overlay.size=Vector2(470,220)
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
 water=box(world,Vector3(0,-4,-85),Vector3(180,.4,240),Color("26c7df"))
 for j in range(36):
  var wave:=box(world,Vector3(sin(j*13.1)*22,-3.77,-j*5.0),Vector3(2.5,.025,.09),Color("9af0f2"))
  wave.rotation.y=sin(j)*.5
 for i in range(13):
  var x:=sin(i*1.7+stage*.3)*5.5 if i>0 else 0.0
  var p:=Vector3(x,float(i%3)*.7,-i*12.0)
  islands.append(p)
  cylinder(world,p-Vector3(0,1.7,0),3.8,3.2,Color("b5a598"))
  cylinder(world,p-Vector3(0,.05,0),3.9,.35,Color("85ce54"))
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
   var q:=p+Vector3(-2.7+j*.7,0,-1.8)
   cylinder(world,q+Vector3.UP*.65,.18,1.3,Color("936542"))
   ball(world,q+Vector3.UP*1.55,.72,Color("59b94b"))
  for j in range(4):
   ball(world,p+Vector3(2.8*cos(j*1.5),-1.7,2.8*sin(j*1.5)),.85,Color("a9bac3"))
  if i==12:
   cylinder(world,p+Vector3(0,1.5,0),.07,3,Color.WHITE)
   box(world,p+Vector3(.5,2.7,0),Vector3(1,.6,.08),Color("ffce45"))
   continue
  var next_x:=sin((i+1)*1.7+stage*.3)*5.5
  var a:=Vector3((x+next_x)*.5,p.y+4.3,p.z-6)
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
  mat.emission_energy_multiplier=.8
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
 hero=Node3D.new()
 world.add_child(hero)
 hero.position=islands[0]+Vector3.UP*.8
 ball(hero,Vector3(0,.65,0),.28,Color("ffd3a0"))
 box(hero,Vector3(0,.16,0),Vector3(.46,.65,.3),Color("285c91"))
 for side in [-1,1]:
  limbs.append(box(hero,Vector3(side*.16,-.38,0),Vector3(.18,.48,.2),Color("263e55")))
  limbs.append(box(hero,Vector3(side*.34,.15,0),Vector3(.16,.55,.17),Color("ffd3a0")))
 box(hero,Vector3(0,.42,.36),Vector3(.32,.14,.6),Color("ef5547"))
 cable=cylinder(world,Vector3.ZERO,.045,1,Color("ffe5a1"))
 cable.visible=false
 camera.position=hero.position+Vector3(0,7,10)
 camera.look_at(hero.position+Vector3(0,1,-4))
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
   if phase==0:
    attach()
  else:
   held=false
   if phase==2:
    launch()
func attach():
 if index>=anchors.size(): return
 selected=index
 beep(480)
 held=true
 start=hero.position
 clock=0
 phase=1
func launch():
 if selected<0: return
 var k:=modes[selected]
 flight_error=Vector3.ZERO
 flight_duration=.72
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
  flight_duration=.65+timing*.16
 start=hero.position
 target=islands[selected+1]+Vector3.UP*.8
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
  var b:=hero.position+Vector3.UP*.3
  cable.visible=true
  cable.position=(a+b)*.5
  cable.scale=Vector3(1,a.distance_to(b),1)
  cable.quaternion=Quaternion(Vector3.UP,(a-b).normalized())
 var desired:=hero.position+Vector3(0,7,10)
 camera.position=camera.position.lerp(desired,minf(1,dt*5))
 camera.look_at(hero.position+Vector3(0,1,-4))
 if phase==5 and not overlay.visible: show_overlay("STAGE COMPLETE!","NEXT STAGE")
 progress.value=index
 status.text="STAGE %02d   |   %d / 12   |   %d" % [stage,index,coins]
 if phase==0:
  status.text+="\n"+names[modes[index]]+"  •  HOLD"
 elif phase==2:
  status.text+="\nRELEASE  •  "+names[modes[selected]]
 elif phase==4:
  status.text+="\nMISSED  •  TAP TO RETRY"
 elif phase==5:
  status.text+="\nCOMPLETE  •  TAP FOR NEXT"
 hud.text="ISLAND HOOK   %02d\n%d / 12" % [stage,index]
 if phase==0: hud.text+="\nTAP TO GRAPPLE"
 if phase==4: hud.text+="\nMISSED! TAP TO RETRY"
 if phase==5: hud.text+="\nCOMPLETE! TAP FOR NEXT"
