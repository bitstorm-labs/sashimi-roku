' Off-device tests for source/utils/DeviceProfile.bs, the DeviceProfile sent
' with PlaybackInfo: what direct-plays, what transcodes, the codec limits and
' the subtitle burn-in rule, for the capability sets a Roku can report.

sub main()
    t = { passed: 0, failed: 0 }

    testEnvelope(t)
    testDirectPlay(t)
    testTranscode(t)
    testWidthAndHeight(t)
    testCodecProfiles(t)
    testSubtitles(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else if (type(actual) = "String" or type(actual) = "roString") and (type(expected) = "String" or type(expected) = "roString") and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

' A 4K Dolby soundbar setup, and the plain HD stick with no extras.
function fourK() as object
    return { ac3: true, eac3: true, aac6: true, hevc: true, h264Level: 51, surround: true, uhd: true, dolbyVision: true }
end function

function stick() as object
    return { ac3: false, eac3: false, aac6: false, hevc: false, h264Level: 41, surround: false, uhd: false, dolbyVision: false }
end function

function codecProfile(profile as object, kind as string, codec as string) as dynamic
    for each cp in profile.CodecProfiles
        if cp.Type = kind and cp.Codec = codec then return cp
    end for
    return invalid
end function

sub testEnvelope(t as object)
    p = DeviceProfile_build(8000000, fourK(), 0)
    eq(t, "the streaming cap is the caller's", p.MaxStreamingBitrate, 8000000)
    eq(t, "static bitrate", p.MaxStaticBitrate, 100000000)
    eq(t, "one direct-play profile", p.DirectPlayProfiles.count(), 1)
    eq(t, "one transcoding profile", p.TranscodingProfiles.count(), 1)
end sub

sub testDirectPlay(t as object)
    hd = DeviceProfile_build(0, stick(), 0).DirectPlayProfiles[0]
    eq(t, "no mkv: its start is slow", hd.Container, "mp4,m4v,mov")
    eq(t, "mkv for Always Play Original", DeviceProfile_build(0, stick(), 0, true).DirectPlayProfiles[0].Container, "mp4,m4v,mov,mkv")
    eq(t, "a stick without HEVC offers h264 only", hd.VideoCodec, "h264")
    eq(t, "and AAC/MP3 only: never DTS or TrueHD", hd.AudioCodec, "aac,mp3")
    full = DeviceProfile_build(0, fourK(), 0).DirectPlayProfiles[0]
    eq(t, "HEVC when decodable", full.VideoCodec, "h264,hevc")
    eq(t, "Dolby when the device says so", full.AudioCodec, "aac,mp3,ac3,eac3")
    eq(t, "no DTS unless the output takes it", Instr(1, FormatJson(DeviceProfile_build(0, fourK(), 0)), "dts") = 0, true)
    caps = fourK()
    caps.dts = true
    p = DeviceProfile_build(0, caps, 0)
    eq(t, "DTS is a second direct play", p.DirectPlayProfiles.count(), 2)
    if p.DirectPlayProfiles.count() = 2
        eq(t, "the first is unchanged", p.DirectPlayProfiles[0].AudioCodec, full.AudioCodec)
        eq(t, "mkv only", p.DirectPlayProfiles[1].Container + "/" + p.DirectPlayProfiles[1].AudioCodec, "mkv/dts")
    end if
    eq(t, "with its limits", codecProfile(p, "VideoAudio", "dts") <> invalid, true)
    eq(t, "never a transcode target", Instr(1, p.TranscodingProfiles[0].AudioCodec, "dts") = 0, true)
    eq(t, "never TrueHD", Instr(1, LCase(FormatJson(p)), "truehd") = 0, true)
end sub

sub testTranscode(t as object)
    hls = DeviceProfile_build(0, fourK(), 0).TranscodingProfiles[0]
    eq(t, "HLS in ts", hls.Container + "/" + hls.Protocol, "ts/hls")
    eq(t, "H.264 first, HEVC may be copied", hls.VideoCodec, "h264,hevc")
    eq(t, "surround goes out as Dolby then AAC", hls.AudioCodec, "ac3,eac3,aac")
    eq(t, "six channels", hls.MaxAudioChannels, "6")
    eq(t, "streaming context", hls.Context, "Streaming")
    low = DeviceProfile_build(0, stick(), 0).TranscodingProfiles[0]
    eq(t, "a stick re-encodes to H.264 only", low.VideoCodec, "h264")
    eq(t, "AAC stereo", low.AudioCodec + "/" + low.MaxAudioChannels, "aac/2")
end sub

sub testWidthAndHeight(t as object)
    hd = codecProfile(DeviceProfile_build(0, stick(), 0), "Video", "hevc")
    eq(t, "an HD device caps HEVC at 1080p", hd.Conditions.count(), 2)
    uhd = DeviceProfile_build(0, fourK(), 0)
    eq(t, "a 4K device has no size cap on HEVC", codecProfile(uhd, "Video", "hevc").Conditions[0].Property, "VideoRangeType")
    tier = DeviceProfile_build(0, fourK(), 1280)
    hevc = tier.CodecProfiles
    found = false
    for each cp in hevc
        if cp.Type = "Video" and cp.Codec = "hevc"
            for each c in cp.Conditions
                if c.Property = "Width" and c.Value = "1280" then found = true
            end for
        end if
    end for
    eq(t, "a quality tier's width limits HEVC", found, true)
    h264 = codecProfile(tier, "Video", "h264")
    widthCap = ""
    for each c in h264.Conditions
        if c.Property = "Width" then widthCap = c.Value
    end for
    eq(t, "and H.264", widthCap, "1280")
end sub

sub testCodecProfiles(t as object)
    h264 = codecProfile(DeviceProfile_build(0, fourK(), 0), "Video", "h264")
    props = []
    for each c in h264.Conditions
        props.push(c.Property)
    end for
    eq(t, "H.264 always has the decoder's own limits", props.Join(","), "VideoBitDepth,VideoProfile,VideoLevel")
    eq(t, "level 5.1 is written 51", h264.Conditions[2].Value, "51")
    eq(t, "a plain stick tops out at 4.1", codecProfile(DeviceProfile_build(0, stick(), 0), "Video", "h264").Conditions[2].Value, "41")
    eq(t, "the range profile rides with HEVC", codecProfile(DeviceProfile_build(0, fourK(), 0), "Video", "hevc") <> invalid, true)
    noHevc = DeviceProfile_build(0, stick(), 0)
    rangeOnly = false
    for each cp in noHevc.CodecProfiles
        if cp.Type = "Video" and cp.Codec = "hevc" and cp.Conditions[0].Property = "VideoRangeType" then rangeOnly = true
    end for
    eq(t, "no range profile without HEVC", rangeOnly, false)
    aac = codecProfile(DeviceProfile_build(0, stick(), 0), "VideoAudio", "aac")
    eq(t, "AAC held to stereo when the device can't do six", aac.Conditions[0].Value, "2")
    eq(t, "no AAC cap when the device decodes six-channel AAC", codecProfile(DeviceProfile_build(0, fourK(), 0), "VideoAudio", "aac") = invalid, true)
end sub

' Roku's own HLS-VTT rendering silently fails, so every text and image format
' is burned in by the server.
sub testSubtitles(t as object)
    subs = DeviceProfile_build(0, fourK(), 0).SubtitleProfiles
    allEncode = true
    formats = []
    for each s in subs
        formats.push(s.Format)
        if s.Method <> "Encode" then allEncode = false
    end for
    eq(t, "every subtitle format is burned in", allEncode, true)
    eq(t, "the formats", formats.Join(","), "srt,subrip,ass,ssa,vtt,webvtt,pgssub,pgs,dvdsub")
end sub
