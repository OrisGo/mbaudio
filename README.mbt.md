# OrisGo/mbaudio

A wasm-first, backend-agnostic audio parsing API for MoonBit. Existing pure
MoonBit decoders are wrapped behind one `AudioBuffer` / `AudioError` model,
with buffered, streaming, and metadata entry points.

## Packages

| Package | Purpose |
| --- | --- |
| `OrisGo/mbaudio` | Core types, `sniff`, buffered `AudioDecoder` |
| `OrisGo/mbaudio/backend/moonaudio` | WAV / AIFF / AU / native FLAC adapter |
| `OrisGo/mbaudio/backend/mp3` | MP3 adapter |
| `OrisGo/mbaudio/backend/vorbis` | Ogg Vorbis adapter |
| `OrisGo/mbaudio/backend/opus` | Ogg Opus adapter (CELT-only mono) |
| `OrisGo/mbaudio/backend/ffmpeg` | Optional broad backend: ADTS AAC, AAC in M4A/MP4, ALAC, Ogg FLAC, multichannel Opus |
| `OrisGo/mbaudio/metadata` | Unified tag reader backed by `moontag` |
| `OrisGo/mbaudio/all` | Lightweight auto-detect, buffered and streaming decode |
| `OrisGo/mbaudio/full` | `all` plus an FFmpeg fallback |

## Supported formats

### Lightweight `all`

| Format | Backend | Notes |
| --- | --- | --- |
| WAV, AIFF/AIFC, AU, FLAC | `Sakuraqwq1/moonaudio` | PCM/float, μ-law/A-law, `WAVE_FORMAT_EXTENSIBLE`, RIFX/RF64; native FLAC only |
| MP3 | `enanandesu/mp3` | MPEG-1/2/2.5 Layer III |
| Ogg Vorbis | `LL728/moonvorbis` | Ogg container + Vorbis |
| Ogg Opus | `LL728/moonopus` | CELT-only, mono, fullband config 28–31 |

### Optional `full`

| Format | How |
| --- | --- |
| AAC in raw ADTS (`.aac`) | `libavcodec` ADTS splitter + AAC-LC decoder |
| AAC in M4A / MP4 | `libavformat` facade (`Mov` demuxer) |
| ALAC in M4A / MOV | `libavformat.MediaFile` packets + `libavcodec` ALAC decoder |
| Ogg FLAC | `av_ogg_flac_open` reassembled to native FLAC + FLAC decoder |
| Stereo / multichannel Ogg Opus | Dedicated Ogg demux + FFmpeg multistream decoder; tested with real 5.1 mapping-family-1 audio at 20 ms and 60 ms framing, including channel order and presentation length; the lightweight Opus backend is mono-only |

`full` tries the lightweight backend first and falls back to FFmpeg when the
lighter decoder cannot handle the stream. Unknown magic bytes go straight to
FFmpeg. The generic facade wires AAC, Opus, and 16-bit PCM; ADTS AAC, ALAC, and
Ogg FLAC use dedicated paths in `backend/ffmpeg`. `sniff` reports Ogg FLAC as
`OggFlac`; the lightweight `all` package returns `UnsupportedFormat` for it,
while `full` decodes it through the dedicated path.

### Backend design: `all` vs `full`

The two aggregates intentionally have different scopes:

- `all` only links pure-MoonBit adapters and keeps the FFmpeg port out of the
  build. Its Ogg Opus backend (`LL728/moonopus`) is CELT-only and mono, so a
  valid stereo or 5.1 Opus file is **expected to fail** there with a clear
  mono-only error. That is a deliberate size/licensing trade-off, not a
  decoder regression.
- `full` adds the optional FFmpeg backend. Its multistream Opus path reads the
  `OpusHead` stream/channel map, decodes every logical stream, and applies
  pre-skip plus final-granule trimming. Use `full` when stereo or multichannel
  Opus matters.

In short: a 5.1 Ogg Opus file failing in `all` and succeeding in `full` is the
designed behaviour.

> The optional `full` package depends on `milkbobo/ffmpeg-moonbit` 0.5.0+
> (the latest published release at the time of writing;
> LGPL-2.1-or-later), which carries a patent notice for AAC/H.264/HEVC.
> Evaluate this dependency before commercial distribution. The lightweight
> `all` package does not import or link the FFmpeg backend.

## Buffered decode

Import only the backend you need, or use `all` / `full` for auto-detection:

