///|
/// Incremental MP3 decoder state.
///
/// `enanandesu/mp3` exposes a forward-only `Decoder`; `pending` holds decoded
/// samples that have not been handed to the caller yet, because a single MPEG
/// frame can be larger than `next(max_frames)`.
priv struct Mp3StreamState {
  decoder : @mp3_lib.Decoder
  mut pending : Array[Float]
  mut pending_offset : Int32
  mut channels : Int32
  mut sample_rate : Int32
  mut finished : Bool
}

///|
/// Incremental Ogg Vorbis decoder state.
///
/// `moonvorbis` keeps cumulative planar PCM inside `VorbisStream`. We retain
/// the unparsed tail of a page in `buffer`, track how many frames were already
/// emitted, and clamp emission to the latest granule position so encoder
/// padding from the final packet is never emitted before `finish` trims it.
priv struct VorbisStreamState {
  stream : @moonvorbis.VorbisStream
  mut buffer : Bytes
  mut extracted_frames : Int32
  mut granule : Int64
  mut ready : Bool
  mut finished : Bool
}

///|
/// Buffered compatibility state for formats without an incremental backend.
///
/// The whole compressed input is accumulated here and decoded in one shot by
/// `finish`. This is a compatibility fallback, not low-memory streaming.
priv struct BufferedStreamState {
  mut data : Array[Byte]
  mut decoder : @mbaudio.AudioDecoder?
}

///|
/// The active decoding strategy behind a [`StreamingDecoder`].
priv enum StreamBackend {
  Sniffing
  Mp3(Mp3StreamState)
  Vorbis(VorbisStreamState)
  Buffered(BufferedStreamState)
  Failed(@mbaudio.AudioError)
}

///|
/// A push-based, format-agnostic streaming decoder.
///
/// Push compressed bytes with [`StreamingDecoder::push`], pull interleaved f32
/// frames with [`StreamingDecoder::next`], then call
/// [`StreamingDecoder::finish`] after the last byte. `next` returns `None`
/// only once the stream has finished and every frame has been consumed; an
/// empty `Some([])` while `is_done()` is false means more input is needed (or,
/// for the buffered fallback, that `finish` has not been called yet).
///
/// MP3 and Ogg Vorbis are decoded incrementally. WAV, AIFF, AU, FLAC, and Ogg
/// Opus use a compatibility fallback that buffers all input and decodes it on
/// `finish`, so `next` produces no audio for those formats until then. Ogg FLAC
/// needs the optional FFmpeg backend and reports `UnsupportedFormat` here.
///
/// Errors are sticky: after a malformed or truncated stream is reported, every
/// further call returns the same error.
pub struct StreamingDecoder {
  priv mut format : @mbaudio.AudioFormat?
  priv mut backend : StreamBackend
  priv mut sniff_buffer : Bytes
  priv mut info : @mbaudio.AudioInfo?
  priv mut finished : Bool
  priv mut done : Bool
}

///|
/// Create a streaming decoder.
///
/// When `format` is `None`, the format is sniffed from the pushed bytes; the
/// decoder waits until it has enough leading bytes to decide. When `format` is
/// supplied, the matching backend is selected immediately and
/// `push`/`finish`/`next` report `UnsupportedFormat` for AAC, MP4, and Ogg
/// FLAC, which need the optional FFmpeg backend.
///
/// The reference arguments are the same as [`decode_as`]: WAV, AIFF, AU, FLAC,
/// and Ogg Opus are buffered until `finish`.
pub fn streaming_decoder(format : @mbaudio.AudioFormat?) -> StreamingDecoder {
  let decoder : StreamingDecoder = {
    format,
    backend: StreamBackend::Sniffing,
    sniff_buffer: b"",
    info: None,
    finished: false,
    done: false,
  }
  match format {
    Some(value) => {
      // `configure` records failures in the backend; the constructor itself
      // cannot fail, so callers see the typed error from push/finish/next.
      let _ = decoder.configure(value, b"")
    }
    None => ()
  }
  decoder
}

