///|
// FFmpeg 9.0.2 libopus, 48 kHz, 0.1 s, mapping family 1, 256 kbit/s.
// Native-order channel tones: 220, 330, 440, 60, 550, 660 Hz.
// Generated with:
// ffmpeg -f lavfi -i 'aevalsrc=0.1*sin(2*PI*220*t)|0.1*sin(2*PI*330*t)|0.1*sin(2*PI*440*t)|0.1*sin(2*PI*60*t)|0.1*sin(2*PI*550*t)|0.1*sin(2*PI*660*t):s=48000:d=0.1:c=5.1' -c:a libopus -mapping_family 1 -b:a 256k fixture.ogg
let fixture_opus_51 : Bytes = @base64.decode_lossy(
  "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" +
  "+0IvgXp7a5nj2P7/+2I=",
)

///|
test "full decodes real 5.1 Ogg Opus" {
  let audio = expect_audio(fixture_opus_51, @mbaudio.AudioFormat::OggOpus)
  assert_eq(audio.channels, 6)
  assert_eq(audio.sample_rate, 48000)
  assert_eq(audio.frames(), 4800)
  assert_true(has_signal(audio))
  // Check native order FL, FR, FC, LFE, BL, BR, including an independent
  // low-frequency LFE. An upmix, swapped map or silent channel must fail.
  let frequencies = [220.0, 330.0, 440.0, 60.0, 550.0, 660.0]
  for channel in 0..<6 {
    let mut error = 0.0
    let mut energy = 0.0
    for frame in 480..<4320 {
      let expected = 0.1 *
        @math.sin(
          2.0 * @math.PI * frequencies[channel] * frame.to_double() / 48000.0,
        )
      let actual = audio.samples[frame * 6 + channel].to_double()
      error += (actual - expected) * (actual - expected)
      energy += expected * expected
    }
    assert_true(error / energy < 0.05, msg="incorrect Opus channel \{channel}")
  }
  // The direct backend and both public full entry points share the result.
  let direct = @backend_ffmpeg.decode(fixture_opus_51).unwrap()
  assert_eq(direct.samples, audio.samples)
  let explicit = decode_as(fixture_opus_51, @mbaudio.AudioFormat::OggOpus).unwrap()
  assert_eq(explicit.samples, audio.samples)
  let buffered = decoder(fixture_opus_51).unwrap()
  assert_eq(buffered.info().channels, 6)
  assert_eq(buffered.info().frames, 4800)
  assert_eq(buffered.next(17).unwrap(), audio.samples[0:102].to_owned())
  buffered.seek(4799)
  assert_eq(buffered.next(17).unwrap(), audio.samples[28794:].to_owned())
  assert_true(buffered.next(1) is None)
}

