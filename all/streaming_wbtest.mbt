///|
/// Whether an interleaved sample array contains a non-trivial signal.
fn stream_has_signal(samples : Array[Float]) -> Bool {
  for sample in samples {
    if sample.abs() > 0.001 {
      return true
    }
  }
  false
}

///|
/// Push a chunk that the test expects the decoder to accept.
fn stream_push(decoder : StreamingDecoder, bytes : Bytes) -> Unit raise {
  match decoder.push(bytes) {
    Ok(_) => ()
    Err(error) => assert_true(false, msg="push failed: " + error.message())
  }
}

///|
/// Drain all frames that are available right now: stops at an empty chunk or
/// at the end of the stream.
fn stream_drain(
  decoder : StreamingDecoder,
  max_frames : Int32,
) -> Array[Float] raise {
  let samples : Array[Float] = []
  while true {
    match decoder.next(max_frames) {
      Ok(Some(chunk)) =>
        if chunk.length() == 0 {
          break
        } else {
          for sample in chunk {
            samples.push(sample)
          }
        }
      Ok(None) => break
      Err(error) => {
        assert_true(false, msg="next failed: " + error.message())
        break
      }
    }
  }
  samples
}

///|
/// Assert that the streamed interleaved samples match a buffered decode.
fn assert_stream_matches(
  expected : @mbaudio.AudioBuffer,
  actual : Array[Float],
) -> Unit raise {
  assert_eq(actual.length(), expected.samples.length())
  let mut index = 0
  while index < actual.length() {
    if (actual[index] - expected.samples[index]).abs() > 0.0001 {
      assert_true(
        false,
        msg="streamed sample differs at index " + index.to_string(),
      )
      return
    }
    index = index + 1
  }
}

///|
/// Decode the expected buffer for fixture-based comparisons.
fn stream_expected(bytes : Bytes) -> @mbaudio.AudioBuffer raise {
  match decode(bytes) {
    Ok(buffer) => buffer
    Err(error) => {
      assert_true(false, msg="buffered decode failed: " + error.message())
      @mbaudio.AudioBuffer::empty()
    }
  }
}

///|
test "streaming mp3 decodes incrementally and matches the buffered decoder" {
  let expected = stream_expected(fixture_mp3)
  let decoder = streaming_decoder(Some(@mbaudio.AudioFormat::Mp3))
  let actual : Array[Float] = []
  let mut offset = 0
  while offset < fixture_mp3.length() {
    let end = if offset + 64 < fixture_mp3.length() {
      offset + 64
    } else {
      fixture_mp3.length()
    }
    stream_push(decoder, fixture_mp3[offset:end].to_owned())
    offset = end
    for sample in stream_drain(decoder, 512) {
      actual.push(sample)
    }
  }
  match decoder.finish() {
    Ok(_) => ()
    Err(error) =>
      assert_true(false, msg="mp3 finish failed: " + error.message())
  }
  for sample in stream_drain(decoder, 512) {
    actual.push(sample)
  }
  assert_eq(decoder.format(), Some(@mbaudio.AudioFormat::Mp3))
  let info = match decoder.info() {
    Some(info) => info
    None => {
      assert_true(false, msg="mp3 info should be known after decoding")
      @mbaudio.AudioInfo::from_buffer(None, @mbaudio.AudioBuffer::empty())
    }
  }
  assert_eq(info.sample_rate, 44100)
  assert_eq(info.channels, 1)
  assert_stream_matches(expected, actual)
  assert_true(stream_has_signal(actual))
  assert_true(decoder.is_done())
}

///|
test "streaming mp3 accepts chunks smaller than one frame" {
  let expected = stream_expected(fixture_mp3)
  let decoder = streaming_decoder(Some(@mbaudio.AudioFormat::Mp3))
  let mut offset = 0
  while offset < fixture_mp3.length() {
    let end = if offset + 7 < fixture_mp3.length() {
      offset + 7
    } else {
      fixture_mp3.length()
    }
    stream_push(decoder, fixture_mp3[offset:end].to_owned())
    offset = end
  }
  match decoder.finish() {
    Ok(_) => ()
    Err(error) =>
      assert_true(false, msg="mp3 finish failed: " + error.message())
  }
  let actual = stream_drain(decoder, 1024)
  assert_stream_matches(expected, actual)
  assert_true(decoder.is_done())
}

