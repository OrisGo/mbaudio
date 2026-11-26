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
/// Decode an Ogg FLAC stream through the dedicated demux/decode path.
test "decode ogg flac" {
  let audio = match decode(fixture_ogg_flac) {
    Ok(audio) => audio
    Err(error) => {
      assert_true(false, msg="unexpected decode error: " + error.message())
      @mbaudio.AudioBuffer::empty()
    }
  }
  assert_eq(audio.sample_rate, 44100)
  assert_eq(audio.channels, 1)
  assert_eq(audio.frames(), 4410)
  assert_true(has_signal(audio))
}

///|
/// Decode an ALAC track inside M4A through the MediaFile packet path.
test "decode alac in m4a" {
  let audio = match decode(fixture_alac_m4a) {
    Ok(audio) => audio
    Err(error) => {
      assert_true(false, msg="unexpected decode error: " + error.message())
      @mbaudio.AudioBuffer::empty()
    }
  }
  assert_eq(audio.sample_rate, 44100)
  assert_eq(audio.channels, 1)
  assert_eq(audio.frames(), 4410)
  assert_true(has_signal(audio))
}
