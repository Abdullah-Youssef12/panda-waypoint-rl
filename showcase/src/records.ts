// The saved training and test tables, with the same calculations as the MATLAB app
// (appTrainData.m and appCompareTests.m).
import tests from './data/tests.json'
import training from './data/training.json'
import { finalRun, mean, median, routes as finalRoutes, unpack, type Method, type Run } from './runs'
import { pandaPose } from './sim/robot'
import type { Agent } from './sim/policy'

export type Cell = string | number
export type Table = { columns: string[]; rows: Cell[][] }
export function parseCsv(text: string): Table {
  const [head, ...lines] = text.trim().split(/\r?\n/)
  return { columns: head.split(','), rows: lines.map(l => l.split(',').map(v => (v !== '' && !Number.isNaN(Number(v)) ? Number(v) : v === 'NaN' ? NaN : v))) }
}
export const column = (t: Table, name: string) => { const k = t.columns.indexOf(name); return t.rows.map(r => r[k]) }
const numbers = (t: Table, name: string) => column(t, name) as number[]

export { training }
const practiceTables = new Map<Agent, Table>()
export function practice(agent: Agent): Table {
  if (!practiceTables.has(agent)) practiceTables.set(agent, parseCsv(training.runs[agent].episodes))
  return practiceTables.get(agent)!
}
export const scores = (agent: Agent) => parseCsv(training.runs[agent].scores)

const over = (v: number[], f: (w: number[]) => number) => v.map((_, k) => f(v.slice(Math.max(0, k - 19), k + 1)))
const movingMean = (v: number[]) => over(v, w => { const ok = w.filter(x => !Number.isNaN(x)); return ok.length ? mean(ok) : NaN })
const movingSum = (v: number[]) => over(v, w => w.reduce((a, b) => a + b, 0))

/** The seven graphs of the MATLAB Train tab. x is the practice move at the end of each attempt. */
export function trainingGraphs(agent: Agent) {
  const t = practice(agent), end = column(t, 'Termination') as string[], steps = numbers(t, 'Steps'), seconds = numbers(t, 'Seconds')
  const change = numbers(t, 'SquaredActionChange'), top = movingSum(steps), bottom = movingSum(seconds)
  const kind = (name: string) => movingSum(end.map(e => (e === name ? 1 : 0)))
  return {
    x: numbers(t, 'GlobalStep'),
    Return: numbers(t, 'Return'),
    Success: movingMean(end.map(e => (e === 'budget_cutoff' ? NaN : e === 'success' ? 1 : 0))).map(v => 100 * v),
    Waypoints: movingMean(numbers(t, 'Holds')),
    Failures: { joint_limit: kind('joint_limit'), self_collision: kind('self_collision'), timeout: kind('timeout'), budget_cutoff: kind('budget_cutoff') } as Record<string, number[]>,
    Speed: top.map((v, k) => v / bottom[k]),
    'Final error': numbers(t, 'FinalErrorM'),
    Smoothness: movingMean(change.map((v, k) => v / Math.max(1, steps[k]))),
    smooth: movingMean,
  }
}

