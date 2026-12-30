' PlayerScreen with its own JellyfinApi task: what each restart asks the
' server for, and what the Video node is given. The Video node here only
' holds fields; the test plays the part of the Roku (state, position).

sub main()
    t = { passed: 0, failed: 0 }
    testMkvTrack(t)
    testPickAudio(t)
    testPickSubtitle(t)
    testPickQuality(t)
    testPreferredLanguage(t)
    testSuperseded(t)
    testRejectedFile(t)
    testCopyThatNeverStarts(t)
    testSilentFile(t)
    testSlowMkvStart(t)
    testRefused(t)
    testQualityLine(t)
    finish(t)
end sub

function jellyfin() as object
    rig = newRig()
    rig.global().addFields({
        serverUrl: "https://jelly.test", serverKind: "jellyfin", authToken: "tok", userId: "u1", deviceId: "dev1"
        measuredBitrate: 0, probedBitrate: 0, toastMessage: {}, launchMilestone: "", sessionSubtitleTitle: "", sessionViewMode: ""
        watchStateVersion: 0, reminderShowing: false
    })
    rig.on("GET", "", [{ code: 404 }])
    rig.on("POST", "/Sessions/Playing", [{ code: 204 }])
    rig.on("DELETE", "/Videos/ActiveEncodings", [{ code: 204 }])
    return rig
end function

' An answer for `session`: the file (container) or, with reasons, HLS.
function info(session as string, container as string, reasons = "" as string, range = "SDR" as string) as object
    ms = { "Id": "film", "Container": container, "Bitrate": 10000000, "RunTimeTicks": 72000000000&, "DefaultAudioStreamIndex": 1, "MediaStreams": [
        { "Type": "Video", "Index": 0, "Codec": "h264", "Width": 1920, "Height": 1080, "BitRate": 9000000, "VideoRangeType": range }
        { "Type": "Audio", "Index": 1, "Codec": "aac", "Language": "eng", "DisplayTitle": "English" }
        { "Type": "Audio", "Index": 2, "Codec": "aac", "Language": "fra", "DisplayTitle": "French" }
        { "Type": "Subtitle", "Index": 3, "Language": "eng", "DisplayTitle": "English subs" }
    ] }
    if reasons <> "" then ms["TranscodingUrl"] = "/videos/film/master.m3u8?PlaySessionId=" + session + "&TranscodeReasons=" + reasons
    return { body: { "PlaySessionId": session, "MediaSources": [ms] } }
end function

function open(rig as object, answers as object) as object
    rig.on("POST", "/PlaybackInfo", answers)
    player = CreateObject("roSGNode", "PlayerScreen")
    player.itemData = { "Id": "film", "Type": "Movie", "Name": "A Film" }
    rig.run()
    return player
end function

' The Roku plays, `secs` in.
sub playing(player as object, secs as integer)
    v = player.findNode("video")
    v.state = "playing"
    v.position = secs
end sub

' Up to the buttons, along to the named one, OK, then the named row, OK.
sub choose(t as object, rig as object, player as object, button as string, row as string)
    rig.press(player, "up")
    buttons = player.findNode("osdBtnRow")
    for i = 1 to 8
        if buttons.getChild(buttons.getChildCount() - 1).text = button then exit for
        rig.press(player, "right")
    end for
    rig.press(player, "OK")
    rows = player.findNode("osdMenuRows")
    for i = 1 to 20
        for j = 0 to rows.getChildCount() - 1
            label = rows.getChild(j).getChild(1)
            if label.color = "#000000" and Left(label.text, Len(row)) = row
                rig.press(player, "OK")
                rig.press(player, "back")
                return
            end if
        end for
        rig.press(player, "down")
    end for
    eq(t, button + " > " + row + " is in the menu", false, true)
end sub

function asked(rig as object) as object
    return rig.sent("/PlaybackInfo")
end function

