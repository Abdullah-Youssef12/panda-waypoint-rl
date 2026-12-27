import { useFrame, useThree } from '@react-three/fiber'
import { useEffect, useRef } from 'react'
import { PerspectiveCamera } from 'three'
import { frameAt, methods, order, poseAt, type Method, type Run } from '../runs'
import { useArm } from './Arm'
import { useTrail } from './Stage'

/** One robot, drawn once per method in its own part of the picture, always from the same camera. */
export function RaceView({ runs, time, angle }: { runs: Record<Method, Run>; time: { current: number }; angle: { current: number } }) {
  const arm = useArm(), trails = { SAC: useTrail(true), TD3: useTrail(true), IK: useTrail(true) }
  const camera = useRef(new PerspectiveCamera(30, 1, 0.1, 10))
  const { gl } = useThree()
  useEffect(() => { camera.current.up.set(0, 0, 1); return () => { gl.setScissorTest(false) } }, [gl])
  useFrame(({ scene, size }) => {
    const w = size.width / 3, h = size.height, c = camera.current
    const back = Math.max(1, 0.8 / (w / h)) * 1.62
    c.position.set(0.2 + back * Math.cos(angle.current), back * Math.sin(angle.current), 0.42 + 0.26 * back)
    c.lookAt(0.2, 0, 0.47); c.aspect = w / h; c.updateProjectionMatrix()
    gl.setScissorTest(true)
    order.forEach((m, i) => {
      const run = runs[m], f = frameAt(run, time.current)
      arm.pose(poseAt(run, time.current))
      for (const k of order) trails[k].group.visible = k === m
      trails[m].show(run.path, f, run.targets, run.done[f], methods[m].colour)
      gl.setViewport(i * w, 0, w, h); gl.setScissor(i * w, 0, w, h)
      gl.shadowMap.needsUpdate = true
      gl.render(scene, c)
    })
  }, 1)
  return <><primitive object={arm.group} />{order.map(m => <primitive key={m} object={trails[m].group} />)}</>
}
