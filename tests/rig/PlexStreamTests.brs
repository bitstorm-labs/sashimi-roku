' PlexApi's plexDoGetPlaybackStream against canned Plex answers: the item,
' the track picks, the decision and (after a refused copy) the second one.

sub main()
    t = { passed: 0, failed: 0 }
    testMp4File(t)
    testCopyAccepted(t)
    testCopyRefused(t)
    testCopyReencoded(t)
    testBothRefused(t)
    testOriginals(t)
    testPickedQualityBeatsOriginals(t)
    testAutoCap(t)
    testBurnedSubtitle(t)
    testPickedAudio(t)
    testTwoTrackMp4(t)
    testDts(t)
    testForcedRetries(t)
    testNoItem(t)
    testReports(t)
    finish(t)
end sub

function plex() as object
    rig = newRig()
    g = rig.global()
    g.serverUrl = "https://plex.test"
    g.serverKind = "plex"
    g.authToken = "ptok"
    g.userId = "p1"
    g.deviceId = "dev1"
    g.measuredBitrate = 0
    g.plexUnreachable = false
    rig.store("seerr", "plexClientId", "client1")
    return rig
end function

function film(container as string, codec as string, audio = "aac" as string) as object
    return { "ratingKey": "501", "type": "movie", "title": "A Film", "duration": 6000000, "Media": [{
        "id": 801, "container": container, "bitrate": 9000, "duration": 6000000, "width": 1920, "height": 800, "aspectRatio": 2.35
        "Part": [{ "id": 901, "key": "/library/parts/901/170/file." + container, "Stream": [
            { "id": 1001, "streamType": 1, "index": 0, "codec": codec, "width": 1920, "height": 800 }
            { "id": 1002, "streamType": 2, "index": 1, "codec": audio, "languageCode": "eng", "displayTitle": "English", "default": true, "selected": true }
            { "id": 1003, "streamType": 2, "index": 2, "codec": "aac", "languageCode": "fra", "displayTitle": "French" }
            { "id": 1004, "streamType": 3, "codec": "srt", "languageCode": "eng", "displayTitle": "English (SRT)", "key": "/library/streams/1004" }
        ] }]
    }] }
end function

' The film with one audio track, as most mp4s are.
function oneTrack(md as object) as object
    md["Media"][0]["Part"][0]["Stream"].Delete(2)
    return md
end function

sub serve(rig as object, md as object)
    rig.on("GET", "/library/metadata/501", [{ body: { "MediaContainer": { "Metadata": [md] } } }])
end sub

function playsFile() as object
    return { body: { "MediaContainer": { "directPlayDecisionCode": 1000, "generalDecisionCode": 1000, "Metadata": [{ "Media": [{ "bitrate": 9000 }] }] } } }
end function

' videoDecision: "copy" (a remux) or "transcode".
function converts(videoDecision as string) as object
    return { body: { "MediaContainer": { "directPlayDecisionCode": 3000, "generalDecisionCode": 1001, "transcodeDecisionCode": 1001
        "Metadata": [{ "Media": [{ "bitrate": 4200, "width": 1280, "height": 534, "videoCodec": "h264", "Part": [{ "Stream": [
            { "id": 1001, "streamType": 1, "decision": videoDecision }
            { "id": 1002, "streamType": 2, "decision": "transcode" }
        ] }] }] }] } } }
end function

function refuses(text as string) as object
    return { body: { "MediaContainer": { "generalDecisionCode": 2000, "generalDecisionText": text } } }
end function

function decisions(rig as object) as object
    return rig.sent("/transcode/universal/decision")
end function

' Whether Plex may send the file and copy its video, as "directPlay directStream".
function allowed(req as object) as string
    return param(req.url, "directPlay") + " " + param(req.url, "directStream")
end function

function play(t as object, rig as object, more = {} as object) as object
    request = { action: "getPlaybackStream", itemId: "501", subtitleStreamIndex: -1, qualityPicked: false }
    request.Append(more)
    return ask(t, rig, request)
end function

sub testMp4File(t as object)
    rig = plex()
    serve(rig, oneTrack(film("mp4", "h264")))
    rig.on("GET", "/decision", [playsFile()])
    r = play(t, rig)
    all = rig.sent("")
    eq(t, "file: the item, then one decision", all.Count(), 2)
    eq(t, "file: the item", all[0].url, "https://plex.test/library/metadata/501")
    eq(t, "file: no token in the address", param(all[1].url, "X-Plex-Token"), invalid)
    eq(t, "file: signed in", all[1].headers["X-Plex-Token"], "ptok")
    eq(t, "file: may be sent as it is", allowed(all[1]), "1 1")
    eq(t, "file: no subtitle", [param(all[1].url, "subtitles"), param(all[1].url, "subtitleStreamID")], ["none", "0"])
    eq(t, "file: Auto's cap", [param(all[1].url, "maxVideoBitrate"), param(all[1].url, "videoResolution")], ["4000", "1920x1080"])
    eq(t, "file: plays", [r.success, r.itemId, r.playMethod, r.streamFormat, r.url], [true, "501", "DirectPlay", "mp4", "https://plex.test/library/parts/901/170/file.mp4?X-Plex-Token=ptok"])
    eq(t, "file: cap", [r.capBps, r.isWired], [4000000, false])
