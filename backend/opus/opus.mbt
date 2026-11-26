///|
/// Decode an Ogg Opus stream with `LL728/moonopus`.
///
/// The current upstream decoder is CELT-only and mono: it rejects SILK,
/// hybrid, stereo, and multichannel streams. No fake channel expansion happens
/// here; the error from the backend is surfaced unchanged.
pub fn decode(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  let channels = match @moonopus.open_opus(bytes) {
    Ok(stream) => stream.channels()
    Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
  }
  let samples = match @moonopus.decode_opus_pcm(bytes) {
    Ok(samples) => samples
    Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
  }
  Ok(
    @mbaudio.AudioBuffer::new(
      48000,
      channels,
      samples.map(fn(sample) { Float::from_double(sample) }),
    ),
  )
}
