' Off-device tests for source/utils/PlexPlayback.bs: the decision/start.m3u8
' query, the stream answer the player reads (same shape as the Jellyfin
' handler's), Plex's refusal text and the timeline query. Fixtures are small
' synthetic shapes of real Plex answers (ids, paths and the token are made up).

sub main()
    t = { passed: 0, failed: 0 }

    testDecisionQuery(t)
    testStreamDirectPlay(t)
    testStreamTranscode(t)
    testTracks(t)
    testQuality(t)
    testPaywallMessage(t)
    testTimeline(t)
    testSegmentsWhole(t)
    testDirectAudioTrack(t)
    testWantsCopy(t)
    testNoCopy(t)
    testUncapped(t)
    testProfileExtra(t)
    testProbePart(t)
    testParamCase(t)
    testTrackPut(t)

    print "passed: "; t.passed; " failed: "; t.failed
    if t.failed = 0 then print "ALL PASSED"
end sub

sub eq(t as object, name as string, actual as dynamic, expected as dynamic)
    same = false
    if type(actual) = type(expected)
        same = (actual = expected)
    else if (type(actual) = "roLongInteger" or type(actual) = "LongInteger") and (type(expected) = "roLongInteger" or type(expected) = "LongInteger")
        same = (actual = expected)
    end if
    if same
        t.passed = t.passed + 1
    else
        t.failed = t.failed + 1
        print "FAIL "; name; ": expected "; expected; " got "; actual
    end if
end sub

function opts() as object
    return {
        key: "501"
        sessionId: "sess-1"
        partId: "901"
        mediaIndex: 0
        maxBitrateKbps: 8000
        maxWidth: 1920
        maxHeight: 1080
        forceTranscode: false
        forceDirectPlay: false
        offsetMs: 0
    }
end function

' /library/metadata/501 with one mkv part: hevc video, two audio tracks (the
' second selected on the server), two subtitles (one forced).
function movie() as object
    return {
        ratingKey: "501"
        type: "movie"
        duration: 6000000
        Media: [{
            id: 801
            container: "mkv"
            bitrate: 9000
            duration: 6000000
            aspectRatio: 2.35
            Part: [{
                id: 901
                key: "/library/parts/901/1700000000/file.mkv"
                size: 123456789
                Stream: [
                    { id: 1001, streamType: 1, codec: "hevc", width: 1920, height: 800, displayTitle: "1080p (HEVC Main)" }
                    { id: 1002, streamType: 2, codec: "eac3", channels: 6, languageCode: "eng", displayTitle: "English (EAC3 5.1)", default: true }
                    { id: 1003, streamType: 2, codec: "aac", channels: 2, languageCode: "fra", displayTitle: "Francais (AAC Stereo)", selected: true }
                    { id: 1004, streamType: 3, codec: "srt", languageCode: "eng", displayTitle: "English (SRT)", key: "/library/streams/1004" }
                    { id: 1005, streamType: 3, codec: "pgs", languageCode: "eng", displayTitle: "English Forced (PGS)", forced: true }
                ]
            }]
        }]
    }
end function

function directDecision() as object
    return { MediaContainer: {
        directPlayDecisionCode: 1000
        directPlayDecisionText: "Direct play OK."
        generalDecisionCode: 1000
        generalDecisionText: "Direct play OK."
        transcodeDecisionCode: 1001
        Metadata: [{ Media: [{ bitrate: 9000, Part: [{ id: 901, decision: "directplay", Stream: [{ id: 1001, streamType: 1, decision: "directplay" }] }] }] }]
    } }
end function

function transcodeDecision(videoDecision as string) as object
    return { MediaContainer: {
        directPlayDecisionCode: 3000
        directPlayDecisionText: "App cannot direct play this item."
        generalDecisionCode: 1001
        generalDecisionText: "Direct play not available; Conversion OK."
        transcodeDecisionCode: 1001
        Metadata: [{ Media: [{ bitrate: 4200, protocol: "hls", container: "mpegts", Part: [{ id: 901, decision: "transcode", Stream: [
            { id: 1001, streamType: 1, decision: videoDecision }
            { id: 1003, streamType: 2, decision: "transcode" }
        ] }] }] }]
    } }
end function

