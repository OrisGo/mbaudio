///|
/// Decode with an explicit format.
///
/// AAC and MP4/M4A go straight to the FFmpeg backend. Every other format
/// tries the lightweight backend first and falls back to FFmpeg on failure,
/// so a stereo Opus stream or a WAV variant the lightweight decoder rejects
/// still decodes when the FFmpeg backend is available.
pub fn decode_as(
  bytes : Bytes,
  format : @mbaudio.AudioFormat,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  match format {
    @mbaudio.AudioFormat::Aac | @mbaudio.AudioFormat::Mp4 =>
      @backend_ffmpeg.decode(bytes)
    _ =>
      match @light.decode_as(bytes, format) {
        Ok(audio) => Ok(audio)
        Err(_) => @backend_ffmpeg.decode(bytes)
      }
  }
}

///|
/// Sniff the bytes, then decode with the lightweight path or FFmpeg.
///
/// Unknown magic bytes are handed to FFmpeg directly; its probe layer covers
/// containers that `sniff` does not name yet.
pub fn decode(
  bytes : Bytes,
) -> Result[@mbaudio.AudioBuffer, @mbaudio.AudioError] {
  match @mbaudio.sniff(bytes) {
    Some(format) => decode_as(bytes, format)
    None => @backend_ffmpeg.decode(bytes)
  }
}
