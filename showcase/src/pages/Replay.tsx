import { useEffect, useMemo, useRef, useState } from 'react'
import { chartColour, Choice, Details, jointColours, LineChart, plain, type Series } from '../charts/Charts'
import { save, stepValues, testNames, testRoutes, testRow, testRun, toCsv, toJson, type Table, type TestName } from '../records'
import { frameAt, methods, order, type Method } from '../runs'
import { ReplayView, views, type View } from '../scene/ReplayView'
import { cfg } from '../sim/robot'

const graphs = ['Error', 'Hold', 'Joint moves', 'Requested moves', 'Joint angles', 'Reward'] as const
type Graph = (typeof graphs)[number]
const about: Record<Graph, [string, string]> = {
  Error: ['Distance from the hand to the active point. It jumps when a point is completed, because the next one becomes active.', 'Distance, mm'],
  Hold: ['How long the hand has stayed inside the 2 cm zone. It must reach half a second, and drops to zero if the hand leaves.', 'Hold time, s'],
  'Joint moves': ['The move each joint made in one 0.05 s step, never more than 0.01 rad.', 'Move per step, rad'],
  'Requested moves': ['What the controller asked for, before the 0.01 rad limit. Only IK asks for more than the limit.', 'Request per step, rad'],
  'Joint angles': ['The angle of each of the seven joints.', 'Angle, rad'],
  Reward: ['The score of each step under the training formula. IK does not learn from it; its score is shown only for reference.', 'Score per step'],
}
const ends: Record<string, string> = { success: 'Finished', timeout: 'Out of time', joint_limit: 'Joint limit', self_collision: 'Self-contact' }

