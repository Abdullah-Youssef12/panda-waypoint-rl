import { OrbitControls } from '@react-three/drei'
import { Canvas } from '@react-three/fiber'
import { useMemo, useState, type CSSProperties, type MouseEvent } from 'react'
import { Choice } from '../charts/Charts'
import { methods, runOf, type Run } from '../runs'
import { lessMotion, useOnScreen } from '../hooks'
import { Player } from '../scene/Player'
import { Stage } from '../scene/Stage'
import { cfg, pandaPose, type Vec3 } from '../sim/robot'
import { stageNetwork, stagesOf, type Agent } from '../sim/policy'
import { playground, type Outcome } from '../sim/task'

const lo = cfg.workspaceMin, hi = cfg.workspaceMax, longest = cfg.segmentRange[2][1], most = 12
const home = pandaPose(cfg.startCenter)
const example: Vec3[] = [[0.4, 0.1, 0.45], [0.48, 0.02, 0.4], [0.42, -0.08, 0.46]]
const names = ['Forward', 'Sideways', 'Height'], agents: Agent[] = ['SAC', 'TD3']
const stages = { SAC: stagesOf('SAC'), TD3: stagesOf('TD3') }
const last = { SAC: stages.SAC.at(-1)!, TD3: stages.TD3.at(-1)! }
const cm = (v: number) => +(100 * v).toFixed(1)
type Try = { run: Run; reached: number; reason: Outcome }

/** Stops at the last point the visitor placed; inside a short group the task would keep holding it. */
function attempt(agent: Agent, step: number, points: Vec3[]): Try {
  const { states, reached, reason } = playground(stageNetwork(agent, step), points)
  const end = states.findIndex(s => s.completed >= points.length)
  return { run: runOf(end < 0 ? states : states.slice(0, end + 1), points), reached, reason: end < 0 ? reason : 'success' }
}
const verdict = (t: Try, n: number) => t.reason === 'success' ? `reached ${n === 1 ? 'the point' : `all ${n} points`} in ${t.run.seconds.toFixed(1)} s, ${Math.round(t.run.errorMm[t.run.frames - 1])} mm from the last one`
  : `reached ${t.reached} of ${n}. ${{ timeout: `It ran out of time${n > 4 ? '. Each group of four points gets 20 s' : ' after 20 s'}`, joint_limit: 'It stopped because a joint would bend too far', self_collision: 'It stopped because the arm would touch itself', success: '' }[t.reason]}`