function lastBody(rig as object) as object
    all = asked(rig)
    return ParseJson(all[all.Count() - 1].body)
end function

' Roku drops a track set before the content: the rig's Video does too.
sub testMkvTrack(t as object)
    rig = jellyfin()
    rig.store("accountSettings", "forceDirectPlay|", "true")
    player = open(rig, [info("s1", "mkv")])
    v = player.findNode("video")
    eq(t, "mkv: started", [v.control, v.content.streamFormat], ["play", "mkv"])
    eq(t, "mkv: on its own first track", v.audioTrack, "2")
    ' The file's own subtitles are not Roku's to draw.
    eq(t, "mkv: Roku's captions off", v.suppressCaptions, true)
end sub

' The line under the clock: what this TV and receiver get, and nothing of
' the last title while the next one is on its way.
sub testQualityLine(t as object)
    rig = jellyfin()
    rig.device({ audio: ["ac3", "eac3", "atmos"], out: "5.1 surround", hdr: ["hdr10"], passthru: "yes" })
    film = info("s1", "mkv", "", "DOVIWithHDR10")
    s = film.body.MediaSources[0].MediaStreams
    s[0].Width = 3840
    s[0].Height = 2160
    s[1].Codec = "eac3"
    s[1].Channels = 6
    s[1].AudioSpatialFormat = "DolbyAtmos"
    player = open(rig, [film])
    v = player.findNode("video")
    v.audioFormat = "eac3"
    playing(player, 10)
    rig.press(player, "OK")
    line = player.findNode("osdQuality")
    d = " " + Chr(183) + " "
    eq(t, "line: shown", [line.visible, line.text], [true, "4K" + d + "HDR10" + d + "Atmos"])
    eq(t, "line: read out in words", rig.spoken(), "4K, HDR10, Dolby Atmos")
    meta = ""
    chips = player.findNode("osdChips")
    for i = 0 to chips.getChildCount() - 1
        c = chips.getChild(i)
        if c.text <> invalid then meta += c.text
    end for
    hasNot(t, "line: the size is not shown twice", meta, "4K")
    ' Another item: the last one's facts go at once.
    player.itemData = { "Id": "next", "Type": "Movie", "Name": "Next" }
    eq(t, "line: hidden until the next stream is known", line.visible, false)
end sub

' A pick restarts: the point first, the node stopped, the old encode ended,
' then one new request; and the new stream opens at that point.
sub testPickAudio(t as object)
    rig = jellyfin()
    player = open(rig, [info("s1", "mkv", "ContainerNotSupported"), info("s2", "mkv", "ContainerNotSupported")])
    v = player.findNode("video")
    playing(player, 100)
    rig.run()
    rig.forget()
    choose(t, rig, player, "Audio", "French")
    eq(t, "audio: the old stream is stopped before the answer", v.control, "stop")
    v.position = 0      ' what a stopped node reads
    rig.run()
    all = rig.sent("")
    stopAt = -1
    askAt = -1
    for i = 0 to all.Count() - 1
        if Instr(1, all[i].url, "/ActiveEncodings") > 0 then stopAt = i
        if Instr(1, all[i].url, "/PlaybackInfo") > 0 then askAt = i
    end for
    eq(t, "audio: one new request, after ending the encode", [asked(rig).Count(), stopAt >= 0 and stopAt < askAt], [1, true])
    eq(t, "audio: ended the right encode", param(all[stopAt].url, "playSessionId"), "s1")
    eq(t, "audio: asked for the track", param(all[askAt].url, "AudioStreamIndex"), "2")
    eq(t, "audio: the new stream, from there", [v.control, param(v.content.url, "PlaySessionId"), v.content.PlayStart], ["play", "s2", 100])
end sub

