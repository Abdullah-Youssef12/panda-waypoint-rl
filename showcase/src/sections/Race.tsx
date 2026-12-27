import { Canvas, useFrame } from '@react-three/fiber'
import { useMemo, useRef, useState, type CSSProperties, type PointerEvent } from 'react'
import { finalRun, frameAt, methods, order, routes, type Method, type Run } from '../runs'
import { lessMotion, useOnScreen } from '../hooks'
import { RaceView } from '../scene/RaceView'
import { Stage } from '../scene/Stage'
import { cfg } from '../sim/robot'

const points = ['none', 'one', 'two', 'three', 'four']

function Clock({ time, playing, speed, end, onTick, onEnd }: { time: { current: number }; playing: boolean; speed: number; end: number; onTick: (t: number) => void; onEnd: () => void }) {
  const last = useRef(-1)
  useFrame((_, dt) => {
    if (playing) {
      time.current = Math.min(time.current + Math.min(dt, 0.25) * speed, end)
      if (time.current >= end) onEnd()
    }
    const t = Math.round(time.current / cfg.dt)
    if (t !== last.current) { last.current = t; onTick(t * cfg.dt) }
  })
  return null
}

function Lane({ method, run, time, end }: { method: Method; run: Run; time: number; end: number }) {
  const f = frameAt(run, time), over = time >= run.seconds - 1e-6, done = run.done[f]
  const text = over
    ? run.finished ? `Finished in ${run.seconds.toFixed(1)} s` : `Out of time with ${points[done]} of four points`
    : run.dwell[f] > 0 ? `Holding point ${done + 1}` : `Moving to point ${done + 1}, ${Math.round(run.errorMm[f])} mm away`
  return (
    <div className="lane" style={{ '--c': methods[method].colour } as CSSProperties}>
      <h3>{methods[method].name} <span>{methods[method].how}</span></h3>
      <p className={over && !run.finished ? 'missed' : ''}>{text}</p>
      <div className="track" aria-hidden="true">
        <i style={{ width: `${(100 * Math.min(time, run.seconds)) / end}%` }} />
        {run.heldAt.map((t, k) => <b key={k} className={time >= t - 1e-6 ? 'on' : ''} style={{ left: `${(100 * t) / end}%` }}>{k + 1}</b>)}
      </div>
    </div>
  )
}

export function Race() {
  const [ref, visible] = useOnScreen<HTMLDivElement>()
  const [route, setRoute] = useState(0)
  const [playing, setPlaying] = useState(!lessMotion())
  const [speed, setSpeed] = useState(1)
  const [shown, setShown] = useState(0)
  const time = useRef(0), angle = useRef(-0.72), drag = useRef<number | null>(null)
  const runs = useMemo(() => Object.fromEntries(order.map(m => [m, finalRun(m, routes[route].id)])) as Record<Method, Run>, [route])
  const end = Math.max(...order.map(m => runs[m].seconds))
  const ended = shown >= end - 1e-6
  const seek = (t: number) => { time.current = t; setShown(t) }
  const choose = (k: number) => { setRoute((k + routes.length) % routes.length); seek(0); setPlaying(true) }
  const toggle = () => { if (ended) { seek(0); setPlaying(true) } else setPlaying(!playing) }
  const turn = (e: PointerEvent) => { if (drag.current !== null) { angle.current -= (e.clientX - drag.current) * 0.006; drag.current = e.clientX } }
  return (
    <section className="race" id="race">
      <div className="race-head">
        <h2>Same arm. Same job. Three ways to move it.</h2>
        <p>Two controllers learned by practice. The third follows equations written by engineers, the usual way to move a robot. Each must reach four points in order and hold still at every one for half a second.</p>
      </div>
      <div className="race-view" ref={ref} onPointerDown={e => { drag.current = e.clientX; e.currentTarget.setPointerCapture(e.pointerId) }} onPointerMove={turn} onPointerUp={() => { drag.current = null }} onPointerCancel={() => { drag.current = null }}>
        <Canvas shadows="percentage" dpr={[1, 1.75]} frameloop={visible ? 'always' : 'never'} role="img" aria-label="Three copies of the same robot arm on the same route, controlled by SAC, TD3 and IK. Drag to rotate all three.">
          <Stage dark /><RaceView runs={runs} time={time} angle={angle} />
          <Clock time={time} playing={playing && visible} speed={speed} end={end} onTick={setShown} onEnd={() => setPlaying(false)} />
        </Canvas>
      </div>
      <div className="lanes">{order.map(m => <Lane key={m} method={m} run={runs[m]} time={shown} end={end} />)}</div>
      <div className="controls">
        <button className="button" onClick={toggle}>{ended ? 'Race again' : playing ? 'Pause' : 'Play'}</button>
        <input type="range" min={0} max={end} step={cfg.dt} value={shown} onChange={e => { setPlaying(false); seek(+e.target.value) }} aria-label="Race time" />
        <span className="clock">{shown.toFixed(1)} s</span>
        <div className="speeds" role="group" aria-label="Playback speed">{[0.5, 1, 2].map(s => <button key={s} aria-pressed={speed === s} onClick={() => setSpeed(s)}>{s}×</button>)}</div>
      </div>
      <div className="routes">
        <div className="routes-head">
          <button onClick={() => choose(route - 1)} aria-label="Previous route">←</button>
          <b>Route {route + 1} of 30</b>
          <button onClick={() => choose(route + 1)} aria-label="Next route">→</button>
          <button className="link" onClick={() => choose(23)}>Show the one route TD3 missed</button>
        </div>
        <div className="route-dots" role="group" aria-label="Choose a route">
          {routes.map((r, k) => <button key={r.id} aria-pressed={k === route} aria-label={`Route ${k + 1}${order.every(m => finalRun(m, r.id).finished) ? '' : ', missed by TD3'}`} className={order.every(m => finalRun(m, r.id).finished) ? '' : 'has-miss'} onClick={() => choose(k)}>{k + 1}</button>)}
        </div>
      </div>
      <p className="truth">The programmed controller was fastest on all 30 routes. The learned controllers were never told how to move, and between them missed only one.</p>
      <p className="source">These are the recorded final test runs, replayed exactly as they happened in simulation.</p>
    </section>
  )
}
