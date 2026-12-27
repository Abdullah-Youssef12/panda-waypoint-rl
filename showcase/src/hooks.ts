import { useEffect, useRef, useState } from 'react'

/** True while the element is on screen, so hidden 3D views stop drawing. */
export function useOnScreen<T extends HTMLElement>() {
  const ref = useRef<T>(null)
  const [visible, setVisible] = useState(false)
  useEffect(() => {
    const o = new IntersectionObserver(([e]) => setVisible(e.isIntersecting), { threshold: 0.05 })
    if (ref.current) o.observe(ref.current)
    return () => o.disconnect()
  }, [])
  return [ref, visible] as const
}
export const lessMotion = () => matchMedia('(prefers-reduced-motion: reduce)').matches
