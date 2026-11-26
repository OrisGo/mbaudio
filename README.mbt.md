# OrisGo/mbaudio

A wasm-first, backend-agnostic audio parsing API for MoonBit. Existing pure
MoonBit decoders are wrapped behind one `AudioBuffer` / `AudioError` model and a
single `decode` entry point.

## Packages

| Package | Purpose |
| --- | --- |
| `OrisGo/mbaudio` | Core types, `sniff`, no codec dependency |
| `OrisGo/mbaudio/backend/moonaudio` | WAV / AIFF / AU / native FLAC adapter |
| `OrisGo/mbaudio/backend/mp3` | MP3 adapter |
| `OrisGo/mbaudio/backend/vorbis` | Ogg Vorbis adapter |
| `OrisGo/mbaudio/backend/opus` | Ogg Opus adapter (CELT-only mono) |
| `OrisGo/mbaudio/backend/ffmpeg` | Optional broad backend: ADTS AAC, AAC in M4A/MP4, multichannel Opus |
| `OrisGo/mbaudio/all` | Lightweight auto-detect and decode |
| `OrisGo/mbaudio/full` | `all` plus an FFmpeg fallback |

## Supported formats

### Lightweight `all`

| Format | Backend | Notes |
| --- | --- | --- |
| WAV, AIFF/AIFC, AU, FLAC | `Sakuraqwq1/moonaudio` | PCM/float, μ-law/A-law, `WAVE_FORMAT_EXTENSIBLE`, RIFX/RF64; native FLAC only (no Ogg FLAC) |
| MP3 | `enanandesu/mp3` | MPEG-1/2/2.5 Layer III |
| Ogg Vorbis | `LL728/moonvorbis` | Ogg container + Vorbis |
| Ogg Opus | `LL728/moonopus` | CELT-only, mono, fullband config 28–31 |

### Optional `full`

| Format | How |
| --- | --- |
| AAC in raw ADTS (`.aac`) | `libavcodec` ADTS splitter + AAC-LC decoder |
| AAC in M4A / MP4 | `libavformat` facade (`Mov` demuxer) |
| Stereo / multichannel Ogg Opus | `libavformat` facade fallback; the lightweight Opus backend is mono-only |

`full` tries the lightweight backend first and falls back to FFmpeg when the
lighter decoder cannot handle the stream. Unknown magic bytes go straight to
FFmpeg. The facade currently wires AAC, Opus, and 16-bit PCM; other codecs in
the FFmpeg port are not exposed by this package yet.

> The optional `full` package depends on `milkbobo/ffmpeg-moonbit`
> (LGPL-2.1-or-later), which carries a patent notice for AAC/H.264/HEVC.
> Evaluate this dependency before commercial distribution. The lightweight
> `all` package does not import or link the FFmpeg backend.

## Usage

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
are also available. A true streaming backend can implement the same interface
later without changing callers.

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
