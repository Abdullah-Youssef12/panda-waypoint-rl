// Recorded MATLAB runs, unpacked for playback.
import final from './data/final.json'
import { cfg, pandaPose, type Vec3 } from './sim/robot'
import { reset, type State } from './sim/task'

export type Method = 'SAC' | 'TD3' | 'IK'
export const methods: Record<Method, { colour: string; name: string; how: string }> = {
  SAC: { colour: '#f2560d', name: 'SAC', how: 'Learned by practice' },
  TD3: { colour: '#3d7bf5', name: 'TD3', how: 'Learned by practice' },
  IK: { colour: '#9aa5ab', name: 'IK', how: 'Programmed' },
}
export const order: Method[] = ['SAC', 'TD3', 'IK']

type Raw = { q: number[]; xyz: number[]; active: number[]; dwell: number[]; done: number[]; errorMm: number[] }
/** Frame 0 is the start pose; frame k is the state after step k. */
export type Run = {
  frames: number; seconds: number; targets: Vec3[]; q: Float32Array; path: Vec3[]
  done: number[]; dwell: number[]; errorMm: number[]; heldAt: number[]; finished: boolean
}
const from5 = (v: number) => v / 1e5

export function unpack(raw: Raw, route: { q0: number[]; targets: number[][] }, start: Vec3): Run {
  const n = raw.active.length
  const targets = route.targets as Vec3[]
  const first = 1000 * Math.hypot(...start.map((v, k) => v - targets[0][k]))
  const done = [0, ...raw.done]
  return {
    frames: n + 1, seconds: n * cfg.dt, targets,
    q: Float32Array.from([...route.q0, ...raw.q.map(from5)]),
    path: [start, ...Array.from({ length: n }, (_, k) => raw.xyz.slice(3 * k, 3 * k + 3).map(from5) as Vec3)],
    done, dwell: [0, ...raw.dwell], errorMm: [first, ...raw.errorMm],
    heldAt: [1, 2, 3, 4].map(k => done.indexOf(k)).filter(k => k >= 0).map(k => k * cfg.dt),
    finished: done[n] === 4,
  }
}

/** Joint angles at any time, blended between the saved 0.05 s steps. */
export function poseAt(run: Run, time: number, out: number[] = []): number[] {
  const f = Math.min(Math.max(time / cfg.dt, 0), run.frames - 1), a = Math.floor(f), b = Math.min(a + 1, run.frames - 1)
  for (let k = 0; k < 7; k++) out[k] = run.q[7 * a + k] + (f - a) * (run.q[7 * b + k] - run.q[7 * a + k])
  return out
}
export const frameAt = (run: Run, time: number) => Math.min(Math.round(time / cfg.dt), run.frames - 1)

export const routes = final.routes
const cache = new Map<string, Run>()
export function finalRun(method: Method, route: string): Run {
  const key = `${method}-${route}`
  if (!cache.has(key)) {
    const r = routes.find(x => x.id === route)!
    cache.set(key, unpack(final.runs.find(x => x.controller === method && x.route === route)!, r, pandaPose(r.q0)))
  }
  return cache.get(key)!
}
export const results = final.results
export const success = final.success
export const paired = final.paired
export type Metric = 'FinalErrorM' | 'SimulatedSeconds' | 'SquaredActionChangeRad2'
export const values = (m: Method, metric: Metric) => results.filter(r => r.Controller === m).map(r => ({ route: r.CaseId, value: r[metric] as number, ok: r.Success === 1 }))
export const mean = (v: number[]) => v.reduce((a, b) => a + b, 0) / v.length
export const median = (v: number[]) => { const s = [...v].sort((a, b) => a - b); return (s[(s.length - 1) >> 1] + s[s.length >> 1]) / 2 }

/** A run worked out in the browser. With no states it is the start pose, waiting. */
export function runOf(states: State[], targets: Vec3[]): Run {
  const s = states.length ? states : [reset(cfg.startCenter, targets.length ? targets : [pandaPose(cfg.startCenter)])]
  const done = s.map(x => x.completed)
  return {
    frames: s.length, seconds: (s.length - 1) * cfg.dt, targets, done, q: Float32Array.from(s.flatMap(x => x.q)), path: s.length > 1 ? s.map(x => x.position) : [s[0].position, s[0].position],
    dwell: s.map(x => x.dwell),
    errorMm: s.map((x, k) => { const before = s[k - 1], goal = x.targets[(before?.targets === x.targets ? before.active : 1) - 1]; return 1000 * Math.hypot(...x.position.map((v, j) => v - goal[j])) }),
    heldAt: targets.map((_, k) => done.indexOf(k + 1)).filter(k => k >= 0).map(k => k * cfg.dt), finished: done[s.length - 1] >= targets.length,
  }
}
