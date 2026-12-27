// The frozen SAC and TD3 networks, greedy action only. Mirrors frozenController.m.
import data from '../data/robot.json'
import saved from '../data/stages.json'
import { cfg } from './robot'

export type Agent = 'SAC' | 'TD3'
export type Network = { mean: number[]; scale: number[]; leak: number; weights: ArrayLike<number>[]; bias: ArrayLike<number>[] }
const networks = data.networks as unknown as Record<Agent, Network>

const floats = (s: string) => new Float32Array(Uint8Array.from(atob(s), c => c.charCodeAt(0)).buffer)
/** Practice moves behind each network saved along the way; the last one is the final agent. */
export const stagesOf = (agent: Agent) => saved.filter(s => s.controller === agent).map(s => s.step)
export function stageNetwork(agent: Agent, step: number): Network {
  const s = saved.find(x => x.controller === agent && x.step === step)!
  return { ...networks[agent], weights: s.weights.map(floats), bias: s.bias.map(floats) }
}

/** Joint increment in rad for one 20-value observation. */
export function act(agent: Agent | Network, obs: number[]): number[] {
  const net = typeof agent === 'string' ? networks[agent] : agent
  let x = obs.map((v, k) => (v - net.mean[k]) / net.scale[k])
  net.weights.forEach((w, layer) => {
    const width = x.length
    x = Array.from(net.bias[layer], (b, r) => {
      let sum = b
      for (let c = 0; c < width; c++) sum += w[r * width + c] * x[c]
      return layer === 2 ? Math.tanh(sum) : sum > 0 ? sum : net.leak * sum
    })
  })
  return x.map((v, k) => v * cfg.maxIncrement[k])
}