///|
// FFmpeg 9.0.2 libopus, 48 kHz, 0.1 s, mapping family 1, 192 kbit/s, 60 ms
// frames. Native-order channel tones: 220, 330, 440, 60, 550, 660 Hz.
// This file is valid RFC 7845 audio, but ffmpeg-moonbit 0.4.0 parsed the whole
// multistream packet as a single Opus packet while computing durations and
// rejected it with "CBR payload not divisible by frame count".
// Generated with:
// ffmpeg -f lavfi -i 'aevalsrc=0.1*sin(2*PI*220*t)|0.1*sin(2*PI*330*t)|0.1*sin(2*PI*440*t)|0.1*sin(2*PI*60*t)|0.1*sin(2*PI*550*t)|0.1*sin(2*PI*660*t):s=48000:d=0.1:c=5.1' -c:a libopus -mapping_family 1 -b:a 192k -frame_duration 60 fixture60.ogg
let fixture_opus_51_60ms : Bytes = @base64.decode_lossy(
  "T2dnUwACAAAAAAAAAABL8dJSAAAAANPqQSUBG09wdXNIZWFkAQY4AYC7AAAAAAEEAgAEAQIDBU9n" +
  "Z1MAAAAAAAAAAAAAS/HSUgEAAAB10kFTATxPcHVzVGFncwwAAABMYXZmNjMuMS4xMDIBAAAAHAAA" +
  "AGVuY29kZXI9TGF2YzYzLjEuMTAyIGxpYm9wdXNPZ2dTAAT4EwAAAAAAAEvx0lICAAAAgoo+EAz/" +
  "/////53//////5//A698m71fT3i9LgHso/g9dS5iz4QkqlAu3l85RPEKuL21mnVeqvoUA9F3d0yD" +
  "8XbzdvV3DMd6hYgW5R68Zks1sqhWzzuWu9YQgOuuQiRXtugyMkeqrEyasLvI6lQMrpPyOie2IIpy" +
  "KqoN2tGHUP7IoETg0VyaZ7+xW3wSBV1ggUH4FGwubmiVTLcG1Jy7DqnbwZxQbQnbT+Fbzy7VRxNT" +
  "PWtpxpAIMprsLVgYPG5AbqvY183ti31YuKKOrYJPUvCtcv0+WV1DcWN4zHOgBp8QWRKZWP23DyCF" +
  "B8riRzoVgXrvHj3PVhu9ymsEDmfn1VepKPNyWUSO0ziERb1Zc4oxOqfqsFnbJBWbK54P1r9ZeH41" +
  "FSOSWGGSWkY0yFx42QOwpk0iXAho9FkEFFhxggAo3panBxtRZgbkMbveSL8EXNrs5l5Ml//GWfx2" +
  "1jpKPCuaZCbzMO5ERE7TcY56us0mtdZxHgUODTIn0gQKQAMLTfw5wiisEL+thOHSzfhqO6EAbr1Y" +
  "B0dlcxR++mexbDqIY24PAuZzZCvkou8gpnMC4dFBJgkjBvvDBYO9cf145uqBUjkfc2QraKWVmjm7" +
  "9NvqXdYphNPJBS+yFYKwJScCQiSIk5q3I0/TBB5qRINIV6rzUPyfSdfZG/ptTO4D+Ytp9DtIifEe" +
  "C/lnkHgRMdbn6b2C1Sh3bdsDwPDFV4lrzrX/A6+1KW0cT7dKL8D8EzVqvGCVp4LcL2KA40EZ5fmD" +
  "x9hW+re6Kfx5BEe43JSJDa/rPnrtFqAWg/qIcX2CD3JDNUWNyLk2IT1ZPu3i4oNmrjiwCc+IMy+a" +
  "pRne3u75TvRDn0iL5XvkfMRX7Mh/1YeNkUCFLyB8Dz+ttRT9FZnakYn+6u1sksmI4o+BNkzSqEpa" +
  "QN7GuiXM1xlnLtobwvD9DteCKZ7GjORnBzyG+PqDKeMOspBeaLzjgWVkZAAF02rdIq+7tlbcPfBK" +
  "nyBdjOLE8IfhLuRQQxpLbUpBSUPa4g7T2s1QW+5x7swBDGIFoTT5ctKSz6RTc5+SnRsQFUhShFbf" +
  "RpUTSQbYPGO8klJJQkjZB/YUTjxkf2cB36lfbHpOUVEYuwqVvWLQnR86fSZq9FvdAvHBxUQbZiZN" +
  "tK2T1BgSG3AX9vJroLsR3iTOKvn0jfVDlV0bcM+hoHxMW/LxCrGkYh2s4/gId7ihukqfdmsRASCp" +
  "v5rwjNgoDoq4c2RmcgJuAaTPFMxWPBj1KQ2DQKYTrCasSTMkDgl0ywhcPNg4ip4X2zs28GIgZhbY" +
  "JwaZSHdIMFbPjY1G8UMif4p3lHWpdqH1Y084TI0HUoWw9JAyzV8ANWP6tybf/I1Tna3A13M+kgPU" +
  "hHfbKEZloUV2NtpzKb5z03UL75ZCLMV7zQc1UoZOH8KFb+NgzUgW5Qr7A21yRMlkxUYwyijK3yo1" +
  "izJRzRDNvzTe3RJCMRxWQggQnlXWkabDWEKpQcXGm4LqWDqwu1rTYZ+aHkjcJQvX4jGlQJZQDiFq" +
  "FEFyrTd7eOzq3cMH4wPzU76b9kTnE5aCKr9YeHS0H8f50YXeu8VasaHlYBwrXIml2N6Kg60kP2yK" +
  "Zqn74yYeYdEvW5LgqqCq/HL0QiyhyBNAOeJJrkkAH8uxzsbnGUNdZyLZovpcB29b9Wgzxk2l/UpE" +
  "hq3o7qupAZoXuCMEfSP7ehoS1B75Bm0fMDUyVaR5KER37rGh5dwJvR8pbllrwn6Jm/WseakxeGrH" +
  "spaiCN9ZotYlnLtyCWQtM6MGA+DdUPQBW/XzskCAnH8ozajS9p1PoQNy+5c0DcufsKYuCQHjG9Vz" +
  "NeE70blG3pTZs0t1OzxZAyR1azRpnZLP3fqM2e6bgw0OhOpeq+0vHGj/6yAA4Ot5LtV9j/RhOa04" +
  "AH0h72m3YfHHoEA74CIk/00e/wOv1kEC/c+iEXLQIYzZlUlPo17k9WoOfZ/x7ARqsfQPSf6w+Gdo" +
  "SmlicA9U/VBSU292dOV6cY25/rQSG/NWwKDdNjr/ipymN9OVzz71fUXDjaIvWmkzyWW1ajercNmu" +
  "0hA/tSllYxGAANIXrOBJkNq+dVw3DFHboEdE1DgtsRdRJzQEUv1mUyPtV7SoaXPMi++lrhavTz17" +
  "54LAggu4oESYLYuW5bbn0qevbyRltaIutddH05xXQmnHmdLEu3NIEWv5hV89Dm8bBWZa+cnK5o4q" +
  "8HeaixpGAMhvMcZGAWVg64Sg8xK7G8pwJZkMyAOgPPOZgmPYhOeINdIxdZN+U7psjiiu+m21J/5z" +
  "Khr6A/FMFClsAFMyydzLRrDsH+w1WRIiVdideyiPe2EccHNqd6E9f7n9UaI6lc8nea/N233QdFfG" +
  "FTTdHA5VVs7DZrxrb6nDbDn3I59KCGHqKHcd9rV9XV4Owb0XV/kfkmgshAeppGmMSp7CQpkHSkO6" +
  "+e6rY2hhD9TaTft7XDcK3vViwriAaBMborDd4Z6qS9I02e3CQT4eaxsmSaf6E5HS/fLOAv+YkgV0" +
  "GRBFpolvbQc0h/pmELRmELViylpdp/R9md+MUzX03KVj2XzaRKA183jjadMkrQUD+FdemtUcQn9F" +
  "ZL3U0vdtoLuMk7wnTmzPQZKYey029kErbI5FBe9fN21+/wOvsZLmtsDv6mAB5awXfP0OHA6kzKVo" +
  "lBmtyH6mUTf+LJ11XixQq4BB4CaxfEflF4Juk7X8CtghIUw4zP9Yz3ZPaY82FysSY9K0wsa4/S0o" +
  "o95uFmZtSX876StLtukCjut0JouIfVhA9zJhFOigRWmLAFJNKQ1KOyRhj9ne1JwM+8dUJoj4l8dQ" +
  "aqeWu297jb6W4HmfHH3TnlQl+hPghEx5Q/sOx427YvmEhbjRD+p7CrGRwGBB/DuZyOCHZbO4OAYL" +
  "zsTJeiVst7HXjOeFNsrwt+dNkpYm1G1jZfGYOjU6axCkIrR//7hx37vCdINccwzbGJ+A6p/n8+J1" +
  "j39BEhlSrH9Blx6V4YFPrIF+5Djwy8SeZcUZtmXwmRYupcGtgZ+wU0hqtMarDH7X6yTgabv1Qnw8" +
  "ssFUG4qZiWdnZhp9LcD6g8M/pqSX9/oT4IeN6sf7l1+Wu6M5rOHdz2fmewp8qXk3NWjSq1N1Uw6l" +
  "hdMJO5UAHE2o8GvhnRnF9lznoRokqLcsE77zOx0evC0opaAGrsC5Y9LlsPcSxwgZoNL86TMIw07w" +
  "bllqJk10AkLlqbfjEjZpN6QgKjH9l9zeJtJOjhuASOtfOoQNPFuGd1QOAzxu0uw5XsiLzBNSFnq1" +
  "MmeoSVQ4aai35NM8ZpTKz8eoJgFiCkktzOFHAlvRgzM4azvu3LO1fSXMfzuweWiu+wNtsEV9ajoa" +
  "XoNeuH2uRVIsr6lyP4fXsm+BMSyjWsVgjxP0ztb5+x1qyN8pUVTQqFvO0mq8ht1nkDfsWv7jEhpe" +
  "/QE2QyQKR/TgR0htYtXnspGab21nmEJEo3+g64GqgVML3d25n7/pVPmrd0177q/pIEmXLN9VwSCL" +
  "abtovQ/adPDGQhVV0T5x7OjBVCeenhWZFA2EfNblfm58hEmXOcpB738tT9fejyuHeSmR7PAJXsy4" +
  "HS/My4EXlU8mw3uzM+vEVGzoq1S7J5pOe9ElAc9vxmFUc0BD+o5PJe58sYQFKFNWmOgwJfWKXc5C" +
  "w79fxBG8geYohr97RUKIemdfrAd4yjJZnZC3iKxITljv3GfHIXlDiPE1QaH6uJC4yS88aaFF4+qH" +
  "cRhWY91NYEd0CUrZtk5vlusiI+jNsB2+IHW+tzOLHCZgKyAsm4MPD+t5UcAoBYgWNcyD5fjtIO+M" +
  "S5TgoJ7TfO4SGvzNIoQ50OLT8EkLIAN93/7Q",
)