end sub

' An mkv comes as Plex's copy, which starts far sooner on a Roku.
sub testCopyAccepted(t as object)
    rig = plex()
    serve(rig, film("mkv", "h264"))
    rig.on("GET", "/decision", [converts("copy")])
    r = play(t, rig)
    d = decisions(rig)
    eq(t, "copy: one decision", d.Count(), 1)
    eq(t, "copy: the file ruled out, the copy not", allowed(d[0]), "0 1")
    eq(t, "copy: plays it", [r.playMethod, r.streamFormat, r.videoCopied, r.noCopy, r.audioTrack], ["DirectStream", "hls", true, false, ""])
    has(t, "copy: url", r.url, "https://plex.test/video/:/transcode/universal/start.m3u8?")
    ' The Video node's own request must name the session that was decided.
    for each name in ["session", "X-Plex-Session-Identifier", "X-Plex-Client-Identifier", "directPlay", "directStream", "maxVideoBitrate", "path"]
        eq(t, "copy: decided and played alike, " + name, param(r.url, name), param(d[0].url, name))
    end for
    eq(t, "copy: session", r.playSessionId, param(d[0].url, "session"))
    eq(t, "copy: client", param(r.url, "X-Plex-Client-Identifier"), "client1")
    eq(t, "copy: the url carries the token", param(r.url, "X-Plex-Token"), "ptok")
end sub

' No copy to be had, by status or by decision: the file is asked for, as a
' new session, and that is what plays.
sub testCopyRefused(t as object)
    for each no in [{ code: 500 }, { code: 503 }, refuses("Transcoder is busy"), { never: true }]
        rig = plex()
        serve(rig, film("mkv", "h264"))
        rig.on("GET", "/decision", [no, playsFile()])
        r = play(t, rig)
        d = decisions(rig)
        eq(t, "refused copy: asked again", d.Count(), 2)
        eq(t, "refused copy: now for the file", [allowed(d[0]), allowed(d[1])], ["0 1", "1 1"])
        eq(t, "refused copy: a new session", param(d[0].url, "session") <> param(d[1].url, "session"), true)
        for each name in ["path", "maxVideoBitrate", "videoResolution", "subtitles", "X-Plex-Client-Profile-Extra"]
            eq(t, "refused copy: otherwise the same, " + name, param(d[1].url, name), param(d[0].url, name))
        end for
        eq(t, "refused copy: plays the file", [r.success, r.playMethod, r.streamFormat, r.audioTrack], [true, "DirectPlay", "mkv", "2"])
        eq(t, "refused copy: in the second session", r.playSessionId, param(d[1].url, "session"))
        eq(t, "refused copy: no copy to fall back on", r.noCopy, true)
    end for
end sub

' Plex re-encodes HEVC where a copy was asked for: the file is better, and
' only when that can't be sent either does the re-encode play.
sub testCopyReencoded(t as object)
    rig = plex()
    serve(rig, film("mkv", "hevc"))
    rig.on("GET", "/decision", [converts("transcode"), playsFile()])
    r = play(t, rig)
    eq(t, "hevc: asked again", decisions(rig).Count(), 2)
    eq(t, "hevc: the file", [r.playMethod, r.streamFormat, r.noCopy], ["DirectPlay", "mkv", true])

    rig = plex()
    serve(rig, film("mkv", "hevc"))
    rig.on("GET", "/decision", [converts("transcode")])
    r = play(t, rig)
    d = decisions(rig)
    eq(t, "hevc over the cap: asked twice, no more", d.Count(), 2)
    eq(t, "hevc over the cap: re-encoded", [r.playMethod, r.streamFormat, r.videoCopied, r.quality.outputHeight, r.targetCodec], ["Transcode", "hls", false, 720, "H264"])
    eq(t, "hevc over the cap: the second session's stream", [r.playSessionId, param(r.url, "session"), param(r.url, "directPlay")], [param(d[1].url, "session"), param(d[1].url, "session"), "1"])
end sub