///|
test "streaming ogg vorbis matches the buffered decoder" {
  let expected = stream_expected(fixture_ogg_vorbis)
  let decoder = streaming_decoder(Some(@mbaudio.AudioFormat::OggVorbis))
  let actual : Array[Float] = []
  let mut offset = 0
  while offset < fixture_ogg_vorbis.length() {
    let end = if offset + 37 < fixture_ogg_vorbis.length() {
      offset + 37
    } else {
      fixture_ogg_vorbis.length()
    }
    stream_push(decoder, fixture_ogg_vorbis[offset:end].to_owned())
    offset = end
    for sample in stream_drain(decoder, 256) {
      actual.push(sample)
    }
  }
  match decoder.finish() {
    Ok(_) => ()
    Err(error) =>
      assert_true(false, msg="vorbis finish failed: " + error.message())
  }
  for sample in stream_drain(decoder, 256) {
    actual.push(sample)
  }
  assert_eq(decoder.format(), Some(@mbaudio.AudioFormat::OggVorbis))
  let info = match decoder.info() {
    Some(info) => info
    None => {
      assert_true(false, msg="vorbis info should be known after its headers")
      @mbaudio.AudioInfo::from_buffer(None, @mbaudio.AudioBuffer::empty())
    }
  }
  assert_eq(info.sample_rate, 44100)
  assert_eq(info.channels, 1)
  assert_stream_matches(expected, actual)
  assert_true(stream_has_signal(actual))
  assert_true(decoder.is_done())
}

///|
test "streaming fallback buffers wav until finish" {
  let decoder = streaming_decoder(None)
  let half = test_wav.length() / 2
  stream_push(decoder, test_wav[:half].to_owned())
  assert_eq(decoder.format(), Some(@mbaudio.AudioFormat::Wav))
  stream_push(decoder, test_wav[half:test_wav.length()].to_owned())
  match decoder.next(16) {
    Ok(Some(chunk)) => assert_eq(chunk.length(), 0)
    Ok(None) => assert_true(false, msg="fallback must not end before finish")
    Err(error) =>
      assert_true(false, msg="unexpected early error: " + error.message())
  }
  match decoder.finish() {
    Ok(_) => ()
    Err(error) =>
      assert_true(false, msg="wav finish failed: " + error.message())
  }
  let info = match decoder.info() {
    Some(info) => info
    None => {
      assert_true(false, msg="buffered wav info should be known after finish")
      @mbaudio.AudioInfo::from_buffer(None, @mbaudio.AudioBuffer::empty())
    }
  }
  assert_eq(info.format, Some(@mbaudio.AudioFormat::Wav))
  assert_eq(info.sample_rate, 8000)
  assert_eq(info.channels, 1)
  assert_eq(info.frames, 2)
  match decoder.next(16) {
    Ok(Some(chunk)) => {
      assert_eq(chunk.length(), 2)
      assert_true(chunk[0].abs() < 0.0001)
      assert_true((chunk[1] - 0.5).abs() < 0.0001)
    }
    Ok(None) => assert_true(false, msg="expected the wav frames")
    Err(error) =>
      assert_true(false, msg="unexpected wav read error: " + error.message())
  }
  match decoder.next(16) {
    Ok(None) => ()
    Ok(Some(_)) => assert_true(false, msg="wav fallback must be exhausted")
    Err(error) =>
      assert_true(false, msg="unexpected wav read error: " + error.message())
  }
  assert_true(decoder.is_done())
}

