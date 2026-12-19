' Off-device tests for source/utils/StreamLine.bs: the player's info lines,
' the same strings Apple TV's PlayerInfoBar draws (PlayerInfoText).

sub main()
    t = { passed: 0, failed: 0 }
    testMethod(t)
    testChip(t)
    testDetail(t)
    testReason(t)
    testResolution(t)
    testMeta(t)
    testTitleAndDate(t)
    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    same = false
    if type(actual) = type(expected) then same = (actual = expected)
    if same
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function texts(p as object) as string
    s = ""
    for each x in p
        s += x.text + "|"
    end for
    return s
end function

sub testMethod(t as object)
    eq(t, "direct play", StreamLine_method("DirectPlay", true), "directPlay")
    eq(t, "remux", StreamLine_method("DirectStream", true), "directStream")
    ' Apple: a transcode whose video is copied is a remux (isVideoDirect).
    eq(t, "audio-only transcode reads as a remux", StreamLine_method("Transcode", true), "directStream")
    eq(t, "re-encode", StreamLine_method("Transcode", false), "transcode")
    eq(t, "unknown is direct play", StreamLine_method(invalid, true), "directPlay")
    eq(t, "Original for direct play", StreamLine_label("directPlay"), "Original")
    eq(t, "Original for a remux", StreamLine_label("directStream"), "Original")
    eq(t, "Converted for a re-encode", StreamLine_label("transcode"), "Converted")
    eq(t, "green", StreamLine_dotColor("directPlay"), "#4CAF50FF")
    eq(t, "yellow", StreamLine_dotColor("directStream"), "#FFC107FF")
    eq(t, "orange", StreamLine_dotColor("transcode"), "#FF9800FF")
end sub

sub testChip(t as object)
    eq(t, "label only", StreamLine_chipText("Original", "", ""), "Original")
    eq(t, "with detail", StreamLine_chipText("Original", "4 Mbps", ""), "Original → 4 Mbps")
    eq(t, "with detail and reason", StreamLine_chipText("Converted", "1080p H264 8 Mbps", "bitrate limit"), "Converted → 1080p H264 8 Mbps (bitrate limit)")
    eq(t, "reason without detail", StreamLine_chipText("Converted", "", "subtitles"), "Converted (subtitles)")
end sub

sub testDetail(t as object)
    ' Direct play / remux: the source file's bitrate (Apple sourceBitrateDetail)
    eq(t, "direct: source rate", StreamLine_detail("directPlay", "", "", "3 Mbps", "4 Mbps"), "4 Mbps")
    eq(t, "direct: delivered when no source", StreamLine_detail("directStream", "", "", "3 Mbps", ""), "3 Mbps")
    ' Re-encode: target resolution, codec, delivered bitrate
    eq(t, "re-encode target", StreamLine_detail("transcode", "1080p", "H264", "8 Mbps", "20 Mbps"), "1080p H264 8 Mbps")
    eq(t, "re-encode, no target rate: source", StreamLine_detail("transcode", "720p", "HEVC", "", "4 Mbps"), "720p HEVC 4 Mbps")
    eq(t, "nothing known", StreamLine_detail("transcode", "", "", "", ""), "")
end sub

sub testReason(t as object)
    eq(t, "bitrate", StreamLine_reasonWord("ContainerBitrateExceedsLimit"), "bitrate limit")
    eq(t, "subs", StreamLine_reasonWord("SubtitleCodecNotSupported"), "subtitles")
    eq(t, "res", StreamLine_reasonWord("VideoResolutionNotSupported"), "resolution")
    eq(t, "unknown video", StreamLine_reasonWord("UnknownVideoStreamInfo"), "stream info")
    eq(t, "unmapped stays raw (Apple)", StreamLine_reasonWord("VideoRangeTypeNotSupported"), "VideoRangeTypeNotSupported")
    eq(t, "none", StreamLine_reasonWord(invalid), "")
    eq(t, "first of a list", StreamLine_firstReason("VideoCodecNotSupported,AudioCodecNotSupported"), "VideoCodecNotSupported")
    eq(t, "first of an encoded list", StreamLine_firstReason("AudioCodecNotSupported%2CContainerNotSupported"), "AudioCodecNotSupported")
    eq(t, "empty list", StreamLine_firstReason(""), "")
end sub

sub testResolution(t as object)
    eq(t, "4K wide scope", StreamLine_resolutionLabel(3840, 1600), "4K")
    eq(t, "1080p", StreamLine_resolutionLabel(1920, 1080), "1080p")
    eq(t, "720p", StreamLine_resolutionLabel(1280, 720), "720p")
    eq(t, "SD", StreamLine_resolutionLabel(720, 480), "480p")
    eq(t, "unknown", StreamLine_resolutionLabel(0, 0), "")
    eq(t, "no cap keeps source", StreamLine_targetResolution(3840, 2160, 0, 0), "4K")
    eq(t, "width cap scales", StreamLine_targetResolution(3840, 2160, 1920, 0), "1080p")
    eq(t, "height cap scales", StreamLine_targetResolution(3840, 2160, 0, 720), "720p")
    eq(t, "cap above source", StreamLine_targetResolution(1920, 1080, 3840, 2160), "1080p")
end sub

sub testMeta(t as object)
    chip = { method: "transcode", detail: "1080p H264 8 Mbps", reason: "bitrate limit" }
    p = StreamLine_metaParts("June 15, 2012", "1080p", "Finishes at 17:46", chip)
    eq(t, "Apple's order", texts(p), "June 15, 2012|·|1080p|·|Finishes at 17:46|·|Converted → 1080p H264 8 Mbps (bitrate limit)|")
    eq(t, "chip has the dot", p[6].dot, "#FF9800FF")
    eq(t, "date has no dot", p[0].dot, "")
    q = StreamLine_metaParts("", "", "", { method: "directPlay", detail: "", reason: "" })
    eq(t, "sparse: just the chip", texts(q), "Original|")
    r = StreamLine_metaParts("2010", "4K", "", invalid)
    eq(t, "no chip yet", texts(r), "2010|·|4K|")
end sub

sub testTitleAndDate(t as object)
    eq(t, "episode title", StreamLine_title("Episode", "Happiness", 1, 1, false), "S1:E1 · Happiness")
    eq(t, "movie title", StreamLine_title("Movie", "Heat", invalid, invalid, false), "Heat")
    eq(t, "youtube: no numbering", StreamLine_title("Episode", "A video", 2024, 17, true), "A video")
    eq(t, "long date", StreamLine_releaseDate("2012-06-23T00:00:00.0000000Z", 2012), "June 23, 2012")
    eq(t, "year fallback", StreamLine_releaseDate(invalid, 1995), "1995")
    eq(t, "nothing", StreamLine_releaseDate(invalid, invalid), "")
end sub