sub testPickSubtitle(t as object)
    rig = jellyfin()
    rig.store("accountSettings", "forceDirectPlay|", "true")
    player = open(rig, [info("s1", "mkv"), info("s2", "mkv", "DirectPlayError")])
    playing(player, 50)
    choose(t, rig, player, "Subtitles", "English subs")
    rig.run()
    b = lastBody(rig)
    eq(t, "subtitle: burned, even for the original", [b.SubtitleStreamIndex, b.EnableDirectPlay, b.AllowVideoStreamCopy], [3, false, false])
    eq(t, "subtitle: the converted stream", [player.findNode("video").content.streamFormat, player.findNode("video").audioTrack], ["hls", ""])
end sub

' A picked quality wins over Always Play Original.
sub testPickQuality(t as object)
    rig = jellyfin()
    rig.store("accountSettings", "forceDirectPlay|", "true")
    player = open(rig, [info("s1", "mkv"), info("s2", "mkv", "ContainerBitrateExceedsLimit")])
    eq(t, "quality: first uncapped", lastBody(rig).MaxStreamingBitrate, 1000000000)
    playing(player, 50)
    choose(t, rig, player, "Quality", "720p")
    rig.run()
    eq(t, "quality: then the pick", [lastBody(rig).MaxStreamingBitrate, lastBody(rig).EnableTranscoding], [4000000, true])

    ' So does one from Settings, from the start.
    rig = jellyfin()
    rig.store("accountSettings", "forceDirectPlay|", "true")
    rig.store("settings", "maxBitrateMbps", "8")
    open(rig, [info("s1", "mkv", "ContainerBitrateExceedsLimit")])
    eq(t, "quality from Settings", [lastBody(rig).MaxStreamingBitrate, lastBody(rig).EnableTranscoding], [8000000, true])

    ' A value from before the shared ladder is read as its tier and rewritten.
    rig = jellyfin()
    rig.store("settings", "maxBitrateMbps", "3")
    open(rig, [info("s1", "mkv", "ContainerBitrateExceedsLimit")])
    eq(t, "old Settings value", [lastBody(rig).MaxStreamingBitrate, rig.stored("settings", "maxBitrateMbps")], [4000000, "4"])
end sub

' The tracks are only known once negotiated: a second request, and only its
' answer plays.
sub testPreferredLanguage(t as object)
    rig = jellyfin()
    rig.store("accountSettings", "preferredAudioLanguage|", "fr")
    player = open(rig, [info("s1", "mkv", "ContainerNotSupported"), info("s2", "mkv", "ContainerNotSupported")])
    eq(t, "language: asked again with the track", [asked(rig).Count(), param(asked(rig)[1].url, "AudioStreamIndex")], [2, "2"])
    eq(t, "language: plays the second", param(player.findNode("video").content.url, "PlaySessionId"), "s2")

    rig = jellyfin()
    rig.store("accountSettings", "preferredAudioLanguage|", "en")
    open(rig, [info("s1", "mkv", "ContainerNotSupported")])
    eq(t, "language: already the server's choice", asked(rig).Count(), 1)
end sub

' Two picks before the first is answered: that answer is ended, not played.
sub testSuperseded(t as object)
    rig = jellyfin()
    player = open(rig, [info("s1", "mkv", "ContainerNotSupported"), info("s2", "mkv", "ContainerNotSupported"), info("s3", "mkv", "ContainerNotSupported")])
    playing(player, 100)
    rig.run()
    choose(t, rig, player, "Audio", "French")
    choose(t, rig, player, "Quality", "720p")
    rig.run()
    ended = []
    for each r in rig.sent("/ActiveEncodings")
        ended.push(param(r.url, "playSessionId"))
    end for
    eq(t, "superseded: both earlier encodes ended", ended, ["s1", "s2"])
    v = player.findNode("video")
    eq(t, "superseded: the last one plays, from the same point", [param(v.content.url, "PlaySessionId"), v.content.PlayStart], ["s3", 100])
end sub

