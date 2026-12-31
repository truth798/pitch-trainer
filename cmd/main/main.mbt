///|
fn main {
  println("Pitch Trainer - A4 practice (440 Hz)")
  let pcm : Array[Double] = []
  for i in 0..<512 {
    pcm.push(0.5 * @math.sin(2.0 * @math.PI * 440.0 * i.to_double() / 8000.0))
  }
  match @lib.detect_pitch(pcm, 8000) {
    Some(hz) => println("Detected test tone: \{hz} Hz")
    None => println("No pitch detected in test tone")
  }
  let frequencies : Array[Double] = [440.0, 445.0, 435.0, 0.0]
  for hz in frequencies {
    match @lib.cents_error(hz, 440.0) {
      Some(error) => println("\{hz} Hz: \{error} cents (\{@lib.feedback(error)})")
      None => println("Unvoiced frame")
    }
  }
  match @lib.evaluate(frequencies, 440.0) {
    Some(report) => {
      println("Voiced frames: \{report.voiced_frames}/\{report.total_frames}")
      println("Mean absolute error: \{report.mean_absolute_error} cents")
      println("Pitch spread: \{report.spread} cents")
      println("In-tune frames: \{report.in_tune_frames}")
    }
    None => println("No valid pitch")
  }
}
