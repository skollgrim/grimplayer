// The two-line identity plate shared by album view's caption and karaoke's
// header.
//
// A record is named by a lead -- the artist -- and cited under it by one credit
// line: album or track title, year, length. When there is no artist to lead
// with, the first of those credited pieces takes the heading instead, so a
// record is never left with a nameless line above its details.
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
    module.exports = { compose: compose }
}
