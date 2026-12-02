# Požemių generatorius (GDScript, Godot 4.6) – generatorius.js kopija.
# Ta pati sėkla duoda tą patį tinklelį kaip JS versija (tikrinama testas_godot.gd per kontr_suma()).
# Pagrindas: „Dungeon Forge“ (majidmanzarpour/threejs-procedural-dungeon, MIT) – LICENSE_dungeon_forge.txt.
#
# Naudojimas:
#   var d := PozemiuGeneratorius.generuoti({"seka": 12345, "kambariai": 24, "kilpos": 0.18, "dekoras": 1.0, "tema": "lava"})
#   d.W, d.H, d.grid[y * d.W + x] (0 tuščia, 1 grindys, 2 siena, 3 bala), d.rooms[i].type, d.entrance, d.boss,
#   d.spawns, d.props, d.torches, d.arches, d.pools, d.bfs
class_name PozemiuGeneratorius
extends RefCounted

const VERSIJA := "0.1.0"
const TUSCIA := 0
const GRINDYS := 1
const SIENA := 2
const BALA := 3
const M32 := 0xFFFFFFFF

const TEMOS := {
	"ola": {"pavadinimas": "Senoji ola", "pools": null,
		"vardaiA": ["Užmiršta", "Senoji", "Tylioji", "Pamiršta", "Gilioji"], "vardaiB": ["ola", "urvas", "slėptuvė", "gelmė"]},
	"lava": {"pavadinimas": "Lavos gelmės", "pools": {"mode": 0, "amount": 0.16, "pits": 2},
		"vardaiA": ["Karštoji", "Rusenanti", "Ugninė", "Pelenų", "Žarijų"], "vardaiB": ["gelmė", "kalvė", "ola", "krosnis"]},
	"ledas": {"pavadinimas": "Ledo rūmai", "pools": {"mode": 1, "amount": 0.0, "pits": 0}, "lakes": true, "icicles": true,
		"vardaiA": ["Ledinė", "Šerkšnota", "Sušalusi", "Baltoji", "Žiemos"], "vardaiB": ["salė", "ola", "pilis", "gelmė"]},
	"katakombos": {"pavadinimas": "Katakombos", "pools": {"mode": 3, "amount": 0.05, "pits": 1}, "graveyards": true, "bones": true,
		"vardaiA": ["Prosenelių", "Tamsioji", "Šešėlių", "Senųjų", "Vėlių"], "vardaiB": ["katakombos", "rūsiai", "kapavietė", "kriptos"]},
	"samanos": {"pavadinimas": "Samanų urvai", "pools": {"mode": 2, "amount": 0.05, "pits": 1}, "roots": true, "shafts": true,
		"vardaiA": ["Samanota", "Žalioji", "Šaknų", "Nendrių", "Miško"], "vardaiB": ["ola", "urvai", "pakalnė", "gelmė"]},
}
const VIETOS := ["Elektrėnų", "Vievio", "Kietaviškių", "Semeliškių", "Pastrėvio", "Abromiškių", "Beižionių", "Kazokiškių"]

# ---------------- RNG (mulberry32, tikslus JS atitikmuo) ----------------
class Rng:
	var a: int
	func _init(s: int) -> void:
		a = s & 0xFFFFFFFF
	static func imul(x: int, y: int) -> int:
		x &= 0xFFFFFFFF
		y &= 0xFFFFFFFF
		var lo := (x * (y & 0xFFFF)) & 0xFFFFFFFF
		var hi := ((x * (y >> 16)) & 0xFFFF) << 16
		return (lo + hi) & 0xFFFFFFFF
	func raw() -> float:
		a = (a + 0x6D2B79F5) & 0xFFFFFFFF
		var t := imul(a ^ (a >> 15), 1 | a)
		t = ((t + imul(t ^ (t >> 7), 61 | t)) & 0xFFFFFFFF) ^ t
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0
	func f(lo: float, hi: float) -> float:
		return lo + raw() * (hi - lo)
	func i(lo: int, hi: int) -> int:
		return lo + int(floor(raw() * float(hi - lo + 1)))
	func pick(arr: Array):
		return arr[int(floor(raw() * arr.size()))]
	func chance(p: float) -> bool:
		return raw() < p

static func _jsround(x: float) -> int:
	return int(floor(x + 0.5))

static func _ceil(x: float) -> int:
	return int(ceil(x))

static func _floor(x: float) -> int:
	return int(floor(x))

# ---------------- Delaunay (Bowyer–Watson) ----------------
static func _delaunay(px: PackedFloat64Array, py: PackedFloat64Array) -> Array:
	var n := px.size()
	if n < 2:
		return []
	if n == 2:
		return [[0, 1]]
	var P: Array = []
	for i in n:
		P.append({"x": px[i] + fmod(i * 0.618033, 1.0) * 1e-3, "y": py[i] + fmod(i * 0.414213, 1.0) * 1e-3, "i": i})
	var minX := 1e18; var minY := 1e18; var maxX := -1e18; var maxY := -1e18
	for p in P:
		if p.x < minX: minX = p.x
		if p.y < minY: minY = p.y
		if p.x > maxX: maxX = p.x
		if p.y > maxY: maxY = p.y
	var dm: float = max(maxX - minX, maxY - minY, 1.0)
	var mx := (minX + maxX) / 2.0
	var my := (minY + maxY) / 2.0
	var s1 := {"x": mx - 30 * dm, "y": my - dm, "i": -1}
	var s2 := {"x": mx, "y": my + 30 * dm, "i": -2}
	var s3 := {"x": mx + 30 * dm, "y": my - dm, "i": -3}
	var tris: Array = [_mk_tri(s1, s2, s3)]
	for p in P:
		var bad: Array = []
		var edges: Array = []
		for t in tris:
			if (p.x - t.ccx) * (p.x - t.ccx) + (p.y - t.ccy) * (p.y - t.ccy) < t.r2:
				bad.append(t)
		for t in bad:
			for e in 3:
				edges.append([t.v[e], t.v[(e + 1) % 3]])
		var poly: Array = []
		for i in edges.size():
			var shared := false
			for j in edges.size():
				if i == j:
					continue
				var a = edges[i]; var b = edges[j]
				if (is_same(a[0], b[0]) and is_same(a[1], b[1])) or (is_same(a[0], b[1]) and is_same(a[1], b[0])):
					shared = true
					break
			if not shared:
				poly.append(edges[i])
		var keep: Array = []
		for t in tris:
			var isbad := false
			for b in bad:
				if is_same(b, t):
					isbad = true
					break
			if not isbad:
				keep.append(t)
		tris = keep
		for e in poly:
			tris.append(_mk_tri(e[0], e[1], p))
	var seen := {}
	var out: Array = []
	for t in tris:
		if t.v[0].i < 0 or t.v[1].i < 0 or t.v[2].i < 0:
			continue
		for e in 3:
			var a: int = t.v[e].i
			var b: int = t.v[(e + 1) % 3].i
			var lo: int = min(a, b)
			var hi: int = max(a, b)
			var k := lo * 4096 + hi
			if not seen.has(k):
				seen[k] = true
				out.append([lo, hi])
	return out

