' JellyfinApi's doGetPlaybackStream against canned server answers: which
' PlaybackInfo requests go out, in what order, and what the player is told.

sub main()
    t = { passed: 0, failed: 0 }
    testDirectPlay(t)
    testServerCopy(t)
    testReencode(t)
    testDirectStreamUrl(t)
    testMp4WithSeveralTracks(t)
    testProfile5KeepsTheFile(t)
    testOriginals(t)
    testOriginalsReencoded(t)
    testPickedQualityBeatsOriginals(t)
    testAutoStepKeepsOriginals(t)
    testAutoCap(t)
    testBurnedSubtitle(t)
    testPickedAudioWithExternalFiles(t)
    testForcedRetries(t)
    testRefusals(t)
    testStopEncoding(t)
    finish(t)
end sub

function jellyfin() as object
    rig = newRig()
    g = rig.global()
    g.serverUrl = "https://jelly.test"
    g.serverKind = "jellyfin"
    g.authToken = "tok"
    g.userId = "u1"
    g.deviceId = "dev1"
    g.measuredBitrate = 0
    rig.on("GET", "/Items?Ids=film&Fields=Trickplay", [{ body: { "Items": [{ "Trickplay": { "film": {} } }] } }])
    return rig
end function

function video(index as integer) as object
    return { "Type": "Video", "Index": index, "Codec": "h264", "Width": 1920, "Height": 1080, "BitRate": 9000000 }
end function

function sound(index as integer, language as string) as object
    return { "Type": "Audio", "Index": index, "Codec": "aac", "Language": language, "DisplayTitle": language }
end function

' A PlaybackInfo answer; more is added to its one media source.
function info(session as string, container as string, streams as object, more = {} as object) as object
    ms = { "Id": "film", "Container": container, "Bitrate": 10000000, "RunTimeTicks": 72000000000&, "MediaStreams": streams }
    ms.Append(more)
    return { body: { "PlaySessionId": session, "MediaSources": [ms] } }
end function

function hls(params as string) as object
    return { "TranscodingUrl": "/videos/film/master.m3u8?" + params }
end function

function plainMp4() as object
    return info("s1", "mov,mp4,m4a", [video(0), sound(1, "eng")], { "DefaultAudioStreamIndex": 1 })
end function

function asked(rig as object) as object
    return rig.sent("/PlaybackInfo")
end function

function bodyOf(req as object) as object
    return ParseJson(req.body)
end function

sub testDirectPlay(t as object)
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [plainMp4()])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", subtitleStreamIndex: -1 })
    reqs = asked(rig)
    eq(t, "direct play: one negotiation", reqs.Count(), 1)
    eq(t, "direct play: the request", reqs[0].url, "https://jelly.test/Items/film/PlaybackInfo?UserId=u1&MediaSourceId=film&SubtitleStreamIndex=-1")
    has(t, "direct play: signed in", reqs[0].headers.authorization, "Token=""tok""")
    b = bodyOf(reqs[0])
    eq(t, "direct play: may play the file", [b.EnableDirectPlay, b.EnableDirectStream, b.EnableTranscoding, b.AllowVideoStreamCopy], [true, true, true, true])
    eq(t, "direct play: no subtitle", b.SubtitleStreamIndex, -1)
    eq(t, "direct play: no audio pick", b.AudioStreamIndex, invalid)
    ' Without Always Play Original an mkv is not offered as a file.
    eq(t, "direct play: containers", b.DeviceProfile.DirectPlayProfiles[0].Container, "mp4,m4v,mov")
    eq(t, "direct play: success", r.success, true)
    eq(t, "direct play: item", r.itemId, "film")
    eq(t, "direct play: url", r.url, "https://jelly.test/Videos/film/stream.mov?Static=true&MediaSourceId=film&api_key=tok&DeviceId=dev1")
    eq(t, "direct play: how", [r.playMethod, r.streamFormat, r.audioTrack, r.videoCopied], ["DirectPlay", "mp4", "", true])
    eq(t, "direct play: session", r.playSessionId, "s1")
    eq(t, "direct play: source", [r.bitrate, r.sourceBitrate, r.runTimeTicks, r.quality.width, r.quality.height, r.videoCodec], [10000000, 10000000, 72000000000&, 1920, 1080, "H264"])
    eq(t, "direct play: tracks", [r.audioTracks.Count(), r.subtitleTracks.Count(), r.defaultAudioIndex], [1, 0, 1])
    eq(t, "direct play: trickplay", r.trickplay, { "film": {} })

    ' The hero trailer has no scrubber.
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [plainMp4()])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", skipTrickplay: true })
    eq(t, "trailer: no trickplay read", rig.sent("Trickplay").Count(), 0)
