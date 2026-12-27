import { training } from '../records'
import { cfg, lower, upper } from '../sim/robot'

const r = training.reward, c = training.curriculum, L = training.learner, cm = (v: number) => +(100 * v).toFixed(1)
const inputs: [string, string, string, string][] = [
  ['1 to 7', 'Joint angles', 'rad', 'Middle of the joint range, half the range'],
  ['8 to 10', 'Offset from the hand to the active point', 'm', `0, ${L.xyzScale}`],
  ['11', 'Number of the active point, 1 to 4', '', '2.5, 1.5'],
  ['12', 'Share of the hold completed', 'share', '0.5, 0.5'],
  ['13', `Time left, never shown below ${cfg.clockFloor}`, 'share', '0.5, 0.5'],
  ['14 to 20', 'Previous joint moves', 'rad', '0, 0.01'],
]
const rewards: [string, string, string][] = [
  [`+${r.progressPerMetre} × distance gained`, 'per metre', 'Moving closer to the active point. Moving away costs the same amount.'],
  [`+${r.hold}`, 'each step inside 2 cm', 'A small reason to stay inside the zone.'],
  [`+${r.waypoint}`, 'each point held', 'Makes a finished hold worth more than hovering nearby.'],
  [`+${r.success}`, 'full route', 'The real goal.'],
  [`−${r.stepCost}`, 'every step', 'A reason not to waste time.'],
  [`−${r.actionChange} × squared change`, 'every step', 'A preference for smooth joint moves.'],
  [`−${r.limit} × Σ max(0, 1 − d/${r.limitMargin})²`, 'every step', `Keeps joints away from their limits. d is the distance to the nearer limit in rad.`],
  [`−${r.timeout}`, 'out of time', `After ${cfg.maxSteps} steps, which is ${cfg.maxSteps * cfg.dt} seconds.`],
  [`−${r.failure}`, 'unsafe move', 'Replaces the whole step score. The move is refused and the attempt ends.'],
]
export function Method() {
  return (
    <>
      <h1>Method</h1>
      <p className="lead">One task, one set of rules and one safety check for all three controllers. Only the part that decides the next move is different.</p>
      <h2>One step, 20 times a second</h2>
      <ol className="loop">
        <li><b>Observe</b><span>20 values: joints, distance to the point, hold, time and the last move</span></li>
        <li className="swap"><b>Decide</b><span>SAC network, TD3 network or IK</span></li>
        <li><b>Limit</b><span>Each joint moves at most 0.01 rad</span></li>
        <li><b>Check</b><span>Refuse a move beyond a joint limit or into self-contact</span></li>
        <li><b>Move</b><span>Update the hand position, the hold and the score</span></li>
      </ol>
      <p className="note">Then the loop starts again, until four points are held, a move is refused or {cfg.maxSteps * cfg.dt} seconds pass.</p>

      <h2>The task</h2>
      <p className="lead">Hold four points in order. A point counts after {cfg.holdSteps} full steps in a row, half a second, with the hand within {cm(cfg.positionTolerance)} cm. The points lie in a box in front of the arm: {cm(cfg.workspaceMin[0])} to {cm(cfg.workspaceMax[0])} cm forward, up to {cm(cfg.workspaceMax[1])} cm to each side and {cm(cfg.workspaceMin[2])} to {cm(cfg.workspaceMax[2])} cm high.</p>
      <div className="duo">
        <div className="scroll"><h3>What a controller sees: 20 inputs</h3><table><thead><tr><th>Input</th><th>Meaning</th><th>Unit</th><th>Centre, scale</th></tr></thead><tbody>{inputs.map(i => <tr key={i[0]}>{i.map((v, k) => <td key={k}>{v}</td>)}</tr>)}</tbody></table><p className="note">The networks receive (value − centre) ÷ scale. The scaling is fixed and the same for both agents.</p></div>
        <div className="scroll"><h3>What it controls: 7 joint moves</h3><table><thead><tr><th>Joint</th><th>Lower limit, rad</th><th>Upper limit, rad</th><th>Largest move, rad</th></tr></thead><tbody>{lower.map((v, k) => <tr key={k}><td>{k + 1}</td><td>{v.toFixed(3).replace('-', '−')}</td><td>{upper[k].toFixed(3).replace('-', '−')}</td><td>{cfg.maxIncrement[k]}</td></tr>)}</tbody></table></div>
      </div>

      <h2>The reward</h2>
      <p className="lead">Both agents learned from the same score. It is the sum of these parts at every step.</p>
      <div className="scroll"><table><thead><tr><th>Score</th><th>When</th><th>Why</th></tr></thead><tbody>{rewards.map(x => <tr key={x[0]}><td><b>{x[0]}</b></td><td>{x[1]}</td><td>{x[2]}</td></tr>)}</tbody></table></div>

      <h2>The network</h2>
      <p className="lead">The part that chooses moves has the same shape in both agents. Its output passes through tanh, so no request can exceed the 0.01 rad limit.</p>
      <ol className="layers" aria-label="Network layers"><li><b>20</b>scaled inputs</li><li><b>128</b>neurons, leaky ReLU</li><li><b>128</b>neurons, leaky ReLU</li><li><b>7</b>joint moves, tanh</li></ol>

      <h2>Three controllers</h2>
      <div className="trio text">
        <div><h3>SAC, soft actor-critic</h3><p>Learns a range of good moves instead of one, and is rewarded for keeping some randomness while it practises. That weight was fixed at {training.sac.entropyWeight}. Two critic networks judge each move, and the lower judgement is used. In tests the randomness is off.</p></div>
        <div><h3>TD3, twin delayed DDPG</h3><p>Learns one move for each situation and explores by adding noise, which falls from {training.td3.noise} to {training.td3.noiseMin} of the largest move. It also has two critics. It updates its own moves once for every {training.td3.policyDelay} critic updates, to keep learning stable.</p></div>
        <div><h3>IK, inverse kinematics</h3><p>Nothing is learned. MATLAB's solver finds joint angles that put the hand on the point, and the arm moves there under the same 0.01 rad limit. It stops moving once it is within 5 mm, which sets how accurate it can be.</p></div>
      </div>

      <h2>Training in three stages</h2>
      <p className="lead">Each agent made {cfg.budget.toLocaleString('en')} moves. Every attempt ends at point 4. Early stages start close to the end, so the agents first learn to hold one point and then learn whole routes.</p>
      <div className="scroll"><table><thead><tr><th>Stage</th><th>Moves</th><th>Attempts start at</th><th>Distance between points</th><th>Practice routes</th></tr></thead><tbody>{c.steps.map((n, k) => <tr key={k}><td>{k + 1}</td><td>{n.toLocaleString('en')}</td><td>{c.starts[k].map((s, j) => (s ? `point ${j + 1}${s < 1 ? ` (${Math.round(100 * s)}%)` : ''}` : '')).filter(Boolean).join(', ')}</td><td>{cm(c.legs[k][0])} to {cm(c.legs[k][1])} cm</td><td>{c.routes[k].toLocaleString('en')}</td></tr>)}</tbody></table></div>

      <h2>How the comparison was kept fair</h2>
      <ul className="findings">
        <li><b>Same conditions for both agents.</b> Same reward, number of moves, practice routes, network shape and learning rate ({L.learnRate}).</li>
        <li><b>Separate routes for each purpose.</b> Practice, choosing the final copy, rehearsal and the final test used different routes.</li>
        <li><b>Frozen before the final test.</b> The controllers and shared code were fingerprinted, then the 30 sealed routes were run once.</li>
        <li><b>No help from IK.</b> The agents never saw IK moves or demonstrations.</li>
      </ul>
    </>
  )
}
