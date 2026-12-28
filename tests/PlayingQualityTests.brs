' Off-device tests for source/utils/PlayingQuality.bs: the line under the
' player's clock, "4K · Dolby Vision · Atmos". The rules are Apple's
' (sashimi-apple PlayingBadges), with what only a Roku can say.

sub main()
    t = { passed: 0, failed: 0 }
    testResolution(t)
    testRange(t)
    testSound(t)
    testText(t)
    testJellyfinFacts(t)
    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    a = FormatJson(actual)
    e = FormatJson(expected)
    if a = e
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": got "; a; " expected "; e
    end if
end sub

' A 4K Dolby Vision (HDR10 base) film with E-AC3 Atmos, played as it is, on a
' TV and receiver that take all of it.
function film() as object
    return {
        stream: {
            videoCopied: true, rangeType: "DOVIWithHDR10", width: 3840, height: 2160, outputWidth: 3840, outputHeight: 2160, trackUnsure: false
            audio: { codec: "eac3", channels: 6, atmos: true, copied: true, maxChannels: 0 }
        }
        segment: invalid
        audioFormat: "eac3"
        audioTrack: ""
        setTrack: ""
        display: { DolbyVision: true, Hdr10: true, Hdr10Plus: true, HLG: true }
        outputChannel: "5.1 surround"
        passthru: true
        atmosOutput: true
    }
end function

' A re-encode to 720p H.264 and stereo AAC.
function converted() as object
    f = film()
    f.stream.videoCopied = false
    f.stream.outputWidth = 1280
    f.stream.outputHeight = 720
    f.stream.audio = { codec: "eac3", channels: 6, atmos: true, copied: false, maxChannels: 2 }
    f.audioFormat = "aac"
    f.passthru = false
    return f
end function

function line(f as object) as string
    return PlayingQuality_text(PlayingQuality_badges(f), 0)
end function

sub testResolution(t as object)
    eq(t, "wide film is 4K", PlayingQuality_resolutionName(3840, 1600), "4K")
    eq(t, "1440p", PlayingQuality_resolutionName(2560, 1440), "1440p")
    eq(t, "wide 1080p", PlayingQuality_resolutionName(1920, 800), "1080p")
    eq(t, "720p", PlayingQuality_resolutionName(1280, 720), "720p")
    eq(t, "SD", PlayingQuality_resolutionName(720, 480), "480p")
    eq(t, "portrait as lying down", PlayingQuality_resolutionName(1080, 1920), "1080p")
    eq(t, "unknown", PlayingQuality_resolutionName(0, invalid), "")

    f = film()
    f.segment = { width: 1920, height: 1080 }
    eq(t, "what the player decodes wins", PlayingQuality_badges(f).resolution, "1080p")
    f.segment = { width: 0, height: 0 }
    eq(t, "an audio segment says nothing", PlayingQuality_badges(f).resolution, "4K")
    eq(t, "converted: the server's output", PlayingQuality_badges(converted()).resolution, "720p")
end sub

