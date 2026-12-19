' Off-device tests for source/utils/FileInfo.bs, run by tests/run.js against
' the transpiled module (with LanguagePrefs for language names). More > File
' Info: Apple's path line first ("Path not available" without one), then the
' source's container / size / bitrate and one line per stream.

sub main()
    t = { passed: 0, failed: 0 }

    testNoSource(t)
    testJellyfinSource(t)
    testPlexSource(t)
    testUnits(t)
    testNames(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    if type(actual) = type(expected) and actual = expected
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function joined(lines as object) as string
    out = ""
    for each l in lines
        if out <> "" then out = out + " | "
        out = out + l
    end for
    return out
end function

function dot() as string
    return " " + Chr(183) + " "
end function

sub testNoSource(t as object)
    ' A series or season has no file; Apple's alert says so.
    eq(t, "no source", joined(FileInfo_lines(invalid)), "Path not available")
    eq(t, "source without a path", joined(FileInfo_lines({ MediaStreams: [] })), "Path not available")
end sub

sub testJellyfinSource(t as object)
    ' Sizes over 2^31 arrive from ParseJSON as LongInteger, as from the server.
    src = ParseJSON("{""Path"":""/media/movies/Example (2020)/Example.mkv"",""Container"":""mkv"",""Size"":4212345678,""Bitrate"":25123456,""MediaStreams"":[" + "{""Type"":""Video"",""Codec"":""hevc"",""Width"":3840,""Height"":2160,""VideoRangeType"":""DOVIWithHDR10"",""BitRate"":24000000}," + "{""Type"":""Audio"",""Codec"":""truehd"",""Language"":""eng"",""Channels"":8,""BitRate"":4100000,""IsDefault"":true}," + "{""Type"":""Audio"",""Codec"":""ac3"",""Language"":""fre"",""Channels"":6,""BitRate"":640000}," + "{""Type"":""Subtitle"",""Codec"":""subrip"",""Language"":""eng"",""IsForced"":true,""IsExternal"":true}," + "{""Type"":""EmbeddedImage"",""Codec"":""mjpeg""}]}")
    lines = FileInfo_lines(src)
    eq(t, "line count (attachments skipped)", lines.count(), 6)
    eq(t, "path first", lines[0], "/media/movies/Example (2020)/Example.mkv")
    eq(t, "file line", lines[1], "File: MKV" + dot() + "4.2 GB" + dot() + "25.1 Mbps")
    eq(t, "video line", lines[2], "Video: HEVC" + dot() + "3840x2160" + dot() + "Dolby Vision / HDR10" + dot() + "24.0 Mbps")
    eq(t, "audio 1", lines[3], "Audio 1: English" + dot() + "Dolby TrueHD" + dot() + "7.1" + dot() + "4.1 Mbps" + dot() + "Default")
    eq(t, "audio 2", lines[4], "Audio 2: French" + dot() + "Dolby Digital" + dot() + "5.1" + dot() + "640 kbps")
    ' One subtitle: no number.
    eq(t, "subtitle", lines[5], "Subtitle: English" + dot() + "SRT" + dot() + "Forced" + dot() + "External")
end sub

' PlexMap.mediaSources' shape: no path, no per-stream bitrate, VideoRange.
sub testPlexSource(t as object)
    src = {
        Id: "1", Container: "mp4", Size: 1500000, Bitrate: 8000000
        MediaStreams: [
            { Index: 1, Type: "Video", Codec: "h264", Width: 1920, Height: 1080, VideoRange: "SDR" }
            { Index: 2, Type: "Audio", Codec: "aac", Language: "en", Channels: 2, IsDefault: false }
        ]
    }
    eq(t, "plex", joined(FileInfo_lines(src)), "Path not available | File: MP4" + dot() + "1.5 MB" + dot() + "8.0 Mbps | Video: H.264" + dot() + "1920x1080" + dot() + "SDR | Audio: English" + dot() + "AAC" + dot() + "Stereo")
end sub

sub testUnits(t as object)
    eq(t, "bytes", FileInfo_sizeText(512), "512 B")
    eq(t, "kb", FileInfo_sizeText(2048), "2.0 KB")
    eq(t, "tb", FileInfo_sizeText(ParseJSON("1234567890123")), "1.2 TB")
    eq(t, "no size", FileInfo_sizeText(invalid), "")
    eq(t, "zero size", FileInfo_sizeText(0), "")
    eq(t, "kbps rounds", FileInfo_bitrateText(127500), "128 kbps")
    eq(t, "mbps", FileInfo_bitrateText(8000000), "8.0 Mbps")
    eq(t, "no bitrate", FileInfo_bitrateText("8000000"), "")
end sub

sub testNames(t as object)
    eq(t, "pgs", FileInfo_codecName("hdmv_pgs_subtitle"), "PGS")
    eq(t, "pgssub", FileInfo_codecName("PGSSUB"), "PGS")
    eq(t, "unknown codec upper-cased", FileInfo_codecName("opus"), "OPUS")
    eq(t, "mono", FileInfo_channelsName(1), "Mono")
    eq(t, "odd layout", FileInfo_channelsName(3), "3ch")
    eq(t, "no channels", FileInfo_channelsName(invalid), "")
    eq(t, "dovi", FileInfo_rangeName({ VideoRangeType: "DOVI" }), "Dolby Vision")
    eq(t, "hdr10 type", FileInfo_rangeName({ VideoRangeType: "HDR10", VideoRange: "HDR" }), "HDR10")
    eq(t, "range fallback", FileInfo_rangeName({ VideoRange: "HDR" }), "HDR")
    eq(t, "unknown range", FileInfo_rangeName({ VideoRangeType: "Unknown" }), "")
    ' A stream with nothing the server filled in still gets a line.
    eq(t, "empty stream", FileInfo_streamText({ Type: "Audio" }), "Unknown")
end sub
