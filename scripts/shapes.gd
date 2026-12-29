class_name Shapes
## Small modelling kit: bevelled extrusions, turned shapes and leaf cards.

static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return
	if n.dot(out) > 0.0:
		var t := b
		b = c
		c = t
	else:
		n = -n
	st.set_normal(n.normalized())
	for v in [a, b, c]:
		st.add_vertex(v)

## Cuts a side profile (points are z, y) out of a plate of the given width along x, with bevelled edges.
static func prism(pts: Array, width: float, bevel := 0.0025, x := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := PackedVector2Array(pts)
	if Geometry2D.is_polygon_clockwise(outer):
		outer.reverse()
	var n := outer.size()
	var inner := PackedVector2Array()
	for i in n:
		var d0 := (outer[i] - outer[(i + n - 1) % n]).normalized()
		var d1 := (outer[(i + 1) % n] - outer[i]).normalized()
		var n0 := Vector2(-d0.y, d0.x)
		var n1 := Vector2(-d1.y, d1.x)
		var m := (n0 + n1).normalized()
		inner.append(outer[i] + m * bevel / maxf(0.4, m.dot(n0)))
	var h := width * 0.5
	var tris := Geometry2D.triangulate_polygon(inner)
	for s: float in [-1.0, 1.0]:
		for i in range(0, tris.size(), 3):
			var q := []
			for k in 3:
				q.append(Vector3(x + s * h, inner[tris[i + k]].y, inner[tris[i + k]].x))
			_face(st, q[0], q[1], q[2], Vector3(s, 0, 0))
	for i in n:
		var j := (i + 1) % n
		var e := outer[j] - outer[i]
		var out := Vector3(0, -e.x, e.y).normalized()
		var a := Vector3(x - h + bevel, outer[i].y, outer[i].x)
		var b := Vector3(x - h + bevel, outer[j].y, outer[j].x)
		var w := Vector3(width - 2.0 * bevel, 0, 0)
		_face(st, a, b, b + w, out)
		_face(st, a, b + w, a + w, out)
		for s: float in [-1.0, 1.0]:
			var o0 := Vector3(x + s * (h - bevel), outer[i].y, outer[i].x)
			var o1 := Vector3(x + s * (h - bevel), outer[j].y, outer[j].x)
			var i0 := Vector3(x + s * h, inner[i].y, inner[i].x)
			var i1 := Vector3(x + s * h, inner[j].y, inner[j].x)
			var bo := (out + Vector3(s, 0, 0)).normalized()
			_face(st, o0, o1, i1, bo)
			_face(st, o0, i1, i0, bo)
	return st.commit()

static func box(z0: float, z1: float, y0: float, y1: float, width: float, bevel := 0.002, x := 0.0) -> ArrayMesh:
	return prism([Vector2(z0, y0), Vector2(z1, y0), Vector2(z1, y1), Vector2(z0, y1)], width, bevel, x)

## Turns a profile (points are z, radius) around the z axis. Each step keeps a hard edge.
static func lathe(pts: Array, segs := 28) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in pts.size() - 1:
		var p: Vector2 = pts[k]
		var q: Vector2 = pts[k + 1]
		if p.is_equal_approx(q):
			continue
		var e := (q - p).normalized()
		for i in segs:
			var c := []
			for a: float in [TAU * i / segs, TAU * (i + 1) / segs]:
				var r := Vector3(cos(a), sin(a), 0)
				var nn := (r * e.x - Vector3(0, 0, 1) * e.y).normalized()
				c.append([r * p.y + Vector3(0, 0, p.x), nn])
				c.append([r * q.y + Vector3(0, 0, q.x), nn])
			for t in [[0, 1, 3], [0, 3, 2]]:
				var v0: Vector3 = c[t[0]][0]
				var v1: Vector3 = c[t[1]][0]
				var v2: Vector3 = c[t[2]][0]
				var flip: bool = (v1 - v0).cross(v2 - v0).dot(c[t[0]][1]) > 0.0
				for m in ([t[0], t[2], t[1]] if flip else t):
					st.set_normal(c[m][1])
					st.add_vertex(c[m][0])
	return st.commit()

## A toothed accessory rail running along z.
static func rail(z0: float, z1: float, y: float, up := 1.0, width := 0.021) -> ArrayMesh:
	var pts := [Vector2(z0, y)]
	var z := z0
	while z + 0.010 <= z1:
		pts.append_array([Vector2(z, y + 0.007 * up), Vector2(z + 0.0055, y + 0.007 * up), Vector2(z + 0.0055, y + 0.0035 * up), Vector2(z + 0.010, y + 0.0035 * up)])
		z += 0.010
	pts.append(Vector2(z, y))
	return prism(pts, width, 0.0006)

## A bent leaf card. `xf` places the stem; the leaf grows along its -z and curls down.
static func leaf(st: SurfaceTool, xf: Transform3D, length: float, width: float, droop: float, segs := 5, lift := 0.6) -> void:
	var rows := []
	for i in segs + 1:
		var t := float(i) / segs
		var ang := lift - droop * t
		var p := Vector3.ZERO
		for k in i:
			var a := lift - droop * (k + 0.5) / segs
			p += Vector3(0, sin(a), -cos(a)) * length / segs
		var up := Vector3(0, cos(ang), sin(ang))
		rows.append([p, up, t])
	for i in segs:
		for tri in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var r: Array = rows[i + tri[0]]
			var s: float = tri[1]
			st.set_color(Color(r[2], 0, 0))
			st.set_uv(Vector2(s, 1.0 - r[2]))
			st.set_normal((xf.basis * r[1] * 0.6 + Vector3.UP * 0.6).normalized())
			st.set_tangent(Plane(xf.basis.x.normalized(), 1.0))
			st.add_vertex(xf * (r[0] + Vector3((s - 0.5) * width, 0, 0)))

## A tapering bent tube through points, for trunks, branches and roots.
static func tube(st: SurfaceTool, pts: Array, radii: Callable, segs := 10, uv_len := 2.5) -> void:
	var run := 0.0
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var step := a.distance_to(b)
		for i in segs:
			for t in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				var kk: int = k + t[0]
				var ang: float = TAU * (i + t[1]) / segs
				var dir: Vector3 = (pts[mini(kk + 1, pts.size() - 1)] - pts[maxi(kk - 1, 0)]).normalized()
				var side := dir.cross(Vector3.FORWARD if absf(dir.y) > 0.9 else Vector3.UP).normalized()
				var n := side * cos(ang) + side.cross(dir) * sin(ang)
				st.set_normal(n)
				st.set_tangent(Plane(dir.cross(n).normalized(), 1.0))
				st.set_uv(Vector2(float(i + t[1]) / segs * 2.0, (run + step * t[0]) / uv_len))
				st.add_vertex(pts[kk] + n * radii.call(kk, ang))
		run += step
