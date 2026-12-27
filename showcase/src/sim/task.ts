// The waypoint task. Mirrors taskObservation.m, taskStep.m and appPlayground.m without the reward,
// which only training needs.
import { pandaSafety, type Unsafe } from './collision'
import { act, type Agent, type Network } from './policy'
import { cfg, pandaPose, type Vec3 } from './robot'

export type Outcome = 'success' | 'timeout' | Unsafe
export type State = {
  q: number[]; position: Vec3; targets: Vec3[]; active: number; dwell: number
  steps: number; completed: number; previous: number[]; reason: Outcome | ''
}
const distance = (a: Vec3, b: Vec3) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2])

/** One to four targets; a short list repeats its last point, as in the MATLAB app. */
export function reset(q0: number[], targets: Vec3[]): State {
  const four = Array.from({ length: 4 }, (_, k) => targets[Math.min(k, targets.length - 1)])
  return { q: q0, position: pandaPose(q0), targets: four, active: 1, dwell: 0, steps: 0, completed: 0, previous: Array(7).fill(0), reason: '' }
}

export function observe(s: State): number[] {
  const goal = s.targets[s.active - 1]
  return [...s.q, ...goal.map((g, k) => g - s.position[k]), s.active, s.dwell / cfg.holdSteps,
    Math.max(cfg.clockFloor, 1 - s.steps / cfg.maxSteps), ...s.previous]
}

export function step(s: State, action: number[]): State {
  const delta = action.map((v, k) => Math.min(Math.max(v, -cfg.maxIncrement[k]), cfg.maxIncrement[k]))
  const candidate = s.q.map((v, k) => v + delta[k])
  const next = { ...s, steps: s.steps + 1 }
  const unsafe = pandaSafety(candidate)
  if (unsafe) return { ...next, previous: Array(7).fill(0), reason: unsafe } // the move is refused
  const goal = s.targets[s.active - 1]
  const before = distance(goal, s.position)
  next.previous = delta; next.q = candidate; next.position = pandaPose(candidate)
  if (before <= cfg.positionTolerance && distance(goal, next.position) <= cfg.positionTolerance) {
    next.dwell++
    if (next.dwell === cfg.holdSteps) {
      next.completed++
      if (s.active === 4) next.reason = 'success'
      else { next.active++; next.dwell = 0 }
    }
  } else next.dwell = 0
  if (!next.reason && next.steps >= cfg.maxSteps) next.reason = 'timeout'
  return next
}

export function rollout(agent: Agent, q0: number[], targets: Vec3[]): State[] {
  const states = [reset(q0, targets)]
  while (!states[states.length - 1].reason) {
    const s = states[states.length - 1]
    states.push(step(s, act(agent, observe(s))))
  }
  return states
}

/** Up to 12 points, in groups of four that each get the full time limit. The arm and its last move carry over. */
export function playground(agent: Agent | Network, points: Vec3[]): { states: State[]; reached: number; reason: Outcome } {
  const states: State[] = []
  let s = reset(cfg.startCenter, points.slice(0, 4)), reached = 0
  for (let from = 0; from < points.length; from += 4) {
    const group = points.slice(from, from + 4)
    if (from) s = { ...reset(s.q, group), previous: s.previous }
    else states.push(s)
    const total = () => from + Math.min(s.completed, group.length)
    while (!s.reason) { s = step(s, act(agent, observe(s))); states.push({ ...s, completed: total() }) }
    reached = total()
    if (s.reason !== 'success') break
  }
  return { states, reached, reason: s.reason as Outcome }
}