///|
test "streaming decoder reports unknown, unsupported, and truncated input" {
  let unknown = streaming_decoder(None)
  match unknown.push(b"this is not audio") {
    Ok(_) => assert_true(false, msg="garbage must not be accepted")
    Err(error) => assert_eq(error, @mbaudio.AudioError::UnknownFormat)
  }
  // The error is sticky.
  match unknown.push(b"more bytes") {
    Ok(_) => assert_true(false, msg="a failed decoder must stay failed")
    Err(error) => assert_eq(error, @mbaudio.AudioError::UnknownFormat)
  }

  let aac = streaming_decoder(Some(@mbaudio.AudioFormat::Aac))
  match aac.push(b"\xFF\xF1\x50\x80") {
    Ok(_) => assert_true(false, msg="AAC needs the full package")
    Err(error) =>
      assert_eq(
        error,
        @mbaudio.AudioError::UnsupportedFormat(@mbaudio.AudioFormat::Aac),
      )
  }

  let ogg_flac = streaming_decoder(Some(@mbaudio.AudioFormat::OggFlac))
  match ogg_flac.push(b"OggS") {
    Ok(_) => assert_true(false, msg="Ogg FLAC needs the full package")
    Err(error) =>
      assert_eq(
        error,
        @mbaudio.AudioError::UnsupportedFormat(@mbaudio.AudioFormat::OggFlac),
      )
  }

  let wav = streaming_decoder(Some(@mbaudio.AudioFormat::Wav))
  stream_push(wav, test_wav[:20].to_owned())
  match wav.finish() {
    Ok(_) => assert_true(false, msg="truncated wav must fail")
    Err(error) =>
      assert_true(
        match error {
          @mbaudio.AudioError::InvalidData(_)
          | @mbaudio.AudioError::DecodeFailed(_) => true
          _ => false
        },
        msg="expected a data error, got: " + error.message(),
      )
  }

  let vorbis = streaming_decoder(Some(@mbaudio.AudioFormat::OggVorbis))
  stream_push(vorbis, fixture_ogg_vorbis[:100].to_owned())
  match vorbis.finish() {
    Ok(_) => assert_true(false, msg="truncated ogg vorbis must fail")
    Err(error) =>
      assert_true(
        match error {
          @mbaudio.AudioError::InvalidData(_) => true
          _ => false
        },
        msg="expected an invalid-data error, got: " + error.message(),
      )
  }

  let mp3 = streaming_decoder(Some(@mbaudio.AudioFormat::Mp3))
  stream_push(mp3, fixture_mp3[:20].to_owned())
  match mp3.finish() {
    Ok(_) => ()
    Err(error) =>
      assert_true(
        false,
        msg="truncated mp3 tail should surface from next, got: " +
          error.message(),
      )
  }
  match mp3.next(128) {
    Ok(_) => assert_true(false, msg="truncated mp3 must fail while draining")
    Err(error) =>
      assert_true(
        match error {
          @mbaudio.AudioError::InvalidData(_)
          | @mbaudio.AudioError::DecodeFailed(_) => true
          _ => false
        },
        msg="expected a data error, got: " + error.message(),
      )
  }
}

///|
test "streaming fallback decodes flac and opus on finish" {
  let flac_expected = stream_expected(fixture_flac)
  let flac = streaming_decoder(Some(@mbaudio.AudioFormat::Flac))
  stream_push(flac, fixture_flac[:100].to_owned())
  stream_push(flac, fixture_flac[100:fixture_flac.length()].to_owned())
  match flac.finish() {
    Ok(_) => ()
    Err(error) =>
      assert_true(false, msg="flac finish failed: " + error.message())
  }
  assert_stream_matches(flac_expected, stream_drain(flac, 128))
  assert_true(flac.is_done())

  let opus_expected = stream_expected(fixture_ogg_opus)
  let opus = streaming_decoder(Some(@mbaudio.AudioFormat::OggOpus))
  stream_push(opus, fixture_ogg_opus)
  match opus.finish() {
    Ok(_) => ()
    Err(error) =>
      assert_true(false, msg="opus finish failed: " + error.message())
  }
  let info = match opus.info() {
    Some(info) => info
    None => {
      assert_true(false, msg="buffered opus info should be known after finish")
      @mbaudio.AudioInfo::from_buffer(None, @mbaudio.AudioBuffer::empty())
    }
  }
  assert_eq(info.format, Some(@mbaudio.AudioFormat::OggOpus))
  assert_eq(info.sample_rate, 48000)
  assert_eq(info.channels, 1)
  assert_stream_matches(opus_expected, stream_drain(opus, 128))
  assert_true(opus.is_done())
}
