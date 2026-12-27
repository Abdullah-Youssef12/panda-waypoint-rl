import { useEffect, useMemo, useRef, useState, type KeyboardEvent, type PointerEvent, type ReactNode } from 'react'

/** Chart colours on a light page. IK is darker than in the 3D views, so thin marks stay readable. */
export const chartColour = { SAC: '#f2560d', TD3: '#3d7bf5', IK: '#6d7a81' }
export const jointColours = ['#257de0', '#f47230', '#00b894', '#f2a600', '#ee7fac', '#008a17', '#6a4ce2']

function useWidth() {
  const ref = useRef<HTMLDivElement>(null), [width, setWidth] = useState(0)
  useEffect(() => {
    const o = new ResizeObserver(([e]) => setWidth(Math.round(e.contentRect.width)))
    if (ref.current) o.observe(ref.current)
    return () => o.disconnect()
  }, [])
  return [ref, width] as const
}
export function ticks(low: number, high: number, count = 5) {
  const raw = (high - low) / count, power = 10 ** Math.floor(Math.log10(raw)), step = [1, 2, 2.5, 5, 10].map(m => m * power).find(s => s >= raw * 0.999)!
  const out: number[] = []
  for (let k = Math.ceil(low / step - 1e-9); k * step <= high + 1e-9 * step; k++) out.push(+(k * step).toPrecision(12))
  return out
}
export const plain = (v: number) => (Math.abs(v) >= 10000 ? `${+(v / 1000).toFixed(1)}k` : String(+v.toPrecision(4))).replace('-', '−')

export type Series = { name: string; colour: string; x: ArrayLike<number>; y: ArrayLike<number>; faint?: boolean }
const edge = { left: 58, right: 14, top: 14, bottom: 46 }
function nearest(x: ArrayLike<number>, v: number) {
  let a = 0, b = x.length - 1
  while (b - a > 1) { const m = (a + b) >> 1; if (x[m] < v) a = m; else b = m }
  return Math.abs(x[a] - v) <= Math.abs(x[b] - v) ? a : b
}

