' Off-device tests for source/utils/StreamQuality.bs, run by tests/run.js
' against the transpiled module (out/source/utils/StreamQuality.brs) with the
' @rokucommunity/brs interpreter. Plain BrightScript: this file is not part of
' the channel package.

sub main()
    t = { passed: 0, failed: 0 }

    testTiers(t)
    testLabels(t)
    testWidths(t)
    testAutoCap(t)
    testStepDown(t)
    testSettingsCap(t)
    testBitrateLadder(t)
    testLocalServer(t)
    testProbe(t)
    testVideoConditions(t)
    testAudioProfile(t)
    testRangeTypes(t)
    testTranscodeCodecs(t)
    testConnection(t)
    testSustainedKey(t)
    testForgetLinkRates(t)
    testSegments(t)
    testReencodes(t)
    testSustainedSamples(t)
    testWirelessCeiling(t)
    testCooldown(t)
    testSustainedUpgrade(t)
    testUpgradeRequestsItsTarget(t)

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

' The shared ladder: 4K at 120/80/40/20 Mbps never caps the width; 1080p 8,
' 720p 4 and 2, 480p 1, 360p 720 kbps cap it to the label's resolution.
sub testTiers(t as object)
    tiers = StreamQuality_tiers()
    eq(t, "tier count", tiers.Count(), 9)
    want = [
        [120000000, 0, "4K"],
        [80000000, 0, "4K"],
        [40000000, 0, "4K"],
        [20000000, 0, "4K"],
        [8000000, 1920, "1080p"],
        [4000000, 1280, "720p"],
        [2000000, 1280, "720p"],
        [1000000, 854, "480p"],
        [720000, 640, "360p"]
    ]
    if tiers.Count() <> 9 then return
    for i = 0 to 8
        n = "tier " + i.ToStr()
        eq(t, n + " bps", tiers[i].bps, want[i][0])
        eq(t, n + " width", tiers[i].width, want[i][1])
        eq(t, n + " name", tiers[i].name, want[i][2])
    end for
end sub

sub testLabels(t as object)
    dot = " " + Chr(183) + " "
    eq(t, "label 20M", StreamQuality_label(20000000), "4K" + dot + "20 Mbps")
    eq(t, "label 120M", StreamQuality_label(120000000), "4K" + dot + "120 Mbps")
    eq(t, "label 40M", StreamQuality_label(40000000), "4K" + dot + "40 Mbps")
    eq(t, "label 8M", StreamQuality_label(8000000), "1080p" + dot + "8 Mbps")
    eq(t, "label 4M", StreamQuality_label(4000000), "720p" + dot + "4 Mbps")
    eq(t, "label 2M", StreamQuality_label(2000000), "720p" + dot + "2 Mbps")
    eq(t, "label floor", StreamQuality_label(720000), "360p" + dot + "720 kbps")
    eq(t, "label non-tier", StreamQuality_label(15000000), "15 Mbps")
    eq(t, "bitrate 2.1M", StreamQuality_bitrateLabel(2125000), "2.1 Mbps")
    eq(t, "bitrate 14.6M", StreamQuality_bitrateLabel(14600000), "15 Mbps")
    eq(t, "bitrate 850k", StreamQuality_bitrateLabel(850000), "850 kbps")
end sub

sub testWidths(t as object)
    eq(t, "width auto", StreamQuality_widthForCap(0), 0)
    eq(t, "width 80M", StreamQuality_widthForCap(80000000), 0)
    eq(t, "width 120M", StreamQuality_widthForCap(120000000), 0)
    eq(t, "width 40M", StreamQuality_widthForCap(40000000), 0)
    eq(t, "width 20M", StreamQuality_widthForCap(20000000), 0)
    eq(t, "width 8M", StreamQuality_widthForCap(8000000), 1920)
    eq(t, "width 4M", StreamQuality_widthForCap(4000000), 1280)
    eq(t, "width 2M", StreamQuality_widthForCap(2000000), 1280)
    ' In between: the tier at or under the cap, never a wider picture.
    eq(t, "width 10M", StreamQuality_widthForCap(10000000), 1920)
    eq(t, "width 3M", StreamQuality_widthForCap(3000000), 1280)
    eq(t, "width 500k", StreamQuality_widthForCap(500000), 640)
    eq(t, "width 1M", StreamQuality_widthForCap(1000000), 854)
    eq(t, "width 720k", StreamQuality_widthForCap(720000), 640)
    ' Auto only narrows the picture once a re-encode is certain.
    eq(t, "auto width 20M", StreamQuality_autoMaxWidth(20000000), 0)
    eq(t, "auto width 4M", StreamQuality_autoMaxWidth(4000000), 0)
    eq(t, "auto width 2.1M", StreamQuality_autoMaxWidth(2125000), 1280)
    eq(t, "auto width 1M", StreamQuality_autoMaxWidth(1000000), 854)
    eq(t, "auto width floor", StreamQuality_autoMaxWidth(720000), 640)
end sub

