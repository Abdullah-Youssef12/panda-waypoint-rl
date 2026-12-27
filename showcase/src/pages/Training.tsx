import { useMemo, useState } from 'react'
import { chartColour, Choice, Details, LineChart, plain, type Series } from '../charts/Charts'
import { column, practice, scores, training, trainingGraphs } from '../records'
import { mean } from '../runs'
import type { Agent } from '../sim/policy'

const agents: Agent[] = ['SAC', 'TD3']
const names = ['Success', 'Waypoints', 'Return', 'Failures', 'Final error', 'Smoothness', 'Speed'] as const
type Name = (typeof names)[number]
const about: Record<Name, { say: string; unit: string; format?: (v: number) => string; min?: number; max?: number; scale?: number; raw?: boolean }> = {
  Success: { say: 'How often recent attempts reached the end of their route. Each new stage is harder, so both agents drop at a stage change and must recover.', unit: 'Attempts that succeeded, %, last 20', format: v => `${plain(+v.toFixed(1))}%`, min: 0, max: 100 },
  Waypoints: { say: 'How many points an attempt held. In stages 1 and 2 an attempt starts near the end of its route, so its best possible score is 1 and then 2. Only stage 3 can reach 4.', unit: 'Points held per attempt, last 20', min: 0, max: 4 },
  Return: { say: 'The total score of each attempt, which is what the agents try to raise. Longer routes offer more points, so compare the agents within a stage and not one stage with another.', unit: 'Score per attempt; faint: every attempt, bold: average of the last 20', raw: true },
  Failures: { say: 'Why recent attempts failed. The kind of failure shows what an agent has not learned yet.', unit: 'Failures among the last 20 attempts', min: 0, max: 20 },
  'Final error': { say: 'How far the hand was from its target when each attempt ended. The dashed line is the 2 cm limit.', unit: 'Distance, mm; faint: every attempt, bold: average of the last 20', scale: 1000, min: 0, raw: true },
  Smoothness: { say: 'How much the joint moves change from one step to the next. Lower is smoother.', unit: 'Squared change, rad² per step, last 20', min: 0, format: v => (v === 0 ? '0' : v.toExponential(1).replace('-', '−')) },
  Speed: { say: 'How fast the computer trained. It says nothing about the robot, and both agents trained at the same time on one laptop.', unit: 'Practice moves per second of computer time, last 20', min: 0 },
}
const kinds = [['joint_limit', 'A joint would bend too far'], ['self_collision', 'The arm would touch itself'], ['timeout', 'Out of time']] as const
const bands = training.curriculum.steps.map((n, k, all) => { const from = all.slice(0, k).reduce((a, b) => a + b, 0); return { from, to: from + n, label: `Stage ${k + 1}` } })

function Samples({ series, format }: { series: Series[]; format: (v: number) => string }) {
  const at = Array.from({ length: 30 }, (_, k) => 10000 * (k + 1))
  const read = (s: Series, v: number) => { let k = 0; while (k < s.x.length - 1 && s.x[k + 1] <= v) k++; return s.y[k] }
  return <div className="scroll"><table><thead><tr><th>Practice moves</th>{series.map(s => <th key={s.name}>{s.name}</th>)}</tr></thead><tbody>{at.map(v => <tr key={v}><td>{v.toLocaleString('en')}</td>{series.map(s => <td key={s.name}>{format(read(s, v))}</td>)}</tr>)}</tbody></table></div>
}

const stageRows = () => agents.flatMap(a => {
  const t = practice(a), stage = column(t, 'Stage'), end = column(t, 'Termination')
  return [1, 2, 3].map(n => {
    const e = end.filter((_, k) => stage[k] === n), judged = e.filter(x => x !== 'budget_cutoff'), of = (x: string) => e.filter(v => v === x).length
    return { a, n, attempts: e.length, rate: (100 * of('success')) / judged.length, joint: of('joint_limit'), self: of('self_collision'), time: of('timeout'), cut: of('budget_cutoff') }
  })
})

