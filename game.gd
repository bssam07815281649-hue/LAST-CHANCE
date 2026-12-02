extends Node2D
var p := Vector2(270,0)
var v := Vector2(100,-120)
var anchor := Vector2.ZERO
var attached := false
var rope := 0.0
var lava := 250.0
var cam := -650.0
var elapsed := 0.0
var state := 0
var points: Array[Vector2] = []
var broken := {}
var strain := 0.0
var best := 0.0
var selected := -1
func _ready():
 reset()
func reset():
 p=Vector2(270,0)
 v=Vector2(100,-120)
 lava=250
 cam=-650
 elapsed=0
 state=0
 attached=false
 best=0
 points.clear()
 broken.clear()
 for i in range(1,29):
  points.append(Vector2(95 if i%2==0 else 445,-i*145.0))
func _input(event):
 if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
  if event.pressed:
   if state>=2:
    reset()
    return
   state=1
   selected=-1
   var dist := 460.0
   for i in range(points.size()):
    var q := points[i]
    if not broken.has(i) and q.y<p.y-45 and p.distance_to(q)<dist:
     dist=p.distance_to(q)
     selected=i
   if selected>=0:
    anchor=points[selected]
    rope=dist
    attached=true
    strain=0
  else:
   attached=false
func _physics_process(dt):
 if state==1:
  elapsed+=dt
  lava-=(85+elapsed*.7)*dt
  v.y+=520*dt
  if attached:
   strain+=dt
   rope=maxf(85,rope-155*dt)
   var n := (anchor-p).normalized()
   v+=n*440*dt
   if strain>1.1 and selected%5==0:
    broken[selected]=true
    attached=false
  v=v.limit_length(780)
  p+=v*dt
  if attached and p.distance_to(anchor)>rope:
   var n := (p-anchor).normalized()
   p=anchor+n*rope
   v-=n*maxf(0,v.dot(n))
  if p.x<35 or p.x>505:
   p.x=clampf(p.x,35,505)
   v.x*=-.65
  best=maxf(best,-p.y)
  cam=lerpf(cam,minf(cam,p.y-580),minf(1,dt*5))
  if p.y+20>lava:
   state=2
   attached=false
  if p.y< -3900:
   state=3
   attached=false
 queue_redraw()
func screen(q:Vector2)->Vector2:
 return q-Vector2(0,cam)
func _draw():
 draw_rect(Rect2(0,0,540,960),Color("8bd8e4"))
 for i in range(8):
  var y := fposmod(i*180-cam*.15,1200)-180
  draw_colored_polygon(PackedVector2Array([Vector2(0,y+230),Vector2(130,y),Vector2(340,y+230)]),Color("6baab7"))
 for i in range(-2,34):
  var y := -i*145.0-cam
  if y< -200 or y>1100: continue
  for side in [0,1]:
   var x := 0.0 if side==0 else 540.0
   var d := 1.0 if side==0 else -1.0
   draw_colored_polygon(PackedVector2Array([Vector2(x,y-80),Vector2(x+d*(65+20*sin(i*2.0)),y-55),Vector2(x+d*40,y+80),Vector2(x,y+80)]),Color("554650"))
 for i in range(points.size()):
  if broken.has(i): continue
  var q := screen(points[i])
  draw_circle(q,23,Color("78606a"))
  draw_circle(q,12,Color("ff795a") if i%5==0 else Color("ffd35c"))
  draw_circle(q,5,Color.WHITE)
 var ly := lava-cam
 if ly<960:
  draw_rect(Rect2(0,maxf(0,ly),540,960-maxf(0,ly)),Color("ef491f"))
  for i in range(19):
   draw_circle(Vector2(i*30,ly+sin(i+elapsed*5)*7),17,Color("ffad36"))
 var s := screen(p)
 if attached: draw_line(screen(anchor),s,Color("ffe1a1"),5,true)
 draw_circle(s+Vector2(0,-15),15,Color("ffcf92"))
 draw_line(s,s+Vector2(0,23),Color("e75a36"),21,true)
 for d in [-1,1]:
  draw_line(s+Vector2(0,5),s+Vector2(d*18,-8+sin(elapsed*12)*8),Color("ffcf92"),7,true)
  draw_line(s+Vector2(0,20),s+Vector2(d*12,35+cos(elapsed*12)*7),Color("34485d"),8,true)
 draw_rect(Rect2(25,28,490,14),Color("34485d"))
 draw_rect(Rect2(25,28,490*clampf(best/3900,0,1),14),Color("b5f55c"))
 var f := ThemeDB.fallback_font
 draw_string(f,Vector2(25,78),str(int(best/10))+" m",HORIZONTAL_ALIGNMENT_LEFT,-1,26,Color("253b50"))
 if state==0 or state>=2:
  draw_rect(Rect2(35,380,470,175),Color(.08,.12,.18,.85))
  var label := "HOLD TO SWING" if state==0 else ("ESCAPED!" if state==3 else "TRY AGAIN")
  draw_string(f,Vector2(50,450),label,HORIZONTAL_ALIGNMENT_CENTER,440,34,Color.WHITE)
  draw_string(f,Vector2(50,505),"RELEASE TO FLY" if state==0 else "TAP",HORIZONTAL_ALIGNMENT_CENTER,440,24,Color("ffd35c"))
