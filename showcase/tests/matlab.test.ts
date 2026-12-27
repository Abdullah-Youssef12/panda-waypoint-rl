// The browser simulation against values written by MATLAB (scripts/showcase/export_showcase.m).
import { writeFileSync } from 'node:fs'
import { afterAll, expect, test } from 'vitest'
import checks from './matlab-checks.json'
import final from '../src/data/final.json'
import { selfCollision } from '../src/sim/collision'
import { act, type Agent } from '../src/sim/policy'
import { pandaPose, type Vec3 } from '../src/sim/robot'
import { rollout } from '../src/sim/task'

const notes: string[] = []
const note = (...a: unknown[]) => notes.push(a.map(x => typeof x === 'string' ? x : JSON.stringify(x)).join(' '))
afterAll(() => writeFileSync('tests/last-check.txt', notes.join('\n') + '\n'))
const worst = (a: number[], b: number[]) => Math.max(...a.map((v, k) => Math.abs(v - b[k])))

test('hand position matches on 1,000 poses', () => {
  const error = Math.max(...checks.pose.q.map((q, k) => worst(pandaPose(q), checks.pose.xyz[k])))
  note(`pose: worst ${error.toExponential(1)} m`)
  expect(checks.pose.q).toHaveLength(1000)
  expect(error).toBeLessThan(1e-5)
})

test.each(['SAC', 'TD3'] as Agent[])('%s gives the same action on 1,000 inputs', agent => {
  const error = Math.max(...checks.network.obs.map((o, k) => worst(act(agent, o), checks.network[agent][k])))
  note(`${agent}: worst ${(error / 0.01).toExponential(1)} of the largest action`)
  expect(error / 0.01).toBeLessThan(1e-5)
})

test('self-collision agrees on 2,200 poses', () => {
  const wrong = checks.collision.q.map((q, k) => [k, selfCollision(q), checks.collision.hit[k]]).filter(r => r[1] !== r[2])
  note(`collision: ${wrong.length} differences`, wrong.slice(0, 5))
  expect(checks.collision.q).toHaveLength(2200)
  // Index 1747 sits 7 nanometres from contact, so rounding decides it. MATLAB says touching, the
  // browser says free. Any other difference fails this test.
  expect(wrong.map(r => r[0])).toEqual([1747])
})

test.each(checks.runs.map(r => [`${r.controller} ${r.id}`, r] as const))('%s repeats the MATLAB run', (name, run) => {
  const states = rollout(run.controller as Agent, run.q0, run.targets as Vec3[])
  const end = states[states.length - 1]
  const shared = Math.min(run.q.length, states.length - 1)
  const drift = Math.max(...Array.from({ length: shared }, (_, k) => worst(states[k + 1].position, run.xyz[k])))
  note(`${name}: ${end.reason}, ${states.length - 1} steps (MATLAB ${run.outcome}, ${run.q.length}), drift ${(1000 * drift).toExponential(1)} mm`)
  expect([end.reason, end.completed, states.length - 1]).toEqual([run.outcome, run.held, run.q.length])
})

test('all 90 final runs are present and their joints give the saved hand positions', () => {
  expect(final.runs).toHaveLength(90)
  for (const run of final.runs) {
    const n = run.active.length
    expect(run.q).toHaveLength(7 * n)
    for (let k = 0; k < n; k += 7) {
      const p = pandaPose(run.q.slice(7 * k, 7 * k + 7).map(v => v / 1e5))
      expect(worst(p, run.xyz.slice(3 * k, 3 * k + 3).map(v => v / 1e5))).toBeLessThan(5e-5)
    }
  }
})
