import { engineeringPages, link } from '../router'
import { compareTests, training } from '../records'
import { success } from '../runs'
import { cfg } from '../sim/robot'

export function Overview() {
  const a = compareTests({ test: 'final', method: 'SAC' }, { test: 'final', method: 'TD3' }), b = compareTests({ test: 'final', method: 'SAC' }, { test: 'final', method: 'IK' })
  return (
    <>
      <h1>The engineering behind it</h1>
      <p className="lead">A Franka Panda arm must hold four ordered points. Two reinforcement-learning agents, SAC and TD3, were trained on the same task and compared with an inverse-kinematics controller, IK, on 30 sealed routes.</p>
      <h2>Final test</h2>
      <div className="scroll"><table className="measures"><thead><tr><th>Measure</th><th>SAC</th><th>TD3</th><th>IK</th></tr></thead><tbody>
        {a.rows.map((r, k) => <tr key={r[0]}><td>{r[0]}</td><td>{r[1]}</td><td>{r[2]}</td><td>{b.rows[k][2]}</td></tr>)}
        <tr><td>Success, 95% Wilson interval</td>{success.map(s => <td key={s.Controller}>{s.WilsonLowPct.toFixed(1)} to {s.WilsonHighPct.toFixed(1)}%</td>)}</tr>
      </tbody></table></div>
      <ul className="findings">
        <li><b>IK was the most accurate and the fastest.</b> It is the right choice when the points are known and nothing is in the way.</li>
        <li><b>SAC finished every route and moved the most smoothly.</b> It was also closer to the points than TD3.</li>
        <li><b>TD3 missed one route in 30.</b> On its slow routes it kept drifting out of the 2 cm zone and had to start the hold again.</li>
        <li><b>Success alone does not separate them.</b> With 30 routes, 29 and 30 are too close to call (McNemar p = 1).</li>
      </ul>
      <h2>In this section</h2>
      <ul className="contents">{engineeringPages.slice(1).map(p => <li key={p.path}><a href={link(p.path)}>{p.title}</a><span>{p.about}</span></li>)}</ul>
      <h2>Limits of this study</h2>
      <dl className="limits">
        <div><dt>Simulation only</dt><dd>No physical robot was used. The simulation covers joint movement, joint limits and self-contact. It leaves out motor forces, loads, sensor errors, grippers holding parts, and obstacles.</dd></div>
        <div><dt>One training run each</dt><dd>SAC and TD3 were each trained once, with {cfg.budget.toLocaleString('en')} practice moves. Another run could be better or worse. The final SAC is a copy saved at 280,097 moves.</dd></div>
        <div><dt>Reward history</dt><dd>The reward weights came from earlier TD3 experiments, so the shared reward may favour TD3.</dd></div>
        <div><dt>A sealed final test</dt><dd>The 30 final routes stayed closed until all three controllers were frozen. The test was then run once.</dd></div>
        <div><dt>Not a safety approval</dt><dd>Nothing here shows that a controller is safe to run near people or on a real machine.</dd></div>
        <div><dt>What the page calculates</dt><dd>Everything replays saved MATLAB results, except "Try it yourself", which runs the trained networks in your browser. The browser copy gave the same outcome as MATLAB, step for step, on 32 check runs.</dd></div>
      </dl>
      <h2>What stays in MATLAB</h2>
      <p className="lead">Training new agents, testing other saved copies on new runs and exporting MATLAB files need the MATLAB app. Run <code>startup</code>, then <code>panda_app</code>.</p>
      <p className="note">Frozen code fingerprint: <code>{training.shared.slice(0, 16)}</code>. Robot shapes: Franka Robotics, <a href="https://github.com/frankarobotics/franka_ros">franka_ros</a>, Apache 2.0 licence, simplified for the web. This is an independent student project, not a Franka product. Fonts: Archivo and Instrument Sans.</p>
    </>
  )
}