sub testDecisionQuery(t as object)
    q = PlexPlayback_decisionQuery(opts())
    eq(t, "path", q.path, "/library/metadata/501")
    eq(t, "protocol", q.protocol, "hls")
    eq(t, "directPlay on", q.directPlay, "1")
    eq(t, "directStream on", q.directStream, "1")
    ' No subtitle chosen: none. "burn" made Plex burn the part's stored
    ' subtitle, so Subtitles Off could not take one away.
    eq(t, "no subtitle", q.subtitles, "none")
    eq(t, "cap", q.maxVideoBitrate, "8000")
    eq(t, "resolution", q.videoResolution, "1920x1080")
    eq(t, "session", q.session, "sess-1")
    eq(t, "session identifier", q["X-Plex-Session-Identifier"], "sess-1")
    eq(t, "fastSeek", q.fastSeek, "1")
    eq(t, "copyts", q.copyts, "1")
    eq(t, "mediaIndex", q.mediaIndex, "0")
    eq(t, "partIndex", q.partIndex, "0")
    eq(t, "offset", q.offset, "0")
    eq(t, "profile extra", q["X-Plex-Client-Profile-Extra"], PlexPlayback_profileExtra(invalid))
    ' Plex folds 5.1 into stereo with rematrix_maxval=0dB at the default
    ' boost (100), scaling the whole mix down about 8 dB so it can't clip:
    ' dialogue came out far quieter than the theme song before it. 200 lets
    ' the downmix keep its level (maxval 10 dB); a copied track is untouched.
    eq(t, "audio boost", q.audioBoost, "200")
    eq(t, "audio boost spelled for Plex", PlexPlayback_queryString(q).Instr("audioBoost=200") >= 0, true)
    o = opts()
    o.audioCaps = { ac3: true, eac3: false }
    eq(t, "profile extra follows the device", PlexPlayback_decisionQuery(o)["X-Plex-Client-Profile-Extra"], PlexPlayback_profileExtra({ ac3: true, eac3: false }))
    eq(t, "no sub id unless chosen", q.subtitleStreamID, invalid)

    o = opts()
    o.forceTranscode = true
    q = PlexPlayback_decisionQuery(o)
    eq(t, "forceTranscode directPlay", q.directPlay, "0")
    ' The retry after a failed direct play may still remux, as on Jellyfin.
    eq(t, "forceTranscode allows a remux", q.directStream, "1")

    ' The hero trailer's cap: a copied video would carry its own bitrate.
    o.noVideoCopy = true
    q = PlexPlayback_decisionQuery(o)
    eq(t, "no copy directPlay", q.directPlay, "0")
    eq(t, "no copy directStream", q.directStream, "0")

    ' A burned subtitle needs the video re-encoded.
    o = opts()
    o.subtitleStreamId = 1004
    o.audioStreamId = 1003
    q = PlexPlayback_decisionQuery(o)
    eq(t, "sub directPlay", q.directPlay, "0")
    eq(t, "sub directStream", q.directStream, "0")
    eq(t, "sub id", q.subtitleStreamID, "1004")
    eq(t, "sub burned", q.subtitles, "burn")
    eq(t, "audio id", q.audioStreamID, "1003")

    ' Subtitles off (-1 from the player) is not a burn.
    o = opts()
    o.subtitleStreamId = -1
    q = PlexPlayback_decisionQuery(o)
    eq(t, "sub off directPlay", q.directPlay, "1")
    eq(t, "sub off id", q.subtitleStreamID, "0")
    eq(t, "sub off not burned", q.subtitles, "none")

    ' Force Direct Play keeps direct play on even when a retry asked for HLS.
    o = opts()
    o.forceDirectPlay = true
    o.maxBitrateKbps = 0
    o.offsetMs = 61500
    q = PlexPlayback_decisionQuery(o)
    eq(t, "forceDirectPlay", q.directPlay, "1")
    eq(t, "no cap", q.maxVideoBitrate, invalid)

    eq(t, "offset seconds", q.offset, "61")

    ' Always Play Original under Auto's 4 Mbps: Plex judges direct play
    ' against the cap and the size, so neither is sent.
    o = opts()
    o.forceDirectPlay = true
    o.maxBitrateKbps = 4000
    o.maxWidth = 854
    o.maxHeight = 480
    q = PlexPlayback_decisionQuery(o)
    eq(t, "original: no bitrate cap", q.maxVideoBitrate, invalid)
    eq(t, "original: no size cap", q.videoResolution, invalid)
    ' A burned subtitle needs the re-encode, which keeps the cap.
    o.subtitleStreamId = 7
    q = PlexPlayback_decisionQuery(o)
    eq(t, "original + burn keeps the cap", q.maxVideoBitrate, "4000")
    eq(t, "original + burn keeps the size", q.videoResolution, "854x480")

    o = opts()
    o.clientId = "client-abc"
    q = PlexPlayback_decisionQuery(o)
    eq(t, "client id", q["X-Plex-Client-Identifier"], "client-abc")
    eq(t, "platform", q["X-Plex-Platform"], "Roku")
