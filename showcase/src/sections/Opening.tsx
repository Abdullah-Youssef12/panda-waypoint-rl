import { OrbitControls } from '@react-three/drei'
import { Canvas } from '@react-three/fiber'
import { useState } from 'react'
import { finalRun, methods } from '../runs'
import { lessMotion, useOnScreen } from '../hooks'
import { Player } from '../scene/Player'
import { Stage } from '../scene/Stage'
import { cfg } from '../sim/robot'

const run = finalRun('SAC', '301-001')

export function Opening() {
  const [ref, visible] = useOnScreen<HTMLElement>()
  const [playing, setPlaying] = useState(!lessMotion())
  const [frame, setFrame] = useState(0)
  const done = run.done[frame]
  const status = done === 4 ? 'All 4 points reached' : run.dwell[frame] > 0 ? `Holding point ${done + 1}` : `Moving to point ${done + 1}`
  return (
    <section className="opening" id="top" ref={ref}>
      <div className="opening-text">
        <h1>A robot that taught itself to move.</h1>
        <p>Nobody programmed these movements. The arm made about 280,000 small practice moves in simulation, and learned from each result which moves bring it closer to its target.</p>
        <p>Then it was tested on 30 routes it had never seen. <strong>It finished all 30.</strong></p>
        <a className="button" href="#/learning">See how it learned</a>
      </div>
      <div className="opening-view">
        <Canvas shadows="percentage" dpr={[1, 2]} frameloop={visible ? 'always' : 'never'} camera={{ position: [1.42, -1.02, 0.86], fov: 32, up: [0, 0, 1] }}
          role="img" aria-label="3D Panda robot arm moving through four numbered points. Drag to rotate.">
          <Stage /><Player run={run} colour={methods.SAC.colour} playing={playing} rest={2} onFrame={setFrame} />
          <OrbitControls target={[0.16, 0, 0.425]} enableZoom={false} enablePan={false} maxPolarAngle={1.55} minPolarAngle={0.5} />
        </Canvas>
        <div className="readout">
          <button className="round" onClick={() => setPlaying(!playing)} aria-label={playing ? 'Pause the robot' : 'Play the robot'}>{playing ? '❚❚' : '►'}</button>
          <span><b>{status}</b>{done < 4 && <> {Math.round(run.errorMm[frame])} mm away</>}</span>
          <span className="clock">{(frame * cfg.dt).toFixed(1)} s</span>
        </div>
      </div>
    </section>
  )
}
