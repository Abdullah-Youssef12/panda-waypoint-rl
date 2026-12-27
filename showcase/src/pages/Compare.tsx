import { useMemo, useState } from 'react'
import { chartColour, Choice, Details, PairChart, type Pair } from '../charts/Charts'
import { compareTests, testNames, testRoutes, testValues, type Pick, type TestName } from '../records'
import { mean, order, paired, type Method } from '../runs'

const measures = {
  'Final error': ['FinalErrorM', 1000, 'mm', 1, 'closer'], Time: ['SimulatedSeconds', 1, 's', 2, 'faster'], Smoothness: ['SquaredActionChangeRad2', 1, 'rad²', 4, 'smoother'],
  'Mean error': ['MeanErrorM', 1000, 'mm', 1, 'closer overall'], 'Decision time': ['DecisionMs', 1, 'ms', 2, 'quicker to decide'],
} as const
type Measure = keyof typeof measures
const key = (p: Pick) => `${p.test}|${p.method}`
const options = (Object.keys(testNames) as TestName[]).flatMap(test => order.map(method => ({ test, method })))

export function Compare() {
  const [a, setA] = useState<Pick>({ test: 'final', method: 'SAC' }), [b, setB] = useState<Pick>({ test: 'final', method: 'IK' }), [measure, setMeasure] = useState<Measure>('Final error')
  const result = compareTests(a, b), [column, scale, unit, digits, better] = measures[measure]
  const names: [string, string] = a.test === b.test ? [a.method, b.method] : [`${a.method}, ${a.test}`, `${b.method}, ${b.test}`]
  const same = key(a) === key(b)
  const pairs = useMemo(() => {
    const read = (p: Pick) => ({ v: testValues(p.test, p.method, column), ok: testValues(p.test, p.method, 'Success') }), x = read(a), y = read(b)
    const n = Math.max(x.v.length, y.v.length), ids = testRoutes(x.v.length >= y.v.length ? a.test : b.test)
    return Array.from({ length: n }, (_, k): Pair => ({ name: result.matched ? `Route ${k + 1} (${ids[k].id})` : `Route ${k + 1} of each test`, a: x.v[k] === undefined ? undefined : x.v[k] * scale, b: y.v[k] === undefined ? undefined : y.v[k] * scale, aOk: !!x.ok[k], bOk: !!y.ok[k] }))
  }, [a, b, column, scale, result.matched])
  const format = (v: number) => (v === 0 ? '0' : v.toFixed(digits))
  const wins = pairs.filter(p => p.a !== undefined && p.b !== undefined && p.a < p.b).length
  const saved = paired.find(p => p.Metric === column && p.Routes === 'all' && a.test === 'final' && b.test === 'final' && [`${a.method} - ${b.method}`, `${b.method} - ${a.method}`].includes(p.Pair))
  const flip = saved && saved.Pair.startsWith(b.method) ? -1 : 1, d = pairs.length && result.matched ? mean(pairs.map(p => p.a! - p.b!)) : 0
  const picker = (p: Pick, set: (p: Pick) => void, label: string) => <label>{label} <select value={key(p)} onChange={e => { const [test, method] = e.target.value.split('|'); set({ test: test as TestName, method: method as Method }) }}>{options.map(o => <option key={key(o)} value={key(o)}>{o.method}: {testNames[o.test]}</option>)}</select></label>
  return (
    <>
      <h1>Compare</h1>
      <p className="lead">Choose any two saved tests. The page tells you if the comparison is fair.</p>
      <div className="filters">{picker(a, setA, 'First')}{picker(b, setB, 'Second')}</div>
      <p className={result.matched && !same ? 'caution good' : 'caution'}><b>{same ? 'You chose the same test twice.' : result.note}</b></p>
      <div className="scroll"><table className="measures"><thead><tr><th>Measure</th><th>{names[0]}</th><th>{names[1]}</th></tr></thead><tbody>{result.rows.map(r => <tr key={r[0]}><td>{r[0]}</td><td>{r[1]}</td><td>{r[2]}</td></tr>)}</tbody></table></div>
      <h2>Route by route</h2>
      <Choice label="Measure" options={Object.keys(measures) as Measure[]} value={measure} onChange={setMeasure} />
      <p className="lead">{result.matched && !same ? <>{names[0]} was {better} on {wins} of {pairs.length} routes. The average difference, {names[0]} minus {names[1]}, is {d.toFixed(digits).replace('-', '−')} {unit}{saved && <> (95% interval {[flip * saved.Low95, flip * saved.High95].sort((x, y) => x - y).map(v => (v * scale).toFixed(digits).replace('-', '−')).join(' to ')})</>}.</> : 'These values come from different routes, so they are not joined and no difference is calculated.'}</p>
      <PairChart pairs={pairs} names={names} colours={[chartColour[a.method], chartColour[b.method]]} joined={result.matched} label={`${measure} per route`} yLabel={`${measure}, ${unit}. Lower is better. Hollow marks did not finish.`} format={format} />
      <Details title="Show the values as a table"><div className="scroll"><table><thead><tr><th>Route</th><th>{names[0]}, {unit}</th><th>{names[1]}, {unit}</th></tr></thead><tbody>{pairs.map(p => <tr key={p.name}><td>{p.name}</td><td>{p.a === undefined ? '' : format(p.a)}{p.aOk || p.a === undefined ? '' : ' (not finished)'}</td><td>{p.b === undefined ? '' : format(p.b)}{p.bOk || p.b === undefined ? '' : ' (not finished)'}</td></tr>)}</tbody></table></div></Details>
      <p className="note">SAC and TD3 were each trained once. A difference here is between these two trained agents, not between the methods in general.</p>
    </>
  )
}