type LineProps = {
  series: Series[]; label: string; xLabel: string; yLabel: string; height?: number; min?: number; max?: number
  format?: (v: number) => string; formatX?: (v: number) => string
  bands?: { from: number; to: number; label: string }[]; limit?: { value: number; label: string }
  /** Vertical line at a chosen x, and what to do when the reader picks another. */
  at?: number; onPick?: (x: number) => void
}
/** Lines over one shared x axis. Point or use the arrow keys to read every series at one place. */
export function LineChart({ series, label, xLabel, yLabel, height = 330, min, max, format = plain, formatX = plain, bands, limit, at, onPick }: LineProps) {
  const [box, width] = useWidth(), [hover, setHover] = useState<number | null>(null)
  const pad = bands ? { ...edge, top: 26 } : edge
  const view = useMemo(() => {
    let x0 = Infinity, x1 = -Infinity, y0 = min ?? Infinity, y1 = max ?? -Infinity
    for (const s of series) for (let k = 0; k < s.x.length; k++) {
      x0 = Math.min(x0, s.x[k]); x1 = Math.max(x1, s.x[k])
      if (Number.isNaN(s.y[k])) continue
      if (min === undefined) y0 = Math.min(y0, s.y[k])
      if (max === undefined) y1 = Math.max(y1, s.y[k])
    }
    if (bands) { x0 = bands[0].from; x1 = bands[bands.length - 1].to }
    if (limit && max === undefined) y1 = Math.max(y1, limit.value * 1.1)
    if (y1 - y0 < 1e-12) { y0 -= 1; y1 += 1 }
    const room = max === undefined ? 0.04 * (y1 - y0) : 0
    return { x0, x1, y0: min ?? y0 - room, y1: y1 + room }
  }, [series, min, max, bands, limit])
  const w = Math.max(width - pad.left - pad.right, 10), h = height - pad.top - pad.bottom
  const X = (v: number) => pad.left + ((v - view.x0) / (view.x1 - view.x0 || 1)) * w, Y = (v: number) => pad.top + (1 - (v - view.y0) / (view.y1 - view.y0)) * h
  const paths = useMemo(() => series.map(s => {
    let d = '', pen = false
    for (let k = 0; k < s.x.length; k++) {
      if (Number.isNaN(s.y[k])) { pen = false; continue }
      d += `${pen ? 'L' : 'M'}${X(s.x[k]).toFixed(1)} ${Y(s.y[k]).toFixed(1)}`; pen = true
    }
    return d
  }), [series, view, w, h]) // eslint-disable-line
  const main = series.filter(s => !s.faint)
  const xOf = (e: PointerEvent) => view.x0 + Math.min(Math.max((e.clientX - box.current!.getBoundingClientRect().left - pad.left) / w, 0), 1) * (view.x1 - view.x0)
  const key = (e: KeyboardEvent) => {
    const d = { ArrowRight: 1, ArrowLeft: -1 }[e.key], now = hover ?? at ?? view.x0
    if (d) { e.preventDefault(); e.stopPropagation(); setHover(Math.min(Math.max(now + (d * (view.x1 - view.x0)) / 60, view.x0), view.x1)) }
    if (e.key === 'Enter' && hover !== null) onPick?.(hover)
  }
  const read = hover === null ? [] : main.map(s => { const k = nearest(s.x, hover); return { s, x: s.x[k], y: s.y[k] } })
  const snapped = read.length ? read.reduce((a, b) => (Math.abs(a.x - hover!) <= Math.abs(b.x - hover!) ? a : b)).x : 0
  return (
    <figure className="chart">
      <div className="chart-box" ref={box} style={{ height }}>
        {width > 0 && (
          <svg width={width} height={height} tabIndex={0} role="img" aria-label={`${label}. Use the left and right arrow keys to read values.`} className={onPick ? 'pickable' : ''}
            onPointerMove={e => setHover(xOf(e))} onPointerLeave={() => setHover(null)} onBlur={() => setHover(null)} onKeyDown={key} onClick={e => onPick?.(xOf(e as unknown as PointerEvent))}>
            {bands?.map((b, k) => <g key={b.label}><rect x={X(b.from)} y={pad.top} width={X(b.to) - X(b.from)} height={h} className={k % 2 ? 'band odd' : 'band'} /><text x={X(b.from) + 2} y={pad.top - 9} className="band-name">{X(b.to) - X(b.from) < 58 ? k + 1 : b.label}</text></g>)}
            {ticks(view.y0, view.y1).map(t => <g key={t}><line x1={pad.left} x2={pad.left + w} y1={Y(t)} y2={Y(t)} className="grid-line" /><text x={pad.left - 8} y={Y(t) + 4} textAnchor="end">{format(t)}</text></g>)}
            {ticks(view.x0, view.x1, Math.max(3, Math.floor(w / 95))).map(t => <text key={t} x={X(t)} y={pad.top + h + 18} textAnchor="middle">{formatX(t)}</text>)}
            <text x={pad.left + w / 2} y={height - 6} textAnchor="middle" className="axis-name">{xLabel}</text>
            {limit && <g><line x1={pad.left} x2={pad.left + w} y1={Y(limit.value)} y2={Y(limit.value)} className="limit" /><text x={pad.left + w - 4} y={Y(limit.value) - 6} textAnchor="end" className="band-name">{limit.label}</text></g>}
            {paths.map((d, k) => <path key={series[k].name + k} d={d} stroke={series[k].colour} className={series[k].faint ? 'line faint' : 'line'} />)}
            {at !== undefined && <line x1={X(at)} x2={X(at)} y1={pad.top} y2={pad.top + h} className="now" />}
            {hover !== null && <g><line x1={X(snapped)} x2={X(snapped)} y1={pad.top} y2={pad.top + h} className="cross" />{read.map(r => !Number.isNaN(r.y) && <circle key={r.s.name} cx={X(r.x)} cy={Y(r.y)} r="4.5" fill={r.s.colour} className="ring" />)}</g>}
          </svg>
        )}
        {hover !== null && <Tip x={X(snapped)} width={width} title={`${xLabel}: ${formatX === plain ? Math.round(snapped).toLocaleString('en') : formatX(snapped)}`} rows={read.map(r => ({ name: r.s.name, colour: r.s.colour, value: Number.isNaN(r.y) ? 'none' : format(r.y) }))} />}
      </div>
      <figcaption><span className="unit">{yLabel}</span><Legend items={main} /></figcaption>
    </figure>
  )
}

export function Legend({ items }: { items: { name: string; colour: string }[] }) {
  return items.length < 2 ? null : <span className="legend">{items.map(s => <span key={s.name}><i style={{ background: s.colour }} />{s.name}</span>)}</span>
}
function Tip({ x, width, title, rows }: { x: number; width: number; title: string; rows: { name: string; colour: string; value: string }[] }) {
  return <div className="tip" role="status" style={x > width / 2 ? { right: width - x + 12 } : { left: x + 12 }}><small>{title}</small>{rows.map(r => <div key={r.name}><i style={{ background: r.colour }} /><b>{r.value}</b> {r.name}</div>)}</div>
}

