import { useThree } from '@react-three/fiber'
import { useEffect, useMemo } from 'react'
import { CanvasTexture, Color, Group, Mesh, MeshBasicMaterial, PMREMGenerator, SphereGeometry, Sprite, SpriteMaterial, SRGBColorSpace } from 'three'
import { Line2 } from 'three/examples/jsm/lines/Line2.js'
import { LineGeometry } from 'three/examples/jsm/lines/LineGeometry.js'
import { LineMaterial } from 'three/examples/jsm/lines/LineMaterial.js'
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js'
import { cfg, type Vec3 } from '../sim/robot'

/** Lights, reflections and a floor that only shows the shadow. */
export function Stage({ dark = false }: { dark?: boolean }) {
  const { gl, scene } = useThree()
  useEffect(() => {
    const pm = new PMREMGenerator(gl)
    const env = pm.fromScene(new RoomEnvironment(), 0.04)
    scene.environment = env.texture
    scene.environmentIntensity = dark ? 0.35 : 0.46
    return () => { scene.environment = null; env.dispose(); pm.dispose() }
  }, [gl, scene, dark])
  return (
    <>
      <directionalLight position={[1.2, -1.4, 2.4]} intensity={dark ? 2.2 : 2} castShadow shadow-mapSize={[2048, 2048]} shadow-radius={6} shadow-normalBias={0.01}
        shadow-camera-left={-1} shadow-camera-right={1} shadow-camera-top={1} shadow-camera-bottom={-1} shadow-camera-far={5} />
      <directionalLight position={[-1.5, 1.2, 0.8]} intensity={dark ? 1.1 : 0.5} />
      <mesh receiveShadow><planeGeometry args={[6, 6]} /><shadowMaterial opacity={dark ? 0.45 : 0.16} /></mesh>
    </>
  )
}

function badge(text: string, fill: string, ink: string) {
  const c = document.createElement('canvas'); c.width = c.height = 96
  const g = c.getContext('2d')!
  g.beginPath(); g.arc(48, 48, 44, 0, 7); g.fillStyle = fill; g.fill()
  g.fillStyle = ink; g.font = '600 54px "Archivo Variable", sans-serif'; g.textAlign = 'center'; g.textBaseline = 'middle'
  g.fillText(text, 48, 52)
  const t = new CanvasTexture(c); t.colorSpace = SRGBColorSpace
  return t
}

export type Trail = { group: Group; show: (path: Vec3[], frames: number, targets: Vec3[], done: number, colour: string, only?: number) => void }
/** Targets with their 2 cm hold zones, and the line the hand has drawn so far. */
export function useTrail(dark = false, count = 4): Trail {
  const { size } = useThree()
  const handle = useMemo(() => {
    const group = new Group()
    const material = new LineMaterial({ linewidth: 3.5, color: 0xffffff })
    let line: Line2 | undefined, current: Vec3[] | undefined
    const zone = new SphereGeometry(cfg.positionTolerance, 32, 20)
    const idle = dark ? '#5c686e' : '#aab3b7'
    const spots = Array.from({ length: count }, (_, i) => i + 1).map(k => {
      const ball = new Mesh(zone, new MeshBasicMaterial({ transparent: true, opacity: 0.3, depthWrite: false }))
      const make = (fill: string, ink: string) => new SpriteMaterial({ map: badge(String(k), fill, ink), depthTest: false, sizeAttenuation: true })
      const waiting = make(dark ? '#263036' : '#ffffff', dark ? '#c3ccd0' : '#4a5358')
      const reached = new Map<string, SpriteMaterial>()
      const label = new Sprite(waiting)
      label.scale.setScalar(0.042); label.renderOrder = 5
      group.add(ball, label)
      return { ball, label, waiting, colourOf: (c: string) => reached.get(c) ?? reached.set(c, make(c, '#ffffff')).get(c)! }
    })
    const show: Trail['show'] = (path, frames, targets, done, colour, only) => {
      if (path !== current) {
        if (line) { group.remove(line); line.geometry.dispose() }
        const g = new LineGeometry(); g.setPositions(path.flat())
        line = new Line2(g, material); line.frustumCulled = false; group.add(line); current = path
      }
      line!.geometry.instanceCount = Math.max(0, frames)
      line!.visible = frames > 0
      material.color = new Color(colour)
      spots.forEach((s, k) => {
        s.ball.visible = k < targets.length && (only === undefined || k === only)
        s.label.visible = s.ball.visible && only === undefined
        if (k >= targets.length) return
        const p = targets[k]
        s.ball.position.set(...p); s.label.position.set(p[0], p[1], p[2] + 0.045)
        const m = s.ball.material as MeshBasicMaterial
        m.color.set(k <= done ? colour : idle); m.opacity = k === done ? 0.55 : 0.3
        s.label.material = k < done ? s.colourOf(colour) : s.waiting
      })
    }
    return { group, material, show }
  }, [dark, count])
  useEffect(() => { handle.material.resolution.set(size.width, size.height) }, [handle, size])
  return handle
}
