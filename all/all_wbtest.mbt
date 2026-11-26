///|
/// A 44-byte PCM16 mono 8000 Hz WAV with two frames: 0 and 16384.
let test_wav : Bytes = b"RIFF\x28\x00\x00\x00WAVEfmt \x10\x00\x00\x00\x01\x00\x01\x00\x40\x1f\x00\x00\x80\x3e\x00\x00\x02\x00\x10\x00data\x04\x00\x00\x00\x00\x00\x00\x40"

///|
test "decode wav through the lightweight aggregate" {
  match decode(test_wav) {
    Ok(audio) => {
      assert_eq(audio.sample_rate, 8000)
      assert_eq(audio.channels, 1)
      assert_eq(audio.frames(), 2)
      assert_eq(audio.samples.length(), 2)
      assert_true((audio.samples[0] - 0.0).abs() < 0.0001)
      assert_true((audio.samples[1] - 0.5).abs() < 0.0001)
    }
    Err(error) =>
      assert_true(false, msg="unexpected decode error: " + error.message())
  }
}

///|
test "decode unsupported aac returns a typed error" {
  match decode(b"\xFF\xF1\x50\x80") {
    Ok(_) => assert_true(false, msg="AAC must not decode without a backend")
    Err(error) =>
      assert_eq(
        error,
        @mbaudio.AudioError::UnsupportedFormat(@mbaudio.AudioFormat::Aac),
      )
  }
}

///|
test "decode unknown bytes returns a typed error" {
  match decode(b"hello world") {
    Ok(_) => assert_true(false, msg="unknown input must not decode")
    Err(error) => assert_eq(error, @mbaudio.AudioError::UnknownFormat)
  }
}

///|
/// Assert the sniffed format and decode with the aggregate entry point.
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
test "decode real flac fixture" {
  let audio = expect_audio(fixture_flac, @mbaudio.AudioFormat::Flac)
  assert_eq(audio.sample_rate, 8000)
  assert_eq(audio.channels, 1)
  assert_eq(audio.frames(), 800)
  assert_true(has_signal(audio))
}

///|
test "decode real mp3 fixture" {
  let audio = expect_audio(fixture_mp3, @mbaudio.AudioFormat::Mp3)
  assert_eq(audio.sample_rate, 44100)
  assert_eq(audio.channels, 1)
  assert_true(audio.frames() >= 4410)
  assert_true(has_signal(audio))
}

///|
test "decode real ogg vorbis fixture" {
  let audio = expect_audio(fixture_ogg_vorbis, @mbaudio.AudioFormat::OggVorbis)
  assert_eq(audio.sample_rate, 44100)
  assert_eq(audio.channels, 1)
  assert_true(audio.frames() >= 4410)
  assert_true(has_signal(audio))
}

///|
test "decode real ogg opus fixture" {
  let audio = expect_audio(fixture_ogg_opus, @mbaudio.AudioFormat::OggOpus)
  assert_eq(audio.sample_rate, 48000)
  assert_eq(audio.channels, 1)
  assert_true(audio.frames() >= 4800)
  assert_true(has_signal(audio))
}
