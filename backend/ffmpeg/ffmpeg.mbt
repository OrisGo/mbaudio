///|
/// Interleave planar f64 channels into the canonical f32 frame layout.
fn interleave(planar : Array[Array[Double]], channels : Int32) -> Array[Float] {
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
      samples[frame * channels + channel] = Float::from_double(source[frame])
      frame = frame + 1
    }
    channel = channel + 1
  }
  samples
}

///|
/// Decode a container through the FFmpeg facade (MP4/M4A, Matroska, Ogg, WAV).
fn decode_container(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  let decoded = @libavformat.decode_audio_file(bytes) catch {
    (error : @libavformat.MediaError) =>
      return Err(
        @mbaudio.AudioError::DecodeFailed(
          @libavformat.MediaError::message(error),
        ),
      )
  }
  let channels = decoded.channels()
  let planar = decoded.samples()
  if channels <= 0 || planar.length() < channels {
    return Err(
      @mbaudio.AudioError::InvalidData(
        "decoded audio has inconsistent channel data",
      ),
    )
  }
  Ok(
    @mbaudio.AudioBuffer::new(
      decoded.sample_rate(),
      channels,
      interleave(planar, channels),
    ),
  )
}

///|
/// Decode a raw ADTS AAC stream.
///
/// `decode_audio_file` only wires the container demuxers, so raw `.aac`
/// goes through the ADTS splitter and the AAC-LC decoder directly.
fn decode_adts(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  let track = match @libavformat.av_adts_open(bytes) {
    Ok(track) => track
    Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
  }
  if track.channels <= 0 || track.frames.length() == 0 {
    return Err(
      @mbaudio.AudioError::InvalidData("ADTS stream has no audio frames"),
    )
  }
  let first_pos = track.frames[0].pos.to_int()
  let decoder_bytes = bytes
    .clamped_view(start=first_pos, end=bytes.length())
    .to_owned()
  let decoder = match
    @libavcodec.new_aac_decoder_from_adts(decoder_bytes, track.channels) {
    Ok(decoder) => decoder
    Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
  }
  let planar : Array[Array[Double]] = []
  for _ in 0..<track.channels {
    planar.push([])
  }
  for frame in track.frames {
    let pos = frame.pos.to_int()
    let header_end = pos + @libavcodec.av_aac_adts_header_size
    if header_end > bytes.length() {
      continue
    }
    let header_bytes = bytes.clamped_view(start=pos, end=header_end).to_owned()
    let header = match @libavcodec.ff_adts_header_parse_buf(header_bytes) {
      Ok(header) => header
      Err(_) => continue
    }
    let payload_start = header_end +
      (if header.crc_absent == 0 { 2 } else { 0 })
    let payload_end = pos + header.frame_length
    if payload_end > bytes.length() || payload_start > payload_end {
      continue
    }
    let payload = bytes
      .clamped_view(start=payload_start, end=payload_end)
      .to_owned()
    let pcm = match decoder.decode_frame(payload) {
      Ok(pcm) => pcm
      Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
    }
    for channel = 0
        channel < pcm.length() && channel < planar.length()
        channel = channel + 1 {
      for sample in pcm[channel].samples {
        planar[channel].push(sample)
      }
    }
  }
  Ok(
    @mbaudio.AudioBuffer::new(
      track.sample_rate,
      track.channels,
      interleave(planar, track.channels),
    ),
  )
}

///|
/// Decode the first audio stream of any container supported by the pure
/// MoonBit FFmpeg port.
///
/// Container formats (MP4/M4A, Matroska, Ogg, WAV) go through the facade;
/// raw ADTS AAC takes the dedicated decoder path above.
pub fn decode(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  match @mbaudio.sniff(bytes) {
    Some(@mbaudio.AudioFormat::Aac) => decode_adts(bytes)
    _ => decode_container(bytes)
  }
}
