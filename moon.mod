// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "OrisGo/mbaudio"

version = "0.0.1"

readme = "README.mbt.md"

repository = "https://github.com/OrisGo/mbaudio"

license = "Apache-2.0"

keywords = [ "audio", "decoder", "wasm", "wav", "flac", "mp3", "ogg", "opus" ]

preferred_target = "wasm"

description = "Unified wasm-first audio parsing API for MoonBit"

import {
  "Sakuraqwq1/moonaudio@0.3.2",
  "enanandesu/mp3@0.1.0",
  "LL728/moonvorbis@0.1.4",
  "LL728/moonopus@0.2.2",
  "milkbobo/ffmpeg-moonbit@0.5.0",
  "cp15695540483/moontag@0.2.1",
}
