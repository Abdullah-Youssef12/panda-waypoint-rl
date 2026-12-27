import { useEffect, useState } from 'react'

export type Page = { path: string; title: string; about?: string }
export const publicPages: Page[] = [
  { path: '', title: 'Home' },
  { path: 'learning', title: 'How it learned', about: 'Watch it improve, from the first tries to the final skill.' },
  { path: 'race', title: 'The race', about: 'Three controllers, one clock, 30 routes.' },
  { path: 'results', title: 'Results', about: 'Who finished, how close, how fast and how smoothly.' },
  { path: 'try', title: 'Try it yourself', about: 'Place your own points and let a trained controller find its way.' },
]
export const engineeringPages: Page[] = [
  { path: 'engineering', title: 'Overview' },
  { path: 'engineering/method', title: 'Method', about: 'The task, the network, the reward and the three controllers.' },
  { path: 'engineering/training', title: 'Training', about: 'Seven graphs over 300,000 practice moves for each agent.' },
  { path: 'engineering/replay', title: 'Replay', about: 'Any of 120 saved test runs, step by step, with its graphs.' },
  { path: 'engineering/compare', title: 'Compare', about: 'Two saved tests side by side, route by route.' },
  { path: 'engineering/settings', title: 'Settings', about: 'Every training setting, what it means and why it was chosen.' },
  { path: 'engineering/data', title: 'Data', about: 'The full tables, with sorting, filters and downloads.' },
]
export const allPages = [...publicPages, ...engineeringPages]
export const link = (path: string) => `#/${path}`
export const goTo = (path: string) => { location.hash = `/${path}` }

const read = () => { const p = location.hash.replace(/^#\/?/, '').split('?')[0].replace(/\/$/, ''); return allPages.some(x => x.path === p) ? p : '' }
/** The page named in the address, for example #/engineering/training. */
export function useRoute() {
  const [path, setPath] = useState(read)
  useEffect(() => {
    const change = () => { setPath(read()); scrollTo({ top: 0, behavior: 'instant' }) }
    addEventListener('hashchange', change)
    return () => removeEventListener('hashchange', change)
  }, [])
  return path
}
