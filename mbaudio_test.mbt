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
