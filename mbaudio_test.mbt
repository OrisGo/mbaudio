///|
test "sniff wav" {
  let bytes = b"RIFF" + Bytes::make(4, b'\x00') + b"WAVE"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Wav))
}

///|
test "sniff rf64" {
  let bytes = b"RF64" + Bytes::make(4, b'\x00') + b"WAVE"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Wav))
}

///|
test "sniff aiff" {
  let bytes = b"FORM" + Bytes::make(4, b'\x00') + b"AIFF"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Aiff))
}

///|
test "sniff aifc" {
  let bytes = b"FORM" + Bytes::make(4, b'\x00') + b"AIFC"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Aiff))
}

///|
test "sniff au" {
  let bytes = b".snd" + Bytes::make(8, b'\x00')
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Au))
}

///|
test "sniff flac" {
  let bytes = b"fLaC" + Bytes::make(4, b'\x00')
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Flac))
}

///|
test "sniff ogg opus" {
  let bytes = b"OggS" + Bytes::make(22, b'\x00') + b"OpusHead"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::OggOpus))
}

///|
test "sniff ogg vorbis" {
  let bytes = b"OggS" + Bytes::make(22, b'\x00') + b"vorbis"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::OggVorbis))
}

///|
test "sniff ogg flac" {
  let bytes = b"OggS" + Bytes::make(22, b'\x00') + b"\x7fFLAC"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::OggFlac))
}

///|
test "sniff ogg flac ignores vorbis text in comments" {
  // The FLAC mapping marker must win over the generic `vorbis` search, since
  // an Ogg FLAC comment block can legitimately contain that word.
  let bytes = b"OggS" + Bytes::make(22, b'\x00') + b"\x7fFLAC" + b"vorbis"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::OggFlac))
}

///|
test "audio format names and extensions" {
  let cases : Array[(@mbaudio.AudioFormat, String, String)] = [
    (@mbaudio.AudioFormat::Wav, "wav", "wav"),
    (@mbaudio.AudioFormat::Aiff, "aiff", "aiff"),
    (@mbaudio.AudioFormat::Au, "au", "au"),
    (@mbaudio.AudioFormat::Flac, "flac", "flac"),
    (@mbaudio.AudioFormat::Mp3, "mp3", "mp3"),
    (@mbaudio.AudioFormat::OggVorbis, "ogg-vorbis", "ogg"),
    (@mbaudio.AudioFormat::OggOpus, "ogg-opus", "opus"),
    (@mbaudio.AudioFormat::OggFlac, "ogg-flac", "oga"),
    (@mbaudio.AudioFormat::Aac, "aac", "aac"),
    (@mbaudio.AudioFormat::Mp4, "mp4", "m4a"),
  ]
  for entry in cases {
    let (format, name, extension) = entry
    assert_eq(format.to_name(), name)
    assert_eq(format.extension(), extension)
  }
}

///|
test "sniff ogg without codec header is unknown" {
  let bytes = b"OggS" + Bytes::make(22, b'\x00')
  assert_eq(@mbaudio.sniff(bytes), None)
}

///|
test "sniff mp3 with id3" {
  let bytes = b"ID3" + Bytes::make(5, b'\x00')
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Mp3))
}

///|
test "sniff raw mpeg audio frame" {
  let bytes = b"\xFF\xFB\x90\x00"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Mp3))
}

///|
test "sniff raw adts aac" {
  let bytes = b"\xFF\xF1\x50\x80"
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Aac))
}

///|
test "sniff mp4 ftyp" {
  let bytes = b"\x00\x00\x00\x20ftypM4A "
  assert_eq(@mbaudio.sniff(bytes), Some(@mbaudio.AudioFormat::Mp4))
}

///|
test "sniff unknown bytes" {
  assert_eq(@mbaudio.sniff(b"hello world"), None)
}

///|
test "audio buffer frame count and duration" {
  let buffer = @mbaudio.AudioBuffer::new(2, 1, [0.0, 0.0, 0.0, 0.0])
  assert_eq(buffer.frames(), 4)
  assert_eq(buffer.duration_seconds(), 2.0)
}

///|
test "audio error message" {
  let error = @mbaudio.AudioError::UnsupportedFormat(@mbaudio.AudioFormat::Aac)
  assert_eq(error.message(), "unsupported audio format: aac")
}

///|
test "audio decoder chunks, seeks, and reports info" {
  let buffer = @mbaudio.AudioBuffer::new(2, 1, [0.0, 0.25, 0.5, 0.75])
  let decoder = @mbaudio.AudioDecoder::new(
    Some(@mbaudio.AudioFormat::Wav),
    buffer,
  )
  assert_eq(decoder.info().format, Some(@mbaudio.AudioFormat::Wav))
  assert_eq(decoder.info().sample_rate, 2)
  assert_eq(decoder.info().channels, 1)
  assert_eq(decoder.info().frames, 4)
  assert_eq(decoder.info().duration_seconds, 2.0)
  assert_eq(decoder.remaining_frames(), 4)
  assert_true(decoder.is_done() == false)
  match decoder.next(2) {
    Some(chunk) => {
      assert_eq(chunk.length(), 2)
      assert_eq(chunk[0], 0.0)
      assert_eq(chunk[1], 0.25)
    }
    None => assert_true(false, msg="expected the first chunk")
  }
  assert_eq(decoder.position(), 2)
  assert_eq(decoder.remaining_frames(), 2)
  match decoder.next(10) {
    Some(chunk) => {
      assert_eq(chunk.length(), 2)
      assert_eq(chunk[0], 0.5)
      assert_eq(chunk[1], 0.75)
    }
    None => assert_true(false, msg="expected the tail chunk")
  }
  assert_true(decoder.is_done())
  match decoder.next(1) {
    None => ()
    Some(_) => assert_true(false, msg="decoder must be exhausted")
  }
  decoder.seek(1)
  assert_eq(decoder.position(), 1)
  match decoder.next_buffer(2) {
    Some(chunk) => {
      assert_eq(chunk.frames(), 2)
      assert_true((chunk.samples[0] - 0.25).abs() < 0.0001)
      assert_true((chunk.samples[1] - 0.5).abs() < 0.0001)
    }
    None => assert_true(false, msg="expected a buffer chunk")
  }
  decoder.reset()
  assert_eq(decoder.position(), 0)
  match decoder.next(0) {
    None => ()
    Some(_) => assert_true(false, msg="max_frames=0 must yield nothing")
  }
}