export function Replay() {
  const [test, setTest] = useState<TestName>('final'), [method, setMethod] = useState<Method>('SAC'), [index, setIndex] = useState(0)
  const [graph, setGraph] = useState<Graph>('Error'), [playing, setPlaying] = useState(false), [speed, setSpeed] = useState(1), [view, setView] = useState<{ name: View }>({ name: '3D' })
  const [frame, setFrame] = useState(0), time = useRef(0)
  const routes = testRoutes(test), route = routes[Math.min(index, routes.length - 1)].id
  const run = useMemo(() => testRun(test, method, route), [test, method, route]), values = useMemo(() => stepValues(test, method, route), [test, method, route]), row = testRow(test, method, route)
  const last = run.frames - 1
  const seek = (f: number) => { const k = Math.min(Math.max(Math.round(f), 0), last); time.current = k * cfg.dt; setFrame(k) }
  useEffect(() => { time.current = 0; setFrame(0); setPlaying(false) }, [run])
  const step = (d: number) => { setPlaying(false); seek(frame + d) }
  const t = useMemo(() => Array.from({ length: run.frames }, (_, k) => k * cfg.dt), [run])
  const series = useMemo((): Series[] => {
    const one = (y: number[], x = t): Series[] => [{ name: method, colour: chartColour[method], x, y }]
    const seven = (y: number[][], x: number[]) => y.map((v, j) => ({ name: `Joint ${j + 1}`, colour: jointColours[j], x, y: v }))
    switch (graph) {
      case 'Error': return one(run.errorMm)
      case 'Hold': return one(run.dwell.map(d => d * cfg.dt))
      case 'Reward': return one(values.reward, t.slice(1))
      case 'Joint moves': return seven(values.moves, t.slice(1))
      case 'Requested moves': return seven(values.asked, t.slice(1))
      case 'Joint angles': return seven([0, 1, 2, 3, 4, 5, 6].map(j => t.map((_, k) => run.q[7 * k + j])), t)
    }
  }, [graph, run, values, t, method])
  const table = useMemo((): Table => ({
    columns: ['Step', 'TimeS', 'PointsHeld', 'HoldSteps', 'ErrorMm', 'Reward', 'X', 'Y', 'Z', ...[1, 2, 3, 4, 5, 6, 7].map(j => `Q${j}`), ...[1, 2, 3, 4, 5, 6, 7].map(j => `Move${j}`), ...[1, 2, 3, 4, 5, 6, 7].map(j => `Requested${j}`)],
    rows: t.slice(1).map((s, i) => { const k = i + 1; return [k, +s.toFixed(2), run.done[k], run.dwell[k], run.errorMm[k], values.reward[i], ...run.path[k], ...[0, 1, 2, 3, 4, 5, 6].map(j => +run.q[7 * k + j].toFixed(5)), ...values.moves.map(m => m[i]), ...values.asked.map(m => m[i])] }),
  }), [run, values, t])
  const name = `${method}-${route}`, now = (frame * cfg.dt)
  const joints = (v: number[][]) => (frame ? v.map(j => j[frame - 1].toFixed(4)).join(', ') : 'none yet')
  return (
    <>
      <h1>Replay</h1>
      <p className="lead">Every saved test run, exactly as recorded in MATLAB. Click the graph to move the robot to that moment.</p>
      <div className="filters">
        <label>Test <select value={test} onChange={e => { setTest(e.target.value as TestName); setIndex(0) }}>{(Object.keys(testNames) as TestName[]).map(k => <option key={k} value={k}>{testNames[k]}</option>)}</select></label>
        <Choice label="Controller" options={order} value={method} onChange={setMethod} />
        <div className="stepper"><button onClick={() => setIndex((index + routes.length - 1) % routes.length)} aria-label="Previous route">←</button>
          <label>Route <select value={index} onChange={e => setIndex(+e.target.value)}>{routes.map((r, k) => <option key={r.id} value={k}>{k + 1}{testRow(test, method, r.id).Success ? '' : ' (not finished)'}</option>)}</select></label>
          <button onClick={() => setIndex((index + 1) % routes.length)} aria-label="Next route">→</button></div>
      </div>
      <div className="replay">
        <div>
          <Choice label="Camera" options={Object.keys(views) as View[]} value={view.name} onChange={v => setView({ name: v })} />
          <ReplayView run={run} time={time} colour={methods[method].colour} view={view} playing={playing} speed={speed} onStep={() => setFrame(frameAt(run, time.current))} onEnd={() => setPlaying(false)} />
        </div>
        <div className="replay-graph">
          <Choice label="Graph" options={graphs} value={graph} onChange={setGraph} />
          <p className="lead">{about[graph][0]}</p>
          <LineChart key={graph} series={series} label={`${graph} for ${method}, route ${index + 1}`} xLabel="Time, s" yLabel={about[graph][1]} height={262} at={now} onPick={x => { setPlaying(false); seek(x / cfg.dt) }} formatX={v => `${+v.toFixed(2)}`} format={v => plain(+v.toFixed(5))}
            min={graph === 'Error' || graph === 'Hold' ? 0 : undefined} max={graph === 'Hold' ? 0.5 : undefined} limit={graph === 'Error' ? { value: 20, label: '2 cm limit' } : undefined} />
        </div>
      </div>
      <div className="transport">
        <button className="button" onClick={() => { if (frame === last) seek(0); setPlaying(!playing) }}>{playing ? 'Pause' : frame === last ? 'Play again' : 'Play'}</button>
        <button onClick={() => step(-1)} disabled={frame === 0}>Back</button><button onClick={() => step(1)} disabled={frame === last}>Step</button><button onClick={() => step(-frame)} disabled={frame === 0}>Reset</button>
        <input type="range" min={0} max={last} value={frame} onChange={e => { setPlaying(false); seek(+e.target.value) }} aria-label="Step" />
        <Choice label="Playback speed" options={[0.25, 0.5, 1, 2, 4]} value={speed} onChange={setSpeed} names={v => `${v}×`} />
      </div>
      <dl className="status" aria-label="Values at this step">
        <div><dt>Result</dt><dd><b>{ends[String(row.Termination)]}</b>, {run.done[last]} of 4 points, {run.seconds.toFixed(2)} s</dd></div>
        <div><dt>Now</dt><dd>Step {frame} of {last}, {now.toFixed(2)} s</dd></div>
        <div><dt>Points held</dt><dd>{run.done[frame]} of 4</dd></div>
        <div><dt>Distance to the active point</dt><dd>{run.errorMm[frame].toFixed(1)} mm</dd></div>
        <div><dt>Hold</dt><dd>{(run.dwell[frame] * cfg.dt).toFixed(2)} of {cfg.holdSeconds.toFixed(2)} s</dd></div>
        <div><dt>Hand position, m</dt><dd>{run.path[frame].map(v => v.toFixed(4)).join(', ')}</dd></div>
        <div><dt>Joint moves, rad</dt><dd>{joints(values.moves)}</dd></div>
        <div><dt>Requested, rad</dt><dd>{joints(values.asked)}</dd></div>
      </dl>
      <Details title="Show every step as a table"><div className="scroll tall"><table><thead><tr>{table.columns.map(c => <th key={c}>{c}</th>)}</tr></thead><tbody>{table.rows.map(r => <tr key={r[0]}>{r.map((v, k) => <td key={k}>{typeof v === 'number' ? +v.toFixed(6) : v}</td>)}</tr>)}</tbody></table></div></Details>
      <div className="saves"><button onClick={() => save(`${name}.csv`, toCsv(table))}>Download this run as CSV</button><button onClick={() => save(`${name}.json`, toJson(table), 'application/json')}>Download as JSON</button></div>
      <p className="note">Joint angles are rounded to 0.00001 rad and positions to 0.01 mm. Error is measured to the point that was active when the step began, as MATLAB records it.</p>
    </>
  )
}