```moonbit nocheck
///|
// moon.pkg
import {
  "OrisGo/mbaudio",
  "OrisGo/mbaudio/all", // or "OrisGo/mbaudio/full"
}
```

```moonbit nocheck
///|
fn show_audio(bytes : Bytes) -> Unit {
  match @all.decode(bytes) {
    Ok(audio) =>
      println(
        "\{audio.sample_rate} Hz, \{audio.channels} ch, \{audio.frames()} frames",
      )
    Err(error) => println(error.message())
  }
}
```

Swap `@all` for `@full` to enable the FFmpeg fallback. Inspect the format
without decoding:

```moonbit nocheck
match @mbaudio.sniff(bytes) {
  Some(format) => println(format.to_name())
  None => println("unrecognised audio format")
}
```

## Unified decoder

`@all.decoder` and `@full.decoder` return an `AudioDecoder` with the same
interface for every format:

```moonbit nocheck
///|
fn read_in_chunks(bytes : Bytes) -> Unit {
  match @all.decoder(bytes) {
    Ok(decoder) => {
      let info = decoder.info()
      println(
        "\{info.sample_rate} Hz, \{info.channels} ch, \{info.frames} frames",
      )
      while !decoder.is_done() {
        match decoder.next(1024) {
          Some(samples) =>
            // Interleaved f32 samples for up to 1024 frames.
            ignore(samples)
          None => break
        }
      }
    }
    Err(error) => println(error.message())
  }
}
```

`AudioDecoder` is buffered: opening it decodes the whole input once, then
`next(max_frames)` walks a frame cursor over the PCM. `seek(frame)`,
`reset()`, `position()`, `remaining_frames()`, and `next_buffer(max_frames)`
are also available.

## Streaming decoder

`@all.streaming_decoder` is a push-based decoder for code that receives
compressed bytes incrementally:

```moonbit nocheck
///|
fn stream_audio(chunks : Array[Bytes]) -> Unit {
  let decoder = @all.streaming_decoder(None) // or Some(format)
  for chunk in chunks {
    match decoder.push(chunk) {
      Ok(_) => ()
      Err(error) => println(error.message())
    }
    match decoder.next(1024) {
      Ok(Some(samples)) =>
        // Interleaved f32 frames; Ok(Some([])) means "need more input".
        ignore(samples)
      Ok(None) => break
      Err(error) => println(error.message())
    }
  }
  match decoder.finish() {
    Ok(_) => ()
    Err(error) => println(error.message())
  }
}
```

- **True incremental decoding**: MP3 and Ogg Vorbis.
- **Buffered fallback**: WAV, AIFF, AU, native FLAC, and Ogg Opus accumulate
  input and decode on `finish`; they are not low-memory streaming.
- `next` returns `Ok(Some([]))` when no frame is currently available,
  `Ok(None)` after `finish` when fully drained, and typed errors for malformed
  or truncated streams.
- `info().frames` and `duration_seconds` are `0` for truly streamed formats;
  total length is unknown until the end. `format()` may be `None` while
  sniffing is undecided.

## Metadata

The optional `metadata` package reads ID3v2/APEv2, Vorbis Comment, and MP4 ilst
tags through `cp15695540483/moontag`:

```moonbit nocheck
///|
// moon.pkg: "OrisGo/mbaudio/metadata" @metadata
fn show_tags(bytes : Bytes) -> Unit {
  match @metadata.read(bytes) {
    Ok(metadata) => {
      match metadata.title {
        Some(title) => println(title)
        None => println("untitled")
      }
      if metadata.has_cover {
        println("cover art present")
      } else {
        println("no cover art")
      }
    }
    Err(error) => println(error.message())
  }
}
```

`TrackMetadata` exposes `format`, `title`, `artist`, `album`, `comment`,
`date`, `genre`, `track`, and `has_cover`. Untagged but recognised files return
`Ok` with empty fields. moontag reports a single `Ogg` format, which maps to
`OggVorbis`; use `@mbaudio.sniff` when the exact Ogg codec matters.

## Canonical sample format

`AudioBuffer` stores interleaved f32 samples normalised to `[-1.0, 1.0]`.
Frame `f`, channel `c` is at `samples[f * channels + c]`. This is the common
denominator of the wasm-compatible backends; 32-bit integer PCM may lose its
lowest bits when converted to f32.

## Verification

```sh
moon test
moon test --target wasm
moon test --target wasm-gc
moon build --target wasm
```

The wasm compatibility matrix for the ecosystem libraries lives in
[`docs/format-support.md`](docs/format-support.md).
