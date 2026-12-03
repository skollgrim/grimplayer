// LRC parsing, the playing-line search, and the lyric scroll arithmetic.
//
// Kept out of GrimPlayer.qml so the timing rules can be exercised without a
// shell: extras/test-lyrics.js loads this file under Node. The guarded module
// export at the bottom is inert inside QML, where `module` does not exist.

function asText(value) {
    return String(value === undefined || value === null ? "" : value)
}

// A lyric file as a flat list of { time, text }. Timed lines come first in
// time order; plain lines follow in file order with time -1. The panel renders
// the list in order and highlights the entry the playback clock has reached.
function parse(text) {
    var source = asText(text)
    var lines = source.replace(/\r\n/g, "\n").replace(/\r/g, "\n").split("\n")
    var out = []
    // LRC's global offset is a timing directive, not just metadata: positive
    // means the words run early, so every timestamp moves back by that much.
    var offsetRe = /\[offset:\s*([+-]?\d+)\s*\]/gi
    var offsetMatch
    var shift = 0
    while ((offsetMatch = offsetRe.exec(source)) !== null)
        shift = (parseInt(offsetMatch[1], 10) || 0) / 1000
    // [mm:ss.xx], and the [mm:ss:xx] spelling some writers emit. A third
    // fraction digit means milliseconds rather than hundredths.
    var re = /\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]/g
    // A line that is nothing but LRC metadata tags -- [ar:], [ti:],
    // [offset:] -- is not lyrics. Without this it would fall through to the
    // plain-text branch and be printed verbatim. Bracket words in plain files,
    // like a "[Chorus]" heading, are left alone.
    var metaOnly = /^(?:\[(?:ar|al|ti|au|by|re|ve|length|offset|tool):[^\]]*\]\s*)+$/i
    for (var i = 0; i < lines.length; i++) {
        var l = lines[i]
        re.lastIndex = 0
        var m
        var times = []
        while ((m = re.exec(l)) !== null) {
            var mm = parseInt(m[1]) || 0
            var ss = parseInt(m[2]) || 0
            var frac = m[3] !== undefined ? m[3] : "0"
            var part = frac.length === 1 ? parseInt(frac) / 10
                    : frac.length === 2 ? parseInt(frac) / 100
                    : parseInt(frac.substring(0, 3)) / 1000
            times.push(mm * 60 + ss + (part || 0))
        }
        if (times.length === 0) {
            var t = l.trim()
            if (t !== "" && !metaOnly.test(t)) out.push({ time: -1, text: t, order: out.length })
            continue
        }
        var content = l.replace(/\[[^\]]*\]/g, "").trim()
        if (content === "") continue
        for (var ti = 0; ti < times.length; ti++) {
            var time = Math.max(0, times[ti] - shift)
            out.push({ time: time, text: content, order: out.length })
        }
    }
    // `order` breaks ties: a plain file has no times at all, and every repeated
    // timestamp would otherwise be free to shuffle.
    out.sort(function (a, b) {
        if (a.time < 0 && b.time < 0) return a.order - b.order
        if (a.time < 0) return 1
        if (b.time < 0) return -1
        if (a.time === b.time) return a.order - b.order
        return a.time < b.time ? -1 : 1
    })
    var sorted = []
    for (var s = 0; s < out.length; s++) sorted.push({ time: out[s].time, text: out[s].text })
    return sorted
}

// The position sent to MPD for a timed lyric, in seconds with hundredths kept.
// Rounding a LRC time like 83.45 down to 83 put the playhead before the line's
// own highlight lead, so the words still showed the previous line and the next
// line key aimed at 83.45 again -- stuck on the same line. MPD's seek accepts
// fractions, so there is no reason to lose the resolution the file carries.
function seekTime(seconds) {
    var t = Number(seconds)
    if (!isFinite(t)) return -1
    return Math.max(0, Math.round(t * 100) / 100)
}

// Index of the last timed line the clock has reached, or -1 before the first
// one. The quarter second of lead lets a line light up as it is sung rather
// than after the word has gone by. Any LRC offset is already baked into the
// timestamps by parse().
function activeIndex(lines, elapsed) {
    if (!lines || lines.length === 0) return -1
    var at = Number(elapsed) || 0
    var best = -1
    for (var i = 0; i < lines.length; i++) {
        var t = Number(lines[i].time)
        // Plain lines sit after the timed ones and have no moment of their own.
        if (t < 0) continue
        if (t <= at + 0.25) best = i
        else break
    }
    return best
}

