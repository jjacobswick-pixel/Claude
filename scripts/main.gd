extends Node3D
## Starts the game, and handles menus, winning and dying.

const SETTINGS := "user://settings.cfg"

var world: World
var player: Player
var hud: Hud
var inventory: Inventory
var kills := 0
var total := 0
var quality := 1
var over := false

func _ready() -> void:
	Game.main = self
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_controls()
	world = World.new()
	add_child(world)
	player = Player.new()
	Game.player = player
	player.position = World.START + Vector3.UP * (world.height(World.START.x, World.START.z) + 0.2)
	add_child(player)
	for c in World.CACHES:
		_cache(c[0], c[1])
	for b in World.BRUTES:
		_brute(b, false)
	_brute(World.CHAMPION, true)
	hud = Hud.new()
	add_child(hud)
	inventory = Inventory.new()
	add_child(inventory)
	_load_settings()
	for s in [["jungle", -9.0, World.START], ["hum", -2.0, Vector3(0, 3, -60)]]:
		var a: Node = AudioStreamPlayer.new() if s[0] == "jungle" else AudioStreamPlayer3D.new()
		var w: AudioStreamWAV = Look.sound(s[0]).duplicate()
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = w.data.size() / 2
		a.stream = w
		a.volume_db = s[1]
		add_child(a)
		if a is AudioStreamPlayer3D:
			a.global_position = s[2]
			a.unit_size = 6.0
		a.play()
	var args := OS.get_cmdline_user_args()
	if args and ResourceLoader.exists("res://tests/%s.gd" % args[0]):
		add_child(load("res://tests/%s.gd" % args[0]).new())
	else:
		hud.show_menu(true)

func _controls() -> void:
	var keys := {forward = KEY_W, back = KEY_S, left = KEY_A, right = KEY_D, run = KEY_SHIFT, crouch = KEY_CTRL, jump = KEY_SPACE, reload = KEY_R, use = KEY_E, heal = KEY_H, inventory = KEY_TAB, menu = KEY_ESCAPE}
	for k in keys:
		InputMap.add_action(k)
		var e := InputEventKey.new()
		e.physical_keycode = keys[k]
		InputMap.action_add_event(k, e)
	for m in {fire = MOUSE_BUTTON_LEFT, aim = MOUSE_BUTTON_RIGHT}.keys():
		InputMap.add_action(m)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT if m == "fire" else MOUSE_BUTTON_RIGHT
		InputMap.action_add_event(m, e)

func _cache(id: String, at: Vector3) -> void:
	var c := Cache.of_part(id)
	c.position = Vector3(at.x, world.height(at.x, at.z), at.z)
	add_child(c)

func _brute(at: Vector3, champion: bool) -> void:
	var b := Brute.new()
	b.champion = champion
	b.position = Vector3(at.x, world.height(at.x, at.z) + 0.1, at.z)
	add_child(b)
	total += 1

func say(text: String) -> void:
	hud.say(text)

func brute_died(b: Brute) -> void:
	kills += 1
	if b.champion:
		_cache(World.PRIZE[0], World.PRIZE[1] + Vector3(0, 0, 2.2))
		say("The champion falls. Something it was guarding rises from the floor.")
	elif kills == total:
		say("The jungle goes quiet. Every brute is down.")

func player_died() -> void:
	over = true
	hud.show_death()

func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func set_quality(q: int) -> void:
	quality = q
	world.set_quality(q)

func _load_settings() -> void:
	var c := ConfigFile.new()
	c.load(SETTINGS)
	set_quality(clampi(c.get_value("video", "quality", 1), 0, 3))
	player.sensitivity = c.get_value("input", "sensitivity", 0.0022)

func save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("video", "quality", quality)
	c.set_value("input", "sensitivity", player.sensitivity)
	c.save(SETTINGS)
