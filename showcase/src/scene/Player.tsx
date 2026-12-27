import { useFrame, useThree } from '@react-three/fiber'
import { useEffect, useRef } from 'react'
import { Vector3 } from 'three'
import { frameAt, poseAt, type Run } from '../runs'
import type { Vec3 } from '../sim/robot'
import { useArm } from './Arm'
import { useTrail } from './Stage'

type Props = {
  run: Run; colour: string; playing: boolean; from?: number; to?: number; speed?: number
  /** Seconds to rest at the end before repeating; leave out to stop there. */
  rest?: number; still?: boolean; spots?: number; /** Show one target only, without its number, for close-ups. */ only?: number; onFrame?: (frame: number) => void; onEnd?: () => void
}
/** The robot playing one run, with its targets and trail. Starts again whenever the run or window changes. */
export function Player({ run, colour, playing, from = 0, to = run.seconds, speed = 1, rest, still = false, spots, only, onFrame, onEnd }: Props) {
  const arm = useArm(), trail = useTrail(false, spots)
  const time = useRef(from), shown = useRef(-1), ended = useRef(false)
  useEffect(() => { time.current = still ? to : from; shown.current = -1; ended.current = false }, [run, from, to, still, only])
  useFrame((_, dt) => {
    if (playing) time.current += Math.min(dt, 0.25) * speed
    if (rest !== undefined && time.current > to + rest * speed) time.current = from
    if (rest === undefined && time.current >= to && !ended.current) { ended.current = true; onEnd?.() }
    const t = Math.min(time.current, to), f = frameAt(run, t)
    arm.pose(poseAt(run, t))
    if (f !== shown.current) { shown.current = f; trail.show(run.path, f, run.targets, run.done[f], colour, only); onFrame?.(f) }
  })
  return <><primitive object={arm.group} /><primitive object={trail.group} /></>
}

/** Glides the camera to a new view when it changes. */
export function CameraTo({ position, target }: { position: Vec3; target: Vec3 }) {
  const { camera } = useThree()
  const look = useRef(new Vector3(...target)), to = useRef(new Vector3())
  useFrame((_, dt) => {
    const k = 1 - Math.exp(-4 * Math.min(dt, 0.25))
    camera.position.lerp(to.current.set(...position), k)
    look.current.lerp(to.current.set(...target), k)
    camera.lookAt(look.current)
  })
  return null
}