sub testAutoCap(t as object)
    ' Unmeasured: conservative over the internet, high on the LAN.
    eq(t, "unmeasured remote", StreamQuality_autoCapBps(0, false), 4000000)
    ' The Auto ceiling at home, as on Apple and Android (B4).
    eq(t, "unmeasured local", StreamQuality_autoCapBps(0, true), 100000000)
    ' Measured: 85%, wherever the server is.
    eq(t, "measured 10M", StreamQuality_autoCapBps(10000000, false), 8500000)
    eq(t, "measured 10M local", StreamQuality_autoCapBps(10000000, true), 8500000)
    ' A slow link is asked for what it can carry, not a 3 Mbps floor.
    eq(t, "measured 2.5M", StreamQuality_autoCapBps(2500000, false), 2125000)

    ' A probe with no reading: a remote server's cap follows what playback
    ' has sustained instead of staying at 4 Mbps for the session.
    eq(t, "unprobed remote, sustained 20M", StreamQuality_autoCapWithReadings(0, false, 20000000), 17000000)
    eq(t, "unprobed remote, nothing sustained", StreamQuality_autoCapWithReadings(0, false, 0), 4000000)
    eq(t, "unprobed local stays at the ceiling", StreamQuality_autoCapWithReadings(0, true, 3000000), 100000000)
    eq(t, "a probe reading wins", StreamQuality_autoCapWithReadings(10000000, false, 30000000), 8500000)
    ' And the step-back-up it bounds can now rise past 4 Mbps (Wi-Fi: half
    ' the sustained rate).
    up = { isAuto: true, isWired: false, isTranscoding: true, isBusy: false, autoCap: StreamQuality_autoCapWithReadings(0, false, 20000000), activeCap: 4000000, sourceBps: 15000000, sustainedBps: 20000000, secondsSinceRecovery: -1, secondsSinceQualityChange: -1, failedUpgrades: 0 }
    eq(t, "unprobed remote can step up", StreamQuality_sustainedUpgrade(up), 0)
    eq(t, "to half the sustained rate", StreamQuality_upgradeTargetBps(up), 10000000)
    eq(t, "measured 1.2M", StreamQuality_autoCapBps(1200000, false), 1020000)
    eq(t, "floor", StreamQuality_autoCapBps(300000, false), 720000)
    eq(t, "ceiling", StreamQuality_autoCapBps(900000000, true), 100000000)
end sub

sub testStepDown(t as object)
    ' The whole ladder from the top tier.
    want = [40000000, 20000000, 8000000, 4000000, 2000000, 1000000, 720000, 0]
    cur = 120000000
    for i = 0 to 7
        cur = StreamQuality_nextStepDownBps(cur)
        eq(t, "ladder step " + i.ToStr(), cur, want[i])
        if cur = 0 then exit for
    end for
    ' From caps that are not tiers.
    eq(t, "step from 9.5M", StreamQuality_nextStepDownBps(9500000), 4000000)
    eq(t, "step from 100M", StreamQuality_nextStepDownBps(100000000), 40000000)
    eq(t, "step from 3M", StreamQuality_nextStepDownBps(3000000), 1000000)
    eq(t, "step from 1.2M", StreamQuality_nextStepDownBps(1200000), 720000)
    eq(t, "step at floor", StreamQuality_nextStepDownBps(720000), 0)
    eq(t, "step unknown", StreamQuality_nextStepDownBps(0), 0)
end sub

sub testSettingsCap(t as object)
    eq(t, "settings auto", StreamQuality_settingsCapBps("0"), 0)
    eq(t, "settings empty", StreamQuality_settingsCapBps(""), 0)
    eq(t, "settings 80", StreamQuality_settingsCapBps("80"), 80000000)
    eq(t, "settings 8", StreamQuality_settingsCapBps("8"), 8000000)
    eq(t, "settings 0.72", StreamQuality_settingsCapBps("0.72"), 720000)
    ' The retired "480p (3 Mbps)" option reads as the 4 Mbps tier.
    eq(t, "settings legacy 3", StreamQuality_settingsCapBps("3"), 4000000)
end sub

sub testBitrateLadder(t as object)
    expected = ["0", "120", "80", "40", "20", "8", "4", "2", "1", "0.72"]
    ladder = StreamQuality_bitrateLadder()
    eq(t, "ladder size", ladder.Count(), expected.Count())
    for i = 0 to expected.Count() - 1
        eq(t, "ladder " + expected[i], ladder[i].value, expected[i])
        ' The stored string and the cap agree.
        eq(t, "ladder bps " + expected[i], StreamQuality_settingsCapBps(ladder[i].value), ladder[i].bps)
        ' A listed value is left alone: no write-back.
        eq(t, "ladder keeps " + expected[i], StreamQuality_ladderMapping(expected[i]).changed, false)
    end for
    eq(t, "ladder 3 -> 4", StreamQuality_ladderMapping("3").value, "4")
    eq(t, "ladder 3 rewritten", StreamQuality_ladderMapping("3").changed, true)
    eq(t, "ladder 10 -> 8", StreamQuality_ladderMapping("10").value, "8")
    eq(t, "ladder 30 -> 20", StreamQuality_ladderMapping("30").value, "20")
    eq(t, "ladder 100 -> 80", StreamQuality_ladderMapping("100").value, "80")
    eq(t, "ladder 500 -> 120", StreamQuality_ladderMapping("500").value, "120")
    eq(t, "ladder 2.5 -> 2", StreamQuality_ladderMapping("2.5").value, "2")
    eq(t, "ladder 0.5 -> 0.72", StreamQuality_ladderMapping("0.5").value, "0.72")
    eq(t, "ladder auto stays", StreamQuality_ladderMapping("0").value, "0")
    eq(t, "ladder empty stays auto", StreamQuality_ladderMapping("").changed, false)
    ' Write-back happens once: the mapped value maps to itself.
    eq(t, "ladder write-back once", StreamQuality_ladderMapping(StreamQuality_ladderMapping("10").value).changed, false)
