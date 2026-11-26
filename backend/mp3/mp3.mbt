///|
/// Decode an MPEG-1/2/2.5 Layer III stream with `enanandesu/mp3`.
///
/// The underlying decoder already returns interleaved f32 samples at the
/// stream's original sample rate, so this adapter only has to translate the
/// error type.
pub fn decode(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  let audio = @mp3_lib.decode_all(bytes) catch {
    (error : @mp3_lib.Mp3Error) =>
      return Err(@mbaudio.AudioError::DecodeFailed(@debug.to_string(error)))
  }
  Ok(
    @mbaudio.AudioBuffer::new(audio.sample_rate, audio.channels, audio.samples),
  )
}
