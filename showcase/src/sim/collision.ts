// Self-collision between the convex shapes MATLAB checks. Mirrors pandaSafety.m.
import { bodies, linkTransforms, lower, skips, upper, type Mat4 } from './robot'

type V = [number, number, number]
const sub = (a: V, b: V): V => [a[0] - b[0], a[1] - b[1], a[2] - b[2]]
const dot = (a: V, b: V) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
const cross = (a: V, b: V): V => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
const neg = (a: V): V => [-a[0], -a[1], -a[2]]

const skipped = new Set(skips.flatMap(p => [p, p.split('|').reverse().join('|')]))
const shapes = bodies.map(b => {
  if (!b.hull.length) return null
  const centre = [0, 1, 2].map(k => b.hull.reduce((s, p) => s + p[k], 0) / b.hull.length) as V
  return { points: b.hull as V[], centre, radius: Math.max(...b.hull.map(p => Math.hypot(...sub(p as V, centre)))) }
})
const pairs: [number, number][] = []
for (let i = 0; i < bodies.length; i++)
  for (let j = i + 1; j < bodies.length; j++)
    if (shapes[i] && shapes[j] && !skipped.has(`${bodies[i].name}|${bodies[j].name}`)) pairs.push([i, j])

const move = (t: Mat4, p: V): V => [
  t[0] * p[0] + t[1] * p[1] + t[2] * p[2] + t[3],
  t[4] * p[0] + t[5] * p[1] + t[6] * p[2] + t[7],
  t[8] * p[0] + t[9] * p[1] + t[10] * p[2] + t[11],
]

function farthest(points: V[], d: V): V {
  let best = points[0], value = -Infinity
  for (const p of points) { const v = dot(p, d); if (v > value) { value = v; best = p } }
  return best
}

/** Gilbert-Johnson-Keerthi test: do two convex point sets overlap? */
export function overlap(a: V[], b: V[], start: V): boolean {
  const support = (d: V) => sub(farthest(a, d), farthest(b, neg(d)))
  let simplex: V[] = [support(start)]
  let d = neg(simplex[0])
  for (let i = 0; i < 100; i++) {
    if (dot(d, d) < 1e-24) return true
    const p = support(d)
    if (dot(p, d) < 0) return false
    simplex.unshift(p)
    const next = reduce(simplex)
    if (!next) return true
    simplex = next.simplex; d = next.d
  }
  return true // touching to within rounding
}

const toward = (edge: V, ao: V) => cross(cross(edge, ao), edge)

function reduce(s: V[]): { simplex: V[]; d: V } | null {
  const a = s[0], ao = neg(a)
  if (s.length === 2) return line(a, s[1], ao)
  if (s.length === 3) return triangle(a, s[1], s[2], ao)
  const [, b, c, e] = s
  const ab = sub(b, a), ac = sub(c, a), ae = sub(e, a)
  const faces: [V, V, V, V][] = [[b, c, cross(ab, ac), ae], [c, e, cross(ac, ae), ab], [e, b, cross(ae, ab), ac]]
  for (const [p, q, normal, inside] of faces) {
    const n = dot(normal, inside) > 0 ? neg(normal) : normal
    if (dot(n, ao) > 0) return triangle(a, p, q, ao)
  }
  return null
}
function line(a: V, b: V, ao: V) {
  const ab = sub(b, a)
  return dot(ab, ao) > 0 ? { simplex: [a, b], d: toward(ab, ao) } : { simplex: [a], d: ao }
}
function triangle(a: V, b: V, c: V, ao: V): { simplex: V[]; d: V } {
  const ab = sub(b, a), ac = sub(c, a), n = cross(ab, ac)
  if (dot(cross(n, ac), ao) > 0) return dot(ac, ao) > 0 ? { simplex: [a, c], d: toward(ac, ao) } : line(a, b, ao)
  if (dot(cross(ab, n), ao) > 0) return line(a, b, ao)
  return dot(n, ao) > 0 ? { simplex: [a, b, c], d: n } : { simplex: [a, c, b], d: neg(n) }
}

export function selfCollision(q: ArrayLike<number>): boolean {
  const t = linkTransforms(q)
  const centres = shapes.map((s, i) => s && move(t[i], s.centre))
  const moved: (V[] | undefined)[] = []
  const world = (i: number) => (moved[i] ??= shapes[i]!.points.map(p => move(t[i], p)))
  return pairs.some(([i, j]) => {
    const gap = sub(centres[i]!, centres[j]!)
    return Math.hypot(...gap) <= shapes[i]!.radius + shapes[j]!.radius && overlap(world(i), world(j), gap)
  })
}

export type Unsafe = 'joint_limit' | 'self_collision'
/** Limits first, as in MATLAB. */
export function pandaSafety(q: number[]): Unsafe | '' {
  if (q.some((v, k) => !Number.isFinite(v) || v < lower[k] || v > upper[k])) return 'joint_limit'
  return selfCollision(q) ? 'self_collision' : ''
}