end sub

' An mkv whose video fits: the server copies it into HLS.
sub testServerCopy(t as object)
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [info("s1", "mkv", [video(0), sound(1, "eng")], hls("VideoCodec=h264&VideoBitrate=20000000&AudioBitrate=192000&TranscodeReasons=ContainerNotSupported&api_key=tok"))])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film" })
    eq(t, "copy: one negotiation", asked(rig).Count(), 1)
    eq(t, "copy: url", r.url, "https://jelly.test/videos/film/master.m3u8?VideoCodec=h264&VideoBitrate=20000000&AudioBitrate=192000&TranscodeReasons=ContainerNotSupported&api_key=tok")
    eq(t, "copy: how", [r.playMethod, r.streamFormat, r.audioTrack, r.noCopy], ["Transcode", "hls", "", false])
    eq(t, "copy: the video is the file's", r.videoCopied, true)
    eq(t, "copy: delivers the source's rate", r.bitrate, 9192000)
end sub

sub testReencode(t as object)
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [info("s1", "mkv", [video(0), sound(1, "eng")], hls("VideoCodec=h264%2Chevc&MaxWidth=1280&VideoBitrate=3808000&AudioBitrate=192000&TranscodeReasons=ContainerBitrateExceedsLimit"))])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film" })
    eq(t, "re-encode: one negotiation", asked(rig).Count(), 1)
    eq(t, "re-encode: how", [r.playMethod, r.streamFormat, r.videoCopied], ["Transcode", "hls", false])
    eq(t, "re-encode: delivers the target's rate", [r.bitrate, r.sourceBitrate], [4000000, 10000000])
    eq(t, "re-encode: target", [r.quality.outputWidth, r.quality.outputHeight, r.targetCodec], [1280, 720, "H264"])
    eq(t, "re-encode: the sound under the clock", [r.quality.audio.codec <> "", r.quality.videoCopied], [true, false])
    eq(t, "re-encode: why", r.transcodeReason, "ContainerBitrateExceedsLimit")
end sub

sub testDirectStreamUrl(t as object)
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [info("s1", "mkv", [video(0), sound(1, "eng")], { "DirectStreamUrl": "/Videos/film/stream.mkv?Static=true", "DefaultAudioStreamIndex": 1 })])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", forceDirectPlay: true })
    eq(t, "direct stream", [r.url, r.playMethod, r.streamFormat, r.audioTrack], ["https://jelly.test/Videos/film/stream.mkv?Static=true", "DirectStream", "mkv", "2"])
end sub

' Roku would choose the track of an mp4 that has several: the server is asked
' again for its copy, and the file plays only when there is none.
sub testMp4WithSeveralTracks(t as object)
    file = info("s1", "mp4", [video(0), sound(1, "eng"), sound(2, "fra")])
    copy = info("s2", "mp4", [video(0), sound(1, "eng"), sound(2, "fra")], hls("TranscodeReasons=DirectPlayError"))
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [file, copy])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", audioStreamIndex: 2 })
    reqs = asked(rig)
    eq(t, "two tracks: asked twice", reqs.Count(), 2)
    eq(t, "two tracks: the same item and picks", reqs[1].url, reqs[0].url)
    eq(t, "two tracks: the pick is in the query", param(reqs[1].url, "AudioStreamIndex"), "2")
    b = bodyOf(reqs[1])
    eq(t, "two tracks: not the file this time", [b.EnableDirectPlay, b.EnableDirectStream, b.EnableTranscoding, b.AllowVideoStreamCopy], [false, false, true, true])
    eq(t, "two tracks: plays the copy", [r.playSessionId, r.streamFormat, r.videoCopied], ["s2", "hls", true])

    ' The same under Always Play Original, where the first ask ruled
    ' transcoding out.
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [file, copy])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", forceDirectPlay: true })
    reqs = asked(rig)
    eq(t, "two tracks, original: first the file", bodyOf(reqs[0]).EnableTranscoding, false)
    b = bodyOf(reqs[1])
    eq(t, "two tracks, original: then a copy, uncapped", [b.EnableTranscoding, b.EnableDirectPlay, b.MaxStreamingBitrate], [true, false, 1000000000])
    eq(t, "two tracks, original: plays the copy", [r.playSessionId, r.capBps], ["s2", 0])

    ' No copy: a re-encode is worse than the wrong track, and so is nothing.
    reencoded = info("s2", "mp4", [video(0), sound(1, "eng"), sound(2, "fra")], hls("TranscodeReasons=VideoCodecNotSupported"))
    for each second in [reencoded, { code: 500 }, { body: { "MediaSources": [] } }]
        rig = jellyfin()
        rig.on("POST", "/PlaybackInfo", [file, second])
        r = ask(t, rig, { action: "getPlaybackStream", itemId: "film" })
        eq(t, "two tracks, no copy: asked twice", asked(rig).Count(), 2)
        eq(t, "two tracks, no copy: the file", [r.success, r.playSessionId, r.playMethod, r.streamFormat], [true, "s1", "DirectPlay", "mp4"])
    end for
