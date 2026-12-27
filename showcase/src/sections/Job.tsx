import { Canvas } from '@react-three/fiber'
import { useState } from 'react'
import { finalRun, methods } from '../runs'
import { lessMotion, useOnScreen } from '../hooks'
import { CameraTo, Player } from '../scene/Player'
import { Stage } from '../scene/Stage'
import { cfg, type Vec3 } from '../sim/robot'

const run = finalRun('SAC', '301-001')
const p1 = run.targets[0], held = run.heldAt[0]
const close = (d: number): Vec3 => [p1[0] + 0.8 * d, p1[1] - 0.75 * d, p1[2] + 0.12 * d]
const rules = [
  { title: 'Reach four points, in order', text: 'The points float anywhere in a work area in front of the arm. Every route is different.', from: 0, to: run.seconds, speed: 1, position: [1.3, -0.95, 0.75] as Vec3, target: [0.2, 0.02, 0.43] as Vec3 },
  { title: 'Get within 2 cm', text: 'The coloured ball around a point is the target zone, drawn at its true size. The spot between the fingertips must be inside it.', from: 0, to: held - cfg.holdSeconds, speed: 0.4, only: 0, position: close(0.62), target: p1 },
  { title: 'Hold still for half a second', text: 'Passing through is not enough. If the hand leaves the zone early, the count starts again.', from: held - cfg.holdSeconds, to: held, speed: 0.25, only: 0, position: close(0.5), target: p1 },
  { title: 'Stay safe', text: 'A move that would bend a joint too far, or make the arm touch itself, is refused and the attempt counts as a failure. So does taking longer than 20 seconds.', from: 0, to: run.seconds, speed: 1, position: [0.5, -1.62, 0.6] as Vec3, target: [0.12, 0, 0.42] as Vec3 },
]

export function Job() {
  const [ref, visible] = useOnScreen<HTMLDivElement>()
  const [rule, setRule] = useState(0)
  const [frame, setFrame] = useState(0)
  const r = rules[rule], dwell = run.dwell[frame] || (run.done[frame] > 0 && rule === 2 ? cfg.holdSteps : 0)
  return (
    <section className="job plain" id="job">
      <div className="job-text">
        <h2>The job sounds easy. Try explaining it to seven joints.</h2>
        <div className="rules" role="group" aria-label="The rules of the job">
          {rules.map((x, k) => (
            <button key={x.title} aria-pressed={k === rule} onClick={() => setRule(k)}>
              <b>{x.title}</b><span>{x.text}</span>
            </button>
          ))}
        </div>
      </div>
      <div className="job-view" ref={ref}>
        <Canvas shadows="percentage" dpr={[1, 2]} frameloop={visible ? 'always' : 'never'} camera={{ position: rules[0].position, fov: 32, up: [0, 0, 1], near: 0.05 }} role="img" aria-label={`The robot showing the rule: ${r.title}`}>
          <Stage /><CameraTo position={r.position} target={r.target} />
          <Player run={run} colour={methods.SAC.colour} playing={!lessMotion()} still={lessMotion()} from={r.from} to={r.to} speed={r.speed} only={r.only} rest={1.5} onFrame={setFrame} />
        </Canvas>
        {rule > 0 && rule < 3 && (
          <div className="readout">
            {rule === 1 ? <span><b>{Math.round(run.errorMm[frame])} mm</b> from the point</span>
              : <><span><b>{(dwell * cfg.dt).toFixed(2)} s</b> held</span><span className="fill"><i style={{ width: `${(100 * dwell) / cfg.holdSteps}%` }} /></span></>}
          </div>
        )}
      </div>
    </section>
  )
}