///|
test "full decodes 5.1 Ogg Opus with 60 ms frames" {
  let audio = expect_audio(fixture_opus_51_60ms, @mbaudio.AudioFormat::OggOpus)
  assert_eq(audio.channels, 6)
  assert_eq(audio.sample_rate, 48000)
  assert_eq(audio.frames(), 4800)
  assert_true(has_signal(audio))
  // Same native channel order check as the 20 ms fixture. The longer frames
  // exercise multistream packet parsing rather than the 20 ms packet layout.
  let frequencies = [220.0, 330.0, 440.0, 60.0, 550.0, 660.0]
  for channel in 0..<6 {
    let mut error = 0.0
    let mut energy = 0.0
    for frame in 480..<4320 {
      let expected = 0.1 *
        @math.sin(
          2.0 * @math.PI * frequencies[channel] * frame.to_double() / 48000.0,
        )
      let actual = audio.samples[frame * 6 + channel].to_double()
      error += (actual - expected) * (actual - expected)
      energy += expected * expected
    }
    assert_true(
      error / energy < 0.05,
      msg="incorrect 60 ms Opus channel \{channel}",
    )
  }
  let direct = @backend_ffmpeg.decode(fixture_opus_51_60ms).unwrap()
  assert_eq(direct.samples, audio.samples)
}