end sub

sub testStreamDirectPlay(t as object)
    r = PlexPlayback_streamResult(directDecision(), movie(), "https://10-0-0-5.0123abcd.plex.direct:32400/", "TOKEN", opts())
    eq(t, "dp url", r.url, "https://10-0-0-5.0123abcd.plex.direct:32400/library/parts/901/1700000000/file.mkv?X-Plex-Token=TOKEN")
    eq(t, "dp format", r.streamFormat, "mkv")
    eq(t, "dp method", r.playMethod, "DirectPlay")
    eq(t, "dp session", r.playSessionId, "sess-1")
    eq(t, "dp ticks", r.runTimeTicks, 60000000000&)
    eq(t, "dp bitrate", r.bitrate, 9000000)
    eq(t, "dp source", r.sourceBitrate, 9000000)
    eq(t, "dp cap", r.capBps, 8000000)
    eq(t, "dp copied", r.videoCopied, true)
    ' Two audio tracks and no file position to name one: Roku chooses.
    q = r.quality
    eq(t, "dp size", FormatJson([q.width, q.height, q.videoCopied, q.trackUnsure]), FormatJson([1920, 800, true, true]))
    eq(t, "dp codec", r.videoCodec, "HEVC")
    eq(t, "dp aspect", Int(r.videoAspect * 100 + 0.5), 235)
    eq(t, "dp trickplay", r.trickplay, invalid)
    eq(t, "dp keys", r.DoesExist("trickplay"), true)

    ' An mp4 direct play is the mp4 stream format.
    md = movie()
    md.Media[0].container = "mp4"
    r = PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", opts())
    eq(t, "dp mp4", r.streamFormat, "mp4")

    ' A forced transcode never direct plays, whatever the decision says.
    o = opts()
    o.forceTranscode = true
    r = PlexPlayback_streamResult(directDecision(), movie(), "https://h", "TOKEN", o)
    eq(t, "forced not dp", r.playMethod <> "DirectPlay", true)
    eq(t, "forced hls", r.streamFormat, "hls")
end sub

sub testStreamTranscode(t as object)
    r = PlexPlayback_streamResult(transcodeDecision("transcode"), movie(), "https://h:32400", "TOKEN", opts())
    prefix = "https://h:32400/video/:/transcode/universal/start.m3u8?"
    eq(t, "tc prefix", Left(r.url, Len(prefix)), prefix)
    eq(t, "tc token last", Right(r.url, 19), "&X-Plex-Token=TOKEN")
    eq(t, "tc path", r.url.Instr("path=%2Flibrary%2Fmetadata%2F501") > 0, true)
    eq(t, "tc session", r.url.Instr("session=sess-1") > 0, true)
    eq(t, "tc no subtitle", r.url.Instr("subtitles=none") > 0, true)
    o = opts()
    o.subtitleStreamId = 1005
    eq(t, "tc burn", PlexPlayback_streamResult(transcodeDecision("transcode"), movie(), "https://h:32400", "TOKEN", o).url.Instr("subtitles=burn") > 0, true)
    eq(t, "tc format", r.streamFormat, "hls")
    eq(t, "tc method", r.playMethod, "Transcode")
    eq(t, "tc bitrate", r.bitrate, 4200000)
    eq(t, "tc source", r.sourceBitrate, 9000000)
    eq(t, "tc copied", r.videoCopied, false)

    ' Video copied into HLS (a remux): direct stream, the link is measurable.
    r = PlexPlayback_streamResult(transcodeDecision("copy"), movie(), "https://h:32400", "TOKEN", opts())
    eq(t, "ds method", r.playMethod, "DirectStream")
    eq(t, "ds format", r.streamFormat, "hls")
    eq(t, "ds copied", r.videoCopied, true)
end sub

