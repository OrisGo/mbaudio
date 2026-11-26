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
