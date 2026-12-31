///|
test "MIDI A4, A3, middle C and alternate tuning" {
  match midi_to_hz(69, 440.0) {
    Some(hz) => assert_true((hz - 440.0).abs() < 0.001)
    None => assert_true(false)
  }
  match midi_to_hz(57, 440.0) {
    Some(hz) => assert_true((hz - 220.0).abs() < 0.001)
    None => assert_true(false)
  }
  match midi_to_hz(60, 440.0) {
    Some(hz) => assert_true((hz - 261.625565).abs() < 0.001)
    None => assert_true(false)
  }
  match midi_to_hz(69, 442.0) {
    Some(hz) => assert_true((hz - 442.0).abs() < 0.001)
    None => assert_true(false)
  }
}

///|
test "MIDI validation and evaluation" {
  assert_true(midi_to_hz(-1, 440.0) is None)
  assert_true(midi_to_hz(128, 440.0) is None)
  assert_true(midi_to_hz(69, 0.0) is None)
  assert_true(evaluate_note([440.0], -1, 440.0) is None)
  match evaluate_note([440.0, 440.0], 69, 440.0) {
    Some(report) => assert_eq(report.in_tune_frames, 2)
    None => assert_true(false)
  }
}
