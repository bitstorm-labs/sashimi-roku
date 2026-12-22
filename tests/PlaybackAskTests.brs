' Off-device tests for source/utils/PlaybackAsk.bs: what the Jellyfin handler
' decides around its PlaybackInfo requests.

sub main()
    t = { passed: 0, failed: 0 }
    testUncapped(t)
    testPlaceInFile(t)
    testWantsCopy(t)
    testAnswers(t)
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

sub testUncapped(t as object)
    eq(t, "originals on Auto", PlaybackAsk_uncapped(true, false, false, false), true)
    eq(t, "a picked quality wins", PlaybackAsk_uncapped(true, false, false, true), false)
    eq(t, "burned subtitle", PlaybackAsk_uncapped(true, true, false, false), false)
    eq(t, "forced transcode", PlaybackAsk_uncapped(true, false, true, false), false)
    eq(t, "setting off", PlaybackAsk_uncapped(false, false, false, false), false)
    eq(t, "no cap to raise", PlaybackAsk_reportedCap(true, 11000000), 0)
    eq(t, "the cap in force", PlaybackAsk_reportedCap(false, 11000000), 11000000)
end sub

function stream(kind as string, index as integer, external as boolean) as object
    return { Type: kind, Index: index, IsExternal: external }
end function

' Jellyfin's numbering with files beside the mkv: they come first.
sub testPlaceInFile(t as object)
    plain = { DefaultAudioStreamIndex: 1, MediaStreams: [stream("Video", 0, false), stream("Audio", 1, false), stream("Audio", 2, false)] }
    eq(t, "default track", PlaybackAsk_placeInFile(plain, PlaybackAsk_playedAudio(plain, invalid)), 1)
    eq(t, "picked track", PlaybackAsk_placeInFile(plain, PlaybackAsk_playedAudio(plain, 2)), 2)
    eq(t, "no such track", PlaybackAsk_placeInFile(plain, PlaybackAsk_playedAudio(plain, 9)) = invalid, true)

    srt = { DefaultAudioStreamIndex: 2, MediaStreams: [stream("Subtitle", 0, true), stream("Video", 1, false), stream("Audio", 2, false), stream("Audio", 3, false)] }
    eq(t, "an external subtitle", PlaybackAsk_placeInFile(srt, PlaybackAsk_playedAudio(srt, invalid)), 1)
    eq(t, "and the second track", PlaybackAsk_placeInFile(srt, PlaybackAsk_playedAudio(srt, 3)), 2)

    dub = { MediaStreams: [stream("Audio", 0, true), stream("Subtitle", 1, true), stream("Video", 2, false), stream("Audio", 3, false)] }
    eq(t, "external audio and subtitle", PlaybackAsk_placeInFile(dub, PlaybackAsk_playedAudio(dub, 3)), 1)
    eq(t, "the external one is not in the file", PlaybackAsk_placeInFile(dub, PlaybackAsk_playedAudio(dub, 0)) = invalid, true)

    after = { MediaStreams: [stream("Video", 0, false), stream("Audio", 1, false), stream("Subtitle", 2, true)] }
    eq(t, "external listed last", PlaybackAsk_placeInFile(after, PlaybackAsk_playedAudio(after, 1)), 1)
    gap = { MediaStreams: [stream("Video", 0, false), stream("Audio", 2, false)] }
    eq(t, "a stream Jellyfin leaves out", PlaybackAsk_placeInFile(gap, PlaybackAsk_playedAudio(gap, 2)), 2)
    eq(t, "no streams", PlaybackAsk_playedAudio({}, 1) = invalid, true)
end sub

function mp4(audios as integer) as object
    ms = { Container: "mov,mp4,m4a", MediaStreams: [stream("Video", 0, false)] }
    for i = 1 to audios
        ms.MediaStreams.push(stream("Audio", i, false))
    end for
    return ms
end function

sub testWantsCopy(t as object)
    eq(t, "two audio tracks", PlaybackAsk_wantsCopy(mp4(2)), true)
    eq(t, "one", PlaybackAsk_wantsCopy(mp4(1)), false)
    one = mp4(1)
    one.MediaStreams.push(stream("Audio", 5, true))
    eq(t, "one and an external one", PlaybackAsk_wantsCopy(one), false)
    mkv = mp4(2)
    mkv.Container = "mkv"
    eq(t, "an mkv's can be chosen", PlaybackAsk_wantsCopy(mkv), false)
    sent = mp4(2)
    sent.TranscodingUrl = "/videos/1/master.m3u8"
    eq(t, "already a stream", PlaybackAsk_wantsCopy(sent), false)
    p5 = mp4(2)
    p5.MediaStreams[0].VideoRangeType = "DOVI"
    eq(t, "Dolby Vision Profile 5 stays", PlaybackAsk_wantsCopy(p5), false)
    eq(t, "and has no copy to switch to", PlaybackAsk_noCopy(p5), true)
    p5.MediaStreams[0].VideoRangeType = "DOVIWithHDR10"
    eq(t, "any other file has", PlaybackAsk_noCopy(p5), false)
    eq(t, "with a base layer it can go", PlaybackAsk_wantsCopy(p5), true)
end sub

function answer(url as dynamic) as object
    ms = { Id: "1" }
    if url <> invalid then ms.TranscodingUrl = url
    return { MediaSources: [ms] }
end function

sub testAnswers(t as object)
    remux = answer("/videos/1/master.m3u8?api_key=k&TranscodeReasons=DirectPlayError")
    eq(t, "a copy", PlaybackAsk_isCopy(remux), true)
    eq(t, "not re-encoded", PlaybackAsk_reencodes(remux), false)
    small = answer("/videos/1/master.m3u8?TranscodeReasons=AudioCodecNotSupported,VideoResolutionNotSupported&x=1")
    eq(t, "re-encoded", PlaybackAsk_reencodes(small), true)
    eq(t, "so not a copy", PlaybackAsk_isCopy(small), false)
    eq(t, "the file is no copy", PlaybackAsk_isCopy(answer(invalid)), false)
    eq(t, "nor re-encoded", PlaybackAsk_reencodes(answer(invalid)), false)
    eq(t, "no answer", PlaybackAsk_isCopy(invalid), false)
    eq(t, "no sources", PlaybackAsk_reencodes({ MediaSources: [] }), false)
end sub
