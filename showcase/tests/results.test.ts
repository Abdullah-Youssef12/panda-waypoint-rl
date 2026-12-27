// Averages the page shows, against summary.csv from the final test.
import { expect, test } from 'vitest'
import { finalRun, mean, order, routes, values } from '../src/runs'
import { rollout } from '../src/sim/task'
import { cfg, type Vec3 } from '../src/sim/robot'
const summary = {
  SAC: [0.00548680385620886, 4.98, 0.00226008901788195], TD3: [0.0121553831695443, 7.64166666666667, 0.0240149458311364], IK: [0.00209507225147985, 4.31166666666667, 0.00384662755540289],
}
test('averages equal the saved summary', () => {
  for (const m of order) (['FinalErrorM', 'SimulatedSeconds', 'SquaredActionChangeRad2'] as const).forEach((k, i) =>
    expect(mean(values(m, k).map(v => v.value))).toBeCloseTo(summary[m][i], 10))
})
test('statements in the text hold', () => {
  for (const r of routes) expect(finalRun('IK', r.id).seconds).toBeLessThan(Math.min(finalRun('SAC', r.id).seconds, finalRun('TD3', r.id).seconds))
  expect(order.flatMap(m => routes.filter(r => !finalRun(m, r.id).finished).map(r => `${m} ${r.id}`))).toEqual(['TD3 301-024'])
})
test('hand-placed points repeat the MATLAB app', () => {
  const points: Vec3[] = [[0.45, 0.05, 0.4], [0.55, 0.02, 0.4], [0.5, -0.08, 0.4], [0.4, -0.06, 0.4]]
  for (const a of ['SAC', 'TD3'] as const) expect(rollout(a, cfg.startCenter, points).at(-1)!.completed).toBe(4)
})