end sub

sub testLocalServer(t as object)
    eq(t, "lan ip", StreamQuality_isLocalServer("http://192.168.1.20:9096"), true)
    eq(t, "10.x", StreamQuality_isLocalServer("http://10.0.0.5:8096/"), true)
    eq(t, "172.16", StreamQuality_isLocalServer("https://172.20.1.1"), true)
    eq(t, "172.32", StreamQuality_isLocalServer("https://172.32.1.1"), false)
    eq(t, "loopback", StreamQuality_isLocalServer("http://127.0.0.1:8096"), true)
    ' Plex's LAN addresses are https names that spell the IP with dashes.
    eq(t, "plex.direct lan", StreamQuality_isLocalServer("https://192-168-1-20.0123456789abcdef.plex.direct:32400"), true)
    eq(t, "plex.direct public", StreamQuality_isLocalServer("https://203-0-113-7.0123456789abcdef.plex.direct:32400"), false)
    eq(t, "plex.direct junk", StreamQuality_isLocalServer("https://relay.0123456789abcdef.plex.direct:8443"), false)
    eq(t, "mdns", StreamQuality_isLocalServer("http://mediabox.local:8096"), true)
    eq(t, "single label", StreamQuality_isLocalServer("http://mediabox:9096"), true)
    eq(t, "ipv6 link-local", StreamQuality_isLocalServer("http://[fe80::1]:8096"), true)
    eq(t, "public host", StreamQuality_isLocalServer("https://jellyfin.example.com"), false)
    eq(t, "public ip", StreamQuality_isLocalServer("http://8.8.8.8:8096"), false)
    eq(t, "tailscale", StreamQuality_isLocalServer("http://100.92.236.87:9096"), false)
    eq(t, "empty", StreamQuality_isLocalServer(""), false)
    ' The host is the one the request reaches (the plain-http sign-in
    ' warning relies on it): user info, query and fragment are not the host.
    eq(t, "user info", StreamQuality_isLocalServer("http://u:p@jellyfin.example.com"), false)
    eq(t, "user info lan", StreamQuality_isLocalServer("http://u:p@192.168.1.20:8096"), true)
    eq(t, "at in password", StreamQuality_isLocalServer("http://u:p@x@jellyfin.example.com/"), false)
    eq(t, "fragment .local", StreamQuality_isLocalServer("http://jellyfin.example.com#.local"), false)
    eq(t, "query .local", StreamQuality_isLocalServer("http://jellyfin.example.com?x=.local"), false)
    eq(t, "query single label", StreamQuality_isLocalServer("http://8.8.8.8?a"), false)
    eq(t, "all-digit label is an address", StreamQuality_isLocalServer("http://134744072:8096"), false)
    eq(t, "label with digits", StreamQuality_isLocalServer("http://nas2:8096"), true)
    ' Normal addresses keep their answers with a path, port and query.
    eq(t, "lan with path", StreamQuality_isLocalServer("http://192.168.1.20:8096/jellyfin?x=1"), true)
    eq(t, "public with path", StreamQuality_isLocalServer("https://jellyfin.example.com/jf/"), false)
end sub

sub testProbe(t as object)
    eq(t, "rate 8MB in 4s", StreamQuality_probeRateBps(8000000, 4000), 16000000)
    eq(t, "rate nothing", StreamQuality_probeRateBps(0, 4000), 0)
    eq(t, "rate no time", StreamQuality_probeRateBps(8000000, 0), 0)
    eq(t, "rate capped", StreamQuality_probeRateBps(8000000, 1), 1000 * 1000000)

    ' Fast link: the follow-up is the full-size sample.
    eq(t, "follow-up fast", StreamQuality_probeFollowUpBytes(60000000, 33), 8000000)
    ' 2.5 Mbps link: about six seconds' worth, not 8 MB.
    eq(t, "follow-up 2.5M", StreamQuality_probeFollowUpBytes(2500000, 800), 1875000)
    ' A pilot that itself took 3 s+ is the measurement.
    eq(t, "follow-up slow pilot", StreamQuality_probeFollowUpBytes(500000, 4000), 0)
    eq(t, "follow-up floor", StreamQuality_probeFollowUpBytes(600000, 2900), 500000)

    ' A download that timed out still yields a number: bounded by what would
    ' have finished in time...
    eq(t, "timeout bound", StreamQuality_probeTimeoutEstimateBps(250000, 8000, 0), 250000)
    ' ...and by an earlier completed sample when that was lower.
    eq(t, "timeout earlier lower", StreamQuality_probeTimeoutEstimateBps(1875000, 12000, 900000), 900000)
    eq(t, "timeout earlier higher", StreamQuality_probeTimeoutEstimateBps(1875000, 12000, 2500000), 1250000)
    ' The old probe's own case: 8 MB not done in 20 s used to mean "unknown".
    eq(t, "timeout 8MB in 20s", StreamQuality_probeTimeoutEstimateBps(8000000, 20000, 0), 3200000)

    ' The audit's scenario end to end: a 2.5 Mbps remote link. The old probe
    ' (8 MB, 20 s wait) timed out, reported nothing, and Auto asked for
    ' 20 Mbps. Now the 250 KB pilot lands in 0.8 s...
    pilotBps = StreamQuality_probeRateBps(250000, 800)
    eq(t, "2.5M link pilot", pilotBps, 2500000)
    ' ...the sample is sized to about six seconds of it and completes...
    sampleBytes = StreamQuality_probeFollowUpBytes(pilotBps, 800)
    measured = StreamQuality_probeRateBps(sampleBytes, 6000)
    eq(t, "2.5M link measured", measured, 2500000)
    ' ...and Auto asks for what the link can carry.
    eq(t, "2.5M link auto cap", StreamQuality_autoCapBps(measured, false), 2125000)
    ' A 400 kbps link: the pilot alone takes 5 s and is the measurement.
    slowBps = StreamQuality_probeRateBps(250000, 5000)
    eq(t, "400k link no follow-up", StreamQuality_probeFollowUpBytes(slowBps, 5000), 0)
    eq(t, "400k link auto cap", StreamQuality_autoCapBps(slowBps, false), 720000)
    ' A link too slow for even the pilot still gets the floor, not 20 Mbps.
    eq(t, "dead-slow link auto cap", StreamQuality_autoCapBps(StreamQuality_probeTimeoutEstimateBps(250000, 8000, 0), false), 720000)