// The first line from `start`, moving by `step`, that carries a time; or -1.
// Plain lines have no moment to jump to, so they are passed over.
function nextTimed(lines, start, step) {
    for (var i = start; i >= 0 && i < lines.length; i += step) {
        if (Number(lines[i].time) >= 0) return i
    }
    return -1
}

// Where to seek for a line step in karaoke. direction < 0 is the previous line,
// anything else the next. The current line is the one the clock has reached;
// before the first timed line, forward jumps to it. Stepping back from the first
// line restarts that line, which is more useful than refusing at the top. Returns
// -1 when there is no timed line in that direction.
function lineTarget(lines, elapsed, direction) {
    if (!lines || lines.length === 0) return -1
    var step = direction < 0 ? -1 : 1
    var at = activeIndex(lines, elapsed)
    var index = -1
    if (at < 0) {
        if (step < 0) return -1
        index = nextTimed(lines, 0, 1)
    } else {
        index = nextTimed(lines, at + step, step)
        if (index < 0 && step < 0 && at === 0) index = 0
    }
    if (index < 0 || index >= lines.length) return -1
    var time = Number(lines[index].time)
    if (!(time >= 0)) return -1
    return Math.max(0, time)
}

// Where the view has to scroll for a line to sit in the middle of the visible
// text. Clamped to the scrollable range, so the first and last lines rest
// against their edges instead of leaving a blank half-screen.
function scrollTarget(itemY, itemHeight, viewportHeight, contentHeight) {
    var max = Math.max(0, contentHeight - viewportHeight)
    var target = itemY - (viewportHeight - itemHeight) / 2
    return Math.max(0, Math.min(target, max))
}

// A keyboard or wheel step, kept inside the same range.
function scrollBy(currentY, delta, contentHeight, viewportHeight) {
    var max = Math.max(0, contentHeight - viewportHeight)
    return Math.max(0, Math.min(currentY + delta, max))
}

// Home and End.
function scrollEdge(edge, contentHeight, viewportHeight) {
    var max = Math.max(0, contentHeight - viewportHeight)
    return edge === 0 ? 0 : max
}

// A tag value as the filename fetch_lyrics.py would have used. Mirrors
// safe_name() there; the cache lookup and the helper have to agree.
function safeName(name) {
    var s = asText(name)
    s = s.replace(/[/\\\x00-\x1f]+/g, "-")
    s = s.replace(/\s+/g, " ")
    s = s.replace(/^[ .]+/, "").replace(/[ .]+$/, "")
    return s || "Unknown"
}

// Cache stems (no extension) for a track, in the order they are tried: the
// title as MPD gives it, then without a trailing parenthetical, which covers
// earlier runs that filed a track under its shorter name.
function cacheStems(home, artist, title) {
    var base = asText(home)
    var names = [asText(title)]
    var short = asText(title).replace(/\s*[\(\[][^\)\]]*[\)\]]\s*$/, "").trim()
    if (short && short !== asText(title)) names.push(short)
    var stems = []
    for (var i = 0; i < names.length; i++) {
        var p = base + "/" + safeName(artist) + " - " + safeName(names[i])
        if (stems.indexOf(p) < 0) stems.push(p)
    }
    return stems
}

// Whether a `currentsong` event names a different file from the one whose
// words are already loaded. MPD rebuilds the current-song map on play and
// pause as well as on a track change, so the caller must not treat every
// event as a new track: reloading clears the words and resets the scroll,
// which read as karaoke jumping to the top when a paused reader pressed Space.
function fileChanged(loaded, current) {
    return asText(loaded) !== asText(current)
}

// The path a sidecar .lrc/.txt would sit at: the track beside the library,
// without its extension.
function localStem(musicDir, rel) {
    return (asText(musicDir) + "/" + asText(rel)).replace(/\.[^./]+$/, "")
}

// The helper's argv. The order is the contract with fetch_lyrics.py's parser.
function helperArgs(options) {
    var o = options || {}
    var args = ["python3", asText(o.script),
        "--music-dir", asText(o.musicDir),
        "--file", asText(o.file),
        "--artist", asText(o.artist),
        "--title", asText(o.title),
        "--album", asText(o.album),
        "--duration", asText(o.duration)]
    // "Fetch lyrics" off keeps the helper to local files only: embedded tags,
    // sidecars and the cache, with no request to lrclib.
    if (o.offline) args.push("--offline")
    return args
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        parse: parse,
        seekTime: seekTime,
        activeIndex: activeIndex,
        lineTarget: lineTarget,
        scrollTarget: scrollTarget,
        scrollBy: scrollBy,
        scrollEdge: scrollEdge,
        safeName: safeName,
        cacheStems: cacheStems,
        fileChanged: fileChanged,
        localStem: localStem,
        helperArgs: helperArgs
    }
}