export function Training() {
  const [name, setName] = useState<Name>('Success')
  const graphs = useMemo(() => ({ SAC: trainingGraphs('SAC'), TD3: trainingGraphs('TD3') }), [])
  const info = about[name], format = info.format ?? plain
  const series = useMemo(() => {
    if (name === 'Failures') return []
    const scaled = (v: number[]) => (info.scale ? v.map(x => x * info.scale!) : v)
    return agents.flatMap((a): Series[] => {
      const y = scaled(graphs[a][name]), base = { colour: chartColour[a], x: graphs[a].x }
      return info.raw ? [{ ...base, name: a, y, faint: true }, { ...base, name: a, y: graphs[a].smooth(y) }] : [{ ...base, name: a, y }]
    }).sort((p, q) => Number(q.faint ?? false) - Number(p.faint ?? false))
  }, [graphs, name, info])
  const failures = useMemo(() => kinds.map(([id, title]) => ({ title, series: agents.map(a => ({ name: a, colour: chartColour[a], x: graphs[a].x, y: graphs[a].Failures[id] })) })), [graphs])
  const rows = useMemo(stageRows, [])
  return (
    <>
      <h1>Training</h1>
      <p className="lead">Every practice attempt of both agents, {practice('SAC').rows.length.toLocaleString('en')} for SAC and {practice('TD3').rows.length.toLocaleString('en')} for TD3. Each agent made 300,000 moves.</p>
      <p className="caution"><b>Practice is not a test.</b> The agents try random moves while they learn, and many attempts start part-way along a route. Judge the final agents by the <a href="#/results">test results</a>.</p>
      <Choice label="Graph" options={names} value={name} onChange={setName} />
      <h2>{name}</h2>
      <p className="lead">{info.say}</p>
      {name === 'Failures'
        ? <div className="trio">{failures.map(f => <div key={f.title}><h3>{f.title}</h3><LineChart series={f.series} label={f.title} xLabel="Practice moves" yLabel={info.unit} height={260} min={0} max={20} bands={bands} /></div>)}</div>
        : <LineChart key={name} series={series} label={`${name} during training`} xLabel="Practice moves" yLabel={info.unit} height={420} min={info.min} max={info.max} format={format} bands={bands} limit={name === 'Final error' ? { value: 20, label: '2 cm limit' } : undefined} />}
      <Details title="Show the values as a table">
        {name === 'Failures' ? <div className="trio">{failures.map(f => <div key={f.title}><h3>{f.title}</h3><Samples series={f.series} format={format} /></div>)}</div> : <Samples series={series.filter(s => !s.faint)} format={format} />}
        <p className="note">Values at every 10,000 moves. The complete records are on the <a href="#/engineering/data">Data page</a>.</p>
      </Details>

      <h2>Attempts by stage</h2>
      <p className="lead">TD3 made fewer attempts from the same number of moves, because its attempts lasted longer.</p>
      <div className="scroll"><table><thead><tr><th>Agent</th><th>Stage</th><th>Attempts</th><th>Succeeded</th><th>Joint limit</th><th>Self-contact</th><th>Out of time</th><th>Cut off</th></tr></thead><tbody>
        {rows.map(r => <tr key={r.a + r.n}><td>{r.a}</td><td>{r.n}</td><td>{r.attempts.toLocaleString('en')}</td><td>{r.rate.toFixed(1)}%</td><td>{r.joint}</td><td>{r.self}</td><td>{r.time}</td><td>{r.cut}</td></tr>)}
      </tbody></table></div>
      <p className="note">"Cut off" attempts were stopped because the stage had used all its moves. They are left out of the success rate. Training took {agents.map(a => `${(training.runs[a].trainingSeconds / 3600).toFixed(1)} hours for ${a}`).join(' and ')}, side by side on the same laptop.</p>

      <h2>Choosing the final copies</h2>
      <p className="lead">The last six saved copies of each agent drove 50 separate development routes. The rule was written before training: most routes finished, then fewest unsafe moves, then most points held, then smallest error.</p>
      <div className="duo">{agents.map(a => {
        const t = scores(a), c = (n: string) => t.columns.indexOf(n), chosen = training.runs[a].chosen
        const byStep = [...t.rows].sort((p, q) => Number(p[c('GlobalStep')]) - Number(q[c('GlobalStep')]))
        return <div key={a} className="scroll"><h3>{a}</h3><table><thead><tr><th>Moves</th><th>Finished</th><th>Unsafe</th><th>Points held</th><th>Final error</th></tr></thead><tbody>
          {byStep.map(r => <tr key={String(r[0])} className={r[0] === chosen ? 'chosen' : ''}><td>{Number(r[c('GlobalStep')]).toLocaleString('en')}{r[0] === chosen && <b> chosen</b>}</td><td>{r[c('Success')]} of {r[c('Trials')]}</td><td>{r[c('Violations')]}</td><td>{r[c('Holds')]} of 200</td><td>{(1000 * Number(r[c('FinalErrorM')])).toFixed(1)} mm</td></tr>)}
        </tbody></table></div>
      })}</div>
      <p className="note">SAC's six copies all finished every route. TD3 swung between {Math.min(...(column(scores('TD3'), 'Success') as number[]))} and {Math.max(...(column(scores('TD3'), 'Success') as number[]))} of 50 across its six, with an average of {mean(column(scores('TD3'), 'Success') as number[]).toFixed(0)}. These scores were used to choose, so they flatter the chosen copies. The final test is the fair measure. This is one training run per agent, so it describes these two runs and not the methods in general.</p>
    </>
  )
}
