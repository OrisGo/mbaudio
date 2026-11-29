///|
/// Decode bytes with an explicit format, bypassing sniffing.
///
/// `Wav`, `Aiff`, `Au`, and `Flac` share the `moonaudio` backend; `Mp3`,
/// `OggVorbis`, and `OggOpus` have dedicated backends. `Aac`, `Mp4`, and
/// `OggFlac` are recognised by `sniff` but need the optional FFmpeg backend,
/// which is not part of the lightweight `all` package.
pub fn decode_as(
  bytes : Bytes,
  format : @mbaudio.AudioFormat,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  match format {
    @mbaudio.AudioFormat::Wav
    | @mbaudio.AudioFormat::Aiff
    | @mbaudio.AudioFormat::Au
    | @mbaudio.AudioFormat::Flac => @backend_moonaudio.decode(bytes)
    @mbaudio.AudioFormat::Mp3 => @backend_mp3.decode(bytes)
    @mbaudio.AudioFormat::OggVorbis => @backend_vorbis.decode(bytes)
    @mbaudio.AudioFormat::OggOpus => @backend_opus.decode(bytes)
    @mbaudio.AudioFormat::Aac
    | @mbaudio.AudioFormat::Mp4
    | @mbaudio.AudioFormat::OggFlac =>
      Err(@mbaudio.AudioError::UnsupportedFormat(format))
  }
}

///|
/// Sniff the bytes and decode them with the matching lightweight backend.
pub fn decode(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  match @mbaudio.sniff(bytes) {
    Some(format) => decode_as(bytes, format)
    None => Err(@mbaudio.AudioError::UnknownFormat)
  }
}

///|
/// Open a buffered decoder for the sniffed format.
pub fn decoder(
  bytes : Bytes,
) -> Result[@mbaudio.AudioDecoder, @mbaudio.AudioError] {
  match @mbaudio.sniff(bytes) {
    Some(format) => decoder_as(bytes, format)
    None => Err(@mbaudio.AudioError::UnknownFormat)
  }
}

///|
/// Open a buffered decoder for an explicit format.
pub fn decoder_as(
  bytes : Bytes,
  format : @mbaudio.AudioFormat,
) -> Result[@mbaudio.AudioDecoder, @mbaudio.AudioError] {
  match decode_as(bytes, format) {
    Ok(buffer) => Ok(@mbaudio.AudioDecoder::new(Some(format), buffer))
    Err(error) => Err(error)
  }
}