sub testRange(t as object)
    eq(t, "Dolby Vision", PlayingQuality_badges(film()).range, "Dolby Vision")
    f = film()
    f.display = { DolbyVision: false, Hdr10: true }
    eq(t, "HDR10 screen gets the base layer", PlayingQuality_badges(f).range, "HDR10")
    f.display = {}
    eq(t, "SDR screen says nothing", PlayingQuality_badges(f).range, "")
    f.display = invalid
    eq(t, "unknown screen says nothing", PlayingQuality_badges(f).range, "")
    f = film()
    f.stream.rangeType = "DOVI"
    f.display = { Hdr10: true }
    eq(t, "Dolby Vision without a base layer on HDR10", PlayingQuality_badges(f).range, "")
    f = film()
    f.stream.rangeType = "HDR10Plus"
    eq(t, "HDR10+", PlayingQuality_badges(f).range, "HDR10+")
    f.display = { Hdr10: true }
    eq(t, "HDR10+ on an HDR10 screen", PlayingQuality_badges(f).range, "HDR10")
    f = film()
    f.stream.rangeType = "HLG"
    eq(t, "HLG", PlayingQuality_badges(f).range, "HLG")
    f.stream.rangeType = "SDR"
    eq(t, "SDR adds nothing", PlayingQuality_badges(f).range, "")
    f.stream.rangeType = invalid
    eq(t, "unknown range", PlayingQuality_badges(f).range, "")
    eq(t, "converted video: no range from the file", PlayingQuality_badges(converted()).range, "")

    f = film()
    f.segment = { width: 3840, height: 2160, hdrModeStr: "hdr10" }
    eq(t, "the player's report wins", PlayingQuality_badges(f).range, "HDR10")
    f.segment.hdrModeStr = "none"
    eq(t, "the player says SDR", PlayingQuality_badges(f).range, "")
    f.segment.hdrModeStr = "unknown"
    eq(t, "the player doesn't know: the file's", PlayingQuality_badges(f).range, "Dolby Vision")
    f.segment.hdrModeStr = "dolby_vision"
    f.display = { Hdr10: true }
    eq(t, "reported Dolby Vision keeps the file's base layer", PlayingQuality_badges(f).range, "HDR10")
    f = converted()
    f.segment = { width: 1280, height: 720, hdrModeStr: "hlg10" }
    eq(t, "converted, but reported HLG", PlayingQuality_badges(f).range, "HLG")
end sub

sub testSound(t as object)
    eq(t, "Atmos passed through", PlayingQuality_badges(film()).sound, "atmos")
    f = film()
    f.passthru = false
    eq(t, "not passed through: channels", PlayingQuality_badges(f).sound, "6")
    f = film()
    f.atmosOutput = false
    eq(t, "output takes no Atmos", PlayingQuality_badges(f).sound, "6")
    f = film()
    f.audioFormat = ""
    eq(t, "nothing playing yet: no Atmos", PlayingQuality_badges(f).sound, "6")
    f = film()
    f.stream.audio.copied = false
    eq(t, "re-encoded audio is not Atmos", PlayingQuality_badges(f).sound, "6")
    f = film()
    f.stream.audio.atmos = false
    eq(t, "plain 5.1", PlayingQuality_badges(f).sound, "6")
    f.passthru = false
    f.outputChannel = "Stereo"
    eq(t, "stereo output downmixes", PlayingQuality_badges(f).sound, "2")
    f.outputChannel = "5.1 surround"
    f.stream.audio.channels = 8
    eq(t, "7.1 into a 5.1 output", PlayingQuality_badges(f).sound, "6")
    f.passthru = true
    eq(t, "7.1 passed through", PlayingQuality_badges(f).sound, "8")
    eq(t, "converted: the channels delivered", PlayingQuality_badges(converted()).sound, "2")
    f = film()
    f.stream.audio.channels = 3
    f.stream.audio.atmos = false
    eq(t, "a layout without a name", PlayingQuality_badges(f).sound, "")
    f = film()
    f.audioFormat = "none"
    eq(t, "silent", PlayingQuality_badges(f).sound, "")
    f = film()
    f.stream.trackUnsure = true
    eq(t, "Roku chose the track itself", PlayingQuality_badges(f).sound, "")
    f = film()
    f.setTrack = "2"
    f.audioTrack = "3"
    eq(t, "another track than asked", PlayingQuality_badges(f).sound, "")
    f = film()
    f.stream.audio = invalid
    eq(t, "no audio stream", PlayingQuality_badges(f).sound, "")
end sub

