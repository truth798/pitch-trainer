///|
/// Summary of a sustained-note attempt. All deviations are in cents.
pub(all) struct PracticeReport {
  total_frames : Int
  voiced_frames : Int
  mean_error : Double
  mean_absolute_error : Double
  spread : Double
  in_tune_frames : Int
}

///|
/// Compute signed pitch error relative to the target. Reject invalid frequencies.
pub fn cents_error(actual : Double, target : Double) -> Double? {
  if actual <= 0.0 || target <= 0.0 || actual.is_nan() || target.is_nan() || actual.is_inf() || target.is_inf() {
    return None
  }
  Some(1200.0 * (@math.log2(actual) - @math.log2(target)))
}

///|
/// Classify pitch with a 10-cent inclusive tolerance.
pub fn feedback(error : Double) -> String {
  feedback_with_tolerance(error, 10.0)
}

///|
/// Classify pitch using a nonnegative, finite tolerance in cents.
pub fn feedback_with_tolerance(error : Double, tolerance : Double) -> String {
  if error.is_nan() || error.is_inf() || tolerance.is_nan() || tolerance.is_inf() || tolerance < 0.0 {
    "invalid"
  } else if error > tolerance {
    "sharp"
  } else if error < -tolerance {
    "flat"
  } else {
    "in tune"
  }
}

///|
/// Evaluate a sequence of estimated frequencies. Zero or invalid frames are unvoiced.
/// Return None when the target is invalid or no voiced frames remain.
pub fn evaluate(frequencies : Array[Double], target : Double) -> PracticeReport? {
  evaluate_with_tolerance(frequencies, target, 10.0)
}

///|
/// Evaluate frequency frames using the supplied inclusive tolerance in cents.
pub fn evaluate_with_tolerance(frequencies : Array[Double], target : Double, tolerance : Double) -> PracticeReport? {
  if tolerance < 0.0 || tolerance.is_nan() || tolerance.is_inf() {
    return None
  }
  let mut count = 0
  let mut in_tune = 0
  let mut sum = 0.0
  let mut abs_sum = 0.0
  let mut min_error = 0.0
  let mut max_error = 0.0
  for frequency in frequencies {
    match cents_error(frequency, target) {
      None => ()
      Some(error) => {
        if count == 0 || error < min_error {
          min_error = error
        }
        if count == 0 || error > max_error {
          max_error = error
        }
        count = count + 1
        sum = sum + error
        abs_sum = abs_sum + error.abs()
        if error.abs() <= tolerance {
          in_tune = in_tune + 1
        }
      }
    }
  }
  if count == 0 {
    return None
  }
  Some(PracticeReport::{
    total_frames: frequencies.length(),
    voiced_frames: count,
    mean_error: sum / count.to_double(),
    mean_absolute_error: abs_sum / count.to_double(),
    spread: max_error - min_error,
    in_tune_frames: in_tune,
  })
}

///|
/// Estimate the fundamental frequency of one monophonic PCM frame.
/// Search periods corresponding to approximately 60–1000 Hz.
/// The earliest strong normalized correlation peak avoids later multiples.
/// A low-energy or weakly periodic frame returns None.
pub fn detect_pitch(samples : Array[Double], sample_rate : Int) -> Double? {
  let n = samples.length()
  if sample_rate < 2000 || sample_rate > 192000 || n < 8 || n > 32768 {
    return None
  }
  let mut mean = 0.0
  for sample in samples {
    if sample.is_nan() || sample.is_inf() || sample.abs() > 1.0 {
      return None
    }
    mean = mean + sample
  }
  mean = mean / n.to_double()
  let centered : Array[Double] = []
  let mut energy = 0.0
  for sample in samples {
    let value = sample - mean
    centered.push(value)
    energy = energy + value * value
  }
  if energy / n.to_double() < 0.000001 {
    return None
  }
  // Search short periods as well to reject high-frequency tones instead of
  // mistakenly reporting a subharmonic that falls inside the vocal range.
  let min_lag = 2
  let max_allowed = sample_rate / 60
  let max_lag = if max_allowed < n / 2 { max_allowed } else { n / 2 }
  if max_lag <= min_lag + 1 {
    return None
  }
  let scores = Array::make(max_lag + 2, 0.0)
  for lag in (min_lag - 1)..<(max_lag + 2) {
    let mut dot = 0.0
    let mut norm = 0.0
    for i in 0..<(n - lag) {
      let a = centered[i]
      let b = centered[i + lag]
      dot = dot + a * b
      norm = norm + a * a + b * b
    }
    if norm > 0.0 {
      scores[lag] = 2.0 * dot / norm
    }
  }
  for lag in min_lag..<(max_lag + 1) {
    let left = scores[lag - 1]
    let center = scores[lag]
    let right = scores[lag + 1]
    if center >= 0.85 && center > left && center >= right {
      let curvature = left - 2.0 * center + right
      let offset = if curvature.abs() > 0.000000001 {
        0.5 * (left - right) / curvature
      } else {
        0.0
      }
      let frequency = sample_rate.to_double() / (lag.to_double() + offset)
      if frequency >= 60.0 && frequency <= 1000.0 {
        return Some(frequency)
      }
      return None
    }
  }
  None
}

///|
/// Analyze consecutive non-overlapping frames of normalized PCM samples.
/// A frame with no reliable pitch is counted as unvoiced.
pub fn evaluate_pcm(samples : Array[Double], sample_rate : Int, frame_size : Int, target : Double) -> PracticeReport? {
  evaluate_pcm_with_tolerance(samples, sample_rate, frame_size, target, 10.0)
}

///|
/// Evaluate PCM with a caller-supplied pitch tolerance in cents.
pub fn evaluate_pcm_with_tolerance(samples : Array[Double], sample_rate : Int, frame_size : Int, target : Double, tolerance : Double) -> PracticeReport? {
  if tolerance < 0.0 || tolerance.is_nan() || tolerance.is_inf() {
    return None
  }
  if frame_size < 8 || frame_size > 32768 || samples.length() < frame_size {
    return None
  }
  let frequencies : Array[Double] = []
  let mut start = 0
  while start <= samples.length() - frame_size {
    let frame : Array[Double] = []
    for i in start..<(start + frame_size) {
      frame.push(samples[i])
    }
    frequencies.push(match detect_pitch(frame, sample_rate) {
      Some(hz) => hz
      None => 0.0
    })
    start = start + frame_size
  }
  evaluate_with_tolerance(frequencies, target, tolerance)
}

///|
/// Compare two valid reports for the same target; positive means improvement
/// in mean absolute error. Frame coverage and spread remain separate metrics.
pub fn improvement(previous : PracticeReport, current : PracticeReport) -> Double {
  previous.mean_absolute_error - current.mean_absolute_error
}
