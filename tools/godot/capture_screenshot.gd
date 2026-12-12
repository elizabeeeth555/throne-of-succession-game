# 指定シーンを起動して数フレーム描画し、ビューポートをPNGに保存して終了する。
# 使い方（ユーザー引数は -- の後ろ）:
#   godot --path game --rendering-driver opengl3 -s <このファイル> -- res://Screens/TitleScreen.tscn /tmp/title.png
# ヘッドレスでは描画されないので、Xvfb 等の仮想ディスプレイ上で動かす（tools/capture.sh を使う）。
extends SceneTree

const SETTLE_FRAMES := 5


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("CAPTURE FAIL: 引数は <scene_path> <out_png>")
		quit(2)
		return
	var packed := ResourceLoader.load(args[0], "PackedScene") as PackedScene
	if packed == null:
		printerr("CAPTURE FAIL: シーンを読めない: " + args[0])
		quit(1)
		return
	root.add_child(packed.instantiate())
	for i in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.save_png(args[1]) != OK:
		printerr("CAPTURE FAIL: PNGを保存できない: " + args[1])
		quit(1)
		return
	print("CAPTURE OK: %s (%dx%d)" % [args[1], image.get_width(), image.get_height()])
	quit(0)
