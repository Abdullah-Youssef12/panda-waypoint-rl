import { useMemo } from 'react'
import { BufferAttribute, BufferGeometry, Group, Mesh, MeshStandardMaterial } from 'three'
import mesh from '../data/panda-mesh.json'
import { bodyIndex, linkTransforms } from '../sim/robot'

const bytes = (s: string) => Uint8Array.from(atob(s), c => c.charCodeAt(0)).buffer
let parts: { body: number; geometry: BufferGeometry; material: MeshStandardMaterial }[] | undefined
function load() {
  return (parts ??= mesh.parts.map(p => {
    const geometry = new BufferGeometry()
    geometry.setAttribute('position', new BufferAttribute(Float32Array.from(new Int16Array(bytes(p.position)), v => v / mesh.scale), 3))
    geometry.setAttribute('normal', new BufferAttribute(new Int8Array(bytes(p.normal)), 3, true))
    geometry.setIndex(new BufferAttribute(new Uint16Array(bytes(p.index)), 1))
    const dark = p.colour === '#404040'
    return {
      body: bodyIndex(p.body), geometry,
      material: new MeshStandardMaterial({ color: dark ? '#2b2e30' : p.colour, roughness: dark ? 0.55 : 0.32, metalness: dark ? 0.2 : 0.02 }),
    }
  }))
}

export type ArmHandle = { group: Group; pose: (q: ArrayLike<number>) => void }
/** The real Panda shapes, moved by the same link transforms MATLAB uses. */
export function useArm(): ArmHandle {
  return useMemo(() => {
    const group = new Group()
    const items = load().map(p => {
      const m = new Mesh(p.geometry, p.material)
      m.castShadow = m.receiveShadow = true
      m.matrixAutoUpdate = false
      m.frustumCulled = false
      group.add(m)
      return { m, body: p.body }
    })
    const pose = (q: ArrayLike<number>) => {
      const t = linkTransforms(q)
      for (const { m, body } of items) m.matrix.set(...(t[body] as Parameters<typeof m.matrix.set>))
      group.updateMatrixWorld(true)
    }
    return { group, pose }
  }, [])
}
