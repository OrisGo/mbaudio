///|
/// Decode Ogg Opus through the multistream decoder rather than the generic
/// facade. The identification header owns the stream/channel mapping; the
/// final Ogg granule and pre-skip define the presentation sample interval.
fn decode_ogg_opus(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  let demux = match @libavformat.av_ogg_opus_open(bytes) {
    Ok(value) => value
    Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
  }
  let head = match @libavcodec.opus_parse_head(demux.extradata) {
    Ok(value) => value
    Err(message) => return Err(@mbaudio.AudioError::InvalidData(message))
  }
  let decoder = match @libavcodec.OpusDecoder::new(head) {
    Ok(value) => value
    Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
  }
  let samples : Array[Float] = []
  let mut position = 0L
  let mut end = -1L
  for packet in demux.packets {
    if packet.granule >= 0L {
      end = packet.granule
    }
  }
  if end >= 0L && end < head.pre_skip.to_int64() {
    return Err(
      @mbaudio.AudioError::InvalidData("Opus granule precedes pre-skip"),
    )
  }
  // Drain once after the last packet to release any SILK/resampler delay.
  for index in 0..<=demux.packets.length() {
    let data = if index < demux.packets.length() {
      Some(demux.packets[index].data)
    } else {
      None
    }
    let (pcm, count) = match decoder.decode_packet(data) {
      Ok(value) => value
      Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
    }
    if count < 0 || (count > 0 && pcm.length() != head.channels) {
      return Err(
        @mbaudio.AudioError::InvalidData("inconsistent Opus channel data"),
      )
    }
    for channel in pcm {
      if channel.length() < count {
        return Err(
          @mbaudio.AudioError::InvalidData("truncated Opus channel data"),
        )
      }
    }
    for frame in 0..<count {
      if position >= head.pre_skip.to_int64() && (end < 0L || position < end) {
        for channel in 0..<head.channels {
          samples.push(pcm[channel][frame])
        }
      }
      position += 1L
    }
  }
  if end >= 0L && position < end {
    return Err(
      @mbaudio.AudioError::InvalidData("Opus granule exceeds decoded audio"),
    )
  }
  Ok(@mbaudio.AudioBuffer::new(48000, head.channels, samples))
}