static func _mk_tri(a: Dictionary, b: Dictionary, c: Dictionary) -> Dictionary:
	var t := {"v": [a, b, c], "ccx": 0.0, "ccy": 0.0, "r2": INF}
	var d: float = 2.0 * (a.x * (b.y - c.y) + b.x * (c.y - a.y) + c.x * (a.y - b.y))
	if abs(d) < 1e-12:
		return t
	var a2: float = a.x * a.x + a.y * a.y
	var b2: float = b.x * b.x + b.y * b.y
	var c2: float = c.x * c.x + c.y * c.y
	t.ccx = (a2 * (b.y - c.y) + b2 * (c.y - a.y) + c2 * (a.y - b.y)) / d
	t.ccy = (a2 * (c.x - b.x) + b2 * (a.x - c.x) + c2 * (b.x - a.x)) / d
	t.r2 = (a.x - t.ccx) * (a.x - t.ccx) + (a.y - t.ccy) * (a.y - t.ccy)
	return t

# ---------------- API ----------------
static func generuoti(p: Dictionary = {}) -> Dictionary:
	var params := {
		"seed": int(p.get("seka", 1)) & M32,
		"roomCount": clampi(_jsround(float(p.get("kambariai", 24))), 6, 60),
		"loopChance": float(p.get("kilpos", 0.18)),
		"decorDensity": float(p.get("dekoras", 1.0)),
		"themeKey": p.get("tema", "ola") if TEMOS.has(p.get("tema", "ola")) else "ola",
	}
	return generate_dungeon(params)

