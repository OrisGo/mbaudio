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