end sub

sub testVideoConditions(t as object)
    ' 4K output, no tier: unconstrained.
    eq(t, "uhd none", StreamQuality_videoConditions(true, 0).Count(), 0)
    ' HD output, no tier: the 1920x1080 limit, as before.
    hd = StreamQuality_videoConditions(false, 0)
    eq(t, "hd count", hd.Count(), 2)
    if hd.Count() = 2
        eq(t, "hd width", hd[0].Value, "1920")
        eq(t, "hd height prop", hd[1].Property, "Height")
        eq(t, "hd height", hd[1].Value, "1080")
    end if
    ' A tier's width reaches the profile on either kind of output.
    uhdTier = StreamQuality_videoConditions(true, 1280)
    eq(t, "uhd tier count", uhdTier.Count(), 1)
    if uhdTier.Count() = 1
        eq(t, "uhd tier prop", uhdTier[0].Property, "Width")
        eq(t, "uhd tier cond", uhdTier[0].Condition, "LessThanEqual")
        eq(t, "uhd tier width", uhdTier[0].Value, "1280")
        eq(t, "uhd tier required", uhdTier[0].IsRequired, true)
    end if
    hdTier = StreamQuality_videoConditions(false, 640)
    if hdTier.Count() > 0 then eq(t, "hd tier width", hdTier[0].Value, "640")
    eq(t, "hd tier count", hdTier.Count(), 2)
    ' A width wider than the output limit does not loosen it.
    wide = StreamQuality_videoConditions(false, 3840)
    if wide.Count() > 0 then eq(t, "hd wide width", wide[0].Value, "1920")
end sub

function audioCaps(ac3 as boolean, eac3 as boolean, aac6 as boolean, surround as boolean) as object
    return { ac3: ac3, eac3: eac3, aac6: aac6, hevc: false, surround: surround, uhd: false }
end function