end sub

' Dolby Vision Profile 5 is never asked for as a copy.
sub testProfile5KeepsTheFile(t as object)
    dv = video(0)
    dv["VideoRangeType"] = "DOVI"
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [info("s1", "mp4", [dv, sound(1, "eng"), sound(2, "fra")])])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film" })
    eq(t, "profile 5: one negotiation", asked(rig).Count(), 1)
    eq(t, "profile 5: the file, no copy to switch to", [r.playMethod, r.noCopy], ["DirectPlay", true])
end sub

sub testOriginals(t as object)
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [info("s1", "mkv", [video(0), sound(1, "eng")], { "DefaultAudioStreamIndex": 1 })])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", forceDirectPlay: true, qualityPicked: false })
    eq(t, "original: one negotiation", asked(rig).Count(), 1)
    b = bodyOf(asked(rig)[0])
    eq(t, "original: no transcoding", [b.EnableDirectPlay, b.EnableTranscoding], [true, false])
    eq(t, "original: no cap", [b.MaxStreamingBitrate, b.DeviceProfile.MaxStreamingBitrate], [1000000000, 1000000000])
    eq(t, "original: mkv offered as a file", b.DeviceProfile.DirectPlayProfiles[0].Container, "mp4,m4v,mov,mkv")
    eq(t, "original: the file", [r.playMethod, r.streamFormat, r.audioTrack], ["DirectPlay", "mkv", "2"])
    eq(t, "original: no cap for Auto to raise", r.capBps, 0)
end sub

' A picture this Roku can't play is re-encoded even so, to Auto's cap.
sub testOriginalsReencoded(t as object)
    first = info("s1", "mkv", [video(0), sound(1, "eng")], hls("VideoBitrate=900000000&TranscodeReasons=VideoResolutionNotSupported"))
    capped = info("s2", "mkv", [video(0), sound(1, "eng")], hls("VideoBitrate=3808000&TranscodeReasons=VideoResolutionNotSupported"))
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [first, capped])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", forceDirectPlay: true })
    reqs = asked(rig)
    eq(t, "original re-encoded: asked twice", reqs.Count(), 2)
    b = bodyOf(reqs[1])
    eq(t, "original re-encoded: to Auto's cap", [b.MaxStreamingBitrate, b.DeviceProfile.MaxStreamingBitrate], [4000000, 4000000])
    eq(t, "original re-encoded: the capped stream", [r.playSessionId, r.capBps, r.videoCopied], ["s2", 4000000, false])

    ' A copy (the container only) is what was asked for: not asked again.
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [info("s1", "avi", [video(0), sound(1, "eng")], hls("TranscodeReasons=ContainerNotSupported"))])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", forceDirectPlay: true })
    eq(t, "original copied: asked once", asked(rig).Count(), 1)
    eq(t, "original copied: no cap", r.capBps, 0)
end sub

