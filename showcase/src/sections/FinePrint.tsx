import { cfg } from '../sim/robot'

export function FinePrint() {
  return (
    <section className="fine plain" id="fine-print">
      <h2>The fine print</h2>
      <dl>
        <div><dt>Simulation only</dt><dd>No physical robot was used. The simulation covers joint movement, joint limits and self-contact. It leaves out motor forces, loads, sensor errors, grippers holding parts, and obstacles.</dd></div>
        <div><dt>A fair test</dt><dd>All three controllers had the same start poses, targets, movement limit and {cfg.maxSteps * cfg.dt}-second limit. The 30 final routes stayed sealed until the controllers were frozen, and the test was run once.</dd></div>
        <div><dt>One training run each</dt><dd>SAC and TD3 were each trained once, with {cfg.budget.toLocaleString('en')} practice moves. The final SAC is a copy saved at 280,097 moves. Training again could give a better or worse result.</dd></div>
        <div><dt>What you are watching</dt><dd>The opening, the job, the race and the results replay the recorded final test. The learning section replays runs recorded in MATLAB from copies saved during training. Only "Try it yourself" calculates in your browser. It uses the same trained networks and gave the same outcome as MATLAB, step for step, on 20 check runs.</dd></div>
        <div><dt>Not a safety approval</dt><dd>Nothing here shows that a controller is safe to run near people or on a real machine.</dd></div>
        <div><dt>Credits</dt><dd>Robot shapes: Franka Robotics, <a href="https://github.com/frankarobotics/franka_ros">franka_ros</a>, Apache 2.0 licence, simplified for the web. This is an independent student project, not a Franka product. Fonts: Archivo and Instrument Sans.</dd></div>
      </dl>
    </section>
  )
}