export type Pair = { name: string; a?: number; b?: number; aOk?: boolean; bOk?: boolean }
/** Two values per route. Joined only when both tests used the same routes. */
export function PairChart({ pairs, names, colours, joined, label, yLabel, format, height = 340 }: { pairs: Pair[]; names: [string, string]; colours: [string, string]; joined: boolean; label: string; yLabel: string; format: (v: number) => string; height?: number }) {
  const [box, width] = useWidth(), [hover, setHover] = useState<number | null>(null)
  const pad = edge, w = Math.max(width - pad.left - pad.right, 10), h = height - pad.top - pad.bottom
  const top = 1.06 * Math.max(...pairs.flatMap(p => [p.a ?? 0, p.b ?? 0])), X = (k: number) => pad.left + ((k + 0.5) / pairs.length) * w, Y = (v: number) => pad.top + (1 - v / top) * h
  const at = (e: PointerEvent) => Math.min(Math.max(Math.floor(((e.clientX - box.current!.getBoundingClientRect().left - pad.left) / w) * pairs.length), 0), pairs.length - 1)
  const diamond = (x: number, y: number) => `M${x} ${y - 7}L${x + 7} ${y}L${x} ${y + 7}L${x - 7} ${y}Z`
  return (
    <figure className="chart">
      <div className="chart-box" ref={box} style={{ height }}>
        {width > 0 && (
          <svg width={width} height={height} tabIndex={0} role="img" aria-label={`${label}. Use the left and right arrow keys to read each route.`} onPointerMove={e => setHover(at(e))} onPointerLeave={() => setHover(null)} onBlur={() => setHover(null)}
            onKeyDown={e => { const d = { ArrowRight: 1, ArrowLeft: -1 }[e.key]; if (d) { e.preventDefault(); e.stopPropagation(); setHover(Math.min(Math.max((hover ?? -d) + d, 0), pairs.length - 1)) } }}>
            {ticks(0, top).map(t => <g key={t}><line x1={pad.left} x2={pad.left + w} y1={Y(t)} y2={Y(t)} className="grid-line" /><text x={pad.left - 8} y={Y(t) + 4} textAnchor="end">{format(t)}</text></g>)}
            {hover !== null && <rect x={X(hover) - w / pairs.length / 2} y={pad.top} width={w / pairs.length} height={h} className="band odd" />}
            {pairs.map((p, k) => <g key={k}>
              {joined && p.a !== undefined && p.b !== undefined && <line x1={X(k)} x2={X(k)} y1={Y(p.a)} y2={Y(p.b)} className="join" />}
              {p.a !== undefined && <circle cx={X(k)} cy={Y(p.a)} r="5.5" fill={p.aOk ? colours[0] : '#fff'} stroke={p.aOk ? '#fff' : colours[0]} strokeWidth="2" />}
              {p.b !== undefined && <path d={diamond(X(k), Y(p.b))} fill={p.bOk ? colours[1] : '#fff'} stroke={p.bOk ? '#fff' : colours[1]} strokeWidth="2" />}
              {(w / pairs.length > 24 || k % 5 === 4 || k === 0) && <text x={X(k)} y={pad.top + h + 18} textAnchor="middle">{k + 1}</text>}
            </g>)}
            <text x={pad.left + w / 2} y={height - 6} textAnchor="middle" className="axis-name">Route in the test</text>
          </svg>
        )}
        {hover !== null && <Tip x={X(hover)} width={width} title={pairs[hover].name} rows={[0, 1].flatMap(i => { const v = i ? pairs[hover].b : pairs[hover].a, ok = i ? pairs[hover].bOk : pairs[hover].aOk; return v === undefined ? [] : [{ name: `${names[i]}${ok ? '' : ', not finished'}`, colour: colours[i], value: format(v) }] })} />}
      </div>
      <figcaption><span className="unit">{yLabel}</span><span className="legend"><span><svg width="14" height="14"><circle cx="7" cy="7" r="5.5" fill={colours[0]} /></svg>{names[0]}</span><span><svg width="16" height="16"><path d={diamond(8, 8)} fill={colours[1]} /></svg>{names[1]}</span></span></figcaption>
    </figure>
  )
}

export function Details({ title, children }: { title: string; children: ReactNode }) {
  const [open, setOpen] = useState(false)
  return <details className="more" open={open} onToggle={e => setOpen(e.currentTarget.open)}><summary>{title}</summary>{open && children}</details>
}
export function Choice<T extends string | number>({ label, options, value, onChange, names }: { label: string; options: readonly T[]; value: T; onChange: (v: T) => void; names?: (v: T) => string }) {
  return <div className="choice" role="group" aria-label={label}>{options.map(o => <button key={o} aria-pressed={o === value} onClick={() => onChange(o)}>{names ? names(o) : o}</button>)}</div>
}
