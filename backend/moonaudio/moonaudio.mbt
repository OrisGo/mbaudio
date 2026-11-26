///|
/// Decode WAV, AIFF/AIFC, Sun AU, or native FLAC bytes with
/// `Sakuraqwq1/moonaudio`.
///
/// The underlying decoder auto-detects among those four containers. Callers
/// normally reach this through `@mbaudio/all`, which has already sniffed the
/// input.
pub fn decode(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  let audio = @moonaudio_lib.decode(bytes) catch {
    (error : @moonaudio_audio.AudioError) =>
      return Err(
        @mbaudio.AudioError::DecodeFailed(
          @moonaudio_audio.AudioError::message(error),
        ),
      )
  }
  let samples = audio.data.map(fn(sample) { Float::from_double(sample) })
  Ok(@mbaudio.AudioBuffer::new(audio.sample_rate, audio.channels, samples))
}
