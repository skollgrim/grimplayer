// The two-line identity plate shared by album view's caption and karaoke's
// header.
//
// Album view names the record: a lead -- the artist -- and one credit line
// under it, album, year, length. Karaoke names the performance: the artist and
// track title share a byline, and the album and length are cited under it. When
// there is no artist to lead with, the first of those credited pieces takes the
// heading instead, so a plate is never left with a nameless line above its
// details.
//
// Plain script rather than a `.pragma library`, like Names.js, so a change is
// picked up with the component that imports it and extras/test-credits.js can
// exercise the rules under Node.

function shownText(piece) {
    if (!piece || !piece.shown) return ""
    var text = piece.text
    if (text === undefined || text === null) return ""
    return String(text)
}

// lead:     { text, shown }        the artist
// fallback: { text, shown }        the piece that can take the heading instead
//                                  (the album in album view, the track title in
//                                  karaoke)
// credits:  [{ text, shown }, ...] everything cited after the fallback
//
// Returns { heading, meta, metaVisible }. The fallback joins the credit line
// only while the lead is heading; when it is the heading itself it is not
// repeated below.
function compose(lead, fallback, credits) {
    var leadText = shownText(lead)
    var fallbackText = shownText(fallback)
    var heading = leadText !== "" ? leadText
        : fallbackText !== "" ? fallbackText : ""

    var parts = []
    if (leadText !== "" && fallbackText !== "") parts.push(fallbackText)
    return plate(heading, parts, credits)
}

// Karaoke names the performance rather than the record: the artist and the
// track title share one byline, and the album and length are cited under it.
// The dash belongs between two names, never trailing one, so a hidden artist or
// title leaves a single name standing alone.
function composeTrack(lead, title, credits) {
    var leadText = shownText(lead)
    var titleText = shownText(title)
    var heading = leadText !== "" && titleText !== ""
        ? leadText + " \u2013 " + titleText
        : leadText !== "" ? leadText : titleText

    return plate(heading, [], credits)
}

// Appends the switched-on credits to the already-built parts, so a piece with
// no tag behind it drops out without leaving a dangling separator.
function plate(heading, parts, credits) {
    if (credits) {
        for (var i = 0; i < credits.length; i++) {
            var text = shownText(credits[i])
            if (text !== "") parts.push(text)
        }
    }

    return {
        heading: heading,
        meta: parts.join(" · "),
        metaVisible: parts.length > 0
    }
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = { compose: compose, composeTrack: composeTrack }
}
