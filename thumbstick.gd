extends Control

const RADIUS:=48.0
var center:=Vector2.ZERO
var thumb:=Vector2.ZERO
var active:=false

func _draw():
	var origin:=center if active else Vector2(82,size.y-100)
	draw_circle(origin,RADIUS,Color("#152421a8"),true,-1,true)
	draw_arc(origin,RADIUS,0,TAU,60,Color("#cfb680bc"),1.8,true)
	draw_circle(origin+thumb*34,19,Color("#e5d5afdc"),true,-1,true)
	draw_circle(origin+thumb*34,13,Color("#665d4e"),true,-1,true)

func show_input(point:Vector2,value:Vector2,engaged:bool):
	center=point
	thumb=value
	active=engaged
	queue_redraw()
