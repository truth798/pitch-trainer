///|
test "exact pitch and octave interval" {
  match cents_error(440.0, 440.0) {
    Some(value) => assert_true(value.abs() < 0.001)
    None => assert_true(false)
  }
  match cents_error(880.0, 440.0) {
    Some(value) => assert_true((value - 1200.0).abs() < 0.001)
    None => assert_true(false)
  }
}

///|
test "sharp and flat" {
  match cents_error(445.0, 440.0) {
    Some(value) => {
      assert_true((value - 19.56).abs() < 0.1)
      assert_eq(feedback(value), "sharp")
    }
    None => assert_true(false)
  }
  match cents_error(435.0, 440.0) {
    Some(value) => {
      assert_true((value + 19.79).abs() < 0.1)
      assert_eq(feedback(value), "flat")
    }
    None => assert_true(false)
  }
  assert_eq(feedback(10.0), "in tune")
  assert_eq(feedback(-10.0), "in tune")
}

///|
test "invalid input" {
  assert_true(cents_error(0.0, 440.0) is None)
  assert_true(cents_error(440.0, -1.0) is None)
  assert_true(evaluate([], 440.0) is None)
  assert_true(evaluate([0.0, -1.0], 440.0) is None)
  assert_true(evaluate([440.0], 0.0) is None)
}

///|
test "sustained note and unvoiced frame" {
  match evaluate([440.0, 0.0, 440.0, 440.0], 440.0) {
    Some(report) => {
      assert_eq(report.total_frames, 4)
      assert_eq(report.voiced_frames, 3)
      assert_eq(report.in_tune_frames, 3)
      assert_true(report.spread < 0.001)
      assert_true(report.mean_absolute_error < 0.001)
    }
    None => assert_true(false)
  }
}

///|
test "unstable and improved practice" {
  match (evaluate([420.0, 460.0], 440.0), evaluate([439.0, 441.0], 440.0)) {
    (Some(before), Some(after)) => {
      assert_true(before.spread > 100.0)
      assert_true(after.spread < 10.0)
      assert_true(improvement(before, after) > 50.0)
    }
    _ => assert_true(false)
  }
}

///|
fn sine(hz : Double, length : Int) -> Array[Double] {
  let samples : Array[Double] = []
  for i in 0..<length {
    samples.push(0.5 * @math.sin(2.0 * @math.PI * hz * i.to_double() / 8000.0))
  }
  samples
}

///|
test "sine reference A4" {
  match detect_pitch(sine(440.0, 512), 8000) {
    Some(value) => assert_true((value - 440.0).abs() < 2.0)
    None => assert_true(false)
  }
}

///|
test "lower reference tone and silence" {
  match detect_pitch(sine(220.0, 512), 8000) {
    Some(value) => assert_true((value - 220.0).abs() < 2.0)
    None => assert_true(false)
  }
  assert_true(detect_pitch(Array::make(512, 0.0), 8000) is None)
  assert_true(detect_pitch([0.0, 0.1], 8000) is None)
  assert_true(detect_pitch(sine(440.0, 512), 0) is None)
}

///|
test "evaluate PCM and count silence" {
  let samples = sine(440.0, 1024)
  for _ in 0..<512 {
    samples.push(0.0)
  }
  match evaluate_pcm(samples, 8000, 512, 440.0) {
    Some(report) => {
      assert_eq(report.total_frames, 3)
      assert_eq(report.voiced_frames, 2)
      assert_true(report.mean_absolute_error < 10.0)
    }
    None => assert_true(false)
  }
}

///|
test "reject suprarange tone instead of reporting subharmonic" {
  assert_true(detect_pitch(sine(1500.0, 512), 8000) is None)
  assert_true(detect_pitch(Array::make(512, 0.5), 8000) is None)
}

///|
test "reject non-normalized samples" {
  let samples = sine(440.0, 512)
  samples[0] = 2.0
  assert_true(detect_pitch(samples, 8000) is None)
}

///|
test "custom tolerance supports beginner and precise practice" {
  assert_eq(feedback_with_tolerance(19.0, 20.0), "in tune")
  assert_eq(feedback_with_tolerance(19.0, 10.0), "sharp")
  assert_eq(feedback_with_tolerance(-19.0, 10.0), "flat")
  assert_eq(feedback_with_tolerance(0.0, -1.0), "invalid")
  assert_true(evaluate_with_tolerance([440.0], 440.0, -1.0) is None)
  match (evaluate_with_tolerance([440.0, 445.0], 440.0, 10.0), evaluate_with_tolerance([440.0, 445.0], 440.0, 20.0)) {
    (Some(strict), Some(relaxed)) => {
      assert_eq(strict.in_tune_frames, 1)
      assert_eq(relaxed.in_tune_frames, 2)
      assert_true((strict.mean_absolute_error - relaxed.mean_absolute_error).abs() < 0.001)
    }
    _ => assert_true(false)
  }
}

///|
test "PCM custom tolerance" {
  match evaluate_pcm_with_tolerance(sine(445.0, 512), 8000, 512, 440.0, 30.0) {
    Some(report) => assert_eq(report.in_tune_frames, 1)
    None => assert_true(false)
  }
  assert_true(evaluate_pcm_with_tolerance(sine(440.0, 512), 8000, 512, 440.0, -1.0) is None)
}
