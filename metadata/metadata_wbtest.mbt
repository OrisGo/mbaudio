///|
fn metadata_of(bytes : Bytes) -> TrackMetadata raise {
  match read(bytes) {
    Ok(metadata) => metadata
    Err(error) => fail("unexpected metadata error: \{error.message()}")
  }
}

///|
test "reads ID3v2 tags from MP3" {
  let metadata = metadata_of(fixture_mp3)
  assert_eq(metadata.format, Some(@mbaudio.AudioFormat::Mp3))
  assert_eq(metadata.title, Some("Test Title"))
  assert_eq(metadata.artist, Some("Test Artist"))
  assert_eq(metadata.album, Some("Test Album"))
  assert_eq(metadata.has_cover, false)
}

///|
test "reads Vorbis comments from FLAC" {
  let metadata = metadata_of(fixture_flac)
  assert_eq(metadata.format, Some(@mbaudio.AudioFormat::Flac))
  assert_eq(metadata.title, Some("Test Title"))
  assert_eq(metadata.artist, Some("Test Artist"))
  assert_eq(metadata.album, Some("Test Album"))
  assert_eq(metadata.has_cover, false)
}

///|
test "reads ilst tags from M4A" {
  let metadata = metadata_of(fixture_m4a)
  assert_eq(metadata.format, Some(@mbaudio.AudioFormat::Mp4))
  assert_eq(metadata.title, Some("Test Title"))
  assert_eq(metadata.artist, Some("Test Artist"))
  assert_eq(metadata.album, Some("Test Album"))
  assert_eq(metadata.has_cover, false)
}

///|
test "unrecognised input yields empty metadata, not an error" {
  // moontag's detect_format reports Unknown and read_track_info returns an
  // empty TrackInfo instead of raising.
  let metadata = metadata_of(b"this is not an audio file")
  assert_eq(metadata.format, None)
  assert_eq(metadata.title, None)
  assert_eq(metadata.artist, None)
  assert_eq(metadata.album, None)
  assert_eq(metadata.comment, None)
  assert_eq(metadata.date, None)
  assert_eq(metadata.genre, None)
  assert_eq(metadata.track, None)
  assert_eq(metadata.has_cover, false)
}

///|
test "recognised but untagged input keeps the detected format" {
  // moontag recognises an MPEG audio frame sync and, with no ID3v2 header
  // and no APEv2 footer, returns an empty TrackInfo carrying the format.
  let metadata = metadata_of(b"\xFF\xE0")
  assert_eq(metadata.format, Some(@mbaudio.AudioFormat::Mp3))
  assert_eq(metadata.title, None)
  assert_eq(metadata.artist, None)
  assert_eq(metadata.album, None)
  assert_eq(metadata.has_cover, false)
}

///|
test "malformed tag maps to InvalidData" {
  // ID3v2 header declaring major version 5, which moontag rejects with
  // TagError::UnsupportedVersion.
  match read(b"ID3\x05\x00\x00\x00\x00\x00\x00") {
    Ok(_) => fail("expected a malformed-tag error")
    Err(error) =>
      match error {
        @mbaudio.AudioError::InvalidData(message) =>
          assert_true(message.contains("UnsupportedVersion"))
        _ => fail("expected InvalidData")
      }
  }
}
