import { useState, type CSSProperties } from 'react'
import { mean, median, methods, order, paired, routes, success, values, type Method, type Metric } from '../runs'

type Question = { metric: Metric; ask: string; answer: string; everyday: string; show: (v: number) => string; from: number; to: number; ticks: number[]; log?: boolean; low: string; high: string }
const avg = (m: Method, k: Metric) => mean(values(m, k).map(v => v.value))
const mid = (m: Method, k: Metric) => median(values(m, k).map(v => v.value))
const mm = (v: number) => `${(1000 * v).toFixed(1)} mm`
const sec = (v: number) => `${v.toFixed(1)} s`
const questions: Question[] = [
  { metric: 'FinalErrorM', ask: 'How close did it stop?', answer: 'Programmed control was the most accurate.',
    everyday: `At the end of a route, IK was ${mm(avg('IK', 'FinalErrorM'))} from the last point, about the thickness of a coin. SAC was ${mm(avg('SAC', 'FinalErrorM'))} away, less than a pencil's width. TD3 was ${mm(avg('TD3', 'FinalErrorM'))} away.`,
    show: mm, from: 0, to: 0.02, ticks: [0, 0.005, 0.01, 0.015, 0.02], low: 'On target', high: 'Edge of the zone' },
  { metric: 'SimulatedSeconds', ask: 'How fast was it?', answer: 'Programmed control won every race. SAC was close behind.',
    everyday: `SAC needed ${(avg('SAC', 'SimulatedSeconds') - avg('IK', 'SimulatedSeconds')).toFixed(1)} seconds more than IK on average. TD3 was often quick, but on its slow routes it kept drifting out of the zone and had to try again. SAC and IK never did.`,
    show: sec, from: 0, to: 20, ticks: [0, 5, 10, 15, 20], low: 'Faster', high: 'Time limit' },
  { metric: 'SquaredActionChangeRad2', ask: 'How smooth was it?', answer: 'SAC, a learned controller, moved the most smoothly.',
    everyday: `Jerky motion usually means more vibration and wear. On a typical route, TD3 scored about ${Math.round(mid('TD3', 'SquaredActionChangeRad2') / mid('SAC', 'SquaredActionChangeRad2'))} times jerkier than SAC.`,
    show: v => v.toFixed(4), from: 0.001, to: 0.2, ticks: [0.001, 0.01, 0.1], log: true, low: 'Smoother', high: 'Jerkier' },
]
const place = (q: Question, v: number) => 100 * (q.log ? Math.log(v / q.from) / Math.log(q.to / q.from) : (v - q.from) / (q.to - q.from))

function Strip({ q }: { q: Question }) {
  return (
    <div className="strip">
      {order.map(m => {
        const all = values(m, q.metric), a = mean(all.map(v => v.value))
        return (
          <div className="strip-row" key={m} style={{ '--c': methods[m].colour } as CSSProperties} role="img" aria-label={`${m}: average ${q.show(a)}, from ${q.show(Math.min(...all.map(v => v.value)))} to ${q.show(Math.max(...all.map(v => v.value)))} over 30 routes`}>
            <b>{m}</b>
            <div className="strip-line">
              {all.map((v, k) => <i key={v.route} className={v.ok ? '' : 'failed'} title={`${m}, route ${k + 1}: ${q.show(v.value)}${v.ok ? '' : ', not finished'}`} style={{ left: `${place(q, v.value)}%`, top: `${30 + ((k * 7) % 5) * 10}%` }} />)}
              <em style={{ left: `${place(q, a)}%` }} />
            </div>
            <strong>{q.show(a)}</strong>
          </div>
        )
      })}
      <div className="strip-axis" aria-hidden="true"><div>{q.ticks.map(t => <span key={t} style={{ left: `${place(q, t)}%` }}>{q.log ? t : Math.round(q.metric === 'FinalErrorM' ? 1000 * t : t)}{q.metric === 'FinalErrorM' ? ' mm' : q.metric === 'SimulatedSeconds' ? ' s' : ''}</span>)}</div></div>
      <div className="strip-ends" aria-hidden="true"><span>{q.low}</span><span>{q.high}</span></div>
    </div>
  )
}