export type TestName = 'final' | 'development'
export const testNames: Record<TestName, string> = { final: 'Final test, 30 routes', development: 'Development test, 10 routes' }
const testTables: Record<TestName, Table> = { final: parseCsv(tests.final.episodes), development: parseCsv(tests.development.episodes) }
export const testTable = (name: TestName) => testTables[name]
export const testRoutes = (name: TestName) => (name === 'final' ? finalRoutes : tests.development.routes)
const devRuns = new Map<string, Run>()
export function testRun(name: TestName, method: Method, route: string): Run {
  if (name === 'final') return finalRun(method, route)
  const key = method + route
  if (!devRuns.has(key)) {
    const r = tests.development.routes.find(x => x.id === route)!
    devRuns.set(key, unpack(tests.development.runs.find(x => x.controller === method && x.route === route)!, r, pandaPose(r.q0)))
  }
  return devRuns.get(key)!
}
/** Reward and joint moves per step. Index 0 is the first step, so frame k uses k - 1. */
export function stepValues(name: TestName, method: Method, route: string) {
  const s = (tests[name].steps as { controller: string; route: string; reward: number[]; moves: number[]; asked: number[] }[]).find(x => x.controller === method && x.route === route)!
  const split = (v: number[]) => Array.from({ length: 7 }, (_, j) => Array.from({ length: s.reward.length }, (_, k) => v[7 * k + j] / 1e6))
  const moves = split(s.moves)
  return { reward: s.reward.map(v => v / 1e4), moves, asked: s.asked.length ? split(s.asked) : moves }
}
export function testRow(name: TestName, method: Method, route: string): Record<string, Cell> {
  const t = testTables[name], c = t.columns.indexOf('Controller'), i = t.columns.indexOf('CaseId')
  const r = t.rows.find(x => x[c] === method && x[i] === route)!
  return Object.fromEntries(t.columns.map((k, j) => [k, r[j]]))
}

const only = (name: TestName, method: Method): Table => { const t = testTables[name], c = t.columns.indexOf('Controller'); return { columns: t.columns, rows: t.rows.filter(r => r[c] === method) } }
export const testValues = (name: TestName, method: Method, measure: string) => numbers(only(name, method), measure)
const measures: [string, (t: Table) => string][] = [
  ['Routes completed', t => `${sum(t, 'Success')} / ${t.rows.length}`],
  ['Waypoints held', t => `${sum(t, 'Waypoints')} / ${4 * t.rows.length}`],
  ['Unsafe endings', t => String(sum(t, 'JointLimit') + sum(t, 'Collision'))],
  ['Failures', t => {
    const ends = (column(t, 'Termination') as string[]).filter((_, k) => !numbers(t, 'Success')[k])
    return [...new Set(ends)].sort().map(e => `${e.replaceAll('_', ' ')}: ${ends.filter(x => x === e).length}`).join(', ') || 'none'
  }],
  ['Mean final error', t => mm(mean(numbers(t, 'FinalErrorM')))],
  ['Median final error', t => mm(median(numbers(t, 'FinalErrorM')))],
  ['Mean error to active waypoint', t => mm(mean(numbers(t, 'MeanErrorM')))],
  ['Mean simulated time', t => `${mean(numbers(t, 'SimulatedSeconds')).toFixed(2)} s`],
  ['Squared action change (lower is smoother)', t => `${mean(numbers(t, 'SquaredActionChangeRad2')).toFixed(4)} rad²`],
  ['Computer time per decision', t => `${mean(numbers(t, 'DecisionMs')).toFixed(2)} ms`],
]
const sum = (t: Table, name: string) => numbers(t, name).reduce((a, b) => a + b, 0)
const mm = (v: number) => `${(1000 * v).toFixed(1)} mm`
export type Pick = { test: TestName; method: Method }
export function compareTests(a: Pick, b: Pick) {
  const ta = only(a.test, a.method), tb = only(b.test, b.method), matched = a.test === b.test
  const note = matched
    ? `Fair comparison: same ${ta.rows.length} routes, settings and simulation code.${a.test === 'final' ? ' These are the final reported routes.' : ''}`
    : 'Different routes, so this is not a fair comparison. Choose tests with the same seed.'
  return { matched, note, rows: measures.map(([name, f]) => [name, f(ta), f(tb)] as [string, string, string]) }
}

export function save(name: string, text: string, type = 'text/csv') {
  const a = document.createElement('a')
  a.href = URL.createObjectURL(new Blob([text], { type })); a.download = name; a.click()
  setTimeout(() => URL.revokeObjectURL(a.href), 1000)
}
export const toCsv = (t: Table) => [t.columns, ...t.rows].map(r => r.join(',')).join('\n') + '\n'
export const toJson = (t: Table) => JSON.stringify(t.rows.map(r => Object.fromEntries(t.columns.map((c, k) => [c, r[k]]))), null, 1)