sub testBothRefused(t as object)
    rig = plex()
    serve(rig, film("mkv", "h264"))
    rig.on("GET", "/decision", [{ code: 500 }, refuses("Not enough bandwidth")])
    r = play(t, rig)
    eq(t, "both refused: asked twice", decisions(rig).Count(), 2)
    eq(t, "both refused: Plex's words", r, { success: false, action: "getPlaybackStream", itemId: "501", error: "Not enough bandwidth" })
end sub

sub testOriginals(t as object)
    rig = plex()
    serve(rig, film("mkv", "h264"))
    rig.on("GET", "/decision", [playsFile()])
    r = play(t, rig, { forceDirectPlay: true })
    d = decisions(rig)
    eq(t, "original: one decision, for the file", [d.Count(), allowed(d[0])], [1, "1 1"])
    eq(t, "original: no cap", [param(d[0].url, "maxVideoBitrate"), param(d[0].url, "videoResolution"), r.capBps], [invalid, invalid, 0])
    eq(t, "original: the file", [r.playMethod, r.streamFormat, r.noCopy], ["DirectPlay", "mkv", false])
end sub

sub testPickedQualityBeatsOriginals(t as object)
    rig = plex()
    serve(rig, oneTrack(film("mp4", "h264")))
    rig.on("GET", "/decision", [converts("transcode")])
    r = play(t, rig, { forceDirectPlay: true, qualityPicked: true, maxBitrate: 2000000, maxWidth: 1280 })
    d = decisions(rig)
    eq(t, "picked quality: capped", [param(d[0].url, "maxVideoBitrate"), param(d[0].url, "videoResolution")], ["2000", "1280x720"])
    eq(t, "picked quality: said to the player", r.capBps, 2000000)

    ' Auto's own step is not a pick.
    rig = plex()
    serve(rig, oneTrack(film("mp4", "h264")))
    rig.on("GET", "/decision", [playsFile()])
    r = play(t, rig, { forceDirectPlay: true, maxBitrate: 8000000, maxWidth: 1920 })
    eq(t, "Auto's step: still the original", [param(decisions(rig)[0].url, "maxVideoBitrate"), r.capBps], [invalid, 0])
end sub

sub testAutoCap(t as object)
    cases = [
        { measured: 10000000, cap: "8500", size: "1920x1080" }
        { measured: 100000000, cap: "24000", size: "1920x1080" }
        { measured: 2000000, cap: "1700", size: "1280x720" }
        { measured: 100000000, readings: "[30000000]", cap: "15000", size: "1920x1080" }
        { measured: 100000000, mode: "2160p60", cap: "24000", size: "3840x2160" }
    ]
    for each c in cases
        rig = plex()
        rig.global().measuredBitrate = c.measured
        if c.mode <> invalid then rig.device({ mode: c.mode })
        if c.readings <> invalid then rig.store("throughput", "linkRates", "{""https://plex.test|wireless"":" + c.readings + "}")
        serve(rig, oneTrack(film("mp4", "h264")))
        rig.on("GET", "/decision", [playsFile()])
        r = play(t, rig)
        u = decisions(rig)[0].url
        eq(t, "Auto from " + FormatJson(c.measured), [param(u, "maxVideoBitrate"), param(u, "videoResolution"), r.capBps], [c.cap, c.size, c.cap.ToInt() * 1000])
    end for
end sub

' Written to the part first (Plex plays the part's selected tracks), then a
' decision that allows neither the file nor a copy.
sub testBurnedSubtitle(t as object)
    rig = plex()
    serve(rig, film("mkv", "h264"))
    rig.on("PUT", "/library/parts/901", [{}])
    rig.on("GET", "/decision", [converts("transcode")])
    r = play(t, rig, { subtitleStreamIndex: 1004, forceDirectPlay: true })
    all = rig.sent("")
    eq(t, "subtitle: item, pick, decision", [all.Count(), all[1].method, all[1].url], [3, "PUT", "https://plex.test/library/parts/901?subtitleStreamID=1004"])
    eq(t, "subtitle: re-encode only", allowed(all[2]), "0 0")
    eq(t, "subtitle: burned", [param(all[2].url, "subtitles"), param(all[2].url, "subtitleStreamID")], ["burn", "1004"])
    eq(t, "subtitle: keeps the cap", [param(all[2].url, "maxVideoBitrate"), r.capBps], ["4000", 4000000])
    eq(t, "subtitle: and the played url says so", [param(r.url, "subtitles"), r.videoCopied], ["burn", false])
end sub

