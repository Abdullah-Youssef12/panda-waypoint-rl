// Panda geometry exported from MATLAB. Mirrors pandaPose.m.
import data from '../data/robot.json'

export type Vec3 = [number, number, number]
/** Row-major 4x4 transform. */
export type Mat4 = number[]

type Body = { name: string; parent: string; type: string; axis: number[]; before: number[][]; after: number[][]; hull: number[][] }
export const bodies = data.bodies as unknown as Body[]
export const cfg = data.cfg as {
  dt: number; positionTolerance: number; holdSteps: number; holdSeconds: number; maxSteps: number; clockFloor: number
  startCenter: number[]; gripper: number[]; workspaceMin: number[]; workspaceMax: number[]
  segmentRange: number[][]; maxIncrement: number[]; budget: number
}
cfg.holdSeconds = cfg.holdSteps * cfg.dt
export const lower = data.lower as number[]
export const upper = data.upper as number[]
export const skips = data.skips as string[]

const index = new Map(bodies.map((b, i) => [b.name, i]))
const parents = bodies.map(b => index.get(b.parent) ?? -1)
const before = bodies.map(b => b.before.flat())
const after = bodies.map(b => b.after.flat())
export const bodyIndex = (name: string) => index.get(name)!
const tool = bodyIndex(data.toolFrame)

export function multiply(a: Mat4, b: Mat4): Mat4 {
  const out = new Array<number>(16)
  for (let r = 0; r < 4; r++)
    for (let c = 0; c < 4; c++)
      out[4 * r + c] = a[4 * r] * b[c] + a[4 * r + 1] * b[4 + c] + a[4 * r + 2] * b[8 + c] + a[4 * r + 3] * b[12 + c]
  return out
}

function motion(body: Body, value: number): Mat4 {
  const [x, y, z] = body.axis
  if (body.type === 'prismatic') return [1, 0, 0, x * value, 0, 1, 0, y * value, 0, 0, 1, z * value, 0, 0, 0, 1]
  const c = Math.cos(value), s = Math.sin(value), t = 1 - c
  return [
    t * x * x + c, t * x * y - s * z, t * x * z + s * y, 0,
    t * x * y + s * z, t * y * y + c, t * y * z - s * x, 0,
    t * x * z - s * y, t * y * z + s * x, t * z * z + c, 0, 0, 0, 0, 1,
  ]
}

/** Transform of every body for seven joint angles, with the fingers fixed. */
export function linkTransforms(q: ArrayLike<number>): Mat4[] {
  const out: Mat4[] = []
  let joint = 0
  bodies.forEach((body, i) => {
    if (parents[i] < 0) { out.push(before[i]); return }
    let t = multiply(out[parents[i]], before[i])
    if (body.type !== 'fixed') {
      t = multiply(t, motion(body, joint < 7 ? q[joint] : cfg.gripper[joint - 7]))
      joint++
    }
    out.push(multiply(t, after[i]))
  })
  return out
}

export const toolOf = (t: Mat4[]): Vec3 => [t[tool][3], t[tool][7], t[tool][11]]
export const pandaPose = (q: ArrayLike<number>): Vec3 => toolOf(linkTransforms(q))
