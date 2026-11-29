///|
/// Unified tag metadata read from an audio file.
///
/// Every text field is optional: a file may carry only a subset of tags, or
/// no tags at all. `format` is the container detected from the file's magic
/// bytes, or `None` when the input is not a recognised audio container.
#derive(Eq, Debug)
pub struct TrackMetadata {
  /// Container format detected from the leading bytes.
  format : @mbaudio.AudioFormat?
  title : String?
  artist : String?
  album : String?
  comment : String?
  date : String?
  genre : String?
  track : String?
  /// Whether the file embeds cover art (ID3 APIC, FLAC PICTURE, MP4 covr,
  /// or an Ogg `METADATA_BLOCK_PICTURE` comment).
  has_cover : Bool
}

///|
/// Map moontag's container format onto [`@mbaudio.AudioFormat`].
///
/// moontag reports a single `Ogg` variant and does not distinguish Vorbis,
/// Opus, or FLAC, so Ogg is mapped to `OggVorbis`; callers that need an exact
/// Ogg codec must sniff the bitstream themselves (`@mbaudio.sniff` reports
/// `OggOpus` when `OpusHead` is present and `OggFlac` for the RFC 5334
/// mapping). `Mp4` covers M4A files and is
/// reported as the `Mp4` container, not `Aac`: moontag does not inspect the
/// codec inside the container. moontag's `Unknown` maps to `None`, matching
/// [`@mbaudio.sniff`]'s "not an audio container" result.
fn map_format(format : @moontag.AudioFormat) -> @mbaudio.AudioFormat? {
  match format {
    @moontag.AudioFormat::Mp3 => Some(@mbaudio.AudioFormat::Mp3)
    @moontag.AudioFormat::Flac => Some(@mbaudio.AudioFormat::Flac)
    @moontag.AudioFormat::Mp4 => Some(@mbaudio.AudioFormat::Mp4)
    @moontag.AudioFormat::Ogg => Some(@mbaudio.AudioFormat::OggVorbis)
    @moontag.AudioFormat::Unknown => None
  }
}

///|
/// Render an error value for a human-readable message.
///
/// `@debug.to_string` is generic over `Debug`; this helper fixes the
/// parameter type to the built-in `Error` trait object, so `TagError`
/// (a suberror) is upcast and its structural `Debug` rendering is used.
fn error_to_string(error : Error) -> String {
  @debug.to_string(error)
}

///|
/// Read unified tag metadata from `bytes`.
///
/// Formats whose tags moontag can parse: MP3 (ID3v2 and APEv2), FLAC (Vorbis
/// Comment plus native PICTURE blocks), MP4/M4A (ilst), and Ogg (Vorbis or
/// Opus comment packets).
///
/// An untagged but recognised container is not an error: moontag returns an
/// empty `TrackInfo` with the detected format, so the result is `Ok` with all
/// text fields `None`. Unrecognised input is also `Ok`, with `format = None`.
///
/// A malformed tag (truncated, bad header, unsupported version, ...) is
/// reported as [`@mbaudio.AudioError::InvalidData`], carrying the debug
/// rendering of moontag's `TagError`.
pub fn read(bytes : Bytes) -> Result[TrackMetadata, @mbaudio.AudioError] {
  let info = @moontag.read_track_info(bytes) catch {
    error =>
      return Err(@mbaudio.AudioError::InvalidData(error_to_string(error)))
  }
  Ok({
    format: map_format(info.format),
    title: info.title,
    artist: info.artist,
    album: info.album,
    comment: info.comment,
    date: info.date,
    genre: info.genre,
    track: info.track,
    has_cover: info.has_cover,
  })
}