///|
/// Sniff the buffered prefix, deciding whether more bytes are required.
///
/// All non-Ogg formats are distinguishable from their first 12 bytes. Ogg
/// needs `vorbis`, `OpusHead`, or the FLAC mapping marker within its first
/// 256 bytes to disambiguate.
fn sniff_is_conclusive(bytes : Bytes) -> Bool {
  if bytes.length() < 12 {
    false
  } else if bytes.length() >= 4 &&
    bytes[0] == b'O' &&
    bytes[1] == b'g' &&
    bytes[2] == b'g' &&
    bytes[3] == b'S' {
    bytes.length() >= 256
  } else {
    true
  }
}

///|
/// Smaller of two `Int32` values.
fn min_i32(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// Select and initialize the backend for a concrete format.
fn StreamingDecoder::configure(
  self : StreamingDecoder,
  format : @mbaudio.AudioFormat,
  initial : Bytes,
) -> Result[Unit, @mbaudio.AudioError] {
  self.format = Some(format)
  self.sniff_buffer = b""
  match format {
    @mbaudio.AudioFormat::Wav
    | @mbaudio.AudioFormat::Aiff
    | @mbaudio.AudioFormat::Au
    | @mbaudio.AudioFormat::Flac
    | @mbaudio.AudioFormat::OggOpus => {
      self.backend = StreamBackend::Buffered({
        data: initial.to_array(),
        decoder: None,
      })
      Ok(())
    }
    @mbaudio.AudioFormat::Mp3 =>
      match make_mp3_state() {
        Ok(state) => {
          self.backend = StreamBackend::Mp3(state)
          match mp3_push(state, initial) {
            Ok(_) => Ok(())
            Err(error) => {
              self.backend = StreamBackend::Failed(error)
              Err(error)
            }
          }
        }
        Err(error) => {
          self.backend = StreamBackend::Failed(error)
          Err(error)
        }
      }
    @mbaudio.AudioFormat::OggVorbis => {
      let state : VorbisStreamState = {
        stream: @moonvorbis.VorbisStream::new(),
        buffer: b"",
        extracted_frames: 0,
        granule: -1L,
        ready: false,
        finished: false,
      }
      self.backend = StreamBackend::Vorbis(state)
      match vorbis_push(state, initial) {
        Ok(_) => {
          self.update_vorbis_info(state)
          Ok(())
        }
        Err(error) => {
          self.backend = StreamBackend::Failed(error)
          Err(error)
        }
      }
    }
    @mbaudio.AudioFormat::Aac
    | @mbaudio.AudioFormat::Mp4
    | @mbaudio.AudioFormat::OggFlac => {
      let error = @mbaudio.AudioError::UnsupportedFormat(format)
      self.backend = StreamBackend::Failed(error)
      Err(error)
    }
  }
}

///|
/// Append bytes while the format is still unknown.
fn StreamingDecoder::push_sniffing(
  self : StreamingDecoder,
  bytes : Bytes,
) -> Result[Unit, @mbaudio.AudioError] {
  self.sniff_buffer = self.sniff_buffer + bytes
  match @mbaudio.sniff(self.sniff_buffer) {
    Some(format) => self.configure(format, self.sniff_buffer)
    None =>
      if sniff_is_conclusive(self.sniff_buffer) {
        let error = @mbaudio.AudioError::UnknownFormat
        self.backend = StreamBackend::Failed(error)
        Err(error)
      } else {
        Ok(())
      }
  }
}

///|
/// Push a chunk of compressed bytes.
///
/// The decoder consumes the whole chunk unless it reports an error. Pushing
/// after `finish` or after a terminal error returns a typed error.
pub fn StreamingDecoder::push(
  self : StreamingDecoder,
  bytes : Bytes,
) -> Result[Unit, @mbaudio.AudioError] {
  match self.backend {
    StreamBackend::Failed(error) => Err(error)
    _ => {
      if self.finished {
        return Err(@mbaudio.AudioError::InvalidData("cannot push after finish"))
      }
      if self.done {
        return Err(
          @mbaudio.AudioError::InvalidData("cannot push after the stream ended"),
        )
      }
      match self.backend {
        StreamBackend::Sniffing => self.push_sniffing(bytes)
        StreamBackend::Mp3(state) =>
          match mp3_push(state, bytes) {
            Ok(_) => {
              self.update_mp3_info(state)
              Ok(())
            }
            Err(error) => {
              self.backend = StreamBackend::Failed(error)
              Err(error)
            }
          }
        StreamBackend::Vorbis(state) =>
          match vorbis_push(state, bytes) {
            Ok(_) => {
              self.update_vorbis_info(state)
              Ok(())
            }
            Err(error) => {
              self.backend = StreamBackend::Failed(error)
              Err(error)
            }
          }
        StreamBackend::Buffered(state) => {
          for byte in bytes {
            state.data.push(byte)
          }
          Ok(())
        }
        StreamBackend::Failed(error) => Err(error)
      }
    }
  }
}

///|
/// Pull at most `max_frames` frames of interleaved f32 samples.
///
/// `None` means the stream is finished and fully drained. `Some([])` means no
/// frames are currently available: feed more bytes, or call `finish` for the
/// buffered fallback formats. `max_frames <= 0` returns `Some([])` without
/// consuming data. Backend failures are reported as typed errors and become
/// sticky.
pub fn StreamingDecoder::next(
  self : StreamingDecoder,
  max_frames : Int32,
) -> Result[Array[Float]?, @mbaudio.AudioError] {
  match self.backend {
    StreamBackend::Failed(error) => return Err(error)
    _ => ()
  }
  if self.done {
    return Ok(None)
  }
  if max_frames <= 0 {
    return Ok(Some([]))
  }
  match self.backend {
    StreamBackend::Sniffing => Ok(Some([]))
    StreamBackend::Mp3(state) => {
      self.update_mp3_info(state)
      match mp3_next(state, max_frames) {
        Ok(None) => {
          self.done = true
          Ok(None)
        }
        Ok(Some(samples)) => Ok(Some(samples))
        Err(error) => {
          self.backend = StreamBackend::Failed(error)
          Err(error)
        }
      }
    }
    StreamBackend::Vorbis(state) => {
      self.update_vorbis_info(state)
      match vorbis_next(state, max_frames) {
        Ok(None) => {
          self.done = true
          Ok(None)
        }
        Ok(Some(samples)) => Ok(Some(samples))
        Err(error) => {
          self.backend = StreamBackend::Failed(error)
          Err(error)
        }
      }
    }
    StreamBackend::Buffered(state) =>
      match state.decoder {
        None => Ok(Some([]))
        Some(decoder) =>
          if decoder.is_done() {
            self.done = true
            Ok(None)
          } else {
            match decoder.next(max_frames) {
              Some(samples) => Ok(Some(samples))
              None => {
                self.done = true
                Ok(None)
              }
            }
          }
      }
    StreamBackend::Failed(error) => Err(error)
  }
}

///|
/// Signal that no more bytes will be pushed.
///
/// For buffered formats this decodes the accumulated input immediately and
/// reports truncation or malformed-data errors here. For incremental formats
/// it confirms end-of-input; decode errors for a truncated tail can then
/// surface from `next`. Calling `finish` more than once is harmless.
pub fn StreamingDecoder::finish(
  self : StreamingDecoder,
) -> Result[Unit, @mbaudio.AudioError] {
  match self.backend {
    StreamBackend::Failed(error) => Err(error)
    _ => {
      if self.finished {
        return Ok(())
      }
      let result = match self.backend {
        StreamBackend::Sniffing => {
          let error = @mbaudio.AudioError::UnknownFormat
          Err(error)
        }
        StreamBackend::Mp3(state) =>
          match mp3_finish(state) {
            Ok(_) => Ok(())
            Err(error) => Err(error)
          }
        StreamBackend::Vorbis(state) =>
          match vorbis_finish(state) {
            Ok(_) => Ok(())
            Err(error) => Err(error)
          }
        StreamBackend::Buffered(state) =>
          match self.format {
            Some(format) => self.buffered_finish(state, format)
            None => Err(@mbaudio.AudioError::UnknownFormat)
          }
        StreamBackend::Failed(error) => Err(error)
      }
      match result {
        Ok(_) => {
          self.finished = true
          Ok(())
        }
        Err(error) => {
          self.backend = StreamBackend::Failed(error)
          Err(error)
        }
      }
    }
  }
}

///|
/// The resolved format, or `None` while sniffing is still undecided.
pub fn StreamingDecoder::format(
  self : StreamingDecoder,
) -> @mbaudio.AudioFormat? {
  self.format
}

///|
/// Stream information, or `None` until the format headers are known.
///
/// `frames` and `duration_seconds` are `0` for truly streamed formats, whose
/// total length is unknown until the end. Buffered fallback formats report the
/// exact values once `finish` has decoded them.
pub fn StreamingDecoder::info(self : StreamingDecoder) -> @mbaudio.AudioInfo? {
  self.info
}

///|
/// Whether `next` has returned `None` because the stream ended.
pub fn StreamingDecoder::is_done(self : StreamingDecoder) -> Bool {
  self.done
}

///|
/// Refresh `info` from decoded MP3 frame headers.
fn StreamingDecoder::update_mp3_info(
  self : StreamingDecoder,
  state : Mp3StreamState,
) -> Unit {
  if self.info is None && state.channels > 0 && state.sample_rate > 0 {
    self.info = Some(
      @mbaudio.AudioInfo::from_buffer(
        Some(@mbaudio.AudioFormat::Mp3),
        @mbaudio.AudioBuffer::new(state.sample_rate, state.channels, []),
      ),
    )
  }
}

///|
/// Refresh `info` once the Vorbis identification header has been parsed.
fn StreamingDecoder::update_vorbis_info(
  self : StreamingDecoder,
  state : VorbisStreamState,
) -> Unit {
  if self.info is None && state.ready {
    let channels = state.stream.channels()
    let sample_rate = state.stream.sample_rate()
    if channels > 0 && sample_rate > 0 {
      self.info = Some(
        @mbaudio.AudioInfo::from_buffer(
          Some(@mbaudio.AudioFormat::OggVorbis),
          @mbaudio.AudioBuffer::new(sample_rate, channels, []),
        ),
      )
    }
  }
}

///|
/// Translate an `enanandesu/mp3` failure into the shared error type.
fn mp3_error(error : @mp3_lib.Mp3Error) -> @mbaudio.AudioError {
  match error {
    @mp3_lib.Mp3Error::DecodeFailure(_, _)
    | @mp3_lib.Mp3Error::FailedDecoder
    | @mp3_lib.Mp3Error::OutputLimit
    | @mp3_lib.Mp3Error::InputFinished =>
      @mbaudio.AudioError::DecodeFailed(repr(error))
    _ => @mbaudio.AudioError::InvalidData(repr(error))
  }
}

///|
/// Construct the incremental MP3 decoder.
fn make_mp3_state() -> Result[Mp3StreamState, @mbaudio.AudioError] {
  let decoder = @mp3_lib.Decoder::new() catch {
    (error : @mp3_lib.Mp3Error) => return Err(mp3_error(error))
  }
  Ok({
    decoder,
    pending: [],
    pending_offset: 0,
    channels: 0,
    sample_rate: 0,
    finished: false,
  })
}

///|
/// Stash one decoded MP3 frame, compacting any already-consumed prefix.
fn mp3_remember_frame(
  state : Mp3StreamState,
  frame : @mp3_lib.PcmFrame,
) -> Unit {
  state.channels = frame.channels
  state.sample_rate = frame.sample_rate
  if state.pending_offset > 0 {
    let rest : Array[Float] = []
    let mut index = state.pending_offset
    while index < state.pending.length() {
      rest.push(state.pending[index])
      index = index + 1
    }
    state.pending = rest
    state.pending_offset = 0
  }
  for sample in frame.samples {
    state.pending.push(sample)
  }
}

///|
/// Feed MP3 bytes, draining decoded frames only when the decoder's ring is
/// full so `push` can always accept the whole chunk.
fn mp3_push(
  state : Mp3StreamState,
  bytes : Bytes,
) -> Result[Unit, @mbaudio.AudioError] {
  if state.finished {
    return Err(
      @mbaudio.AudioError::InvalidData("cannot push to a finished mp3 stream"),
    )
  }
  let mut offset = 0
  while offset < bytes.length() {
    let accepted = state.decoder.push(bytes, offset~) catch {
      (error : @mp3_lib.Mp3Error) => return Err(mp3_error(error))
    }
    if accepted > 0 {
      offset = offset + accepted
    } else {
      let result = state.decoder.next_frame() catch {
        (error : @mp3_lib.Mp3Error) => return Err(mp3_error(error))
      }
      match result {
        @mp3_lib.DecodeResult::Frame(frame) => mp3_remember_frame(state, frame)
        @mp3_lib.DecodeResult::NeedMoreInput =>
          return Err(
            @mbaudio.AudioError::DecodeFailed(
              "mp3 decoder cannot make progress with a full input buffer",
            ),
          )
        @mp3_lib.DecodeResult::EndOfInput =>
          return Err(
            @mbaudio.AudioError::InvalidData(
              "mp3 stream ended before all input was accepted",
            ),
          )
      }
    }
  }
  Ok(())
}

///|
/// Pull MP3 frames, emitting at most `max_frames` frames per call.
fn mp3_next(
  state : Mp3StreamState,
  max_frames : Int32,
) -> Result[Array[Float]?, @mbaudio.AudioError] {
  while true {
    let channels = state.channels
    if channels > 0 && state.pending.length() > state.pending_offset {
      let available_frames = (state.pending.length() - state.pending_offset) /
        channels
      let frames = min_i32(max_frames, available_frames)
      if frames <= 0 {
        return Ok(Some([]))
      }
      let samples : Array[Float] = []
      let start = state.pending_offset
      let end = start + frames * channels
      let mut index = start
      while index < end {
        samples.push(state.pending[index])
        index = index + 1
      }
      state.pending_offset = end
      if state.pending_offset >= state.pending.length() {
        state.pending = []
        state.pending_offset = 0
      }
      return Ok(Some(samples))
    }
    let result = state.decoder.next_frame() catch {
      (error : @mp3_lib.Mp3Error) => return Err(mp3_error(error))
    }
    match result {
      @mp3_lib.DecodeResult::Frame(frame) => mp3_remember_frame(state, frame)
      @mp3_lib.DecodeResult::NeedMoreInput =>
        if state.finished {
          return Err(
            @mbaudio.AudioError::DecodeFailed(
              "mp3 decoder requested more input after finish",
            ),
          )
        } else {
          return Ok(Some([]))
        }
      @mp3_lib.DecodeResult::EndOfInput =>
        if state.finished {
          return Ok(None)
        } else {
          return Err(
            @mbaudio.AudioError::InvalidData(
              "mp3 stream ended unexpectedly before finish",
            ),
          )
        }
    }
  } nobreak {
    Err(@mbaudio.AudioError::DecodeFailed("mp3 decoder made no progress"))
  }
}

///|
/// Confirm MP3 end-of-input so the remaining frames can be drained.
fn mp3_finish(state : Mp3StreamState) -> Result[Unit, @mbaudio.AudioError] {
  if state.finished {
    return Ok(())
  }
  state.decoder.finish_input() catch {
    (error : @mp3_lib.Mp3Error) => return Err(mp3_error(error))
  }
  state.finished = true
  Ok(())
}

///|
/// Size of the complete Ogg page at the start of `bytes`.
///
/// `Ok(None)` means the page is not complete yet. Magic and version are
/// validated here so malformed input fails immediately instead of waiting for
/// more bytes.
fn ogg_page_size(bytes : Bytes) -> Result[Int32?, @mbaudio.AudioError] {
  let length = bytes.length()
  if length < 27 {
    return Ok(None)
  }
  if bytes[0] != b'O' ||
    bytes[1] != b'g' ||
    bytes[2] != b'g' ||
    bytes[3] != b'S' {
    return Err(@mbaudio.AudioError::InvalidData("expected an Ogg page"))
  }
  if bytes[4] != b'\x00' {
    return Err(
      @mbaudio.AudioError::InvalidData("unsupported Ogg stream version"),
    )
  }
  let segments = bytes[26].to_int()
  if length < 27 + segments {
    return Ok(None)
  }
  let mut body = 0
  let mut index = 0
  while index < segments {
    body = body + bytes[27 + index].to_int()
    index = index + 1
  }
  let total = 27 + segments + body
  if length < total {
    Ok(None)
  } else {
    Ok(Some(total))
  }
}

///|
/// Feed Ogg bytes, parsing every complete page and retaining a partial tail.
fn vorbis_push(
  state : VorbisStreamState,
  bytes : Bytes,
) -> Result[Unit, @mbaudio.AudioError] {
  if state.finished {
    return Err(
      @mbaudio.AudioError::InvalidData(
        "cannot push to a finished vorbis stream",
      ),
    )
  }
  state.buffer = state.buffer + bytes
  while true {
    let total = match ogg_page_size(state.buffer) {
      Ok(size) => size
      Err(error) => return Err(error)
    }
    let size = match total {
      Some(size) => size
      None => break
    }
    let page = match @moonvorbis.OggPage::parse(state.buffer, 0) {
      Ok(page) => page
      Err(message) => return Err(@mbaudio.AudioError::InvalidData(message))
    }
    let granule = page.granule_position
    match state.stream.push_page(page) {
      Ok(_) => ()
      Err(message) => return Err(@mbaudio.AudioError::DecodeFailed(message))
    }
    if granule >= 0L && granule > state.granule {
      state.granule = granule
    }
    state.buffer = state.buffer[size:state.buffer.length()].to_owned()
  }
  state.ready = state.stream.is_ready()
  Ok(())
}

///|
/// Frames decoded in every channel of the cumulative Vorbis PCM.
fn vorbis_decoded_frames(state : VorbisStreamState) -> Int32 {
  let pcm = state.stream.pcm()
  if pcm.length() == 0 {
    return 0
  }
  let channels = state.stream.channels()
  let mut frames = pcm[0].length()
  let mut channel = 1
  while channel < channels && channel < pcm.length() {
    if pcm[channel].length() < frames {
      frames = pcm[channel].length()
    }
    channel = channel + 1
  }
  frames
}

///|
/// Frames that are decoded and allowed by the latest granule position but not
/// emitted yet.
///
/// Clamping to the granule prevents emitting encoder padding from the final
/// packet before `finish` calls `trim_to_granule`.
fn vorbis_available_frames(state : VorbisStreamState) -> Int32 {
  let decoded = vorbis_decoded_frames(state)
  let limit = if state.granule >= 0L {
    min_i32(state.granule.to_int(), decoded)
  } else {
    decoded
  }
  let available = limit - state.extracted_frames
  if available < 0 {
    0
  } else {
    available
  }
}

///|
/// Emit up to `max_frames` new Vorbis frames, interleaving the planar PCM.
fn vorbis_next(
  state : VorbisStreamState,
  max_frames : Int32,
) -> Result[Array[Float]?, @mbaudio.AudioError] {
  let available = vorbis_available_frames(state)
  if available <= 0 {
    if state.finished {
      return Ok(None)
    }
    return Ok(Some([]))
  }
  let frames = min_i32(max_frames, available)
  if frames <= 0 {
    return Ok(Some([]))
  }
  let channels = state.stream.channels()
  if channels <= 0 {
    return Err(
      @mbaudio.AudioError::InvalidData("vorbis stream has no channel data"),
    )
  }
  let pcm = state.stream.pcm()
  if pcm.length() < channels {
    return Err(
      @mbaudio.AudioError::InvalidData(
        "vorbis stream has inconsistent channel data",
      ),
    )
  }
  let samples : Array[Float] = []
  let mut frame = 0
  while frame < frames {
    let index = state.extracted_frames + frame
    let mut channel = 0
    while channel < channels {
      samples.push(pcm[channel][index])
      channel = channel + 1
    }
    frame = frame + 1
  }
  state.extracted_frames = state.extracted_frames + frames
  Ok(Some(samples))
}

///|
/// Validate and finalize the Vorbis stream, trimming block padding.
fn vorbis_finish(
  state : VorbisStreamState,
) -> Result[Unit, @mbaudio.AudioError] {
  if state.finished {
    return Ok(())
  }
  if state.buffer.length() > 0 {
    return Err(
      @mbaudio.AudioError::InvalidData("truncated Ogg page at end of stream"),
    )
  }
  if !state.stream.is_ready() {
    return Err(
      @mbaudio.AudioError::InvalidData(
        "Ogg Vorbis stream ended before its headers were complete",
      ),
    )
  }
  state.stream.trim_to_granule()
  state.finished = true
  Ok(())
}

///|
/// Decode the buffered fallback input in one shot.
fn StreamingDecoder::buffered_finish(
  self : StreamingDecoder,
  state : BufferedStreamState,
  format : @mbaudio.AudioFormat,
) -> Result[Unit, @mbaudio.AudioError] {
  match decode_as(Bytes::from_array(state.data), format) {
    Ok(buffer) => {
      self.info = Some(@mbaudio.AudioInfo::from_buffer(Some(format), buffer))
      state.decoder = Some(@mbaudio.AudioDecoder::new(Some(format), buffer))
      state.data = []
      Ok(())
    }
    Err(error) => Err(error)
  }
}
