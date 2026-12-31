///|
/// Decoded uncompressed mono PCM samples, normalized to [-1, 1).
pub(all) struct PcmWav {
  sample_rate : Int
  samples : Array[Double]
}

///|
fn read_u16_le(data : Bytes, offset : Int) -> Int {
  data[offset].to_int() + data[offset + 1].to_int() * 256
}

///|
fn read_u32_le(data : Bytes, offset : Int) -> Int64 {
  read_u16_le(data, offset).to_int64() +
  read_u16_le(data, offset + 2).to_int64() * 65536L
}

///|
fn has_tag(data : Bytes, offset : Int, tag : Bytes) -> Bool {
  if offset < 0 || offset > data.length() - tag.length() {
    return false
  }
  for i in 0..<tag.length() {
    if data[offset + i] != tag[i] {
      return false
    }
  }
  true
}

///|
/// Decode RIFF/WAVE mono, signed 16-bit little-endian PCM.
/// Unknown chunks are skipped, including required odd-byte padding.
/// Reject truncated, malformed, multichannel, compressed, or oversized input.
pub fn decode_pcm16_mono_wav(data : Bytes) -> PcmWav? {
  if data.length() < 12 || !has_tag(data, 0, b"RIFF") || !has_tag(data, 8, b"WAVE") {
    return None
  }
  let declared = read_u32_le(data, 4) + 8L
  if declared < 12L || declared > data.length().to_int64() {
    return None
  }
  let limit = declared.to_int()
  let mut position = 12
  let mut sample_rate = 0
  let mut payload_position = -1
  let mut payload_size = 0
  while position <= limit - 8 {
    let chunk_size = read_u32_le(data, position + 4)
    let start = position + 8
    if chunk_size > (limit - start).to_int64() {
      return None
    }
    let size = chunk_size.to_int()
    let padding = size % 2
    if size > limit - start - padding {
      return None
    }
    if has_tag(data, position, b"fmt ") {
      if sample_rate != 0 || size < 16 {
        return None
      }
      let encoding = read_u16_le(data, start)
      let channels = read_u16_le(data, start + 2)
      let rate = read_u32_le(data, start + 4)
      let byte_rate = read_u32_le(data, start + 8)
      let alignment = read_u16_le(data, start + 12)
      let bits = read_u16_le(data, start + 14)
      if encoding != 1 || channels != 1 || rate < 2000L || rate > 192000L || byte_rate != rate * 2L || alignment != 2 || bits != 16 {
        return None
      }
      sample_rate = rate.to_int()
    } else if has_tag(data, position, b"data") {
      if payload_position >= 0 || size % 2 != 0 || size == 0 || size > 20000000 {
        return None
      }
      payload_position = start
      payload_size = size
    }
    position = start + size + padding
  }
  if position != limit || sample_rate == 0 || payload_position < 0 {
    return None
  }
  let samples : Array[Double] = []
  for i in 0..<(payload_size / 2) {
    let raw = read_u16_le(data, payload_position + i * 2)
    let signed = if raw >= 32768 { raw - 65536 } else { raw }
    samples.push(signed.to_double() / 32768.0)
  }
  Some(PcmWav::{ sample_rate, samples })
}

///|
/// Analyze recording bytes directly without requiring the caller to decode WAV.
/// The caller supplies file bytes; the library does not access the filesystem.
pub fn evaluate_wav(data : Bytes, frame_size : Int, target : Double, tolerance : Double) -> PracticeReport? {
  match decode_pcm16_mono_wav(data) {
    Some(wav) => evaluate_pcm_with_tolerance(wav.samples, wav.sample_rate, frame_size, target, tolerance)
    None => None
  }
}
