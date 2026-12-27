import { useState } from 'react'
import { Choice } from '../charts/Charts'
import { training } from '../records'

type Setting = { id: string; label: string; units: string; only: string; meaning: string; why: string; SAC: unknown; TD3: unknown; file: string; line: number; code: string }
const settings = training.settings as Setting[]
const show = (v: unknown): string => {
  if (typeof v === 'string') return 'Not used'
  if (Array.isArray(v)) return v.length > 1 && v.every(x => x === v[0]) ? `${v[0]} for each of ${v.length} joints` : v.join(', ')
  const n = v as number
  return n >= 1000 ? n.toLocaleString('en') : n < 1e-3 ? n.toExponential().replace('-', '−') : String(n)
}
const groups = ['All', 'Same for both', 'Only one agent', 'Reward'] as const
const groupOf = (s: Setting) => (s.only ? 'Only one agent' : s.id.startsWith('reward') ? 'Reward' : 'Same for both')

export function Settings() {
  const [group, setGroup] = useState<(typeof groups)[number]>('All'), [find, setFind] = useState('')
  const rows = settings.filter(s => (group === 'All' || groupOf(s) === group) && `${s.label} ${s.meaning} ${s.why}`.toLowerCase().includes(find.trim().toLowerCase()))
  const differ = settings.filter(s => s.only)
  return (
    <>
      <h1>Settings</h1>
      <p className="lead">The locked settings of both final agents. {settings.length - differ.length} of these {settings.length} are shared. The other {differ.length} belong to one method, because SAC and TD3 explore in different ways.</p>
      <div className="filters"><Choice label="Group" options={groups} value={group} onChange={setGroup} /><label>Find <input type="search" value={find} onChange={e => setFind(e.target.value)} placeholder="for example, batch" /></label></div>
      <div className="scroll"><table className="settings"><thead><tr><th>Setting</th><th>SAC</th><th>TD3</th><th>What it does and why</th><th>Where it is set</th></tr></thead><tbody>
        {rows.map(s => <tr key={s.id}><td><b>{s.label}</b><br /><small>{s.units}</small></td><td className={typeof s.SAC === 'string' ? 'off' : ''}>{show(s.SAC)}</td><td className={typeof s.TD3 === 'string' ? 'off' : ''}>{show(s.TD3)}</td><td>{s.meaning} {s.why}</td><td><code>{s.file.split('/').pop()}:{s.line}</code></td></tr>)}
      </tbody></table></div>
      {!rows.length && <p>No setting matches "{find}". Try a shorter word.</p>}
      <p className="note">To change a setting and train a new agent, use the MATLAB app: run <code>startup</code>, then <code>panda_app</code>, and open Configure.</p>
    </>
  )
}
