import { useMemo, useState } from 'react'
import { practice, save, scores, testTable, toCsv, toJson, type Cell, type Table } from '../records'
import { paired, success } from '../runs'

const fromRows = (rows: Record<string, Cell>[]): Table => ({ columns: Object.keys(rows[0]), rows: rows.map(r => Object.values(r)) })
const sets: { id: string; name: string; about: string; get: () => Table }[] = [
  { id: 'final-test', name: 'Final test, all runs', about: '30 sealed routes, three controllers, run once.', get: () => testTable('final') },
  { id: 'final-success', name: 'Final test, success', about: 'Finished routes with 95% Wilson intervals.', get: () => fromRows(success as Record<string, Cell>[]) },
  { id: 'final-paired', name: 'Final test, paired differences', about: 'Differences on the same route with 95% bootstrap intervals.', get: () => fromRows(paired as unknown as Record<string, Cell>[]) },
  { id: 'development-test', name: 'Development test, all runs', about: '10 routes used for rehearsal before the final test.', get: () => testTable('development') },
  { id: 'sac-training', name: 'SAC practice attempts', about: 'One row per attempt during training.', get: () => practice('SAC') },
  { id: 'td3-training', name: 'TD3 practice attempts', about: 'One row per attempt during training.', get: () => practice('TD3') },
  { id: 'sac-selection', name: 'SAC copies considered', about: 'The six candidates for the final agent, 50 routes each.', get: () => scores('SAC') },
  { id: 'td3-selection', name: 'TD3 copies considered', about: 'The six candidates for the final agent, 50 routes each.', get: () => scores('TD3') },
]
const size = 25
const show = (v: Cell) => (typeof v !== 'number' ? v : Number.isNaN(v) ? 'none' : Number.isInteger(v) ? String(v) : String(+v.toPrecision(5)))

export function Data() {
  const [set, setSet] = useState(0), [find, setFind] = useState(''), [group, setGroup] = useState(''), [page, setPage] = useState(0)
  const [sort, setSort] = useState<{ column: number; down: boolean } | null>(null)
  const table = useMemo(() => sets[set].get(), [set])
  // The most useful column to filter by: the controller, or how an attempt ended.
  const by = table.columns.indexOf(table.columns.includes('Controller') ? 'Controller' : 'Termination'), end = table.columns.indexOf('Termination'), use = [by, end].filter((v, k, a) => v >= 0 && a.indexOf(v) === k)
  const rows = useMemo(() => {
    const text = find.trim().toLowerCase(), [c, v] = group.split('|')
    const kept = table.rows.filter(r => (!group || String(r[+c]) === v) && (!text || r.some(x => String(x).toLowerCase().includes(text))))
    if (sort) kept.sort((p, q) => { const x = p[sort.column], y = q[sort.column], d = typeof x === 'number' && typeof y === 'number' ? x - y : String(x).localeCompare(String(y)); return sort.down ? -d : d })
    return kept
  }, [table, find, group, sort])
  const pages = Math.max(1, Math.ceil(rows.length / size)), at = Math.min(page, pages - 1)
  const out: Table = { columns: table.columns, rows }, part = rows.length < table.rows.length ? '-filtered' : ''
  return (
    <>
      <h1>Data</h1>
      <p className="lead">The numbers behind every graph, as saved by MATLAB. Click a column name to sort.</p>
      <div className="filters">
        <label>Table <select value={set} onChange={e => { setSet(+e.target.value); setFind(''); setGroup(''); setSort(null); setPage(0) }}>{sets.map((s, k) => <option key={s.id} value={k}>{s.name}</option>)}</select></label>
        {use.length > 0 && <label>Show <select value={group} onChange={e => { setGroup(e.target.value); setPage(0) }}><option value="">Everything</option>{use.flatMap(c => [...new Set(table.rows.map(r => String(r[c])))].sort().map(v => <option key={`${c}|${v}`} value={`${c}|${v}`}>{v.replaceAll('_', ' ')}</option>))}</select></label>}
        <label>Find <input type="search" value={find} onChange={e => { setFind(e.target.value); setPage(0) }} placeholder="for example, 301-024" /></label>
      </div>
      <p className="count" aria-live="polite"><b>{rows.length.toLocaleString('en')}</b> of {table.rows.length.toLocaleString('en')} rows. {sets[set].about}</p>
      <div className="scroll tall"><table className="data"><thead><tr>{table.columns.map((c, k) => <th key={c} aria-sort={sort?.column === k ? (sort.down ? 'descending' : 'ascending') : 'none'}><button onClick={() => { setSort({ column: k, down: sort?.column === k ? !sort.down : false }); setPage(0) }}>{c}{sort?.column === k ? (sort.down ? ' ↓' : ' ↑') : ''}</button></th>)}</tr></thead>
        <tbody>{rows.slice(at * size, (at + 1) * size).map((r, k) => <tr key={k}>{r.map((v, j) => <td key={j}>{show(v)}</td>)}</tr>)}</tbody></table></div>
      {!rows.length && <p>No row matches. Clear the search or choose "Everything".</p>}
      <div className="saves">
        <button onClick={() => setPage(at - 1)} disabled={at === 0}>Previous</button><span>Page {at + 1} of {pages}</span><button onClick={() => setPage(at + 1)} disabled={at === pages - 1}>Next</button>
        <button onClick={() => save(`${sets[set].id}${part}.csv`, toCsv(out))} disabled={!rows.length}>Download CSV</button><button onClick={() => save(`${sets[set].id}${part}.json`, toJson(out), 'application/json')} disabled={!rows.length}>Download JSON</button>
      </div>
      <p className="note">Downloads contain the rows shown by your filters, at full saved precision. The table rounds to five digits. For step-by-step records, use the download on the <a href="#/engineering/replay">Replay page</a>.</p>
    </>
  )
}