const unit: Record<Metric, (v: number) => string> = {
  FinalErrorM: v => (1000 * v).toFixed(1), SimulatedSeconds: v => v.toFixed(2), SquaredActionChangeRad2: v => v.toFixed(4),
}
function Science() {
  const rows: [Metric, string][] = [['FinalErrorM', 'Final error (mm)'], ['SimulatedSeconds', 'Simulated time (s)'], ['SquaredActionChangeRad2', 'Squared action change (rad²)']]
  const pairs = [...new Set(paired.map(p => p.Pair))]
  return (
    <div className="science">
      <div>
        <h3>Success, with 95% Wilson intervals</h3>
        <table><thead><tr><th>Method</th><th>Finished</th><th>Interval</th></tr></thead><tbody>
          {success.map(s => <tr key={s.Controller}><td>{s.Controller}</td><td>{s.Successes} of {s.Trials}</td><td>{s.WilsonLowPct.toFixed(1)}% to {s.WilsonHighPct.toFixed(1)}%</td></tr>)}
        </tbody></table>
        <p>McNemar's test gives p = 1 for every pair, so success alone does not separate the three methods.</p>
      </div>
      <div>
        <h3>Average difference on the same route, with 95% bootstrap intervals</h3>
        <table><thead><tr><th>Measure</th>{pairs.map(p => <th key={p}>{p.replace(' - ', ' minus ')}</th>)}</tr></thead><tbody>
          {rows.map(([metric, name]) => <tr key={metric}><td>{name}</td>{pairs.map(p => { const d = paired.find(x => x.Pair === p && x.Metric === metric && x.Routes === 'all')!, u = unit[metric]; return <td key={p}>{u(d.MeanDifference)}<br /><small>{u(d.Low95)} to {u(d.High95)}</small></td> })}</tr>)}
        </tbody></table>
      </div>
      <p>Lines in the charts mark averages, and hollow dots mark the route that was not finished. Smoothness is the sum of squared changes between joint moves, on a scale where each mark is 10 times the last. Mean decision time was 1.9 ms for SAC, 1.5 ms for TD3 and 1.8 ms for IK on the same laptop. SAC and TD3 had the same reward, the same number of practice moves and the same practice routes, with one training run each. These results compare these two trained agents, not the algorithms in general.</p>
    </div>
  )
}

export function Results() {
  const [science, setScience] = useState(false)
  return (
    <section className="results plain" id="results">
      <h2>Thirty new routes. Four simple questions.</h2>
      <article>
        <div><h3>Did it finish?</h3><p className="answer">Almost always. Only one attempt out of 90 failed.</p><p>That was TD3 on route 24, which ran out of time at the last point. No attempt ended with an unsafe move.</p></div>
        <div className="finish">
          {order.map(m => {
            const all = values(m, 'SimulatedSeconds')
            return <div key={m} style={{ '--c': methods[m].colour } as CSSProperties} role="img" aria-label={`${m} finished ${all.filter(v => v.ok).length} of 30 routes`}>
              <b>{m}</b><span className="grid">{all.map((v, k) => <i key={v.route} className={v.ok ? '' : 'failed'} title={`${m}, route ${k + 1}: ${v.ok ? 'finished' : 'not finished'}`} />)}</span><strong>{all.filter(v => v.ok).length} of {routes.length}</strong>
            </div>
          })}
        </div>
      </article>
      {questions.map(q => <article key={q.metric}><div><h3>{q.ask}</h3><p className="answer">{q.answer}</p><p>{q.everyday}</p></div><Strip q={q} /></article>)}
      <button className="button quiet" aria-expanded={science} onClick={() => setScience(!science)}>{science ? 'Hide the science' : 'Show the science'}</button>
      {science && <Science />}
    </section>
  )
}
