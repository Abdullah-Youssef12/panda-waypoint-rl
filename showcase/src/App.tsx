import { useCallback, useEffect, useRef, useState, type ComponentType } from 'react'
import { Compare } from './pages/Compare'
import { Data } from './pages/Data'
import { Method } from './pages/Method'
import { Overview } from './pages/Overview'
import { Replay } from './pages/Replay'
import { Settings } from './pages/Settings'
import { Training } from './pages/Training'
import { allPages, engineeringPages, goTo, link, publicPages, useRoute } from './router'
import { Fit } from './sections/Fit'
import { FinePrint } from './sections/FinePrint'
import { Job } from './sections/Job'
import { Learning } from './sections/Learning'
import { Opening } from './sections/Opening'
import { Race } from './sections/Race'
import { Results } from './sections/Results'
import { TryIt } from './sections/TryIt'

function Home() {
  return <><Opening /><Job /><section className="next plain"><h2>Where to next?</h2><ul className="contents">{[...publicPages.slice(1), { ...engineeringPages[0], title: 'Engineering', about: 'Method, training graphs, replays, comparisons, settings and data.' }].map(p => <li key={p.path}><a href={link(p.path)}>{p.title}</a><span>{p.about}</span></li>)}</ul></section></>
}
const content: Record<string, ComponentType> = {
  '': Home, learning: Learning, race: Race, results: () => <><Results /><Fit /></>, try: TryIt,
  engineering: Overview, 'engineering/method': Method, 'engineering/training': Training, 'engineering/replay': Replay,
  'engineering/compare': Compare, 'engineering/settings': Settings, 'engineering/data': Data,
}
/** Presentation steps: name, content and the page to return to. */
type Scene = [string, ComponentType, string]
const decks: Record<'story' | 'engineering', Scene[]> = {
  story: [['Opening', Opening, ''], ['The job', Job, ''], ['How it learned', Learning, 'learning'], ['The race', Race, 'race'], ['Results', Results, 'results'], ['Which one fits', Fit, 'results'], ['Try it yourself', TryIt, 'try'], ['The fine print', FinePrint, 'engineering']],
  engineering: engineeringPages.map(p => [p.title, () => { const Page = content[p.path]; return <section className="tech"><Page /></section> }, p.path]),
}
type Show = { deck: keyof typeof decks; at: number }

export function App() {
  const path = useRoute(), technical = path.startsWith('engineering'), Page = content[path]
  const [show, setShow] = useState<Show | null>(null), [menu, setMenu] = useState(false)
  const main = useRef<HTMLElement>(null), first = useRef(true), menuBox = useRef<HTMLDivElement>(null)
  const steps = show && decks[show.deck]

  useEffect(() => {
    document.title = `${path ? `${technical && path !== 'engineering' ? 'Engineering: ' : ''}${path === 'engineering' ? 'Engineering' : allPages.find(p => p.path === path)!.title} | ` : ''}Panda Motion Lab`
    if (first.current) first.current = false
    else main.current?.focus({ preventScroll: true })
  }, [path, technical])

  const go = useCallback((d: number) => { setShow(s => s && { ...s, at: Math.min(Math.max(s.at + d, 0), decks[s.deck].length - 1) }); scrollTo({ top: 0, behavior: 'instant' }) }, [])
  const stop = useCallback(() => {
    if (!show) return
    const to = decks[show.deck][show.at][2]
    setShow(null)
    if (document.fullscreenElement) void document.exitFullscreen()
    goTo(to); scrollTo({ top: 0, behavior: 'instant' })
  }, [show])
  const start = (deck: Show['deck']) => {
    const at = decks[deck].findIndex(s => s[2] === path)
    setMenu(false); setShow({ deck, at: Math.max(at, 0) }); scrollTo({ top: 0, behavior: 'instant' })
    document.documentElement.requestFullscreen?.().catch(() => {}) // still works in the window if refused
  }
  useEffect(() => {
    if (!show) return
    const key = (e: KeyboardEvent) => {
      if (e.key === 'Escape') { stop(); return }
      if (e.defaultPrevented || e.target instanceof HTMLInputElement || e.target instanceof HTMLSelectElement) return // arrows belong to the control in use
      // Engineering pages are longer than a screen, so there Up and Down keep scrolling.
      const move = { ArrowRight: 1, PageDown: 1, ArrowLeft: -1, PageUp: -1, ...(show.deck === 'story' ? { ArrowDown: 1, ArrowUp: -1 } : {}) }[e.key]
      if (move) { e.preventDefault(); go(move) }
    }
    const left = () => { if (!document.fullscreenElement) stop() }
    addEventListener('keydown', key); document.addEventListener('fullscreenchange', left)
    return () => { removeEventListener('keydown', key); document.removeEventListener('fullscreenchange', left) }
  }, [show, go, stop])
  useEffect(() => {
    if (!menu) return
    const close = (e: Event) => { if (e instanceof KeyboardEvent ? e.key === 'Escape' : !menuBox.current?.contains(e.target as Node)) setMenu(false) }
    addEventListener('pointerdown', close); addEventListener('keydown', close)
    return () => { removeEventListener('pointerdown', close); removeEventListener('keydown', close) }
  }, [menu])

  if (show && steps) {
    const Scene = steps[show.at][1]
    return (
      <div className={`presenting ${show.deck}`}>
        <main><div className="scene" key={show.at}><Scene /></div></main>
        <div className="deck" role="group" aria-label="Presentation controls">
          <button onClick={() => go(-1)} disabled={show.at === 0} aria-label="Previous step">←</button>
          <span aria-live="polite">{steps[show.at][0]} <small>{show.at + 1} of {steps.length}</small></span>
          <button onClick={() => go(1)} disabled={show.at === steps.length - 1} aria-label="Next step">→</button>
          <button onClick={stop}>Exit</button>
        </div>
      </div>
    )
  }
  const here = (p: string) => (p === path || (p === 'engineering' && technical) ? 'page' : undefined)
  return (
    <div className={path === '' ? 'home' : ''}>
      <a className="skip" href={link(path)} onClick={e => { e.preventDefault(); main.current?.focus() }}>Skip to the content</a>
      <header className="bar">
        <a className="brand" href={link('')}>Panda Motion Lab</a>
        <span className="tag">Simulation study</span>
        <nav aria-label="Pages">{publicPages.slice(1).map(p => <a key={p.path} href={link(p.path)} aria-current={here(p.path)}>{p.title}</a>)}<a href={link('engineering')} aria-current={here('engineering')}>Engineering</a></nav>
        <div className="present-box" ref={menuBox}>
          <button className="present" aria-expanded={menu} onClick={() => setMenu(!menu)}>Present</button>
          {menu && <div className="present-menu"><button onClick={() => start('story')}><b>Present the story</b>8 steps for any audience</button><button onClick={() => start('engineering')}><b>Present engineering</b>7 steps with graphs and data</button></div>}
        </div>
      </header>
      {technical && <nav className="subnav" aria-label="Engineering pages">{engineeringPages.map(p => <a key={p.path} href={link(p.path)} aria-current={p.path === path ? 'page' : undefined}>{p.title}</a>)}</nav>}
      <main ref={main} tabIndex={-1}>{technical ? <section className="tech" key={path}><Page /></section> : <Page key={path} />}</main>
      <footer className="foot"><span>Simulation study. No physical robot was used.</span><a href={link('engineering')}>Limits and credits</a></footer>
    </div>
  )
}
