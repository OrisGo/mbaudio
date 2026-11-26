# OrisGo/mbaudio

A wasm-first, backend-agnostic audio parsing API for MoonBit. Existing pure
MoonBit decoders are wrapped behind one `AudioBuffer` / `AudioError` model and a
single `decode` entry point.

## Supported formats (lightweight `all` package)

| Format | Backend | Notes |
| --- | --- | --- |
| WAV, AIFF/AIFC, AU, FLAC | `Sakuraqwq1/moonaudio` | PCM/float, μ-law/A-law, `WAVE_FORMAT_EXTENSIBLE`, RIFX/RF64; native FLAC only (no Ogg FLAC) |
| MP3 | `enanandesu/mp3` | MPEG-1/2/2.5 Layer III |
| Ogg Vorbis | `LL728/moonvorbis` | Ogg container + Vorbis |
| Ogg Opus | `LL728/moonopus` | CELT-only, mono, fullband config 28–31; SILK/hybrid/stereo are not supported by the upstream decoder |

AAC and MP4/M4A are recognised by `sniff` but are not decoded by the
lightweight `all` package. The optional FFmpeg backend would cover them; see
[`docs/format-support.md`](docs/format-support.md).

## Packages

| Package | Purpose |
| --- | --- |
| `OrisGo/mbaudio` | Core types, `sniff`, no codec dependency |
| `OrisGo/mbaudio/backend/moonaudio` | WAV / AIFF / AU / native FLAC adapter |
| `OrisGo/mbaudio/backend/mp3` | MP3 adapter |
| `OrisGo/mbaudio/backend/vorbis` | Ogg Vorbis adapter |
| `OrisGo/mbaudio/backend/opus` | Ogg Opus adapter |
| `OrisGo/mbaudio/all` | Auto-detect and decode with all lightweight backends |

Import only the backend you need, or use `all` for auto-detection:

```moonbit nocheck
///|
// moon.pkg
import {
  "OrisGo/mbaudio",
  "OrisGo/mbaudio/all",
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

Inspect the format without decoding:

```moonbit nocheck
match @mbaudio.sniff(bytes) {
  Some(format) => println(format.to_name())
  None => println("unrecognised audio format")
}
```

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