' A file the hardware rejects comes back converted, once; the next item is
' asked for as if nothing had happened.
sub testRejectedFile(t as object)
    rig = jellyfin()
    player = open(rig, [info("s1", "mkv"), info("s2", "mkv", "DirectPlayError")])
    v = player.findNode("video")
    v.state = "error"
    rig.run()
    b = lastBody(rig)
    eq(t, "rejected: a converted stream", [asked(rig).Count(), b.EnableDirectPlay, b.AllowVideoStreamCopy, v.content.streamFormat], [2, false, true, "hls"])
    rig.on("POST", "/PlaybackInfo", [info("s3", "mkv")])
    player.itemData = { "Id": "film2", "Type": "Movie", "Name": "Another" }
    rig.run()
    b = lastBody(rig)
    eq(t, "rejected: not held against the next item", [b.EnableDirectPlay, b.AllowVideoStreamCopy], [true, true])
end sub

' A copy that errors before it starts is not asked for again.
sub testCopyThatNeverStarts(t as object)
    rig = jellyfin()
    player = open(rig, [info("s1", "mkv", "ContainerNotSupported"), info("s2", "mkv", "DirectPlayError")])
    player.findNode("video").state = "error"
    rig.run()
    b = lastBody(rig)
    eq(t, "dead copy: re-encoded, lower", [asked(rig).Count(), b.AllowVideoStreamCopy, b.MaxStreamingBitrate], [2, false, 2000000])
end sub

' Roku raises no error for a track nothing can play.
sub testSilentFile(t as object)
    rig = jellyfin()
    rig.store("accountSettings", "forceDirectPlay|", "true")
    player = open(rig, [info("s1", "mkv"), info("s2", "mkv", "AudioCodecNotSupported")])
    v = player.findNode("video")
    v.audioFormat = "none"
    playing(player, 1)
    v.position = 2
    rig.run()
    eq(t, "silent: not at once", asked(rig).Count(), 1)
    v.position = 3
    rig.run()
    b = lastBody(rig)
    eq(t, "silent: converted, against the setting", [asked(rig).Count(), b.EnableDirectPlay, b.EnableTranscoding], [2, false, true])
    eq(t, "silent: from the same spot", v.content.PlayStart, 3)
end sub

' The stall watchdog, while an mkv's index is still being read.
sub testSlowMkvStart(t as object)
    rig = jellyfin()
    player = open(rig, [info("s1", "mkv"), info("s2", "mkv", "DirectPlayError")])
    player.findNode("video").state = "buffering"
    player.findNode("bufferTimer").fire = true
    rig.run()
    eq(t, "slow start: the copy instead", [asked(rig).Count(), lastBody(rig).EnableDirectPlay, lastBody(rig).MaxStreamingBitrate], [2, false, 4000000])

    ' No copy to switch to (Dolby Vision Profile 5): given more time.
    rig = jellyfin()
    player = open(rig, [info("s1", "mkv", "", "DOVI")])
    v = player.findNode("video")
    v.state = "buffering"
    player.findNode("bufferTimer").fire = true
    player.findNode("bufferTimer").fire = true
    rig.run()
    eq(t, "slow start without a copy: waits", asked(rig).Count(), 1)

    ' Once it has played, a stall is the link's: a lower quality.
    v.state = "playing"
    v.state = "buffering"
    player.findNode("bufferTimer").fire = true
    rig.run()
    eq(t, "stall after playing: steps down", [asked(rig).Count(), lastBody(rig).MaxStreamingBitrate], [2, 2000000])
end sub

sub testRefused(t as object)
    rig = jellyfin()
    player = open(rig, [{ code: 500 }, info("s1", "mp4", "DirectPlayError")])
    v = player.findNode("video")
    eq(t, "refused: nothing started", [v.control, player.dialog.title], ["", "Can't play this item"])
    player.dialog.buttonSelected = 0
    rig.run()
    eq(t, "refused: Try Again asks again", [asked(rig).Count(), v.control], [2, "play"])
end sub