' The pick is Plex's stream id; the Video node is told the place in the file,
' which the subtitle file beside it does not shift.
sub testPickedAudio(t as object)
    rig = plex()
    serve(rig, film("mkv", "h264"))
    rig.on("PUT", "/library/parts/901", [{}])
    rig.on("GET", "/decision", [playsFile()])
    r = play(t, rig, { audioStreamIndex: 1003, forceDirectPlay: true })
    all = rig.sent("")
    eq(t, "audio pick: item, pick, decision", [all.Count(), all[1].method, all[1].url], [3, "PUT", "https://plex.test/library/parts/901?audioStreamID=1003"])
    eq(t, "audio pick: in the decision", param(all[2].url, "audioStreamID"), "1003")
    eq(t, "audio pick: played", [r.streamFormat, r.audioTrack], ["mkv", "3"])
    eq(t, "audio pick: listed", [r.audioTracks.Count(), r.subtitleTracks.Count(), r.defaultAudioIndex], [2, 1, 1002])

    ' Already the server's choice: nothing to write.
    rig = plex()
    serve(rig, film("mkv", "h264"))
    rig.on("GET", "/decision", [playsFile()])
    r = play(t, rig, { audioStreamIndex: 1002, forceDirectPlay: true })
    eq(t, "audio pick already selected: no write", [rig.sent("/library/parts").Count(), r.audioTrack], [0, "2"])
end sub

sub testTwoTrackMp4(t as object)
    rig = plex()
    serve(rig, film("mp4", "h264"))
    rig.on("GET", "/decision", [converts("copy")])
    r = play(t, rig, { forceDirectPlay: true })
    eq(t, "two-track mp4: a copy, even for the original", [allowed(decisions(rig)[0]), r.streamFormat, r.playMethod], ["0 1", "hls", "DirectStream"])
end sub

' DTS a receiver takes can't be carried by the copy: the mkv is sent.
sub testDts(t as object)
    rig = plex()
    rig.device({ audio: ["ac3", "eac3", "dts"], out: "5.1 surround", sink: "6:7:0:0:" })
    serve(rig, film("mkv", "h264", "dca"))
    rig.on("GET", "/decision", [playsFile()])
    r = play(t, rig)
    d = decisions(rig)
    eq(t, "DTS: one decision, for the file", [d.Count(), allowed(d[0]), r.streamFormat], [1, "1 1", "mkv"])
end sub

sub testForcedRetries(t as object)
    rig = plex()
    serve(rig, film("mkv", "h264"))
    rig.on("GET", "/decision", [converts("copy")])
    r = play(t, rig, { forceTranscode: true })
    eq(t, "forced: a copy is fine", [decisions(rig).Count(), allowed(decisions(rig)[0]), r.playMethod], [1, "0 1", "DirectStream"])

    rig = plex()
    serve(rig, film("mkv", "h264"))
    rig.on("GET", "/decision", [converts("transcode")])
    r = play(t, rig, { forceTranscode: true, allowVideoStreamCopy: false })
    eq(t, "no copy: re-encode only", [decisions(rig).Count(), allowed(decisions(rig)[0]), r.playMethod], [1, "0 0", "Transcode"])
end sub

sub testNoItem(t as object)
    rig = plex()
    rig.on("GET", "/library/metadata/501", [{ code: 404 }])
    r = play(t, rig)
    eq(t, "gone: no decision", [r.success, r.error, decisions(rig).Count()], [false, "", 0])

    rig = plex()
    rig.on("GET", "/library/metadata/501", [{ code: 401 }])
    r = play(t, rig)
    has(t, "not allowed: says why", r.error, "Plex Pass")

    ' A title with no file.
    rig = plex()
    serve(rig, { "ratingKey": "501", "type": "movie" })
    r = play(t, rig)
    eq(t, "no file: no decision", [r.success, decisions(rig).Count()], [false, 0])
end sub

' The task remembers the duration from the negotiation, for the timeline.
sub testReports(t as object)
    rig = plex()
    task = newTask()
    serve(rig, film("mkv", "h264"))
    rig.on("GET", "/decision", [converts("copy")])
    rig.on("GET", "/:/timeline", [{}])
    rig.on("GET", "/transcode/universal/stop", [{}])
    r = ask(t, rig, { action: "getPlaybackStream", itemId: "501" }, task)
    ask(t, rig, { action: "reportProgress", itemId: "501", positionTicks: 600000000&, playSessionId: r.playSessionId }, task)
    u = rig.sent("/:/timeline")[0].url
    eq(t, "report", [param(u, "ratingKey"), param(u, "state"), param(u, "time"), param(u, "duration"), param(u, "X-Plex-Session-Identifier")], ["501", "playing", "60000", "6000000", r.playSessionId])
    eq(t, "report: the stream goes on", rig.sent("/universal/stop").Count(), 0)
    ask(t, rig, { action: "reportStopped", itemId: "501", positionTicks: 600000000&, playSessionId: r.playSessionId }, task)
    eq(t, "stopped: ends the conversion", param(rig.sent("/universal/stop")[0].url, "session"), r.playSessionId)
end sub
