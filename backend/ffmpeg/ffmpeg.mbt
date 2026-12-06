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
/// Convert FFmpeg-style interleaved integers to normalised f32 samples.
///
/// Both the FLAC and ALAC decoders align their output the way FFmpeg does:
/// 16-bit and narrower streams stay in the low half of an `Int32` (`S16`),
/// while wider streams are left-justified in 32 bits (`S32`). Dividing by
/// the matching full-scale magnitude maps either layout to `[-1.0, 1.0)`.
fn normalize_pcm(samples : Array[Int32], bits : Int32) -> Array[Float] {
  let scale = if bits <= 16 { 32768.0 } else { 2147483648.0 }
  let normalized : Array[Float] = Array::make(samples.length(), 0.0)
  let mut index = 0
  while index < samples.length() {
    normalized[index] = Float::from_double(samples[index].to_double() / scale)
    index = index + 1
  }
  normalized
}

///|
/// Whether the buffer is an Ogg stream whose first packet carries the RFC
/// 5334 FLAC mapping marker (`\x7fFLAC`).
///
/// `@mbaudio.sniff` reports `OggFlac` for this mapping, but the backend also
/// checks it before dispatching so callers that use the backend directly do
/// not depend on sniffing first.
fn is_ogg_flac(bytes : Bytes) -> Bool {
  if bytes.length() < 5 ||
    bytes[0] != b'O' ||
    bytes[1] != b'g' ||
    bytes[2] != b'g' ||
    bytes[3] != b'S' {
    return false
  }
  let limit = if bytes.length() < 256 { bytes.length() } else { 256 }
  let mut offset = 4
  while offset + 5 <= limit {
    if bytes[offset].to_int() == 0x7F &&
      bytes[offset + 1] == b'F' &&
      bytes[offset + 2] == b'L' &&
      bytes[offset + 3] == b'A' &&
      bytes[offset + 4] == b'C' {
      return true
    }
    offset = offset + 1
  }
  false
}

///|
/// Decode an Ogg FLAC stream.
///
/// The demuxer validates the Ogg mapping and assembles the equivalent native
/// `fLaC` image, which the FLAC decoder consumes directly.
fn decode_ogg_flac(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  let demux = match @libavformat.av_ogg_flac_open(bytes) {
    Ok(demux) => demux
    Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
  }
  let audio = match @libavcodec.ff_flac_decode(demux.stream) {
    Ok(audio) => audio
    Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
  }
  if audio.channels <= 0 ||
    audio.bits <= 0 ||
    audio.samples.length() < audio.channels.to_int() {
    return Err(
      @mbaudio.AudioError::InvalidData(
        "decoded FLAC audio has inconsistent channel data",
      ),
    )
  }
  Ok(
    @mbaudio.AudioBuffer::new(
      audio.sample_rate,
      audio.channels,
      normalize_pcm(audio.samples, audio.bits),
    ),
  )
}

///|
/// Decode the first ALAC stream of an MP4/MOV container.
///
/// `Ok(None)` means the container opened but has no ALAC audio stream, so the
/// caller falls back to the generic facade path. Only `Ok(Some(buffer))`
/// signals that this path handled the file.
fn try_decode_alac(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer?, @mbaudio.AudioError] {
  let media = @libavformat.MediaFile::open(bytes) catch {
    (_error : @libavformat.MediaError) => return Ok(None)
  }
  let streams = media.streams()
  let mut alac_stream : @libavformat.StreamInfo? = None
  let mut index = 0
  while index < streams.length() && alac_stream is None {
    let stream = streams[index]
    if stream.media_type == @libavformat.MediaType::Audio &&
      stream.codec_id == "alac" {
      alac_stream = Some(stream)
    }
    index = index + 1
  }
  let stream = match alac_stream {
    Some(stream) => stream
    None => return Ok(None)
  }
  let extradata = match stream.extradata {
    Some(extradata) => extradata
    None =>
      return Err(
        @mbaudio.AudioError::InvalidData("ALAC stream has no extradata"),
      )
  }
  let decoder = match @libavcodec.alac_decoder_new(extradata) {
    Ok(decoder) => decoder
    Err(message) => return Err(@mbaudio.AudioError::InvalidData(message))
  }
  let samples : Array[Int32] = []
  let mut bits = 0
  let mut channels = stream.channels
  let mut sample_rate = stream.sample_rate
  while true {
    let packet = media.next_packet() catch {
      (error : @libavformat.MediaError) =>
        return Err(
          @mbaudio.AudioError::DecodeFailed(
            @libavformat.MediaError::message(error),
          ),
        )
    }
    match packet {
      None => break
      Some(packet) => {
        if packet.stream_index != stream.index {
          continue
        }
        let frame = match decoder.decode_frame(packet.data) {
          Ok(frame) => frame
          Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
        }
        if bits == 0 {
          bits = frame.bits
        }
        if frame.channels > 0 {
          channels = frame.channels
        }
        if frame.sample_rate > 0 {
          sample_rate = frame.sample_rate
        }
        for sample in frame.samples {
          samples.push(sample)
        }
      }
    }
  }
  if bits <= 0 || channels <= 0 || samples.length() < channels.to_int() {
    return Err(
      @mbaudio.AudioError::InvalidData("ALAC stream produced no audio samples"),
    )
  }
  Ok(
    Some(
      @mbaudio.AudioBuffer::new(
        sample_rate,
        channels,
        normalize_pcm(samples, bits),
      ),
    ),
  )
}

///|
/// Decode a container: ALAC tracks take the dedicated path, everything else
/// goes through the generic FFmpeg facade (MP4/M4A, Matroska, Ogg, WAV).
fn decode_container(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  match try_decode_alac(bytes) {
    Ok(Some(audio)) => Ok(audio)
    Ok(None) => decode_container_generic(bytes)
    Err(error) => Err(error)
  }
}

///|
/// Decode an audio container through the generic FFmpeg facade.
fn decode_container_generic(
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
/// Container formats (MP4/M4A including ALAC, Matroska, Ogg, WAV) go through
/// the facade; Ogg Opus, Ogg FLAC and raw ADTS AAC take dedicated paths.
pub fn decode(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  if is_ogg_flac(bytes) {
    return decode_ogg_flac(bytes)
  }
  match @mbaudio.sniff(bytes) {
    Some(@mbaudio.AudioFormat::Aac) => decode_adts(bytes)
    Some(@mbaudio.AudioFormat::OggOpus) => decode_ogg_opus(bytes)
    _ => decode_container(bytes)
  }
}