sub testPickedQualityBeatsOriginals(t as object)
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [plainMp4()])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", forceDirectPlay: true, qualityPicked: true, maxBitrate: 2000000, maxWidth: 1280 })
    b = bodyOf(asked(rig)[0])
    eq(t, "picked quality: capped", [b.MaxStreamingBitrate, b.DeviceProfile.MaxStreamingBitrate, b.EnableTranscoding], [2000000, 2000000, true])
    has(t, "picked quality: its width", asked(rig)[0].body, """Value"":""1280""")
    eq(t, "picked quality: said to the player", r.capBps, 2000000)
end sub

' Auto's own step travels as maxBitrate too, but nobody picked it.
sub testAutoStepKeepsOriginals(t as object)
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [plainMp4()])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", forceDirectPlay: true, qualityPicked: false, maxBitrate: 8000000, maxWidth: 1920 })
    b = bodyOf(asked(rig)[0])
    eq(t, "Auto's step: still the original", [b.MaxStreamingBitrate, b.EnableTranscoding, r.capBps], [1000000000, false, 0])
end sub

' What Auto asks for: from the probe, else the readings playback left, else
' where the server is; over Wi-Fi never more than the link has sustained.
sub testAutoCap(t as object)
    cases = [
        { name: "remote, unmeasured", cap: 4000000 }
        { name: "remote, measured", measured: 10000000, cap: 8500000 }
        { name: "Wi-Fi is held back", measured: 100000000, cap: 24000000 }
        { name: "wired is not", measured: 100000000, link: "WiredConnection", cap: 85000000 }
        { name: "Wi-Fi with readings", measured: 100000000, readings: "[60000000,30000000]", cap: 15000000 }
        { name: "readings stand in for the probe", link: "WiredConnection", readings: "[20000000]", cap: 17000000 }
        { name: "slow: a smaller picture", measured: 2000000, cap: 1700000, width: "1280" }
        { name: "at home", url: "http://localhost:8096", link: "WiredConnection", cap: 100000000 }
    ]
    for each c in cases
        rig = jellyfin()
        g = rig.global()
        if c.url <> invalid then g.serverUrl = c.url
        if c.measured <> invalid then g.measuredBitrate = c.measured
        kind = "wireless"
        if c.link <> invalid
            rig.device({ link: c.link })
            kind = "wired"
        end if
        if c.readings <> invalid then rig.store("throughput", "linkRates", "{""https://jelly.test|" + kind + """:" + c.readings + "}")
        rig.on("POST", "/PlaybackInfo", [plainMp4()])
        r = ask(t, rig, { action: "getPlaybackStream", itemId: "film" })
        b = bodyOf(asked(rig)[0])
        eq(t, "Auto, " + c.name, [b.MaxStreamingBitrate, b.DeviceProfile.MaxStreamingBitrate, r.capBps], [c.cap, c.cap, c.cap])
        eq(t, "Auto, " + c.name + ": link", r.isWired, kind = "wired")
        if c.width <> invalid then has(t, "Auto, " + c.name + ": width", asked(rig)[0].body, """Value"":""" + c.width + """")
    end for
end sub

' A burned subtitle is a re-encode, whatever the settings say.
sub testBurnedSubtitle(t as object)
    answer = info("s1", "mp4", [video(0), sound(1, "eng"), { "Type": "Subtitle", "Index": 2, "Language": "eng", "IsForced": true }], hls("VideoBitrate=3808000&TranscodeReasons=DirectPlayError"))
    for each originals in [false, true]
        rig = jellyfin()
        rig.on("POST", "/PlaybackInfo", [answer])
        r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", subtitleStreamIndex: 2, forceDirectPlay: originals })
        reqs = asked(rig)
        eq(t, "subtitle: one negotiation", reqs.Count(), 1)
        eq(t, "subtitle: in the query", [param(reqs[0].url, "SubtitleStreamIndex"), param(reqs[0].url, "MediaSourceId")], ["2", "film"])
        b = bodyOf(reqs[0])
        eq(t, "subtitle: no direct play, no copy", [b.EnableDirectPlay, b.EnableDirectStream, b.AllowVideoStreamCopy, b.EnableTranscoding], [false, false, false, true])
        eq(t, "subtitle: keeps the cap", [b.MaxStreamingBitrate, r.capBps], [4000000, 4000000])
        ' The server's reasons don't say so, but the video is not the file's.
        eq(t, "subtitle: re-encoded", r.videoCopied, false)
        eq(t, "subtitle: listed", r.subtitleTracks, [{ index: 2, title: "eng", isForced: true, isDefault: false, language: "eng" }])
    end for
end sub

' Jellyfin numbers the files beside an mkv first. The pick goes to the server
' by its number there; the Video node is told the place in the file.
sub testPickedAudioWithExternalFiles(t as object)
    streams = [
        { "Type": "Subtitle", "Index": 0, "Language": "eng", "IsExternal": true }
        { "Type": "Audio", "Index": 1, "Codec": "aac", "Language": "spa", "IsExternal": true }
        video(2), sound(3, "eng"), sound(4, "fra")
    ]
    cases = [
        { pick: 4, track: "3" }
        { pick: invalid, track: "2" }   ' the server's default, stream 3
        { pick: 1, track: "" }          ' not in the file at all
    ]
    for each c in cases
        rig = jellyfin()
        rig.on("POST", "/PlaybackInfo", [info("s1", "mkv", streams, { "DefaultAudioStreamIndex": 3 })])
        request = { action: "getPlaybackStream", itemId: "film", forceDirectPlay: true }
        if c.pick <> invalid then request.audioStreamIndex = c.pick
        r = ask(t, rig, request)
        reqs = asked(rig)
        sent = invalid
        if c.pick <> invalid then sent = c.pick.ToStr()
        eq(t, "audio pick " + FormatJson(c.pick) + ": sent", [param(reqs[0].url, "AudioStreamIndex"), bodyOf(reqs[0]).AudioStreamIndex], [sent, c.pick])
        eq(t, "audio pick " + FormatJson(c.pick) + ": played", [r.streamFormat, r.audioTrack], ["mkv", c.track])
    end for
    eq(t, "external audio: listed", r.audioTracks.Count(), 3)

    ' An audio file beside an mp4 is not a second track in it.
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [info("s1", "mp4", [{ "Type": "Audio", "Index": 0, "IsExternal": true }, video(1), sound(2, "eng")])])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film" })
    eq(t, "external audio beside an mp4: asked once", [asked(rig).Count(), r.playMethod], [1, "DirectPlay"])
