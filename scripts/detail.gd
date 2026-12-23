class_name Detail
extends RefCounted
## How finely the game's own meshes are cut, and builders for the finely cut shapes that Godot has no primitive for.
## The detailed models (rocks, grass, pipes, props) come from Blender; this is for what is still built in code.

## Sides of a round pipe or post, and rings along its length.
const SIDES := 128
const RINGS := 8
## Segments and rings of a ball.
const BALL_SEGMENTS := 96
const BALL_RINGS := 48
## Rounded boxes: points along each side of a face.
const BOX_STEPS := 40
## Rings of a torus: around the big circle and around the tube.
const TORUS_MAJOR := 128
const TORUS_MINOR := 32



static func cylinder(radius: float, height: float, sides := SIDES) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = sides
	c.rings = RINGS
	return c


static func ball(radius: float, segments := BALL_SEGMENTS, rings := BALL_RINGS) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = segments
	s.rings = rings
	return s


static func torus(inner: float, outer: float, major := TORUS_MAJOR, minor := TORUS_MINOR) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = major
	t.ring_segments = minor
	return t


## Number of triangles in a mesh.
static func triangles(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var idx = arrays[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			n += idx.size() / 3
		else:
			n += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


## A box with rounded edges and corners (`radius`) and smooth shading, cut finely.
static func rounded_box(size: Vector3, radius: float, steps := BOX_STEPS) -> ArrayMesh:
	var half := size * 0.5
	var r := minf(radius, minf(half.x, minf(half.y, half.z)) * 0.9)
	var inner := half - Vector3(r, r, r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for axis in 3:
		for sign: float in [-1.0, 1.0]:
			for j in steps + 1:
				for i in steps + 1:
					var u := -1.0 + 2.0 * i / steps
					var v := -1.0 + 2.0 * j / steps
					var q := Vector3.ZERO
					q[axis] = sign
					q[(axis + 1) % 3] = u
					q[(axis + 2) % 3] = v
					var p := q * half
					var core := p.clamp(-inner, inner)
					var d := p - core
					var n := d.normalized() if d.length() > 0.00001 else q
					st.set_normal(n)
					st.add_vertex(core + n * r)
			var flip: bool = sign < 0.0
			for j in steps:
				for i in steps:
					var a := base + j * (steps + 1) + i
					var b := a + 1
					var c := a + steps + 1
					var d2 := c + 1
					var order := [a, b, c, b, d2, c] if flip else [a, c, b, b, c, d2]
					for k in order:
						st.add_index(k)
			base += (steps + 1) * (steps + 1)
	return st.commit()
