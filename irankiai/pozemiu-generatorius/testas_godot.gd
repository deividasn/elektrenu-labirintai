extends SceneTree
# godot --headless --script testas_godot.gd -- <isvestis.txt>
func _init() -> void:
	var temos := ["ola", "lava", "ledas", "katakombos", "samanos"]
	var out := []
	var t0 := Time.get_ticks_msec()
	for tema in temos:
		for k in [8, 24, 48]:
			for s in range(1, 41):
				var d := PozemiuGeneratorius.generuoti({"seka": s * 7919, "kambariai": k, "tema": tema})
				out.append("%s %d %d %d %d %d %d %d %d %s" % [tema, k, s * 7919, PozemiuGeneratorius.kontr_suma(d), d.W, d.H, d.entrance, d.boss, d.props.size() * 1000 + d.spawns.size(), d.name])
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	print("GD baigta ", out.size(), " per ", Time.get_ticks_msec() - t0, " ms")
	quit()