export function TryIt() {
  const [ref, visible] = useOnScreen<HTMLDivElement>()
  const [points, setPoints] = useState<Vec3[]>(example)
  const [height, setHeight] = useState(0.42)
  const [version, setVersion] = useState<Record<Agent, number>>(last)
  const [tries, setTries] = useState<Partial<Record<Agent, Try>>>({})
  const [active, setActive] = useState<{ agent: Agent; n: number } | null>(null)
  const [playing, setPlaying] = useState(false), [speed, setSpeed] = useState(1)
  const [note, setNote] = useState('')
  const waiting = useMemo(() => runOf([], points), [points])
  const current = active && tries[active.agent]
  const clear = () => { setTries({}); setActive(null); setPlaying(false); setNote('') }
  const change = (p: Vec3[]) => { setPoints(p); clear() }
  const add = (p: Vec3) => points.length < most ? change([...points, p]) : setNote(`${most} points is the most. Remove one first.`)
  const pick = (e: MouseEvent<SVGSVGElement>) => {
    // The drawing may be centred inside a wider box, so let the browser convert the click.
    const at = new DOMPoint(e.clientX, e.clientY).matrixTransform(e.currentTarget.getScreenCTM()!.inverse())
    const side = -at.x / 100, ahead = -at.y / 100
    if (ahead < lo[0] || ahead > hi[0] || side < lo[1] || side > hi[1]) { setNote('That spot is outside the work area. Click inside the marked box.'); return }
    add([+ahead.toFixed(3), +side.toFixed(3), height])
  }
  const edit = (i: number, k: number, text: string) => {
    const v = +text / 100
    if (text === '' || !Number.isFinite(v)) return
    if (v < lo[k] - 1e-9 || v > hi[k] + 1e-9) { setNote(`${names[k]} must be between ${cm(lo[k])} and ${cm(hi[k])} cm.`); return }
    change(points.map((p, j) => (j === i ? p.map((x, m) => (m === k ? v : x)) as Vec3 : p)))
  }
  const run = (agent: Agent) => {
    if (!points.length) { setNote('Place at least one point first.'); return }
    setNote('')
    const t = tries[agent] ?? attempt(agent, version[agent], points)
    setTries({ ...tries, [agent]: { ...t, run: { ...t.run } } }) // a new object restarts the playback
    setActive({ agent, n: (active?.n ?? 0) + 1 }); setPlaying(true)
  }
  const long = points.map((p, k) => Math.hypot(...p.map((v, j) => v - (k ? points[k - 1] : home)[j]))).findIndex(d => d > longest)
  const early = agents.filter(a => version[a] !== last[a])
  return (
    <section className="try plain" id="try">
      <div className="try-head"><h2>Your turn. Give it somewhere to go.</h2>
        <p>Place up to {most} points and let a trained controller find its own way there. It has never seen your route, and it may fail.</p></div>
      <div className="try-panel">
        <div>
          <p className="label" id="map-label">Click the box to place a point. You are looking down from above.</p>
          <svg className="map" viewBox="-36 -72 72 80" onClick={pick} role="img" aria-labelledby="map-label">
            <rect x={-100 * hi[1]} y={-100 * hi[0]} width={100 * (hi[1] - lo[1])} height={100 * (hi[0] - lo[0])} rx="1.5" className="area" />
            <circle r="5.5" className="base" /><text y="1" className="base-text">Robot</text>
            <polyline points={[home, ...points].map(p => `${-100 * p[1]},${-100 * p[0]}`).join(' ')} className="legs" />
            <circle cx={-100 * home[1]} cy={-100 * home[0]} r="1.1" className="home" />
            {points.map((p, k) => <g key={k} transform={`translate(${-100 * p[1]} ${-100 * p[0]})`}><circle r="3" className="spot" /><text className="spot-text">{k + 1}</text></g>)}
          </svg>
        </div>
        <label className="height">Height of the next point <b>{cm(height).toFixed(0)} cm</b>
          <input type="range" min={lo[2]} max={hi[2]} step={0.01} value={height} onChange={e => setHeight(+e.target.value)} /></label>
        <div className="point-buttons">
          <button onClick={() => add([0.45, 0, height])} disabled={points.length === most}>Add a point</button>
          <button onClick={() => change(points.slice(0, -1))} disabled={!points.length}>Undo last</button>
          <button onClick={() => change([])} disabled={!points.length}>Clear</button>
          <button onClick={() => change(example)}>Use the example</button>
        </div>
        <p className="note" aria-live="polite">{note || (long >= 0 ? `The move to point ${long + 1} is longer than 16.5 cm, more than the controllers practised. They may fail.` : '')}</p>
        {points.length > 0 && <div className="points-box"><table className="points"><thead><tr><th>Point</th>{names.map(n => <th key={n}>{n}, cm</th>)}<th /></tr></thead><tbody>
          {points.map((p, i) => <tr key={i}><td>{i + 1}</td>{p.map((v, k) => <td key={k}><input type="number" step="1" min={cm(lo[k])} max={cm(hi[k])} defaultValue={cm(v)} key={`${i}-${k}-${v}`} onBlur={e => +e.target.value !== cm(v) && edit(i, k, e.target.value)} onKeyDown={e => e.key === 'Enter' && e.currentTarget.blur()} aria-label={`Point ${i + 1}, ${names[k].toLowerCase()} in cm`} /></td>)}
            <td><button className="remove" onClick={() => change(points.filter((_, j) => j !== i))} aria-label={`Remove point ${i + 1}`}>×</button></td></tr>)}
        </tbody></table></div>}
        <details className="more"><summary>More options: use a less trained version</summary>
          <p>Each agent was saved along the way. Choose an earlier copy to see what it could not do yet.</p>
          {agents.map(a => <label key={a}>{a} after <select value={version[a]} onChange={e => { setVersion({ ...version, [a]: +e.target.value }); clear() }}>{stages[a].map(s => <option key={s} value={s}>{(Math.round(s / 1000) * 1000).toLocaleString('en')} moves{s === last[a] ? ' (final)' : ''}</option>)}</select></label>)}
        </details>
      </div>
      <div className="try-view" ref={ref}>
        <div className="try-run">
          {agents.map(a => <div key={a} style={{ '--c': methods[a].colour } as CSSProperties}>
            <button className="button" onClick={() => run(a)}>{tries[a] ? `Replay ${a}` : `Run ${a}`}</button>
            <p aria-live="polite">{tries[a] ? <><b>{a}</b> {verdict(tries[a], points.length)}.</> : ''}</p></div>)}
        </div>
        {early.length > 0 && <p className="early">You are using an early copy of {early.join(' and ')}, not the final one.</p>}
        <div className="try-play">
          <button onClick={() => setPlaying(!playing)} disabled={!current}>{playing || !current ? 'Pause' : 'Continue'}</button>
          <button onClick={() => active && run(active.agent)} disabled={!current}>Restart</button>
          <Choice label="Playback speed" options={[0.25, 0.5, 1, 2]} value={speed} onChange={setSpeed} names={v => `${v}×`} />
        </div>
        <Canvas shadows="percentage" dpr={[1, 2]} frameloop={visible ? 'always' : 'never'} camera={{ position: [1.55, -1.1, 0.9], fov: 31, up: [0, 0, 1] }} role="img" aria-label="The robot and your points in 3D. Drag to rotate.">
          <Stage />
          <mesh position={lo.map((v, k) => (v + hi[k]) / 2) as Vec3}><boxGeometry args={lo.map((v, k) => hi[k] - v) as Vec3} /><meshBasicMaterial color="#8fa0a8" transparent opacity={0.07} depthWrite={false} /></mesh>
          <Player key={active?.n ?? 0} spots={most} run={current ? current.run : waiting} colour={active ? methods[active.agent].colour : '#58636a'} playing={playing && !lessMotion()} speed={speed} still={!!current && lessMotion()} onEnd={() => setPlaying(false)} />
          <OrbitControls target={[0.2, 0, 0.4]} enableZoom={false} enablePan={false} maxPolarAngle={1.55} minPolarAngle={0.3} />
        </Canvas>
      </div>
    </section>
  )
}
