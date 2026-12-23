# build123d/OCCT: validate profile wires — self-intersecting curves fail silently

Lesson from debugging a deformed revolved part (3d-prints repo, clay-models
cup mold, 2026-12):

- A self-intersecting 2D profile wire still reports `wire.is_valid == True`,
  but `Face(wire)` comes out **invalid** (`face.is_valid == False`). Viewers
  (marimo-cad etc.) then tessellate the invalid face into garbage triangles
  that look nothing like the 3D solid, while `revolve`/booleans happily
  produce a *deformed but "valid"* solid (bulging lips, floating fragments)
  with no error. Always check `Face(...).is_valid` (and bounding boxes
  against expected dimensions) after building profiles, not just wire validity.
- Root cause in that case: curve-shape parameters fitted at one overall size
  (Bezier tangent lengths, control-point offsets) do **not** scale when the
  user changes overall dimensions — control points landed far outside the
  part and the curves overshot and crossed each other. `_check_params`
  asserts all passed, so nothing warned.
- Fix that worked: replace free-form curves (cubic Bezier with tangent/angle
  parameters) with **constrained primitives that cannot self-intersect** —
  here a circular arc tangent to the wall at the shoulder start and through
  the rim point (fully determined by one parameter; provably monotonic, plus
  explicit ValueError guards for degenerate/overshoot combos). Re-fit the
  remaining free parameter (shoulder start height) to reference data by
  scanning + least squares.
- Diagnostic technique that paid off: slice the reference STL and the built
  model at fixed heights/planes with a small pure-Python binary-STL parser
  (struct.unpack, no numpy needed) and compare radii/outlines numerically;
  render cross-sections to PNG with a ~40-line zlib/struct rasterizer to
  *see* wire vs tessellated-face vs revolved-slice differences.
