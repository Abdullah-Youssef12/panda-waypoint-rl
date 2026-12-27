export function Fit() {
  return (
    <section className="fit" id="fit">
      <h2>So which one belongs on your robot?</h2>
      <div className="fit-cols">
        <div><h3>For a job like this one, programmed control</h3>
          <p>Known points, open space, nothing to touch. IK was faster and more accurate on this test, and it needed no training. If you can write the job down as clear geometry, start here.</p></div>
        <div><h3>For smooth motion, learned control is a real option</h3>
          <p>SAC finished every route with the smoothest motion of the three, after about three hours of practice on a laptop. Between the two learners, SAC was the steadier choice in this test.</p></div>
        <div><h3>For jobs that are hard to write down, learning is worth testing</h3>
          <p>Learning needs a score, not instructions. That is its appeal for contact, soft parts or changing conditions. We did not test any of those here, so treat this as a reason to run a trial, not as a result.</p></div>
      </div>
    </section>
  )
}
