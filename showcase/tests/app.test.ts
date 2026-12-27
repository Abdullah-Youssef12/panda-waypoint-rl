// The Engineering pages against what the MATLAB app itself calculates (export_showcase "appchecks").
import { describe, expect, test } from 'vitest'
import app from './matlab-app-checks.json'
import { column, compareTests, practice, stepValues, testNames, testRoutes, testRow, testRun, toCsv, toJson, trainingGraphs, training, type Pick, type TestName } from '../src/records'
import { order } from '../src/runs'
import { act, stageNetwork, stagesOf, type Agent } from '../src/sim/policy'
import { cfg, type Vec3 } from '../src/sim/robot'
import { playground } from '../src/sim/task'

type Graph = { name: string; x: number[]; y: (number | null)[] | (number | null)[][] }
const same = (a: ArrayLike<number>, b: (number | null)[], name: string) => {
  expect(a.length, name).toBe(b.length)
  let worst = 0
  for (let k = 0; k < b.length; k++) {
    if (b[k] === null) { expect(a[k], `${name} ${k}`).toBeNaN(); continue }
    worst = Math.max(worst, Math.abs(a[k] - b[k]!) / Math.max(1, Math.abs(b[k]!)))
  }
  expect(worst, name).toBeLessThan(1e-9)
}
describe.each(['SAC', 'TD3'] as Agent[])('%s training graphs', agent => {
  const mine = trainingGraphs(agent) as unknown as Record<string, number[]>
  test.each((app.graphs[agent] as unknown as (Graph & { labels: string | string[] })[]).map(g => [g.name, g] as const))('%s', (name, g) => {
    same(mine.x, g.x, 'x')
    if (name !== 'Failures') { same(mine[name], g.y as number[], name); return }
    const f = mine.Failures as unknown as Record<string, number[]>
    ;(g.labels as string[]).forEach((kind, j) => same(f[kind], g.y[j] as number[], kind))
  })
  test('nothing missing', () => {
    const last = column(practice(agent), 'GlobalStep').at(-1)
    expect(last).toBe(300000)
  })
})
test.each(app.compare.map((c, k) => [k + 1, c] as const))('comparison %i', (_, c) => {
  const pick = (p: { test: string; method: string }) => ({ test: p.test === 'final' ? 'final' : 'development', method: p.method }) as Pick
  const r = compareTests(pick(c.a), pick(c.b)), n = c.rows.length / 3
  expect([r.matched, r.note]).toEqual([c.matched, c.note])
  expect([0, 1, 2].flatMap(k => r.rows.map(x => x[k]))).toEqual(c.rows)
  expect(n).toBe(10)
})
test('all 120 replays are complete and match the result tables', () => {
  let count = 0
  for (const name of Object.keys(testNames) as TestName[]) for (const r of testRoutes(name)) for (const m of order) {
    const run = testRun(name, m, r.id), v = stepValues(name, m, r.id), row = testRow(name, m, r.id)
    expect(run.seconds).toBeCloseTo(row.SimulatedSeconds as number, 9)
    expect(v.reward.length).toBe(run.frames - 1)
    expect(v.reward.reduce((a, b) => a + b, 0)).toBeCloseTo(row.Return as number, 1)
    expect(run.errorMm.at(-1)! / 1000).toBeCloseTo(row.FinalErrorM as number, 3)
    expect(run.done.at(-1)).toBe(row.Waypoints)
    // Joint moves add up to the joint angles.
    for (let j = 0; j < 7; j++) expect(Math.abs(run.q[j] + v.moves[j].reduce((a, b) => a + b, 0) - run.q[7 * (run.frames - 1) + j])).toBeLessThan(3e-4)
    count++
  }
  expect(count).toBe(120)
})
test('the 18 saved networks act as in MATLAB', () => {
  let worst = 0
  for (const s of app.stages) {
    const net = stageNetwork(s.controller as Agent, s.step)
    app.obs.forEach((o, k) => act(net, o).forEach((v, j) => { worst = Math.max(worst, Math.abs(v - s.action[k][j]) / cfg.maxIncrement[j]) }))
  }
  expect(app.stages.length).toBe(18)
  expect([stagesOf('SAC').at(-1), stagesOf('TD3').at(-1)]).toEqual([280097, 300000])
  expect(worst).toBeLessThan(1e-5)
})
test.each(app.play.map(p => [`${p.controller} ${p.step}, ${Array.isArray(p.points[0]) ? p.points.length : 1} points`, p] as const))('hand-placed: %s', (_, p) => {
  const points = (Array.isArray(p.points[0]) ? p.points : [p.points]) as Vec3[]
  const r = playground(stageNetwork(p.controller as Agent, p.step), points)
  expect([r.reached, r.reason, r.states.length - 1]).toEqual([p.reached, p.reason, p.steps])
  const drift = Math.max(...r.states.map((s, k) => 1000 * Math.hypot(...s.position.map((v, j) => v - p.xyz[k][j]))))
  expect(drift).toBeLessThan(0.5)
})
test('settings and downloads', () => {
  expect(training.settings.length).toBe(26)
  expect(training.settings.filter(s => s.only).map(s => s.only)).toEqual(['sac', 'td3', 'td3', 'td3'])
  for (const a of ['SAC', 'TD3'] as Agent[]) {
    const back = toCsv(practice(a)).trim().split('\n'), source = training.runs[a].episodes.trim().split(/\r?\n/)
    expect(back.length).toBe(source.length)
    source.forEach((l, k) => l.split(',').forEach((v, j) => { const b = back[k].split(',')[j]; if (b !== v) expect(Number(b)).toBe(Number(v)) }))
    expect(JSON.parse(toJson(practice(a))).length).toBe(source.length - 1)
  }
})