sub testText(t as object)
    d = Chr(183)
    b = PlayingQuality_badges(film())
    eq(t, "full", PlayingQuality_text(b, 0), "4K " + d + " Dolby Vision " + d + " Atmos")
    eq(t, "without sound", PlayingQuality_text(b, 1), "4K " + d + " Dolby Vision")
    eq(t, "without range", PlayingQuality_text(b, 2), "4K")
    eq(t, "converted", line(converted()), "720p " + d + " Stereo")
    f = film()
    f.stream = invalid
    eq(t, "nothing known", line(f), "")
    eq(t, "spoken", PlayingQuality_spoken(b), "4K, Dolby Vision, Dolby Atmos")
    f = film()
    f.atmosOutput = false
    eq(t, "spoken surround", PlayingQuality_spoken(PlayingQuality_badges(f)), "4K, Dolby Vision, 5.1 surround sound")
    eq(t, "spoken stereo", PlayingQuality_spoken(PlayingQuality_badges(converted())), "720p, Stereo")
end sub

sub testJellyfinFacts(t as object)
    video = { Type: "Video", Width: 3840, Height: 2160, VideoRangeType: "HDR10" }
    audio = { Type: "Audio", Codec: "eac3", Channels: 6, Profile: "Dolby Digital Plus + Dolby Atmos", BitRate: 768000 }
    f = PlayingQuality_jellyfin(video, audio, "", "DirectPlay", true)
    eq(t, "direct: the file", [f.videoCopied, f.rangeType, f.width, f.height, f.audio.channels, f.audio.atmos, f.audio.copied], [true, "HDR10", 3840, 2160, 6, true, true])
    audio.Profile = ""
    audio.AudioSpatialFormat = "DolbyAtmos"
    eq(t, "Atmos by spatial format", PlayingQuality_jellyfin(video, audio, "", "DirectPlay", true).audio.atmos, true)

    url = "/videos/a/master.m3u8?VideoCodec=h264,hevc&AudioCodec=eac3,ac3,aac&TranscodingMaxAudioChannels=6&AudioBitrate=768000&MaxWidth=1280&TranscodeReasons=VideoResolutionNotSupported"
    f = PlayingQuality_jellyfin(video, audio, url, "Transcode", false)
    eq(t, "re-encode: target size", [f.outputWidth, f.outputHeight], [1280, 720])
    eq(t, "re-encode: audio copied", f.audio.copied, true)

    eq(t, "an audio reason converts", PlayingQuality_jellyfin(video, audio, url + ",AudioCodecNotSupported", "Transcode", false).audio.copied, false)
    eq(t, "codec not in the list", PlayingQuality_jellyfin(video, audio, "/a?AudioCodec=aac", "Transcode", true).audio.copied, false)
    eq(t, "over the bitrate", PlayingQuality_jellyfin(video, audio, "/a?AudioCodec=eac3&AudioBitrate=384000", "Transcode", true).audio.copied, false)
    eq(t, "copy forbidden", PlayingQuality_jellyfin(video, audio, "/a?AudioCodec=eac3&AllowAudioStreamCopy=false", "Transcode", true).audio.copied, false)
    f = PlayingQuality_jellyfin(video, audio, "/a?AudioCodec=aac%2Cac3&TranscodingMaxAudioChannels=6&aac-audiochannels=2", "Transcode", true)
    eq(t, "converted to the encoder's channels", [f.audio.copied, f.audio.maxChannels], [false, 2])
    audio.Channels = 8
    f = PlayingQuality_jellyfin(video, audio, "/a?AudioCodec=eac3&TranscodingMaxAudioChannels=8", "Transcode", true)
    eq(t, "over no cap: copied", f.audio.copied, true)
    f = PlayingQuality_jellyfin(video, audio, "/a?AudioCodec=eac3&TranscodingMaxAudioChannels=6", "Transcode", true)
    eq(t, "over the channel cap", [f.audio.copied, f.audio.maxChannels], [false, 6])
    eq(t, "no streams", PlayingQuality_jellyfin(invalid, invalid, "", "DirectPlay", true).audio, invalid)
end sub
