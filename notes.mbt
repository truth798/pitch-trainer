///|
/// Convert a MIDI note number (0–127) to frequency with a caller-selected A4 tuning.
/// Return None for an invalid tuning or note number.
pub fn midi_to_hz(note : Int, a4_hz : Double) -> Double? {
  if note < 0 || note > 127 || a4_hz <= 0.0 || a4_hz.is_inf() || a4_hz.is_nan() {
    return None
  }
  let hz = a4_hz * @math.pow(2.0, (note - 69).to_double() / 12.0)
  if hz <= 0.0 || hz.is_inf() || hz.is_nan() {
    None
  } else {
    Some(hz)
  }
}

///|
/// Evaluate frequencies against a MIDI target rather than entering hertz.
pub fn evaluate_note(frequencies : Array[Double], note : Int, a4_hz : Double) -> PracticeReport? {
  match midi_to_hz(note, a4_hz) {
    Some(hz) => evaluate(frequencies, hz)
    None => None
  }
}