' What the line under the clock is told (PlayingQuality).
sub testQuality(t as object)
    md = movie()
    video = md.Media[0].Part[0].Stream[0]
    audio = md.Media[0].Part[0].Stream[2]
    video.DOVIPresent = true
    video.DOVIBLPresent = true
    video.DOVIBLCompatID = 1
    audio.codec = "eac3"
    audio.channels = 6
    audio.extendedDisplayTitle = "English (EAC3 5.1 Atmos)"
    q = PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", opts()).quality
    eq(t, "DV with an HDR10 base", q.rangeType, "DOVIWithHDR10")
    eq(t, "Atmos track", FormatJson([q.audio.codec, q.audio.channels, q.audio.atmos, q.audio.copied]), FormatJson(["eac3", 6, true, true]))
    video.DOVIPresent = false
    video.colorTrc = "smpte2084"
    eq(t, "HDR10", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", opts()).quality.rangeType, "HDR10")
    video.colorTrc = "arib-std-b67"
    eq(t, "HLG", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", opts()).quality.rangeType, "HLG")
    video.colorTrc = "bt709"
    eq(t, "SDR", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", opts()).quality.rangeType, "SDR")

    ' A conversion: the decision's size and channels, not the file's.
    d = { MediaContainer: { directPlayDecisionCode: 3000, Metadata: [{ Media: [{ width: 1280, height: 544, bitrate: 4000, videoCodec: "h264", Part: [{ Stream: [
        { streamType: 1, decision: "transcode" }
        { streamType: 2, decision: "transcode", codec: "aac", channels: 2 }
    ] }] }] }] } }
    q = PlexPlayback_streamResult(d, md, "https://h", "TOKEN", opts()).quality
    eq(t, "converted video", FormatJson([q.videoCopied, q.outputWidth, q.outputHeight]), FormatJson([false, 1280, 544]))
    eq(t, "converted audio", FormatJson([q.audio.copied, q.audio.channels]), FormatJson([false, 2]))
end sub

sub testTracks(t as object)
    r = PlexPlayback_streamResult(directDecision(), movie(), "https://h", "TOKEN", opts())
    eq(t, "subs", r.subtitleTracks.Count(), 2)
    eq(t, "sub index", r.subtitleTracks[0].index, 1004)
    eq(t, "sub title", r.subtitleTracks[0].title, "English (SRT)")
    eq(t, "sub lang", r.subtitleTracks[0].language, "eng")
    eq(t, "sub forced", r.subtitleTracks[1].isForced, true)
    eq(t, "sub not default", r.subtitleTracks[0].isDefault, false)
    eq(t, "audios", r.audioTracks.Count(), 2)
    eq(t, "audio index", r.audioTracks[0].index, 1002)
    eq(t, "audio title", r.audioTracks[1].title, "Francais (AAC Stereo)")
    eq(t, "audio default flag", r.audioTracks[0].isDefault, true)
    eq(t, "audio keys", r.audioTracks[0].DoesExist("isForced"), false)
    ' The server plays its selected track when none is asked for.
    eq(t, "default audio = selected", r.defaultAudioIndex, 1003)

    md = movie()
    md.Media[0].Part[0].Stream[2].Delete("selected")
    r = PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", opts())
    eq(t, "default audio = default flag", r.defaultAudioIndex, 1002)

    ' No titles at all: numbered, as the Jellyfin handler does.
    md = { duration: 1000, Media: [{ container: "mp4", Part: [{ id: 1, key: "/p", Stream: [
        { id: 7, streamType: 2, codec: "aac" }
        { id: 8, streamType: 3, codec: "srt" }
    ] }] }] }
    r = PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", opts())
    eq(t, "untitled audio", r.audioTracks[0].title, "Audio 7")
    eq(t, "untitled sub", r.subtitleTracks[0].title, "Subtitle 8")
    eq(t, "first audio default", r.defaultAudioIndex, 7)
    eq(t, "no video size", FormatJson([r.quality.width, r.quality.height]), FormatJson([0, 0]))

    r = PlexPlayback_streamResult(directDecision(), {}, "https://h", "TOKEN", opts())
    eq(t, "sparse subs", r.subtitleTracks.Count(), 0)
    eq(t, "sparse audio default", r.defaultAudioIndex, -1)
end sub

sub testPaywallMessage(t as object)
    pass = "This Plex server needs Plex Pass or a Remote Watch Pass to stream outside its home network."
    eq(t, "403", PlexPlayback_errorText(403, invalid), pass)
    eq(t, "401", PlexPlayback_errorText(401, invalid), pass)
    eq(t, "500 none", PlexPlayback_errorText(500, invalid), "")
    refusal = { MediaContainer: { generalDecisionCode: 2000, generalDecisionText: "Remote streaming requires a Plex Pass.", transcodeDecisionCode: 1001, transcodeDecisionText: "OK" } }
    eq(t, "decision text wins", PlexPlayback_errorText(403, refusal), "Remote streaming requires a Plex Pass.")
    eq(t, "refused", PlexPlayback_refused(refusal), true)
    tc = { generalDecisionCode: 1001, transcodeDecisionCode: 2004, transcodeDecisionText: "Transcoder is busy." }
    eq(t, "transcode text", PlexPlayback_errorText(200, tc), "Transcoder is busy.")
    eq(t, "transcode refused", PlexPlayback_refused(tc), true)
    eq(t, "ok not refused", PlexPlayback_refused(directDecision()), false)
    eq(t, "conversion ok not refused", PlexPlayback_refused(transcodeDecision("transcode")), false)
    eq(t, "missing refused", PlexPlayback_refused(invalid), true)
end sub

sub testTimeline(t as object)
    q = PlexPlayback_timelineQuery({ itemId: "501", state: "playing", positionTicks: 123450000&, durationMs: 6000000, sessionId: "sess-1" })
    eq(t, "ratingKey", q.ratingKey, "501")
    eq(t, "key", q.key, "/library/metadata/501")
    eq(t, "state", q.state, "playing")
    eq(t, "time ms", q.time, "12345")
    eq(t, "duration", q.duration, "6000000")
    eq(t, "session", q["X-Plex-Session-Identifier"], "sess-1")
    ' Past 24 days of ticks would overflow an Integer; a 3-hour film must not.
    q = PlexPlayback_timelineQuery({ itemId: "1", state: "stopped", positionTicks: 108000000000&, sessionId: "" })
    eq(t, "long time", q.time, "10800000")
    eq(t, "no duration", q.duration, invalid)
    eq(t, "no session", q["X-Plex-Session-Identifier"], invalid)
    eq(t, "state paused", PlexPlayback_timelineState("reportProgress", true), "paused")
    eq(t, "state playing", PlexPlayback_timelineState("reportStart", false), "playing")
    eq(t, "state stopped", PlexPlayback_timelineState("reportStopped", false), "stopped")
end sub

' Jellyfin's segments are whole seconds, the end rounded up; Plex markers are
' milliseconds.
sub testSegmentsWhole(t as object)
    s = PlexPlayback_wholeSeconds([{ segType: "Introduction", startSec: 12.4, endSec: 80.2 }, { segType: "Credits", startSec: 3000.0, endSec: 3000.0 }])
    eq(t, "segments kept", s.Count(), 1)
    eq(t, "start floor", s[0].startSec, 12)
    eq(t, "end ceil", s[0].endSec, 81)
    eq(t, "type", s[0].segType, "Introduction")
end sub

' The Video node gets the mkv's track number, not Plex's stream id.
sub testDirectAudioTrack(t as object)
    md = movie()
    md.Media[0].Part[0].Stream = [
        { id: 1001, streamType: 1, index: 0, codec: "h264", width: 1920, height: 1080 }
        { id: 1002, streamType: 2, index: 1, codec: "dca", channels: 6, default: true, selected: true }
        { id: 1003, streamType: 2, index: 2, codec: "dca", channels: 6 }
        { id: 1004, streamType: 2, index: 3, codec: "ac3", channels: 6 }
    ]
    o = opts()
    o.audioStreamId = 1003
    eq(t, "the second dts track", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", o).audioTrack, "3")
    o.Delete("audioStreamId")
    eq(t, "none asked: the server's", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", o).audioTrack, "2")
    o.audioStreamId = 1004
    eq(t, "any codec's track", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", o).audioTrack, "4")
    o.audioStreamId = 1003
    eq(t, "hls carries one track", PlexPlayback_streamResult(transcodeDecision("copy"), md, "https://h", "TOKEN", o).audioTrack, "")
    md.Media[0].Part[0].Stream[2].Delete("index")
    eq(t, "place unknown", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", o).audioTrack, "")
end sub

' An mkv starts slowly and an mp4 with two languages plays on a track Roku
' picks: both come as the server's copy.
sub testWantsCopy(t as object)
    md = movie()
    eq(t, "mkv", PlexPlayback_wantsCopy(md, opts()), true)
    o = opts()
    o.forceDirectPlay = true
    eq(t, "mkv, Always Play Original", PlexPlayback_wantsCopy(md, o), false)
    o = opts()
    o.forceTranscode = true
    eq(t, "forced anyway", PlexPlayback_wantsCopy(md, o), false)
    o = opts()
    o.subtitleStreamId = 1005
    eq(t, "burned anyway", PlexPlayback_wantsCopy(md, o), false)
    dts = movie()
    dts.Media[0].Part[0].Stream[1].codec = "dca"
    o = opts()
    o.audioStreamId = 1002
    eq(t, "dts the output can't take", PlexPlayback_wantsCopy(dts, o), true)
    o.audioCaps = { dts: true }
    eq(t, "dts it can", PlexPlayback_wantsCopy(dts, o), false)
    o.audioStreamId = 1003
    eq(t, "another track of that file", PlexPlayback_wantsCopy(dts, o), true)

    md.Media[0].container = "mp4"
    eq(t, "mp4, two audio tracks", PlexPlayback_wantsCopy(md, opts()), true)
    o = opts()
    o.forceDirectPlay = true
    eq(t, "even Always Play Original", PlexPlayback_wantsCopy(md, o), true)
    o.asCopy = true
    q = PlexPlayback_decisionQuery(o)
    eq(t, "not direct", q.directPlay, "0")
    eq(t, "the video is copied", q.directStream, "1")
    eq(t, "hls whatever the decision", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", o).streamFormat, "hls")
    md.Media[0].Part[0].Stream[0].DOVIPresent = true
    md.Media[0].Part[0].Stream[0].DOVIProfile = 5
    eq(t, "Dolby Vision Profile 5 stays", PlexPlayback_wantsCopy(md, opts()), false)
    md.Media[0].Part[0].Stream[0].DOVIProfile = 8
    eq(t, "Profile 8 has a base layer", PlexPlayback_wantsCopy(md, opts()), true)
    md.Media[0].Part[0].Stream.Delete(2)
    eq(t, "mp4, one audio track", PlexPlayback_wantsCopy(md, opts()), false)

    ' A copy that isn't one falls back to the file.
    eq(t, "copied", PlexPlayback_isCopy(transcodeDecision("copy")), true)
    eq(t, "re-encoded", PlexPlayback_isCopy(transcodeDecision("transcode")), false)
    no = transcodeDecision("copy")
    no.MediaContainer.generalDecisionCode = 2000
    eq(t, "refused", PlexPlayback_isCopy(no), false)
    eq(t, "no answer", PlexPlayback_isCopy(invalid), false)
end sub

' What the stall watchdog hears about a file sent as it is.
sub testNoCopy(t as object)
    md = movie()
    o = opts()
    eq(t, "hevc: Plex re-encodes it", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", o).noCopy, true)
    eq(t, "a stream already", PlexPlayback_streamResult(transcodeDecision("copy"), md, "https://h", "TOKEN", o).noCopy, false)
    md.Media[0].Part[0].Stream[0].codec = "h264"
    eq(t, "h264 (a dts file): there is one", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", o).noCopy, false)
    o.copyRefused = true
    eq(t, "refused", PlexPlayback_streamResult(directDecision(), md, "https://h", "TOKEN", o).noCopy, true)
    o.copyRefused = false
    md.Media[0].Part[0].Stream[0].DOVIPresent = true
    md.Media[0].Part[0].Stream[0].DOVIProfile = 5
    eq(t, "Dolby Vision Profile 5", PlexPlayback_noCopy(md, o), true)
end sub

' Always Play Original drops Auto's cap, not one the viewer picked.
sub testUncapped(t as object)
    o = opts()
    o.forceDirectPlay = true
    eq(t, "original: no cap", PlexPlayback_decisionQuery(o).DoesExist("maxVideoBitrate"), false)
    eq(t, "and none reported", PlexPlayback_streamResult(transcodeDecision("copy"), movie(), "https://h", "TOKEN", o).capBps, 0)
    o.forceTranscode = true
    eq(t, "a step-down keeps its cap", PlexPlayback_decisionQuery(o).maxVideoBitrate, "8000")
    o.forceTranscode = false
    o.pickedCap = true
    q = PlexPlayback_decisionQuery(o)
    eq(t, "picked quality wins", q.maxVideoBitrate, "8000")
    eq(t, "with its size", q.videoResolution, "1920x1080")
    eq(t, "and is reported", PlexPlayback_streamResult(transcodeDecision("transcode"), movie(), "https://h", "TOKEN", o).capBps, 8000000)
end sub

sub testProfileExtra(t as object)
    ' Plex refuses add-transcode-target for a context its Roku profile
    ' already has ("video transcode target already exists for streaming
    ' hls"), so the stock target (aac,mp3, two channels) stayed and every
    ' 5.1 source came out as quiet stereo MP3. Codecs are appended instead.
    both = PlexPlayback_profileExtra({ ac3: true, eac3: true })
    eq(t, "no add-transcode-target", both.Instr("add-transcode-target"), -1)
    eq(t, "dolby appended to hls", both.Instr("append-transcode-target-codec(type=videoProfile&context=streaming&protocol=hls&audioCodec=ac3,eac3)") >= 0, true)
    eq(t, "direct play mkv", both.Instr("container=mp4,mkv,mov") > 0, true)
    eq(t, "direct play dolby", both.Instr("audioCodec=aac,mp3,ac3,eac3)") > 0, true)

    ' A Roku that decodes neither (a stick on a TV without Dolby) is never
    ' handed Dolby: it can neither play nor pass it through.
    none = PlexPlayback_profileExtra({ ac3: false, eac3: false })
    eq(t, "no dolby target", none.Instr("transcode-target"), -1)
    eq(t, "direct play stereo codecs", none.Instr("audioCodec=aac,mp3)") > 0, true)
    eq(t, "unknown caps = none", PlexPlayback_profileExtra(invalid), none)

    ac3 = PlexPlayback_profileExtra({ ac3: true, eac3: false })
    eq(t, "ac3 only target", ac3.Instr("audioCodec=ac3)") > 0, true)
    eq(t, "ac3 only direct", ac3.Instr("audioCodec=aac,mp3,ac3)") > 0, true)

    ' DTS ("dca") only when the output takes it: direct play, never a target.
    eq(t, "no dts by default", both.Instr("dca"), -1)
    dts = PlexPlayback_profileExtra({ ac3: true, eac3: true, dts: true })
    eq(t, "dts direct play from mkv", dts.Instr("add-direct-play-profile(type=videoProfile&container=mkv&videoCodec=h264&audioCodec=dca)") >= 0, true)
    eq(t, "dts 5.1 at most", dts.Instr("add-limitation(scope=videoAudioCodec&scopeName=dca&type=upperBound&name=audio.channels&value=6)") >= 0, true)
    eq(t, "hls target keeps only dolby", dts.Instr("protocol=hls&audioCodec=ac3,eac3)") >= 0, true)

    ' Gated by the device like the Jellyfin profile: hevc only when decoded,
    ' 1080p unless the output is 4K, 2-channel AAC unless six decode.
    hd = PlexPlayback_profileExtra({ hevc: false, uhd: false, aac6: false })
    eq(t, "no hevc anywhere", hd.Instr("hevc"), -1)
    eq(t, "hd width cap", hd.Instr("add-limitation(scope=videoCodec&scopeName=h264&type=upperBound&name=video.width&value=1920)") >= 0, true)
    eq(t, "hd height cap", hd.Instr("scopeName=h264&type=upperBound&name=video.height&value=1080)") >= 0, true)
    eq(t, "stereo aac", hd.Instr("add-limitation(scope=videoAudioCodec&scopeName=aac&type=upperBound&name=audio.channels&value=2)") >= 0, true)
    uhd = PlexPlayback_profileExtra({ hevc: true, uhd: true, aac6: true, surround: true })
    eq(t, "hevc is no hls target", uhd.Instr("&videoCodec=hevc)"), -1)
    eq(t, "hevc when decoded", uhd.Instr("videoCodec=h264,hevc&") > 0, true)
    eq(t, "4k: no size cap", uhd.Instr("video.width"), -1)
    eq(t, "aac6: no channel cap", uhd.Instr("audio.channels"), -1)
    ' Six-channel AAC needs a 5.1 output too, as on Jellyfin.
    stereoOut = PlexPlayback_profileExtra({ aac6: true, surround: false })
    eq(t, "aac6 on stereo output: 2 channels", stereoOut.Instr("name=audio.channels&value=2)") >= 0, true)
    hevcHd = PlexPlayback_profileExtra({ hevc: true, uhd: false })
    eq(t, "hevc capped too", hevcHd.Instr("scopeName=hevc&type=upperBound&name=video.width&value=1920") >= 0, true)
end sub

' A Roku keeps an associative array's unquoted keys in lower case (literal
' or q.name = ...), and Plex reads its query parameters case-sensitively:
' lower-case directplay/maxvideobitrate/videoresolution were ignored, so Plex
' picked direct play and refused the HLS stream. The url carries Plex's
' spelling whatever case the key was stored in.
sub testParamCase(t as object)
    lower = { directplay: "0", directstream: "0", maxvideobitrate: "4000", videoresolution: "1920x1080", subtitlestreamid: "7", audiostreamid: "8", mediaindex: "0", partindex: "0", fastseek: "1", ratingkey: "5", includemarkers: "1", includeextras: "1", inprogress: "1", firstcharacter: "A" }
    lower["x-plex-client-identifier"] = "c"
    qs = PlexPlayback_queryString(lower)
    for each want in ["directPlay=0", "directStream=0", "maxVideoBitrate=4000", "videoResolution=1920x1080", "subtitleStreamID=7", "audioStreamID=8", "mediaIndex=0", "partIndex=0", "fastSeek=1", "ratingKey=5", "includeMarkers=1", "includeExtras=1", "inProgress=1", "firstCharacter=A", "X-Plex-Client-Identifier=c"]
        eq(t, "param " + want, qs.Instr(want) >= 0, true)
    end for
    eq(t, "unknown kept", PlexMap_paramName("session"), "session")
    o = opts()
    o.maxBitrateKbps = 4000
    o.subtitleStreamId = 7
    o.audioStreamId = 8
    qs = PlexPlayback_queryString(PlexPlayback_decisionQuery(o))
    eq(t, "decision bitrate", qs.Instr("maxVideoBitrate=4000") >= 0, true)
    eq(t, "decision subtitle", qs.Instr("subtitleStreamID=7") >= 0, true)
    eq(t, "decision audio", qs.Instr("audioStreamID=8") >= 0, true)
    eq(t, "decision directPlay", qs.Instr("directPlay=0") >= 0, true)
end sub

' Plex plays the part's SELECTED tracks, so a pick is written to the part --
' which is the viewer's saved choice on every Plex client. Only a real change
' is written; "subtitles off" never is (the Roku only shows burned subtitles,
' which the decision controls), so a plain play no longer wipes a saved forced
' subtitle (2026-12-18 review).
sub testTrackPut(t as object)
    md = { Media: [{ Part: [{ id: 9, Stream: [
        { id: 2, streamType: 2, selected: true }
        { id: 3, streamType: 2 }
        { id: 5, streamType: 3, selected: true, forced: true }
        { id: 6, streamType: 3 }
    ] }] }] }
    eq(t, "off: nothing written", PlexPlayback_trackPut(md, -1, -1).Count(), 0)
    eq(t, "same picks: nothing", PlexPlayback_trackPut(md, 2, 5).Count(), 0)
    p = PlexPlayback_trackPut(md, 3, 6)
    eq(t, "audio change", p.audioStreamID, "3")
    eq(t, "subtitle change", p.subtitleStreamID, "6")
    eq(t, "subtitle off keeps saved", PlexPlayback_trackPut(md, 2, -1).DoesExist("subtitleStreamID"), false)
    eq(t, "no part", PlexPlayback_trackPut({}, 3, 6).audioStreamID, "3")
end sub

' Auto on a Plex server had no measurement (Plex has no BitrateTest route),
' so it started every remote stream at the 4 Mbps default and, the video
' being re-encoded, never learned better. The launch probe times a ranged
' read of a library file instead: the first part big enough for the
' largest sample, so the read never runs out of file.
sub testProbePart(t as object)
    big = PlexPlayback_probeFileMinBytes()
    c = { Metadata: [
        { Media: [{ Part: [{ key: "/library/parts/1/1/file.mkv", size: 1000 }] }] }
        { Media: [] }
        { Media: [{ Part: [{ key: "/library/parts/2/2/file.mkv", size: big }] }] }
        { Media: [{ Part: [{ key: "/library/parts/3/3/file.mkv", size: big * 2 }] }] }
    ] }
    eq(t, "first big enough part", PlexPlayback_probePart(c), "/library/parts/2/2/file.mkv")
    eq(t, "none big enough", PlexPlayback_probePart({ Metadata: [c.Metadata[0]] }), "")
    eq(t, "no container", PlexPlayback_probePart(invalid), "")
    eq(t, "size as string", PlexPlayback_probePart({ Metadata: [{ Media: [{ Part: [{ key: "/k", size: "20000000" }] }] }] }), "/k")
    ' StreamQuality's 8 MB sample plus the 250 KB pilot.
    eq(t, "min covers the largest sample", big > 8250000, true)
    ' A file past 2 GB parses as a LongInteger.
    eq(t, "long size", PlexPlayback_probePart({ Metadata: [{ Media: [{ Part: [ParseJSON("{""key"":""/l"",""size"":3000000000}")] }] }] }), "/l")
    eq(t, "range header", PlexPlayback_rangeHeader(250000), "bytes=0-249999")
end sub