end sub

' The player's retries.
sub testForcedRetries(t as object)
    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [info("s1", "mp4", [video(0), sound(1, "eng")], hls("TranscodeReasons=DirectPlayError"))])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", forceTranscode: true, forceDirectPlay: true })
    b = bodyOf(asked(rig)[0])
    eq(t, "forced: not the file, a copy is fine", [b.EnableDirectPlay, b.EnableDirectStream, b.AllowVideoStreamCopy, b.EnableTranscoding], [false, false, true, true])
    eq(t, "forced: capped", [b.MaxStreamingBitrate, r.capBps, r.videoCopied], [4000000, 4000000, true])

    rig = jellyfin()
    rig.on("POST", "/PlaybackInfo", [info("s1", "mp4", [video(0), sound(1, "eng")], hls("TranscodeReasons=DirectPlayError"))])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "film", forceTranscode: true, allowVideoStreamCopy: false })
    eq(t, "no copy: said so", bodyOf(asked(rig)[0]).AllowVideoStreamCopy, false)
    eq(t, "no copy: re-encoded", r.videoCopied, false)
end sub

sub testRefusals(t as object)
    for each answer in [{ code: 500 }, { body: { "MediaSources": [] } }, { never: true }]
        rig = jellyfin()
        rig.on("POST", "/PlaybackInfo", [answer])
        r = ask(t, rig, { action: "getPlaybackStream", itemId: "film" })
        eq(t, "refused", r, { success: false, action: "getPlaybackStream", itemId: "film" })
        eq(t, "refused: nothing else asked", rig.sent("").Count(), 1)
    end for
end sub

sub testStopEncoding(t as object)
    rig = jellyfin()
    rig.on("DELETE", "/Videos/ActiveEncodings", [{ code: 204 }])
    ask(t, rig, { action: "stopEncoding", playSessionId: "s1" })
    eq(t, "stop: which encode", rig.sent("")[0].url, "https://jelly.test/Videos/ActiveEncodings?deviceId=dev1&playSessionId=s1")
end sub
