import { OrbitControls } from '@react-three/drei'
import { Canvas, useFrame, useThree } from '@react-three/fiber'
import { useEffect, useRef, type ComponentRef } from 'react'
import type { PerspectiveCamera } from 'three'
import { useOnScreen } from '../hooks'
import { frameAt, poseAt, type Run } from '../runs'
import { useArm } from './Arm'
import { Stage, useTrail } from './Stage'

export const views = { '3D': [1.45, -1.25, 0.95], Top: [0.24, -0.002, 2.75], Front: [0.25, -2.35, 0.45], Side: [2.6, 0, 0.45] } satisfies Record<string, [number, number, number]>
export type View = keyof typeof views

function Robot({ run, time, colour }: { run: Run; time: { current: number }; colour: string }) {
  const arm = useArm(), trail = useTrail()
  useFrame(() => {
    const f = frameAt(run, time.current)
    arm.pose(poseAt(run, time.current)); trail.show(run.path, f, run.targets, run.done[f], colour)
  })
  return <><primitive object={arm.group} /><primitive object={trail.group} /></>
}
function Eye({ view }: { view: { name: View } }) {
  const { camera, size } = useThree(), controls = useRef<ComponentRef<typeof OrbitControls>>(null)
  useEffect(() => { camera.position.set(...views[view.name]); controls.current?.update() }, [view, camera])
  // A narrow window needs a wider view to keep the whole arm in the picture.
  useEffect(() => { const c = camera as PerspectiveCamera; c.fov = size.width < size.height ? 36 : 25; c.updateProjectionMatrix() }, [camera, size])
  return <OrbitControls ref={controls} target={[0.24, 0, 0.42]} enableZoom={false} enablePan={false} />
}
/** Runs the clock and shows the arm at it. Setting time.current moves the robot. */
function Tick({ time, playing, speed, end, onStep, onEnd }: { time: { current: number }; playing: boolean; speed: number; end: number; onStep: () => void; onEnd: () => void }) {
  useFrame((_, dt) => {
    if (!playing) return
    time.current = Math.min(time.current + Math.min(dt, 0.25) * speed, end)
    onStep()
    if (time.current >= end) onEnd()
  })
  return null
}
export function ReplayView(p: { run: Run; time: { current: number }; colour: string; view: { name: View }; playing: boolean; speed: number; onStep: () => void; onEnd: () => void }) {
  const [ref, visible] = useOnScreen<HTMLDivElement>()
  return (
    <div className="replay-view" ref={ref}>
      <Canvas shadows="percentage" dpr={[1, 2]} frameloop={visible ? 'always' : 'never'} camera={{ position: views['3D'], fov: 25, up: [0, 0, 1] }} role="img" aria-label="The robot at the chosen step. Drag to rotate.">
        <Stage /><Tick {...p} end={p.run.seconds} /><Robot run={p.run} time={p.time} colour={p.colour} /><Eye view={p.view} />
      </Canvas>
    </div>
  )
}
