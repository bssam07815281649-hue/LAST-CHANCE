extends SceneTree
func _initialize():
 call_deferred("run")
func run():
 var game=load("res://main.tscn").instantiate()
 root.add_child(game)
 await process_frame
 var event=InputEventScreenTouch.new()
 event.pressed=true
 game._input(event)
 await create_timer(.65).timeout
 if not game.attached:
  push_error("Initial attachment failed")
  quit(1)
  return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://review/playing.png")
 event.pressed=false
 game._input(event)
 if game.attached:
  quit(1)
  return
 await create_timer(.25).timeout
 print("Touch and release passed")
 quit()
