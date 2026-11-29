///|
/// Assert the sniffed format and decode through the full aggregate.
fn expect_audio(
  bytes : Bytes,
  format : @mbaudio.AudioFormat,
) -> @mbaudio.AudioBuffer raise {
  assert_eq(@mbaudio.sniff(bytes), Some(format))
  match decode(bytes) {
    Ok(audio) => audio
    Err(error) => {
      assert_true(false, msg="unexpected decode error: " + error.message())
      @mbaudio.AudioBuffer::empty()
    }
  }
}

///|
/// Whether the buffer contains a non-trivial sample.
fn has_signal(audio : @mbaudio.AudioBuffer) -> Bool {
  for sample in audio.samples {
    if sample.abs() > 0.001 {
      return true
    }
  }
  false
}

///|
test "decode aac adts with the ffmpeg backend" {
  let audio = expect_audio(fixture_aac_adts, @mbaudio.AudioFormat::Aac)
  assert_eq(audio.sample_rate, 44100)
  assert_eq(audio.channels, 1)
  assert_true(audio.frames() > 0)
  assert_true(has_signal(audio))
}

///|
test "decode aac in m4a with the ffmpeg backend" {
  let audio = expect_audio(fixture_m4a, @mbaudio.AudioFormat::Mp4)
  assert_eq(audio.sample_rate, 44100)
  assert_eq(audio.channels, 1)
  assert_true(audio.frames() > 0)
  assert_true(has_signal(audio))
}

///|
test "full falls back to ffmpeg for stereo opus" {
  // The lightweight Opus backend is CELT-only mono, so this must fail there
  // and succeed through the FFmpeg fallback.
  match @light.decode(fixture_ogg_opus_stereo) {
    Ok(_) => assert_true(false, msg="lightweight opus must reject stereo input")
    Err(_) => ()
  }
  let audio = expect_audio(
    fixture_ogg_opus_stereo,
    @mbaudio.AudioFormat::OggOpus,
  )
  assert_eq(audio.sample_rate, 48000)
  assert_eq(audio.channels, 2)
  assert_true(audio.frames() > 0)
  assert_true(has_signal(audio))
}

///|
test "full keeps the lightweight path for wav" {
  let wav = b"RIFF\x28\x00\x00\x00WAVEfmt \x10\x00\x00\x00\x01\x00\x01\x00\x40\x1f\x00\x00\x80\x3e\x00\x00\x02\x00\x10\x00data\x04\x00\x00\x00\x00\x00\x00\x40"
  let audio = expect_audio(wav, @mbaudio.AudioFormat::Wav)
  assert_eq(audio.sample_rate, 8000)
  assert_eq(audio.channels, 1)
  assert_eq(audio.frames(), 2)
  assert_true((audio.samples[1] - 0.5).abs() < 0.0001)
}

///|
test "full decoder opens adts aac" {
  let decoder = match decoder(fixture_aac_adts) {
    Ok(decoder) => decoder
    Err(error) => {
      assert_true(false, msg="unexpected decoder error: " + error.message())
      @mbaudio.AudioDecoder::new(None, @mbaudio.AudioBuffer::empty())
    }
  }
  let info = decoder.info()
  assert_eq(info.format, Some(@mbaudio.AudioFormat::Aac))
  assert_eq(info.sample_rate, 44100)
  assert_eq(info.channels, 1)
  assert_true(info.frames > 0)
  match decoder.next(1024) {
    Some(chunk) => assert_true(chunk.length() > 0)
    None => assert_true(false, msg="expected an AAC chunk")
  }
}

///|
test "full decodes ogg flac through the ffmpeg backend" {
  // `sniff` reports the RFC 5334 mapping as `OggFlac`; `full` routes it
  // straight to the FFmpeg backend.
  let audio = expect_audio(fixture_ogg_flac, @mbaudio.AudioFormat::OggFlac)
  assert_eq(audio.sample_rate, 44100)
  assert_eq(audio.channels, 1)
  assert_true(audio.frames() > 0)
  assert_true(has_signal(audio))
}

///|
test "full decoder reports ogg flac format" {
  let decoder = match decoder(fixture_ogg_flac) {
    Ok(decoder) => decoder
    Err(error) => {
      assert_true(
        false,
        msg="unexpected Ogg FLAC decoder error: " + error.message(),
      )
      @mbaudio.AudioDecoder::new(None, @mbaudio.AudioBuffer::empty())
    }
  }
  assert_eq(decoder.info().format, Some(@mbaudio.AudioFormat::OggFlac))
  assert_eq(decoder.info().sample_rate, 44100)
  assert_true(decoder.info().frames > 0)
  match decoder.next(1024) {
    Some(chunk) => assert_true(chunk.length() > 0)
    None => assert_true(false, msg="expected an Ogg FLAC chunk")
  }
}

///|
test "full decodes alac in m4a through the ffmpeg backend" {
  let audio = expect_audio(fixture_alac_m4a, @mbaudio.AudioFormat::Mp4)
  assert_eq(audio.sample_rate, 44100)
  assert_eq(audio.channels, 1)
  assert_true(audio.frames() > 0)
  assert_true(has_signal(audio))
}

///|
test "full decoder opens m4a and stereo opus" {
  let m4a = match decoder(fixture_m4a) {
    Ok(decoder) => decoder
    Err(error) => {
      assert_true(false, msg="unexpected M4A decoder error: " + error.message())
      @mbaudio.AudioDecoder::new(None, @mbaudio.AudioBuffer::empty())
    }
  }
  assert_eq(m4a.info().format, Some(@mbaudio.AudioFormat::Mp4))
  assert_eq(m4a.info().sample_rate, 44100)
  assert_eq(m4a.info().channels, 1)
  assert_true(m4a.info().frames > 0)
  let opus = match decoder(fixture_ogg_opus_stereo) {
    Ok(decoder) => decoder
    Err(error) => {
      assert_true(
        false,
        msg="unexpected stereo Opus decoder error: " + error.message(),
      )
      @mbaudio.AudioDecoder::new(None, @mbaudio.AudioBuffer::empty())
    }
  }
  assert_eq(opus.info().format, Some(@mbaudio.AudioFormat::OggOpus))
  assert_eq(opus.info().sample_rate, 48000)
  assert_eq(opus.info().channels, 2)
  assert_true(opus.info().frames > 0)
  match opus.next(1024) {
    Some(chunk) => assert_eq(chunk.length() % 2, 0)
    None => assert_true(false, msg="expected a stereo Opus chunk")
  }
}