static func generate_dungeon(params: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var attempt := 0
	var sk: int = params.seed & M32
	var d: Dictionary = {}
	while attempt < 5:
		d = _try_generate(sk, params)
		if d.valid:
			break
		sk = (Rng.imul(sk, 9301) + 49297) & M32
		attempt += 1
	d.stats.genMs = (Time.get_ticks_usec() - t0) / 1000.0
	d.stats.attempts = attempt + 1
	return d

static func dienos_seka() -> int:
	var t := Time.get_date_dict_from_system()
	return t.year * 10000 + t.month * 100 + t.day

static func kontr_suma(d: Dictionary) -> int:
	var h := 0x811c9dc5
	var g: PackedByteArray = d.grid
	for i in g.size():
		h ^= g[i]
		h = Rng.imul(h, 0x01000193)
	return h & M32

# Stabilus rūšiavimas (kaip JS Array.sort): pagal raktą, lygius palieka pradine tvarka.
static func _stable_sort(arr: Array, key: Callable, desc: bool) -> Array:
	var tmp: Array = []
	for k in arr.size():
		tmp.append([key.call(arr[k]), k, arr[k]])
	tmp.sort_custom(func(a, b):
		if a[0] != b[0]:
			return a[0] > b[0] if desc else a[0] < b[0]
		return a[1] < b[1])
	var out: Array = []
	for e in tmp:
		out.append(e[2])
	return out

static func _try_generate(sk: int, params: Dictionary) -> Dictionary:
	var rng := Rng.new(sk)
	var N: int = params.roomCount
	var TH: Dictionary = TEMOS[params.themeKey]
	var pools_cfg = TH.get("pools")

	# 1. išbarstymas
	var R := sqrt(float(N)) * 4.6
	var rooms: Array = []
	var large: Array = []
	for i in N:
		var t := rng.raw()
		var w: int; var h: int; var arch: String
		if t < 0.45:
			arch = "s"; w = rng.i(5, 7); h = rng.i(5, 7)
		elif t < 0.85:
			arch = "m"; w = rng.i(8, 12); h = rng.i(8, 12)
		else:
			arch = "l"; w = rng.i(13, 18); h = rng.i(13, 18); large.append(i)
		var st := rng.raw()
		var shape := "rect" if st < 0.60 else ("ellipse" if st < 0.82 else "oct")
		var ang := rng.f(0.0, PI * 2.0)
		var rad := R * sqrt(rng.raw())
		rooms.append({"id": i, "cx": cos(ang) * rad, "cy": sin(ang) * rad, "w": w, "h": h, "arch": arch, "shape": shape,
			"sx0": cos(ang) * rad, "sy0": sin(ang) * rad, "type": "kova", "depth": 0, "difficulty": 0.2, "degree": 0,
			"lake": false, "grave": false})
	while large.size() < 2:
		var j := rng.i(0, N - 1)
		if rooms[j].arch != "l":
			rooms[j].arch = "l"; rooms[j].w = rng.i(13, 18); rooms[j].h = rng.i(13, 18); rooms[j].shape = "rect"; large.append(j)

	# 2. atskyrimas
	var PAD := 2.0
	var CX := PackedFloat64Array(); var CY := PackedFloat64Array(); var HW := PackedFloat64Array(); var HH := PackedFloat64Array()
	CX.resize(N); CY.resize(N); HW.resize(N); HH.resize(N)
	for i in N:
		CX[i] = rooms[i].cx; CY[i] = rooms[i].cy
		HW[i] = rooms[i].w / 2.0 + PAD / 2.0; HH[i] = rooms[i].h / 2.0 + PAD / 2.0
	for _iter in 300:
		var moved := false
		for i in N:
			for j in range(i + 1, N):
				var ox: float = HW[i] + HW[j] - absf(CX[i] - CX[j])
				if ox <= 0:
					continue
				var oy: float = HH[i] + HH[j] - absf(CY[i] - CY[j])
				if oy <= 0:
					continue
				moved = true
				if ox < oy:
					var s := -1.0 if CX[i] <= CX[j] else 1.0
					CX[i] += s * ox / 2.0; CX[j] -= s * ox / 2.0
				else:
					var s := -1.0 if CY[i] <= CY[j] else 1.0
					CY[i] += s * oy / 2.0; CY[j] -= s * oy / 2.0
		if not moved:
			break
	for i in N:
		rooms[i].cx = _jsround(CX[i]); rooms[i].cy = _jsround(CY[i])

	# 3. grafas: Delaunay -> MST -> kilpos
	var cxs := PackedFloat64Array(); var cys := PackedFloat64Array()
	for r in rooms:
		cxs.append(float(r.cx)); cys.append(float(r.cy))
	var del_edges: Array = _delaunay(cxs, cys)
	if del_edges.is_empty():
		for i in N - 1:
			del_edges.append([i, i + 1])
	var elen := func(a: int, b: int) -> float:
		var dx := cxs[a] - cxs[b]
		var dy := cys[a] - cys[b]
		return sqrt(dx * dx + dy * dy)

	var adj: Array = []
	for i in N:
		adj.append([])
	for idx in del_edges.size():
		var e = del_edges[idx]
		var w: float = elen.call(e[0], e[1])
		adj[e[0]].append({"b": e[1], "w": w, "idx": idx})
		adj[e[1]].append({"b": e[0], "w": w, "idx": idx})
	var inT := PackedByteArray(); inT.resize(N); inT[0] = 1
	var in_count := 1
	var mst_order: Array = []
	var mst_set := {}
	while in_count < N:
		var best = null
		for a in N:
			if inT[a]:
				for e in adj[a]:
					if not inT[e.b] and (best == null or e.w < best.w):
						best = e
		if best == null:
			break
		inT[best.b] = 1; in_count += 1
		if not mst_set.has(best.idx):
			mst_set[best.idx] = true; mst_order.append(best.idx)
	if in_count < N:
		return {"valid": false, "stats": {}}
	var mst_len_sum := 0.0
	for i in mst_order:
		mst_len_sum += elen.call(del_edges[i][0], del_edges[i][1])
	var mst_mean: float = mst_len_sum / max(1, mst_order.size())

	var edges: Array = []
	for idx in del_edges.size():
		var e = del_edges[idx]
		if mst_set.has(idx):
			edges.append({"a": e[0], "b": e[1], "isLoop": false, "isCritical": false})
		elif elen.call(e[0], e[1]) < mst_mean * 2.2 and rng.chance(params.loopChance):
			edges.append({"a": e[0], "b": e[1], "isLoop": true, "isCritical": false})
	for e in edges:
		rooms[e.a].degree += 1; rooms[e.b].degree += 1

	if N >= 20:
		var leaf_count := 0
		for i in N:
			if rooms[i].degree == 1: leaf_count += 1
		while leaf_count < 3:
			var bi := -1; var bs := -1.0
			for i in edges.size():
				var e = edges[i]
				if not e.isLoop: continue
				var s := (1 if rooms[e.a].degree == 2 else 0) + (1 if rooms[e.b].degree == 2 else 0)
				var L: float = elen.call(e.a, e.b)
				var score := s * 10000.0 + L
				if score > bs:
					bs = score; bi = i
			if bi < 0: break
			var e = edges[bi]
			rooms[e.a].degree -= 1
			if rooms[e.a].degree == 1: leaf_count += 1
			rooms[e.b].degree -= 1
			if rooms[e.b].degree == 1: leaf_count += 1
			edges.remove_at(bi)

	# 4. rolės
	var g_adj: Array = []
	for i in N:
		g_adj.append([])
	for i in edges.size():
		var e = edges[i]
		g_adj[e.a].append({"b": e.b, "i": i}); g_adj[e.b].append({"b": e.a, "i": i})
	var boss := 0
	for i in range(1, N):
		if rooms[i].w * rooms[i].h > rooms[boss].w * rooms[boss].h: boss = i
	var dist_from := func(src: int) -> PackedInt32Array:
		var D := PackedInt32Array(); D.resize(N); D.fill(-1); D[src] = 0
		var q: Array = [src]
		var hh := 0
		while hh < q.size():
			var a: int = q[hh]; hh += 1
			for e in g_adj[a]:
				if D[e.b] < 0:
					D[e.b] = D[a] + 1; q.append(e.b)
		return D
	var dB: PackedInt32Array = dist_from.call(boss)
	var entrance := -1; var bestD := -1
	for i in N:
		if i != boss and rooms[i].degree == 1 and dB[i] > bestD:
			bestD = dB[i]; entrance = i
	if entrance < 0:
		for i in N:
			if i != boss and dB[i] > bestD:
				bestD = dB[i]; entrance = i
	var dE: PackedInt32Array = dist_from.call(entrance)
	var max_depth := 1
	for i in N:
		if dE[i] > max_depth: max_depth = dE[i]
	for i in N:
		rooms[i].depth = max(0, dE[i])
		rooms[i].difficulty = min(1.0, 0.15 + 0.85 * (float(rooms[i].depth) / float(max_depth)))
	rooms[entrance].type = "iejimas"; rooms[entrance].difficulty = 0.0
	rooms[boss].type = "bosas"; rooms[boss].difficulty = 1.0

	var par := PackedInt32Array(); par.resize(N); par.fill(-1)
	var pe := PackedInt32Array(); pe.resize(N); pe.fill(-1)
	var vis := PackedByteArray(); vis.resize(N); vis[entrance] = 1
	var qq: Array = [entrance]
	var hq := 0
	while hq < qq.size():
		var a: int = qq[hq]; hq += 1
		for e in g_adj[a]:
			if not vis[e.b]:
				vis[e.b] = 1; par[e.b] = a; pe[e.b] = e.i; qq.append(e.b)
	var crit_order: Array = []
	var crit_set := {}
	var crit_len := 0
	var c := boss
	while c != -1:
		if not crit_set.has(c):
			crit_set[c] = true; crit_order.append(c)
		if pe[c] >= 0:
			edges[pe[c]].isCritical = true; crit_len += 1
		if c == entrance: break
		c = par[c]

	var leaves: Array = []
	for i in N:
		if i != entrance and i != boss and rooms[i].degree == 1: leaves.append(i)
	leaves = _stable_sort(leaves, func(i): return rooms[i].depth, true)
	for k in min(4, leaves.size()):
		rooms[leaves[k]].type = "lobis"

	var shrine_c: Array = []
	for i in N:
		var r = rooms[i]
		if r.type == "kova" and not crit_set.has(i) and r.depth > max_depth * 0.3 and r.depth < max_depth * 0.85:
			shrine_c.append(i)
	for k in 2:
		if shrine_c.is_empty(): break
		var j: int = shrine_c.pop_at(rng.i(0, shrine_c.size() - 1))
		rooms[j].type = "aukuras"
	var elite_c: Array = []
	for i in crit_order:
		var r = rooms[i]
		if r.type == "kova" and r.depth >= max_depth * 0.55 and r.depth <= max_depth * 0.85: elite_c.append(i)
	elite_c = _stable_sort(elite_c, func(i): return rooms[i].depth, false)
	for k in min(2, elite_c.size()):
		rooms[elite_c[elite_c.size() - 1 - k]].type = "elitas"

	# 4.5 temų pakeitimai
	if TH.get("lakes", false):
		var lc: Array = []
		for i in N:
			var r = rooms[i]
			if (r.type == "kova" or r.type == "elitas") and min(r.w, r.h) >= 9: lc.append(i)
		for k in 2:
			if lc.is_empty(): break
			rooms[lc.pop_at(rng.i(0, lc.size() - 1))].lake = true
	if TH.get("graveyards", false):
		var gc: Array = []
		for i in N:
			var r = rooms[i]
			if r.type == "kova" and r.shape != "ellipse" and min(r.w, r.h) >= 8: gc.append(i)
		for k in 3:
			if gc.is_empty(): break
			rooms[gc.pop_at(rng.i(0, gc.size() - 1))].grave = true

	# 5. iškirtimas
	var minX := 1000000000; var minY := 1000000000; var maxX := -1000000000; var maxY := -1000000000
	for r in rooms:
		minX = min(minX, r.cx - _ceil(r.w / 2.0)); maxX = max(maxX, r.cx + _ceil(r.w / 2.0))
		minY = min(minY, r.cy - _ceil(r.h / 2.0)); maxY = max(maxY, r.cy + _ceil(r.h / 2.0))
	var PADG := 5
	var offX := PADG - minX; var offY := PADG - minY
	var W := (maxX - minX) + PADG * 2 + 1
	var H := (maxY - minY) + PADG * 2 + 1
	for r in rooms:
		r.cx += offX; r.cy += offY; r.sx0 += offX; r.sy0 += offY

	var grid := PackedByteArray(); grid.resize(W * H)
	var room_id := PackedInt32Array(); room_id.resize(W * H); room_id.fill(-1)
	var corridor := PackedByteArray(); corridor.resize(W * H)

	for r in rooms:
		var rx: float = r.w / 2.0; var ry: float = r.h / 2.0; var sh: String = r.shape
		var ch: float = min(rx, ry) * 0.55
		var irx2 := 1.0 / (rx * rx); var iry2 := 1.0 / (ry * ry)
		var y0: int = max(0, _floor(r.cy - ry)); var y1: int = min(H - 1, _ceil(r.cy + ry))
		var x0: int = max(0, _floor(r.cx - rx)); var x1: int = min(W - 1, _ceil(r.cx + rx))
		for y in range(y0, y1 + 1):
			var dy: float = y - r.cy
			var ady: float = abs(dy)
			if ady > ry: continue
			for x in range(x0, x1 + 1):
				var dx: float = x - r.cx
				var adx: float = abs(dx)
				if adx > rx: continue
				var ok := true
				if sh == "ellipse":
					ok = dx * dx * irx2 + dy * dy * iry2 <= 1.0
				elif sh == "oct":
					ok = adx <= rx - ch or ady <= ry - ch or (adx - (rx - ch)) + (ady - (ry - ch)) <= ch
				if ok:
					grid[y * W + x] = GRINDYS; room_id[y * W + x] = r.id

	var stamp := func(x: int, y: int):
		if x >= 0 and y >= 0 and x < W and y < H and grid[y * W + x] != GRINDYS:
			grid[y * W + x] = GRINDYS; corridor[y * W + x] = 1
	var offs := func(w: int) -> Array:
		return [0] if w == 1 else ([0, 1] if w == 2 else [-1, 0, 1])
	var h_line := func(xa: int, xb: int, y: int, w: int):
		var o: Array = offs.call(w)
		for x in range(min(xa, xb), max(xa, xb) + 1):
			for k in o: stamp.call(x, y + k)
	var v_line := func(ya: int, yb: int, x: int, w: int):
		var o: Array = offs.call(w)
		for y in range(min(ya, yb), max(ya, yb) + 1):
			for k in o: stamp.call(x + k, y)

	for e in edges:
		var A = rooms[e.a]; var B = rooms[e.b]
		var w := 3 if e.isCritical else 2
		if not e.isCritical and (A.type == "lobis" or B.type == "lobis") and rng.chance(0.4): w = 1
		var ddx: int = abs(A.cx - B.cx); var ddy: int = abs(A.cy - B.cy)
		var ovX: float = min(A.cx + A.w / 2.0, B.cx + B.w / 2.0) - max(A.cx - A.w / 2.0, B.cx - B.w / 2.0)
		var ovY: float = min(A.cy + A.h / 2.0, B.cy + B.h / 2.0) - max(A.cy - A.h / 2.0, B.cy - B.h / 2.0)
		if ovX >= w + 2 and ddy > 0:
			var x := _jsround((max(A.cx - A.w / 2.0, B.cx - B.w / 2.0) + min(A.cx + A.w / 2.0, B.cx + B.w / 2.0)) / 2.0)
			v_line.call(A.cy, B.cy, x, w)
		elif ovY >= w + 2 and ddx > 0:
			var y := _jsround((max(A.cy - A.h / 2.0, B.cy - B.h / 2.0) + min(A.cy + A.h / 2.0, B.cy + B.h / 2.0)) / 2.0)
			h_line.call(A.cx, B.cx, y, w)
		elif rng.chance(0.5):
			h_line.call(A.cx, B.cx, A.cy, w); v_line.call(A.cy, B.cy, B.cx, w)
		else:
			v_line.call(A.cy, B.cy, A.cx, w); h_line.call(A.cx, B.cx, B.cy, w)

	for y in H:
		for x in W:
			if grid[y * W + x] != GRINDYS: continue
			for ny in range(max(0, y - 1), min(H - 1, y + 1) + 1):
				for nx in range(max(0, x - 1), min(W - 1, x + 1) + 1):
					if grid[ny * W + nx] == TUSCIA: grid[ny * W + nx] = SIENA

	var doorway := PackedByteArray(); doorway.resize(W * H)
	for y in H:
		for x in W:
			var ci := y * W + x
			if not corridor[ci]: continue
			if (x < W - 1 and room_id[ci + 1] >= 0) or (x > 0 and room_id[ci - 1] >= 0) or \
				(y < H - 1 and room_id[ci + W] >= 0) or (y > 0 and room_id[ci - W] >= 0):
				doorway[ci] = 1

	# 5.5 balos, ežerai, arkos
	var pools: Array = []
	if pools_cfg != null and pools_cfg.amount > 0:
		var cand: Array = []
		for y in range(1, H - 1):
			for x in range(1, W - 1):
				var ci := y * W + x
				if grid[ci] != SIENA or _near(doorway, W, H, x, y, 2): continue
				var nf := 0
				if grid[ci + 1] == GRINDYS: nf += 1
				if grid[ci - 1] == GRINDYS: nf += 1
				if grid[ci + W] == GRINDYS: nf += 1
				if grid[ci - W] == GRINDYS: nf += 1
				if nf == 1: cand.append(Vector2i(x, y))
		_shuffle(cand, rng)
		var target := _jsround(cand.size() * pools_cfg.amount)
		for s in cand:
			if pools.size() >= target: break
			var close := false
			for p in pools:
				if max(abs(p.x - s.x), abs(p.y - s.y)) < 3:
					close = true; break
			if close: continue
			grid[s.y * W + s.x] = BALA; pools.append(s)
		for p in pools:
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var nx: int = p.x + ox; var ny: int = p.y + oy
					if nx >= 0 and ny >= 0 and nx < W and ny < H and grid[ny * W + nx] == TUSCIA: grid[ny * W + nx] = SIENA
	if pools_cfg != null and pools_cfg.get("pits", 0) > 0:
		for r in rooms:
			if (r.type != "kova" and r.type != "elitas") or r.lake or r.grave: continue
			var n: int = min(pools_cfg.pits, int(floor(r.w * r.h / 45.0)) + 1)
			var guard := 0
			while n > 0 and guard < 40:
				guard += 1
				var x := rng.i(_floor(r.cx - r.w / 2.0) + 2, _ceil(r.cx + r.w / 2.0) - 2)
				var y := rng.i(_floor(r.cy - r.h / 2.0) + 2, _ceil(r.cy + r.h / 2.0) - 2)
				if not (x >= 0 and y >= 0 and x < W and y < H): continue
				var ci := y * W + x
				if room_id[ci] != r.id or grid[ci] != GRINDYS or doorway[ci]: continue
				var ok := true
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						if grid[(y + oy) * W + x + ox] != GRINDYS:
							ok = false; break
					if not ok: break
				if ok:
					for p in pools:
						if max(abs(p.x - x), abs(p.y - y)) < 4:
							ok = false; break
				if not ok: continue
				grid[ci] = BALA; pools.append(Vector2i(x, y)); n -= 1

	var lake_mask := PackedByteArray(); lake_mask.resize(W * H)
	var lake_cells: Array = []
	for r in rooms:
		if not r.lake: continue
		for y in range(_floor(r.cy - r.h / 2.0) + 2, _ceil(r.cy + r.h / 2.0) - 2 + 1):
			for x in range(_floor(r.cx - r.w / 2.0) + 2, _ceil(r.cx + r.w / 2.0) - 2 + 1):
				if not (x >= 0 and y >= 0 and x < W and y < H): continue
				var ci := y * W + x
				if room_id[ci] != r.id or grid[ci] != GRINDYS or doorway[ci]: continue
				var solid := false
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						if grid[(y + oy) * W + x + ox] != GRINDYS:
							solid = true; break
					if solid: break
				if not solid:
					lake_mask[ci] = 1; lake_cells.append(Vector2i(x, y))

	var arches: Array = []
	var aseen := PackedByteArray(); aseen.resize(W * H)
	for y in H:
		for x in W:
			var ci := y * W + x
			if not doorway[ci] or aseen[ci]: continue
			var rx := 0; var ry := 0
			if x < W - 1 and room_id[ci + 1] >= 0: rx = 1
			elif x > 0 and room_id[ci - 1] >= 0: rx = -1
			elif y < H - 1 and room_id[ci + W] >= 0: ry = 1
			else: ry = -1
			var px := 1 if rx == 0 else 0
			var py := 0 if rx == 0 else 1
			var ax0 := x; var ay0 := y; var ax1 := x; var ay1 := y
			while _in(ax0 - px, ay0 - py, W, H) and doorway[(ay0 - py) * W + ax0 - px] and not aseen[(ay0 - py) * W + ax0 - px]:
				ax0 -= px; ay0 -= py
			while _in(ax1 + px, ay1 + py, W, H) and doorway[(ay1 + py) * W + ax1 + px] and not aseen[(ay1 + py) * W + ax1 + px]:
				ax1 += px; ay1 += py
			var ln := 0
			var bx := ax0; var by := ay0
			while true:
				aseen[by * W + bx] = 1; ln += 1
				if bx == ax1 and by == ay1: break
				bx += px; by += py
			if ln <= 3:
				arches.append({"x": (ax0 + ax1) / 2.0, "y": (ay0 + ay1) / 2.0, "px": px, "py": py, "len": ln})

	# 6. BFS ir patikra
	var bfs := PackedInt32Array(); bfs.resize(W * H); bfs.fill(-1)
	var ei: int = rooms[entrance].cy * W + rooms[entrance].cx
	var total := W * H
	var floor_total := 0
	for i in total:
		if grid[i] == GRINDYS: floor_total += 1
	var reach := 0; var max_bfs := 0
	if grid[ei] == GRINDYS:
		var q := PackedInt32Array(); q.resize(floor_total)
		var qh := 0; var qt := 0
		q[qt] = ei; qt += 1; bfs[ei] = 0; reach = 1
		while qh < qt:
			var cc := q[qh]; qh += 1
			var x := cc % W
			var b := bfs[cc] + 1
			for n in [cc - 1 if x > 0 else -1, cc + 1 if x < W - 1 else -1, cc - W if cc >= W else -1, cc + W if cc < total - W else -1]:
				if n >= 0 and grid[n] == GRINDYS and bfs[n] < 0:
					bfs[n] = b; q[qt] = n; qt += 1; reach += 1
		max_bfs = bfs[q[qt - 1]]
	var valid := reach == floor_total and floor_total > 0

	# 7. dekoracijos (duomenys)
	var props: Array = []
	var spawns: Array = []
	var occ := PackedByteArray(); occ.resize(W * H)
	var interior := func(x: int, y: int) -> bool:
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				if not _in(x + ox, y + oy, W, H) or grid[(y + oy) * W + x + ox] != GRINDYS: return false
		return true
	var put := func(kind: String, x: int, y: int, rot: float, scale: float, rid: int):
		props.append({"kind": kind, "x": x, "y": y, "rot": rot, "scale": scale, "roomId": rid}); occ[y * W + x] = 1

	for r in rooms:
		var cix: int = r.cy * W + r.cx
		if r.type == "iejimas": put.call("ring", r.cx, r.cy, 0.0, 1.0, r.id)
		if r.type == "bosas":
			put.call("bossCrystal", r.cx, r.cy, rng.f(0, 6.28), 1.0, r.id)
			var rr: float = max(2.5, min(r.w, r.h) / 2.0 - 2.0)
			var a0 := rng.f(0, 1)
			for k in 6:
				var a := a0 + k * PI / 3.0
				var bx := _jsround(r.cx + cos(a) * rr); var by := _jsround(r.cy + sin(a) * rr)
				if _in(bx, by, W, H) and grid[by * W + bx] == GRINDYS and not occ[by * W + bx] and not _near(doorway, W, H, bx, by, 1):
					put.call("brazier", bx, by, 0.0, 1.0, r.id)
		if r.type == "lobis" and grid[cix] == GRINDYS: put.call("chest", r.cx, r.cy, rng.i(0, 3) * PI / 2.0, 1.0, r.id)
		if r.type == "aukuras" and grid[cix] == GRINDYS: put.call("shrineCrystal", r.cx, r.cy, rng.f(0, 6.28), 1.0, r.id)

		if (r.type == "kova" or r.type == "elitas") and min(r.w, r.h) >= 10 and r.shape != "ellipse" and not r.grave and not r.lake:
			var step := 4 if min(r.w, r.h) >= 14 else 3
			var yy := _ceil(r.cy - r.h / 2.0) + 2
			while yy <= r.cy + r.h / 2.0 - 2:
				var xx := _ceil(r.cx - r.w / 2.0) + 2
				while xx <= r.cx + r.w / 2.0 - 2:
					if ((xx - r.cx) % step) == 0 and ((yy - r.cy) % step) == 0 and not (xx == r.cx and yy == r.cy):
						if interior.call(xx, yy) and not occ[yy * W + xx] and not _near(doorway, W, H, xx, yy, 2):
							put.call("pillar", xx, yy, 0.0, rng.f(0.94, 1.06), r.id)
					xx += 1
				yy += 1
		if r.grave:
			var yy := _ceil(r.cy - r.h / 2.0) + 2
			while yy <= r.cy + r.h / 2.0 - 2:
				var xx := _ceil(r.cx - r.w / 2.0) + 2
				while xx <= r.cx + r.w / 2.0 - 2:
					if not (abs(xx - r.cx) <= 1 and abs(yy - r.cy) <= 1):
						if interior.call(xx, yy) and not occ[yy * W + xx] and not _near(doorway, W, H, xx, yy, 2) and rng.chance(0.8):
							put.call("grave", xx, yy, rng.f(-0.3, 0.3), rng.f(0.85, 1.15), r.id)
					xx += 2
				yy += 2
			if min(r.w, r.h) >= 10 and grid[cix] == GRINDYS and not occ[cix]:
				put.call("sarco", r.cx, r.cy, 0.0 if rng.chance(0.5) else PI / 2.0, 1.0, r.id)
			var cd := 4
			while cd > 0:
				cd -= 1
				var x := rng.i(_floor(r.cx - r.w / 2.0) + 1, _ceil(r.cx + r.w / 2.0) - 1)
				var y := rng.i(_floor(r.cy - r.h / 2.0) + 1, _ceil(r.cy + r.h / 2.0) - 1)
				if _in(x, y, W, H) and room_id[y * W + x] == r.id and grid[y * W + x] == GRINDYS and not occ[y * W + x]:
					put.call("candle", x, y, 0.0, rng.f(0.85, 1.2), r.id)
		if r.type == "kova" or r.type == "elitas" or r.type == "bosas":
			var area := 0
			for y in range(_floor(r.cy - r.h / 2.0), _ceil(r.cy + r.h / 2.0) + 1):
				for x in range(_floor(r.cx - r.w / 2.0), _ceil(r.cx + r.w / 2.0) + 1):
					if _in(x, y, W, H) and room_id[y * W + x] == r.id: area += 1
			var count := _jsround((area / 18.0) * (0.5 + r.difficulty))
			if r.type == "elitas": count = max(2, _jsround(count * 0.6))
			if r.type == "bosas": count = rng.i(2, 3)
			var tier: int = 3 if r.type == "elitas" else max(1, _ceil(r.difficulty * 3))
			var guard := 0
			while count > 0 and guard < 220:
				guard += 1
				var x := rng.i(_floor(r.cx - r.w / 2.0) + 1, _ceil(r.cx + r.w / 2.0) - 1)
				var y := rng.i(_floor(r.cy - r.h / 2.0) + 1, _ceil(r.cy + r.h / 2.0) - 1)
				if not _in(x, y, W, H): continue
				var ci := y * W + x
				if room_id[ci] == r.id and grid[ci] == GRINDYS and not occ[ci] and not doorway[ci] and not lake_mask[ci]:
					spawns.append({"x": x, "y": y, "tier": tier, "roomId": r.id}); occ[ci] = 1; count -= 1

	var torch_cand: Array = []
	for y in H:
		for x in W:
			var ci := y * W + x
			if grid[ci] != SIENA: continue
			if x < W - 1 and grid[ci + 1] == GRINDYS: torch_cand.append({"x": x, "y": y, "dx": 1, "dy": 0})
			elif x > 0 and grid[ci - 1] == GRINDYS: torch_cand.append({"x": x, "y": y, "dx": -1, "dy": 0})
			elif y < H - 1 and grid[ci + W] == GRINDYS: torch_cand.append({"x": x, "y": y, "dx": 0, "dy": 1})
			elif y > 0 and grid[ci - W] == GRINDYS: torch_cand.append({"x": x, "y": y, "dx": 0, "dy": -1})
	_shuffle(torch_cand, rng)
	var torches: Array = []
	for cc in torch_cand:
		var ok := true
		for t in torches:
			if max(abs(t.x - cc.x), abs(t.y - cc.y)) < 4:
				ok = false; break
		if ok: torches.append(cc)
	for y in H:
		for x in W:
			var ci := y * W + x
			if grid[ci] != GRINDYS or occ[ci] or doorway[ci] or lake_mask[ci]: continue
			var rid := room_id[ci]
			var diff: float = rooms[rid].difficulty if rid >= 0 else 0.5
			var p: float = params.decorDensity * 0.045 * (1.25 - 0.6 * diff)
			if corridor[ci]: p *= 0.45
			if rng.chance(p):
				props.append({"kind": "debris", "x": x, "y": y, "rot": rng.f(0, 6.28), "scale": rng.f(0.6, 1.35), "roomId": rid, "v": rng.i(0, 2)})

	# 7.5 temų dekoracijos
	if TH.get("icicles", false):
		for y in H:
			for x in W:
				if grid[y * W + x] != SIENA: continue
				var d = _floor_dir(grid, W, H, x, y)
				if d != null and rng.chance(0.06 + 0.08 * params.decorDensity):
					props.append({"kind": "icicle", "x": x, "y": y, "dx": d.x, "dy": d.y, "rot": rng.f(0, 6.28), "scale": rng.f(0.7, 1.3)})
		for lc in lake_cells:
			if rng.chance(0.05): props.append({"kind": "shardIce", "x": lc.x, "y": lc.y, "rot": rng.f(0, 6.28), "scale": rng.f(0.6, 1.2)})
	if TH.get("roots", false):
		var sites: Array = []
		for y in range(1, H - 1):
			for x in range(1, W - 1):
				if grid[y * W + x] != SIENA: continue
				var d = _floor_dir(grid, W, H, x, y)
				if d != null and room_id[(y + d.y) * W + x + d.x] >= 0: sites.append({"x": x, "y": y, "dx": d.x, "dy": d.y})
		_shuffle(sites, rng)
		var breaches: Array = []
		for s in sites:
			if breaches.size() >= 5: break
			var close := false
			for b in breaches:
				if max(abs(b.x - s.x), abs(b.y - s.y)) < 7:
					close = true; break
			if not close: breaches.append(s)
		var moss_mask := PackedByteArray(); moss_mask.resize(W * H)
		for b in breaches:
			props.append({"kind": "roots", "x": b.x, "y": b.y, "dx": b.dx, "dy": b.dy, "rot": 0.0, "scale": rng.f(0.9, 1.2)})
			for oy in range(-2, 3):
				for ox in range(-2, 3):
					var nx: int = b.x + ox; var ny: int = b.y + oy
					if not _in(nx, ny, W, H): continue
					var ci := ny * W + nx
					if grid[ci] == GRINDYS and not moss_mask[ci] and rng.chance(0.75):
						moss_mask[ci] = 1; props.append({"kind": "moss", "x": nx, "y": ny, "rot": rng.f(0, 6.28), "scale": rng.f(0.7, 1.4)})
		for y in H:
			for x in W:
				var ci := y * W + x
				if grid[ci] != GRINDYS or moss_mask[ci] or lake_mask[ci]: continue
				var nw := 0
				if x < W - 1 and grid[ci + 1] == SIENA: nw += 1
				if x > 0 and grid[ci - 1] == SIENA: nw += 1
				if y < H - 1 and grid[ci + W] == SIENA: nw += 1
				if y > 0 and grid[ci - W] == SIENA: nw += 1
				if nw > 0 and rng.chance(0.12 * params.decorDensity):
					moss_mask[ci] = 1; props.append({"kind": "moss", "x": x, "y": y, "rot": rng.f(0, 6.28), "scale": rng.f(0.6, 1.3)})
	if TH.get("bones", false):
		for y in H:
			for x in W:
				var ci := y * W + x
				if grid[ci] != GRINDYS or occ[ci] or doorway[ci] or corridor[ci]: continue
				var rid := room_id[ci]
				if rid >= 0 and rooms[rid].depth > 1 and rng.chance(0.018 + 0.02 * params.decorDensity):
					props.append({"kind": "bones", "x": x, "y": y, "rot": rng.f(0, 6.28), "scale": rng.f(0.8, 1.2), "roomId": rid})
	var DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if pools_cfg != null and (pools_cfg.mode == 0 or pools_cfg.mode == 3):
		var pv := 0.8 if pools_cfg.mode == 0 else 0.45
		for p in pools:
			for dd in DIRS:
				var nx: int = p.x + dd.x; var ny: int = p.y + dd.y
				if not _in(nx, ny, W, H) or grid[ny * W + nx] != GRINDYS: continue
				if rng.chance(pv):
					props.append({"kind": "crack", "x": nx, "y": ny, "dx": dd.x, "dy": dd.y, "rot": rng.f(0, 6.28), "scale": rng.f(0.9, 1.5)})
	if TH.get("lakes", false):
		for lc in lake_cells:
			for dd in DIRS:
				var nx: int = lc.x + dd.x; var ny: int = lc.y + dd.y
				if not _in(nx, ny, W, H): continue
				var c2 := ny * W + nx
				if grid[c2] != GRINDYS or lake_mask[c2]: continue
				if rng.chance(0.3):
					props.append({"kind": "crack", "x": nx, "y": ny, "dx": dd.x, "dy": dd.y, "rot": rng.f(0, 6.28), "scale": rng.f(0.7, 1.2), "ice": 1})
	for r in rooms:
		if r.type != "elitas" and r.type != "bosas": continue
		var cand: Array = []
		for y in range(_floor(r.cy - r.h / 2.0) - 1, _ceil(r.cy + r.h / 2.0) + 1 + 1):
			for x in range(_floor(r.cx - r.w / 2.0) - 1, _ceil(r.cx + r.w / 2.0) + 1 + 1):
				if not _in(x, y, W, H) or grid[y * W + x] != SIENA: continue
				var d = _floor_dir(grid, W, H, x, y)
				if d != null and room_id[(y + d.y) * W + x + d.x] == r.id: cand.append({"x": x, "y": y, "dx": d.x, "dy": d.y})
		_shuffle(cand, rng)
		var placed: Array = []
		for s in cand:
			if placed.size() >= (4 if r.type == "bosas" else 2): break
			var close := false
			for p in placed:
				if max(abs(p.x - s.x), abs(p.y - s.y)) < 4:
					close = true; break
			if not close:
				placed.append(s); props.append({"kind": "banner", "x": s.x, "y": s.y, "dx": s.dx, "dy": s.dy, "rot": 0.0, "scale": 1.0})

	var loops := 0
	for e in edges:
		if e.isLoop: loops += 1
	var name: String = rng.pick(TH.vardaiA) + " " + rng.pick(VIETOS) + " " + rng.pick(TH.vardaiB)
	return {
		"valid": valid, "params": params, "seed": sk, "name": name,
		"W": W, "H": H, "grid": grid, "roomId": room_id, "corridor": corridor, "doorway": doorway, "bfs": bfs, "maxBfs": max_bfs,
		"rooms": rooms, "edges": edges, "entrance": entrance, "boss": boss, "maxDepth": max_depth,
		"props": props, "spawns": spawns, "torches": torches, "pools": pools, "lakeCells": lake_cells, "lakeMask": lake_mask, "arches": arches,
		"stats": {"rooms": N, "edges": edges.size(), "loops": loops, "critLen": crit_len, "floorTiles": floor_total, "reach": reach, "genMs": 0.0, "attempts": 1},
	}

static func _in(x: int, y: int, W: int, H: int) -> bool:
	return x >= 0 and y >= 0 and x < W and y < H

static func _near(doorway: PackedByteArray, W: int, H: int, x: int, y: int, d: int) -> bool:
	for oy in range(-d, d + 1):
		for ox in range(-d, d + 1):
			var nx := x + ox; var ny := y + oy
			if nx >= 0 and ny >= 0 and nx < W and ny < H and doorway[ny * W + nx]: return true
	return false

static func _floor_dir(grid: PackedByteArray, W: int, H: int, x: int, y: int):
	var ci := y * W + x
	if x < W - 1 and grid[ci + 1] == GRINDYS: return Vector2i(1, 0)
	if x > 0 and grid[ci - 1] == GRINDYS: return Vector2i(-1, 0)
	if y < H - 1 and grid[ci + W] == GRINDYS: return Vector2i(0, 1)
	if y > 0 and grid[ci - W] == GRINDYS: return Vector2i(0, -1)
	return null

static func _shuffle(arr: Array, rng: Rng) -> void:
	var i := arr.size() - 1
	while i > 0:
		var j := rng.i(0, i)
		var t = arr[i]; arr[i] = arr[j]; arr[j] = t
		i -= 1

## Tekstinis vaizdas derinimui
static func i_teksta(d: Dictionary) -> String:
	var ch := [" ", ".", "#", "~"]
	var lines: Array = []
	var E = d.rooms[d.entrance]; var B = d.rooms[d.boss]
	for y in d.H:
		var s := ""
		for x in d.W:
			if x == E.cx and y == E.cy: s += "E"
			elif x == B.cx and y == B.cy: s += "B"
			else: s += ch[d.grid[y * d.W + x]]
		lines.append(s)
	return "\n".join(lines)
