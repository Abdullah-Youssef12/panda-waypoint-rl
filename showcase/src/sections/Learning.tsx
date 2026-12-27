import { OrbitControls } from '@react-three/drei'
import { Canvas } from '@react-three/fiber'
import { useMemo, useState, type CSSProperties } from 'react'
import data from '../data/learning.json'
import { methods, unpack } from '../runs'
import { lessMotion, useOnScreen } from '../hooks'
import { Player } from '../scene/Player'
import { Stage } from '../scene/Stage'
import { pandaPose } from '../sim/robot'
import type { Agent } from '../sim/policy'

const start = pandaPose(data.route.q0)
const all = data.runs.map(r => ({ ...r, run: unpack(r, data.route, start) }))
const stages = ['', 'Practising one short reach', 'Practising two longer reaches', 'Practising mostly full routes']
const words = ['none', 'one', 'two', 'three', 'all four']
const why: Record<string, string> = {
  timeout: 'then ran out of time', joint_limit: 'then bent a joint too far', self_collision: 'then nearly hit itself',
}
const moves = (n: number) => (Math.round(n / 1000) * 1000).toLocaleString('en')

export function Learning() {
  const [ref, visible] = useOnScreen<HTMLDivElement>()
  const [agent, setAgent] = useState<Agent>('SAC')
  const [k, setK] = useState(0)
  const runs = useMemo(() => all.filter(r => r.controller === agent), [agent])
  const r = runs[k], colour = methods[agent].colour
  return (
    <section className="learning plain" id="learning">
      <div className="learning-head">
        <h2>Practice, from the first tries to the final skill.</h2>
        <p>The arm got points for moving closer, for each target it held and for finishing. It lost points for jerky or unsafe moves. That score was its only teacher. We saved copies along the way and gave every copy the same route.</p>
      </div>
      <div className="learning-view" ref={ref}>
        <Canvas shadows="percentage" dpr={[1, 2]} frameloop={visible ? 'always' : 'never'} camera={{ position: [1.5, -1.1, 0.85], fov: 30, up: [0, 0, 1] }} role="img" aria-label={`The robot after ${moves(r.step)} practice moves. Drag to rotate.`}>
          <Stage /><Player run={r.run} colour={colour} playing={!lessMotion()} still={lessMotion()} rest={1.5} />
          <OrbitControls target={[0.12, 0, 0.43]} enableZoom={false} enablePan={false} maxPolarAngle={1.55} minPolarAngle={0.5} />
        </Canvas>
      </div>
      <div className="learning-side">
        <div className="switch" role="group" aria-label="Learning method">
          {(['SAC', 'TD3'] as Agent[]).map(a => <button key={a} aria-pressed={a === agent} onClick={() => setAgent(a)}>{a}</button>)}
        </div>
        <p className="moves"><b>{moves(r.step)}</b> practice moves</p>
        <p className="stage">{stages[r.stage]}</p>
        <p className="verdict" aria-live="polite">Held {words[r.held]} of the points{r.held === 4 ? ` in ${r.seconds.toFixed(1)} seconds` : `, ${why[r.outcome]}`}.</p>
      </div>
      <div className="timeline">
        <input type="range" min={0} max={runs.length - 1} step={1} value={k} onChange={e => setK(+e.target.value)} aria-label="Amount of practice" aria-valuetext={`${moves(r.step)} practice moves`} style={{ '--c': colour } as CSSProperties} />
        <ol aria-hidden="true">
          {runs.map((x, i) => (
            <li key={x.step} className={i === k ? 'on' : ''} onClick={() => setK(i)}>
              <span className="pips">{[1, 2, 3, 4].map(n => <i key={n} style={x.held >= n ? { background: colour } : undefined} />)}</span>
              {Math.round(x.step / 1000)}k
            </li>
          ))}
        </ol>
        <p className="source">{agent === 'SAC'
          ? 'Each column shows how many of the four points that version held. SAC failed for half of its training, then found the skill and kept it on this route.'
          : 'Each column shows how many of the four points that version held. TD3 learned the skill, lost it around 250,000 moves, and got it back by the end.'} One practice route is shown here. The final score comes from 30 different ones.</p>
      </div>
    </section>
  )
}
