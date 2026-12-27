// Pack Franka's Apache-2.0 Panda meshes (the ones the MATLAB app shows) into one small file.
// usage: node tools/build-mesh.mjs <folder with the .dae files>
import { readFileSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { DOMParser } from '@xmldom/xmldom'
import { MeshoptSimplifier } from 'meshoptimizer'
import { Matrix4, Vector3, Matrix3 } from 'three'
await MeshoptSimplifier.ready

const folder = process.argv[2]
const parts = [...Array(8).keys()].map(k => [`panda_link${k}`, `link${k}`])
parts.push(['panda_hand', 'hand'], ['panda_leftfinger', 'finger'], ['panda_rightfinger', 'finger'])
const b64 = a => Buffer.from(a.buffer, a.byteOffset, a.byteLength).toString('base64')
const tags = (node, name) => Array.from(node.getElementsByTagName(name))
const numbers = node => node.textContent.trim().split(/\s+/).map(Number)
const hex = c => '#' + c.slice(0, 3).map(v => Math.round(v * 255).toString(16).padStart(2, '0')).join('')

// These files hold plain triangle lists under one matrix per node, so a small reader is enough.
function read(file) {
  const doc = new DOMParser().parseFromString(readFileSync(join(folder, file + '.dae'), 'utf8'), 'text/xml')
  const byId = new Map()
  for (const name of ['source', 'vertices', 'geometry', 'material', 'effect'])
    for (const n of tags(doc, name)) byId.set('#' + n.getAttribute('id'), n)
  const colour = id => hex(numbers(tags(tags(byId.get(tags(byId.get(id), 'instance_effect')[0].getAttribute('url')), 'diffuse')[0], 'color')[0]))
  const groups = new Map()
  for (const node of tags(tags(doc, 'visual_scene')[0], 'node')) {
    if (tags(node, 'node').length) throw new Error('Nested nodes are not supported')
    const m = new Matrix4().set(...numbers(tags(node, 'matrix')[0])), nm = new Matrix3().getNormalMatrix(m)
    for (const inst of tags(node, 'instance_geometry')) {
      const bound = new Map(tags(inst, 'instance_material').map(i => [i.getAttribute('symbol'), i.getAttribute('target')]))
      for (const tri of tags(byId.get(inst.getAttribute('url')), 'triangles')) {
        const inputs = tags(tri, 'input'), stride = 1 + Math.max(...inputs.map(i => +i.getAttribute('offset')))
        const get = s => { const i = inputs.find(x => x.getAttribute('semantic') === s); return [byId.get(i.getAttribute('source')), +i.getAttribute('offset')] }
        let [ps, po] = get('VERTEX'); ps = byId.get(tags(ps, 'input')[0].getAttribute('source'))
        const [ns, no] = get('NORMAL')
        const P = numbers(tags(ps, 'float_array')[0]), N = numbers(tags(ns, 'float_array')[0]), p = numbers(tags(tri, 'p')[0])
        const key = colour(bound.get(tri.getAttribute('material')))
        const e = groups.get(key) ?? { p: [], n: [] }; groups.set(key, e)
        const v = new Vector3()
        for (let i = 0; i < p.length; i += stride) {
          v.fromArray(P, 3 * p[i + po]).applyMatrix4(m); e.p.push(v.x, v.y, v.z)
          v.fromArray(N, 3 * p[i + no]).applyMatrix3(nm).normalize(); e.n.push(v.x, v.y, v.z)
        }
      }
    }
  }
  return groups
}

const out = []; let before = 0, after = 0
for (const [body, file] of parts)
  for (const [colour, raw] of read(file)) {
    if (body === 'panda_rightfinger') // same half turn as appArm.m
      for (const a of [raw.p, raw.n]) for (let i = 0; i < a.length; i += 3) { a[i] = -a[i]; a[i + 1] = -a[i + 1] }
    // Weld identical corners, then simplify within 0.25 mm of the original surface.
    const seen = new Map(), P = [], N = [], idx = new Uint32Array(raw.p.length / 3)
    for (let i = 0; i < idx.length; i++) {
      const p = raw.p.slice(3 * i, 3 * i + 3).map(v => Math.round(v * 5e4)), n = raw.n.slice(3 * i, 3 * i + 3).map(v => Math.round(v * 127))
      const key = p.join() + '/' + n.join()
      if (!seen.has(key)) { seen.set(key, seen.size); P.push(...p); N.push(...n) }
      idx[i] = seen.get(key)
    }
    const [small] = MeshoptSimplifier.simplify(idx, Float32Array.from(P, v => v / 5e4), 3, 0, 0.00025, ['ErrorAbsolute', 'Permissive'])
    before += idx.length / 3; after += small.length / 3
    const map = new Map(), P2 = [], N2 = []
    const I = Uint16Array.from(small, v => { if (!map.has(v)) { map.set(v, map.size); P2.push(...P.slice(3 * v, 3 * v + 3)); N2.push(...N.slice(3 * v, 3 * v + 3)) } return map.get(v) })
    if (map.size > 65535 || P2.some(v => Math.abs(v) > 32767)) throw new Error('Part too large to pack')
    out.push({ body, colour, position: b64(Int16Array.from(P2)), normal: b64(Int8Array.from(N2)), index: b64(I) })
  }
writeFileSync('src/data/panda-mesh.json', JSON.stringify({ scale: 5e4, parts: out }))
console.log(`${before} triangles in, ${after} out, colours: ${[...new Set(out.map(o => o.colour))].join(' ')}`)