sub testAudioProfile(t as object)
    ' The remote viewer whose every episode froze at 2 s: a 5.1 output that
    ' takes AC3 but not E-AC3 or six-channel AAC. E-AC3 5.1 sources must be
    ' streamed as AC3, never 5.1 AAC, and AAC is held to stereo.
    a = StreamQuality_audioProfile(audioCaps(true, false, false, true))
    eq(t, "ac3 5.1 stream", a.stream, "ac3,aac")
    eq(t, "ac3 5.1 channels", a.channels, "6")
    eq(t, "ac3 5.1 direct", a.direct, "aac,mp3,ac3")
    eq(t, "ac3 5.1 aac profile", a.profiles.Count(), 1)
    if a.profiles.Count() = 1
        p = a.profiles[0]
        eq(t, "aac profile type", p.Type, "VideoAudio")
        eq(t, "aac profile codec", p.Codec, "aac")
        eq(t, "aac profile prop", p.Conditions[0].Property, "AudioChannels")
        eq(t, "aac profile cond", p.Conditions[0].Condition, "LessThanEqual")
        eq(t, "aac profile value", p.Conditions[0].Value, "2")
    end if
    ' Both Dolby codecs: both ahead of AAC.
    both = StreamQuality_audioProfile(audioCaps(true, true, false, true))
    eq(t, "dolby stream", both.stream, "ac3,eac3,aac")
    eq(t, "dolby direct", both.direct, "aac,mp3,ac3,eac3")
    ' A device that decodes six-channel AAC keeps it, with no stereo cap.
    aac = StreamQuality_audioProfile(audioCaps(false, false, true, true))
    eq(t, "aac6 stream", aac.stream, "aac")
    eq(t, "aac6 channels", aac.channels, "6")
    eq(t, "aac6 no profile", aac.profiles.Count(), 0)
    ' Surround output but nothing that carries it: stereo AAC.
    none = StreamQuality_audioProfile(audioCaps(false, false, false, true))
    eq(t, "no surround codec channels", none.channels, "2")
    eq(t, "no surround codec stream", none.stream, "aac")
    eq(t, "no surround codec profile", none.profiles.Count(), 1)
    ' Stereo output: stereo whatever the device decodes, AAC first.
    tv = StreamQuality_audioProfile(audioCaps(true, false, true, false))
    eq(t, "stereo channels", tv.channels, "2")
    eq(t, "stereo stream", tv.stream, "aac,ac3")
    eq(t, "stereo aac profile", tv.profiles.Count(), 1)
    ' DTS where the output takes it: its own direct play, held to 5.1 and to
    ' the kinds with a DTS core, never a transcode target. TrueHD never.
    dts = audioCaps(true, false, false, true)
    dts.dts = true
    dts.truehd = true
    d = StreamQuality_audioProfile(dts)
    eq(t, "dts offered", d.dts, true)
    eq(t, "the other codecs unchanged, no truehd", d.direct, "aac,mp3,ac3")
    eq(t, "no dts in the transcode", d.stream, "ac3,aac")
    eq(t, "dts limits next to the aac cap", d.profiles.Count(), 2)
    if d.profiles.Count() = 2
        lim = d.profiles[1]
        eq(t, "dts profile", lim.Type + " " + lim.Codec, "VideoAudio dts")
        eq(t, "dts 5.1 at most", lim.Conditions[0].Property + " " + lim.Conditions[0].Value, "AudioChannels 6")
        eq(t, "unknown channels are converted", lim.Conditions[0].IsRequired, true)
        eq(t, "no DTS Express", Instr(1, lim.Conditions[1].Value, "Express"), 0)
    end if
    eq(t, "not offered otherwise", a.dts, false)

    ' Both reports have to say yes.
    yes = { result: true }
    receiver = { "AC3": "6:80:0:1:", "DTS": "6:192:0:1:" }
    eq(t, "receiver takes dts", StreamQuality_dtsToOutput(yes, receiver, true), true)
    eq(t, "tv lists no dts", StreamQuality_dtsToOutput(yes, { "AC3": "6:80:0:1:" }, true), false)
    eq(t, "stereo dts only", StreamQuality_dtsToOutput(yes, { "DTS": "2:192:0:1:" }, true), false)
    eq(t, "roku says no", StreamQuality_dtsToOutput({ result: false }, receiver, true), false)
    eq(t, "stereo output", StreamQuality_dtsToOutput(yes, receiver, false), false)
    ' What the dev Roku's soundbar answers.
    soundbar = { result: false, updated: "codec", codec: ["aac", "ac3", "eac3"] }
    eq(t, "soundbar without dts", StreamQuality_dtsToOutput(soundbar, { "AC3": "6:0:0:0:", "DD+": "8:0:0:0:" }, true), false)
    ' Empty or unknown reports: the server converts.
    eq(t, "no answer", StreamQuality_dtsToOutput(invalid, receiver, true), false)
    eq(t, "empty answer", StreamQuality_dtsToOutput({}, receiver, true), false)
    eq(t, "no list", StreamQuality_dtsToOutput(yes, invalid, true), false)
    eq(t, "empty list", StreamQuality_dtsToOutput(yes, {}, true), false)
    eq(t, "unreadable entry", StreamQuality_dtsToOutput(yes, { "DTS": "" }, true), false)
    eq(t, "entry is no string", StreamQuality_dtsToOutput(yes, { "DTS": invalid }, true), false)

    ' Opening the file: an mkv as one, on the track the server chose.
    o = StreamQuality_staticOpen("mkv", 2)
    eq(t, "mkv", o.format + "|" + o.audioTrack, "mkv|3")
    o = StreamQuality_staticOpen("MKV,webm", 1)
    eq(t, "mkv in a list", o.format + "|" + o.audioTrack, "mkv|2")
    o = StreamQuality_staticOpen("mkv", invalid)
    eq(t, "track unknown", o.format + "|" + o.audioTrack, "mkv|")
    for each c in ["mp4", "m4v", "mov", "mov,mp4,m4a,3gp,3g2,mj2", invalid]
        o = StreamQuality_staticOpen(c, 1)
        eq(t, "opened as mp4", o.format + "|" + o.audioTrack, "mp4|")
    end for

    ' A picked quality, as opposed to Auto moving its own cap.
    eq(t, "picked in the player", StreamQuality_viewerPicked(8000000, 0), true)
    eq(t, "the Settings maximum", StreamQuality_viewerPicked(0, 20000000), true)
    eq(t, "Auto", StreamQuality_viewerPicked(0, 0), false)

    ' Only an mkv's track can be chosen.
    eq(t, "mp4, two languages", StreamQuality_mp4TrackUnsure("mp4", 2), true)
    eq(t, "ffprobe's mp4 list", StreamQuality_mp4TrackUnsure("mov,mp4,m4a", 3), true)
    eq(t, "mp4, one track", StreamQuality_mp4TrackUnsure("mp4", 1), false)
    eq(t, "mp4, no audio", StreamQuality_mp4TrackUnsure("mp4", 0), false)
    eq(t, "mkv", StreamQuality_mp4TrackUnsure("mkv", 5), false)

    ' H.264: 8-bit, the usual profiles, the device's level (Jellyfin's 41).
    h = StreamQuality_h264Conditions(41)
    eq(t, "h264 conditions", h.Count(), 3)
    if h.Count() = 3
        eq(t, "h264 bit depth", h[0].Property + " " + h[0].Condition + " " + h[0].Value, "VideoBitDepth LessThanEqual 8")
        eq(t, "h264 profiles", h[1].Property + " " + h[1].Condition + " " + h[1].Value, "VideoProfile EqualsAny high|main|baseline|constrained baseline")
        eq(t, "h264 level", h[2].Property + " " + h[2].Condition + " " + h[2].Value, "VideoLevel LessThanEqual 41")
        eq(t, "unknown values still play", h[0].IsRequired or h[1].IsRequired or h[2].IsRequired, false)
    end if
    eq(t, "4K device level", StreamQuality_h264Conditions(51)[2].Value, "51")
    ' The level offered: 5.1, else 4.2 (many HD Rokus), 4.1 only when the
    ' device says neither, so a level-4.2 file still direct-plays there.
    eq(t, "decodes 5.1", StreamQuality_h264MaxLevel(true, false), 51)
    eq(t, "5.1 wins over 4.2", StreamQuality_h264MaxLevel(true, true), 51)
    eq(t, "HD Roku with 4.2", StreamQuality_h264MaxLevel(false, true), 42)
    eq(t, "neither: 4.1", StreamQuality_h264MaxLevel(false, false), 41)

    ' The last-resort direct-play url's extension: Jellyfin's Container can be
    ' ffprobe's comma list, which is no path.
    eq(t, "comma list: first name", StreamQuality_staticExtension("mov,mp4,m4a,3gp,3g2,mj2"), "mov")
    eq(t, "single container", StreamQuality_staticExtension("mkv"), "mkv")
    eq(t, "no container", StreamQuality_staticExtension(invalid), "mp4")
    eq(t, "empty container", StreamQuality_staticExtension(""), "mp4")
    eq(t, "spaces and case", StreamQuality_staticExtension(" MP4 , m4v"), "mp4")
end sub

' Dolby Vision with a base layer must be listed, or Jellyfin re-encodes 54
' 4K films (DOVIWithHDR10 MKVs such as Moonrise Kingdom) instead of copying
' them. Bare DOVI only for a Dolby Vision display.
sub testRangeTypes(t as object)
    plain = StreamQuality_hevcRangeTypes(false)
    eq(t, "range types no dv", plain, "SDR|HDR10|HDR10Plus|HLG|DOVIWithHDR10|DOVIWithHDR10Plus|DOVIWithHLG|DOVIWithSDR")
    eq(t, "range types dv", StreamQuality_hevcRangeTypes(true), plain + "|DOVI")
    parts = plain.Split("|")
    bare = false
    for each p in parts
        if p = "DOVI" then bare = true
    end for
    eq(t, "no bare DOVI without dv display", bare, false)
    rp = StreamQuality_videoRangeProfile(false)
    eq(t, "range profile type", rp.Type, "Video")
    eq(t, "range profile codec", rp.Codec, "hevc")
    eq(t, "range profile cond", rp.Conditions[0].Condition, "EqualsAny")
    eq(t, "range profile prop", rp.Conditions[0].Property, "VideoRangeType")
    eq(t, "range profile value", rp.Conditions[0].Value, plain)
    eq(t, "range profile not required", rp.Conditions[0].IsRequired, false)
end sub

sub testTranscodeCodecs(t as object)
    ' H.264 first (re-encode target), HEVC copyable after it.
    eq(t, "hevc device", StreamQuality_transcodeVideoCodecs(true), "h264,hevc")
    eq(t, "no hevc device", StreamQuality_transcodeVideoCodecs(false), "h264")
end sub

sub testConnection(t as object)
    eq(t, "wired", StreamQuality_isWiredConnection("WiredConnection"), true)
    eq(t, "wifi", StreamQuality_isWiredConnection("WiFiConnection"), false)
    eq(t, "offline", StreamQuality_isWiredConnection(""), false)
end sub

sub testSustainedKey(t as object)
    eq(t, "key wireless", StreamQuality_sustainedKey("http://192.168.1.20:9096", false), "http://192.168.1.20:9096|wireless")
    eq(t, "key wired", StreamQuality_sustainedKey("http://192.168.1.20:9096", true), "http://192.168.1.20:9096|wired")
    eq(t, "key case + slash", StreamQuality_sustainedKey("HTTPS://Jelly.Example.com/jf/", false), "https://jelly.example.com/jf|wireless")
    eq(t, "key same server", StreamQuality_sustainedKey("http://mediabox:9096/", true), StreamQuality_sustainedKey("http://MEDIABOX:9096", true))
end sub

sub testSegments(t as object)
    w = { bytes: 0, ms: 0 }
    ' 2 MB segments at 1 s each: nothing until 16 MB, then 16 Mbps.
    for i = 1 to 7
        eq(t, "segment " + i.ToStr() + " no reading", StreamQuality_addSegment(w, 2000000, 1000), 0)
    end for
    eq(t, "segment 8 reading", StreamQuality_addSegment(w, 2000000, 1000), 16000000)
    eq(t, "window reset bytes", w.bytes, 0)
    eq(t, "window reset ms", w.ms, 0)
    ' A short burst of fast segments is not a reading on its own.
    eq(t, "burst under 16MB", StreamQuality_addSegment(w, 4000000, 100), 0)
    eq(t, "bad segment ignored", StreamQuality_addSegment(w, 0, 100), 0)
    eq(t, "bad segment keeps window", w.bytes, 4000000)
end sub

sub testSustainedSamples(t as object)
    s = []
    for each bps in [90000000, 40000000, 120000000, 80000000, 70000000]
        s = StreamQuality_addSustainedSample(s, bps)
    end for
    eq(t, "five kept", s.Count(), 5)
    ' The lowest, not the average.
    eq(t, "sustained lowest", StreamQuality_sustainedBps(s), 40000000)
    ' A sixth pushes the oldest out; the slow one stays until it ages out.
    s = StreamQuality_addSustainedSample(s, 100000000)
    eq(t, "still five", s.Count(), 5)
    eq(t, "oldest dropped", s[0], 40000000)
    s = StreamQuality_addSustainedSample(s, 100000000)
    eq(t, "slow reading aged out", StreamQuality_sustainedBps(s), 70000000)
    eq(t, "none remembered", StreamQuality_sustainedBps([]), 0)
    eq(t, "nothing stored", StreamQuality_sustainedBps(invalid), 0)
    ' Registry JSON: doubles and junk.
    j = ParseJSON("[30000000.0, ""x"", 50000000]")
    eq(t, "json samples", StreamQuality_sustainedBps(j), 30000000)
    eq(t, "json kept", StreamQuality_addSustainedSample(j, 0).Count(), 2)
    eq(t, "zero reading not kept", StreamQuality_addSustainedSample([], 0).Count(), 0)
end sub

sub testWirelessCeiling(t as object)
    ' Nothing remembered: the old smooth-4K clamp.
    eq(t, "wifi unremembered", StreamQuality_wirelessCeilingBps(85000000, 0), 24000000)
    eq(t, "wifi unremembered slow cap", StreamQuality_wirelessCeilingBps(4000000, 0), 4000000)
    ' Remembered: half the sustained rate, under the cap.
    eq(t, "wifi half sustained", StreamQuality_wirelessCeilingBps(85000000, 120000000), 60000000)
    eq(t, "wifi capped", StreamQuality_wirelessCeilingBps(30000000, 120000000), 30000000)
    ' A link that proved 100 Mbps copies a 44 Mbps 4K source on Wi-Fi.
    eq(t, "wifi link cap", StreamQuality_linkCapBps(85000000, false, 100000000), 50000000)
    eq(t, "wifi link cap unremembered", StreamQuality_linkCapBps(85000000, false, 0), 24000000)
    ' Ethernet carries what it measured.
    eq(t, "wired link cap", StreamQuality_linkCapBps(85000000, true, 10000000), 85000000)
end sub

sub testCooldown(t as object)
    eq(t, "cooldown 0", StreamQuality_adaptiveCooldownSecs(0), 120)
    eq(t, "cooldown 1", StreamQuality_adaptiveCooldownSecs(1), 240)
    eq(t, "cooldown 3", StreamQuality_adaptiveCooldownSecs(3), 960)
    eq(t, "cooldown capped 32x", StreamQuality_adaptiveCooldownSecs(9), 3840)
    eq(t, "cooldown negative", StreamQuality_adaptiveCooldownSecs(-2), 120)
end sub

function upgradeCtx() as object
    ' Wi-Fi, Auto held a 44 Mbps 4K source to 24 Mbps; the link now has
    ' proven 100 Mbps sustained.
    return {
        isAuto: true, isWired: false, isTranscoding: true, isBusy: false,
        autoCap: 85000000, activeCap: 24000000, sourceBps: 44000000, sustainedBps: 100000000,
        secondsSinceRecovery: -1, secondsSinceQualityChange: -1, failedUpgrades: 0
    }
end function

sub testSustainedUpgrade(t as object)
    eq(t, "upgrade now", StreamQuality_sustainedUpgrade(upgradeCtx()), 0)
    ' Never over a quality the viewer picked.
    c = upgradeCtx() : c.isAuto = false
    eq(t, "viewer pick", StreamQuality_sustainedUpgrade(c), -1)
    ' Nothing held down: direct play, or a cap that already covers the source.
    c = upgradeCtx() : c.isTranscoding = false
    eq(t, "not transcoding", StreamQuality_sustainedUpgrade(c), -1)
    c = upgradeCtx() : c.activeCap = 50000000
    eq(t, "cap covers source", StreamQuality_sustainedUpgrade(c), -1)
    c = upgradeCtx() : c.sustainedBps = 0
    eq(t, "nothing remembered", StreamQuality_sustainedUpgrade(c), -1)
    ' Wi-Fi ceiling 30 Mbps: under the source and under 2x 24 Mbps.
    c = upgradeCtx() : c.sustainedBps = 60000000
    eq(t, "not enough", StreamQuality_sustainedUpgrade(c), -1)
    ' A stall step-down to 4 Mbps: 2x the cap is enough, short of the source.
    c = upgradeCtx() : c.activeCap = 4000000 : c.sustainedBps = 20000000
    eq(t, "double the step-down", StreamQuality_sustainedUpgrade(c), 0)
    c = upgradeCtx() : c.activeCap = 8000000 : c.sustainedBps = 30000000
    eq(t, "short of double", StreamQuality_sustainedUpgrade(c), -1)
    ' Wired: the ceiling is the sustained rate itself, under the Auto cap.
    c = upgradeCtx() : c.isWired = true : c.activeCap = 8000000 : c.sustainedBps = 30000000
    eq(t, "wired double", StreamQuality_sustainedUpgrade(c), 0)
    c = upgradeCtx() : c.isWired = true : c.autoCap = 12000000 : c.activeCap = 8000000 : c.sustainedBps = 90000000
    eq(t, "wired auto cap limits", StreamQuality_sustainedUpgrade(c), -1)
    ' Timing: busy, a fresh rebuffer, and the cooldown.
    c = upgradeCtx() : c.isBusy = true
    eq(t, "busy waits", StreamQuality_sustainedUpgrade(c), 15)
    c = upgradeCtx() : c.secondsSinceRecovery = 5
    eq(t, "recovery quiet", StreamQuality_sustainedUpgrade(c), 10)
    c = upgradeCtx() : c.secondsSinceQualityChange = 100
    eq(t, "cooldown wait", StreamQuality_sustainedUpgrade(c), 20)
    c = upgradeCtx() : c.secondsSinceQualityChange = 130
    eq(t, "cooldown over", StreamQuality_sustainedUpgrade(c), 0)
    c = upgradeCtx() : c.secondsSinceQualityChange = 130 : c.failedUpgrades = 1
    eq(t, "cooldown doubled", StreamQuality_sustainedUpgrade(c), 110)
end sub

' Production 2026-11-05 (#273): Wi-Fi, a 10.6 Mbps episode transcoded at
' 5.64 Mbps, this item's readings far above it, the remembered remux
' throughput low. The step-up fired every ~2 min and re-requested 5.64 Mbps.
function remoteUpgradeCtx() as object
    return {
        isAuto: true, isWired: false, isTranscoding: true, isBusy: false,
        autoCap: 34000000, activeCap: 5640000, sourceBps: 10600000, sustainedBps: 30000000,
        secondsSinceRecovery: -1, secondsSinceQualityChange: -1, failedUpgrades: 0
    }
end function

sub testUpgradeRequestsItsTarget(t as object)
    c = remoteUpgradeCtx()
    eq(t, "remote upgrade fires", StreamQuality_sustainedUpgrade(c), 0)
    eq(t, "target is the source", StreamQuality_upgradeTargetBps(c), 10600000)
    eq(t, "target under a low ceiling", StreamQuality_upgradeTargetBps(upgradeCtx()), 44000000)
    c = remoteUpgradeCtx() : c.sustainedBps = 16000000
    eq(t, "target is the wifi ceiling", StreamQuality_upgradeTargetBps(c), 8000000)
    ' The request carries the target, not a recomputed Auto cap.
    eq(t, "auto request uses the target", StreamQuality_requestCapBps(0, 0, 0, 10600000), 10600000)
    eq(t, "plain auto", StreamQuality_requestCapBps(0, 0, 0, 0), 0)
    eq(t, "pick beats target", StreamQuality_requestCapBps(8000000, 0, 0, 10600000), 8000000)
    eq(t, "settings cap beats target", StreamQuality_requestCapBps(0, 3000000, 0, 10600000), 3000000)
    eq(t, "step-down beats target", StreamQuality_requestCapBps(0, 0, 4000000, 10600000), 4000000)
    ' No restart for a step too small to see.
    c = remoteUpgradeCtx() : c.activeCap = 9000000
    eq(t, "too small a gain", StreamQuality_sustainedUpgrade(c), -1)
    c = remoteUpgradeCtx() : c.activeCap = 8000000
    eq(t, "a third more", StreamQuality_sustainedUpgrade(c), 0)
    ' A restart that came back no higher failed.
    eq(t, "same cap is a noop", StreamQuality_upgradeWasNoop(5640000, 5640000), true)
    eq(t, "lower cap is a noop", StreamQuality_upgradeWasNoop(5640000, 5000000), true)
    eq(t, "higher cap worked", StreamQuality_upgradeWasNoop(5640000, 10600000), false)
    eq(t, "no upgrade pending", StreamQuality_upgradeWasNoop(0, 5640000), false)
end sub

' Only a remux's readings measure the link; a re-encode's are the encoder's.
sub testReencodes(t as object)
    eq(t, "audio only", StreamQuality_reencodesVideo("AudioCodecNotSupported"), false)
    eq(t, "remux after direct play refused", StreamQuality_reencodesVideo("DirectPlayError"), false)
    eq(t, "over the cap", StreamQuality_reencodesVideo("AudioCodecNotSupported,ContainerBitrateExceedsLimit"), true)
    eq(t, "url-encoded", StreamQuality_reencodesVideo("AudioCodecNotSupported%2CContainerBitrateExceedsLimit"), true)
    eq(t, "codec", StreamQuality_reencodesVideo("VideoCodecNotSupported"), true)
    eq(t, "range", StreamQuality_reencodesVideo("VideoRangeTypeNotSupported"), true)
    eq(t, "nothing", StreamQuality_reencodesVideo(""), false)
end sub

sub testForgetLinkRates(t as object)
    rates = {}
    rates[StreamQuality_sustainedKey("http://a.example.test:8096", true)] = [1]
    rates[StreamQuality_sustainedKey("http://a.example.test:8096", false)] = [2]
    rates[StreamQuality_sustainedKey("http://b.example.test:8096", false)] = [3]
    kept = StreamQuality_withoutLinkRates(rates, ["HTTP://A.example.test:8096/"])
    eq(t, "both link kinds gone", kept.Count(), 1)
    eq(t, "other server kept", kept.DoesExist(StreamQuality_sustainedKey("http://b.example.test:8096", false)), true)
    eq(t, "input untouched", rates.Count(), 3)
    eq(t, "nothing to drop", StreamQuality_withoutLinkRates(rates, []).Count(), 3)
    eq(t, "nothing stored", StreamQuality_withoutLinkRates(invalid, ["x"]).Count(), 0)
end sub
