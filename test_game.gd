extends SceneTree
func _initialize():
 call_deferred("run")
func run():
 var game=load("res://main.tscn").instantiate()
 root.add_child(game)
 await process_frame
 game.stage=1
 game.build()
 game.menu_action()
 await process_frame
 game.attach()
 await create_timer(.6).timeout
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://review/playing.png")
 game.held=false
 if game.phase==2: game.launch()
 await create_timer(1.0).timeout
 if game.index!=1:
  push_error("Traversal failed")
  quit(1)
  return
 quit()
