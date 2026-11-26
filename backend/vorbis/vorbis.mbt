///|
/// Interleave planar channels into the canonical frame layout.
fn interleave(planar : Array[Array[Float]], channels : Int32) -> Array[Float] {
  if channels <= 0 || planar.length() == 0 {
    return []
  }
  let frames = planar[0].length()
  let samples : Array[Float] = Array::make(frames * channels, 0.0)
  let mut channel = 0
  while channel < channels && channel < planar.length() {
    let source = planar[channel]
    let count = if source.length() < frames { source.length() } else { frames }
    let mut frame = 0
    while frame < count {
      samples[frame * channels + channel] = source[frame]
      frame = frame + 1
    }
    channel = channel + 1
  }
  samples
}

///|
/// Decode an Ogg Vorbis stream with `LL728/moonvorbis`.
pub fn decode(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  match @moonvorbis.decode_ogg(bytes) {
    Ok(stream) => {
      let channels = stream.channels()
      let planar = stream.pcm()
      if channels <= 0 || planar.length() < channels {
        return Err(
          @mbaudio.AudioError::InvalidData(
            "vorbis stream has inconsistent channel data",
          ),
        )
      }
      Ok(
        @mbaudio.AudioBuffer::new(
          stream.sample_rate(),
          channels,
          interleave(planar, channels),
        ),
      )
    }
    Err(message) => Err(@mbaudio.AudioError::DecodeFailed(message))
  }
}
