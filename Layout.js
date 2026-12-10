// The cover's geometry: how big it is in each placement, where the cover
// pane sits, the window inset the threshold is measured against, and the
// hyprctl readings that feed the inset.
//
// These are the numbers behind the divider and anchor regressions: a cover a
// few pixels too wide eats the pane rule, a band that does not yield to a full
// height cover leaves a margin it cannot afford, and an inset derived wrongly
// makes the widest allowed panel unreachable. Kept here so
// extras/test-layout.js can exercise the clamps without a compositor.

function asNumber(value) {
    var n = Number(value)
    return isFinite(n) ? n : 0
}

// Where a block starts when it is centred in its viewport. Returns zero once
// the block no longer fits, so the caller scrolls from the top instead of
// hiding a row above the viewport. Shared by the album caption/list block and
// karaoke's lines, which both centre what fits and scroll what does not.
function centeredOffset(parentHeight, contentHeight) {
    return Math.max(0, Math.round((asNumber(parentHeight) - asNumber(contentHeight)) / 2))
}

// The share of the pane region the cover takes. In auto mode the placement the
// compositor chose picks the size; with the pane pinned on or off the stored
// cover-size setting is in charge.
function coverScalePct(mode, band, scale) {
    return mode === "auto" ? (band ? 100 : 30) : asNumber(scale)
}

// 100% is the full distance from the top of the player to the now-playing
// strip; every smaller value is that fraction. A share, not a pixel count, so
// one setting means the same thing on any monitor.
function heroCover(paneHeight, scalePct, uiScale) {
    return Math.max(Math.round(48 * uiScale),
        Math.round(asNumber(paneHeight) * asNumber(scalePct) / 100))
}

// Width the three lists keep beside the cover pane. Up to a readable maximum
// it is the old 40% of the window, so a small panel behaves exactly as before.
// Past that the lists stop growing and the cover may take the whole pane height:
// on a large, tall window a fixed 40% would hold the cover short of the top and the
// strip even though there is plenty of room for both.
function browserListMinWidth(windowWidth, uiScale) {
    var ui = asNumber(uiScale) || 1
    return Math.min(Math.round(asNumber(windowWidth) * 0.40),
        Math.round(680 * ui))
}

// The framed cover is the same feature in album view and karaoke beside the
// words: one fit from the pane height, a 60% width cap and the room left beside
// a readable companion column. Sharing it means equal scale settings draw the
// same square; both views then centre it with the same margin, so it lands in
// the same spot when the bar is hidden. The companion floor keeps a cramped
// window from squeezing the titles or the words away.
function featureCoverSize(paneHeight, windowWidth, margin, gap, minCompanionWidth, uiScale, scalePct) {
    var heightRoom = asNumber(paneHeight) - asNumber(margin) * 2
    var companionRoom = asNumber(windowWidth) - asNumber(margin) * 2
        - asNumber(gap) - asNumber(minCompanionWidth)
    var fit = Math.min(heightRoom, Math.round(asNumber(windowWidth) * 0.60), companionRoom)
    var pct = scalePct === undefined ? 100 : asNumber(scalePct)
    var scaled = Math.round(fit * pct / 100)
    return Math.max(Math.round(48 * uiScale),
        Math.min(heightRoom, companionRoom, scaled))
}

// Album view follows karaoke's fit rather than keeping its own 50%/list-room
// rule: at the same 100% setting the cover was a different size and sat at a
// different y, which read as the cover jumping when switching views.
function albumCoverSize(windowWidth, paneHeight, margin, gap, minCompanionWidth, uiScale, scalePct) {
    return featureCoverSize(paneHeight, windowWidth, margin, gap,
        minCompanionWidth, uiScale, scalePct)
}

// The width a feature view reserves beside the companion column. Below 100% it
// is the cover's natural fit: shrinking the cover then changes only the cover, so
// the titles or lyrics keep their width and the cover's centre stays put. Above
// 100% the cover has been let into the room the companion can spare, so the slot
// grows with it and the layout moves exactly as it did before.
function featureCoverSlotSize(windowWidth, paneHeight, margin, gap, minCompanionWidth, uiScale, scalePct) {
    var natural = featureCoverSize(paneHeight, windowWidth, margin, gap,
        minCompanionWidth, uiScale, 100)
    var scaled = featureCoverSize(paneHeight, windowWidth, margin, gap,
        minCompanionWidth, uiScale, scalePct)
    return Math.max(natural, scaled)
}

// Centres a framed cover in that slot. The slot is measured from the right edge
// of the reading frame, so its centre -- and the cover's -- holds still while the
// size changes.
function featureCoverX(windowWidth, slotWidth, coverWidth, rightGap) {
    var center = asNumber(windowWidth) - asNumber(rightGap)
        - asNumber(slotWidth) / 2
    return Math.round(center - asNumber(coverWidth) / 2)
}

// The right-hand margin of the cover pane. It comes from the same padding
// setting as the other edges: off is flush with the panel, on uses the same
// inset as the top, bottom and inner edge. A fixed extra gutter made the cover
// stop short of the edge by an amount that only made sense on one monitor.
function paneCoverRightGap(padded, pad) {
    return padded ? Math.max(0, asNumber(pad)) : 0
}

// Album view frames the cover as a feature, so it keeps the same right margin as
// the karaoke reading surface instead of running flush with the library pane.
// The browser's edge alone follows Cover padding.
function coverPaneEdgeGap(options) {
    var o = options || {}
    if (o.albumView) return Math.max(0, asNumber(o.readingMargin))
    return paneCoverRightGap(o.padded, o.pad)
}

// The square the cover is drawn at in its pane, or 0 when no pane is showing.
// The cap is the room the three lists must keep rather than a fixed share of the
// window, so a full-height cover is reachable on a large display. The floor keeps
// a tiny panel from drawing a postage stamp.
function paneCoverSize(options) {
    var o = options || {}
    if (!o.shown) return 0
    if (o.albumView) return o.albumCover
    var ui = asNumber(o.uiScale) || 1
    var reserved = o.minListWidth === undefined
        ? browserListMinWidth(asNumber(o.windowWidth), ui)
        : asNumber(o.minListWidth)
    // The right margin from the padding setting is always in the pane. Padding
    // adds the inner margin and its rule too; all of it is width the cover
    // itself cannot use.
    var paneExtras = asNumber(o.edgeGap)
    if (o.padded)
        paneExtras += asNumber(o.coverPad) + asNumber(o.rule)
    var maxCover = asNumber(o.windowWidth) - reserved - paneExtras
    return Math.max(Math.round(48 * ui),
        Math.min(asNumber(o.heroCover), maxCover))
}

// Width of the cover pane: the cover, its right margin, and -- when padding
// is on -- the inner margin plus the rule. With padding off the cover meets both
// the divider and the panel edge, riding over the rule with no strip reserved.
// Album view never reserves the rule: its pane sits beside the centred column.
function coverPaneWidth(options) {
    var o = options || {}
    if (!o.shown) return 0
    var pad = o.padded ? asNumber(o.coverPad) : 0
    var rule = o.padded && !o.albumView ? asNumber(o.rule) : 0
    return asNumber(o.paneCoverSize) + asNumber(o.edgeGap) + pad + rule
}

// How far the cover is held off the pane edge it is aligned to. Fixed at the
// padding until the space left over shrinks below it, at which point the inset
// gives way so a full-height cover sits flush against the top and the strip.
function coverBandInset(coverPad, paneHeight, paneCoverSize) {
    return Math.min(asNumber(coverPad),
        Math.max(0, Math.round((asNumber(paneHeight) - asNumber(paneCoverSize)) / 2)))
}

// The cover's y inside the pane: against the top or bottom edge (bar the inset
// above), or centred.
function coverBandY(align, paneHeight, paneCoverSize, inset) {
    if (align === "top") return inset
    if (align === "middle")
        return Math.round((asNumber(paneHeight) - asNumber(paneCoverSize)) / 2)
    return asNumber(paneHeight) - inset - asNumber(paneCoverSize)
}

// The floating cover: the same share of the pane height, capped so it never
// spills past the gutter it keeps from the window edges.
function floatingCoverSize(hero, windowWidth, paneHeight, gutter, uiScale) {
    return Math.max(Math.round(48 * uiScale),
        Math.min(hero, asNumber(windowWidth) - gutter * 2,
            asNumber(paneHeight) - gutter * 2))
}

// Karaoke's cover beside the lyrics uses the shared feature fit. The height is
// the reading pane, not the whole window, so showing the footer for the session
// with Alt+P shrinks the cover with the rest of the pane instead of overflowing it.
function karaokeCoverSize(windowWidth, paneHeight, margin, gap, minTextWidth, uiScale, scalePct) {
    return featureCoverSize(paneHeight, windowWidth, margin, gap,
        minTextWidth, uiScale, scalePct)
}

// Karaoke's background cover: a wash behind the words that fills the reading
// area. The cover-size setting scales it in both dimensions and keeps it
// centred, so a smaller share pulls it in from every edge rather than leaving
// it stuck to the top-left corner. Returns both the box and its centred offset.
function karaokeBackgroundCover(parentWidth, parentHeight, scalePct) {
    // A corrupt stored size must never produce a negative item box; zero is the
    // same "no wash" answer the other scaled helpers fall back to.
    var pct = Math.max(0, scalePct === undefined ? 100 : asNumber(scalePct))
    var w = Math.round(asNumber(parentWidth) * pct / 100)
    var h = Math.round(asNumber(parentHeight) * pct / 100)
    return {
        width: w,
        height: h,
        x: Math.round((asNumber(parentWidth) - w) / 2),
        y: Math.round((asNumber(parentHeight) - h) / 2)
    }
}

// The shared home for the transient overlays: typed letters, transport replies
// and MPD errors all read their x from here, so one setting moves the lot. Both
// homes centre on the tracks pane; with no browser on screen the window centre
// is the only meaningful place. A floating cover owns the lower right, so the
// box slides left only as far as it must to clear it.
function readoutX(options) {
    var o = options || {}
    var w = Math.max(0, asNumber(o.width))
    var gutter = asNumber(o.gutter)
    if (!o.paneVisible)
        return Math.round((asNumber(o.parentWidth) - w) / 2)
    var guard = o.guard === undefined ? asNumber(o.parentWidth) : asNumber(o.guard)
    var left = asNumber(o.tracksLeft)
    var center = asNumber(o.tracksCenter)
    return Math.round(Math.max(left + gutter + w,
        Math.min(center + w / 2, guard)) - w)
}

// Vertical home for one box in a stack sharing that x. Items run bottom-to-top
// (find, transport, error): "bottom" grows the stack up from the band above the
// strip, "center" centres the whole stack in the list area, so a queue of
// notices still lands where the eye is. Hidden items take no room and leave no
// gap behind, which keeps a single notice in exactly the find readout's spot.
function readoutStackY(options) {
    var o = options || {}
    var items = o.items || []
    var index = Math.max(0, Math.min(items.length - 1, Math.round(asNumber(o.index))))
    var gap = Math.max(0, asNumber(o.gap))
    var i, count = 0, total = 0, below = 0
    for (i = 0; i < items.length; i++) {
        if (items[i] && items[i].visible) {
            count++
            total += Math.max(0, asNumber(items[i].height))
        }
    }
    total += gap * Math.max(0, count - 1)
    for (i = 0; i < index; i++) {
        if (items[i] && items[i].visible)
            below += Math.max(0, asNumber(items[i].height)) + gap
    }
    var h = items[index] && items[index].visible
        ? Math.max(0, asNumber(items[index].height)) : 0
    if (o.centered) {
        var paneArea = Math.max(0, asNumber(o.parentHeight) - asNumber(o.stripHeight))
        return Math.round((paneArea - total) / 2) + Math.round(total - h - below)
    }
    return Math.round(asNumber(o.parentHeight) - asNumber(o.stripHeight)
        - asNumber(o.gutter) - below - h)
}

// The width of the track column when lyrics share album view's surface. The
// column takes about a third of the room beside the cover, held inside a band
// that keeps a title readable without leaving the words a sliver. Zero is the
// signal that the two columns cannot fit: album view then keeps the tracks and
// drops the companion rather than squeezing both.
function companionTrackWidth(options) {
    var o = options || {}
    var content = asNumber(o.contentWidth)
    var ui = asNumber(o.uiScale) || 1
    var min = Math.round(180 * ui)
    var max = Math.round(360 * ui)
    var room = content - asNumber(o.minLyricsWidth)
    if (room < min) return 0
    return Math.max(min, Math.min(max, Math.round(content * 0.34), room))
}

// Whether the cover pane is showing. Auto hides it on a narrow window so the
// three-pane layout stays usable, and keeps it while the screen's frame is
// still unknown rather than flickering it away for the frame before the
// compositor answers. A few pixels of slack cover the compositor's own
// per-side rounding, which otherwise makes the top of the range unreachable.
function coverBandVisible(options) {
    var o = options || {}
    if (o.mode === "on") return true
    if (o.mode === "off") return false
    // Auto-hide at very narrow widths to keep the three-pane layout usable.
    if (o.width > 0 && o.width < Math.round(680 * o.uiScale)) return false
    if (o.screenWidth <= 0 || !o.frameRead) return true
    return o.windowWidth + o.slack >= o.minWidth
}

// Room the seeker claims when it becomes the strip's top edge: the bar itself
// plus a couple of pixels of air before the labels start. The strip grows by
// exactly this much and the content row is inset by the same amount, so the
// row keeps its old height and the transport stays on its centre line.
function seekEdgeInset(thickness, uiScale) {
    var bar = Math.max(1, Math.round(asNumber(thickness)))
    return Math.round((bar + 2) * (asNumber(uiScale) || 1))
}

// Height of the reduced footer: one square seek bar with no room for a title or
// transport. It reuses Seeker height so the same rung the normal bar is set to
// draws the pure strip too; only the top pad stands down.
function seekerOnlyHeight(seekThickness, uiScale) {
    var ui = asNumber(uiScale) || 1
    return Math.max(1, Math.round(asNumber(seekThickness) * ui))
}

// Height of the now-playing strip. Inline progress removes its progress row
// when that arrangement is actually on show, so the strip gives that space back
// instead of holding an empty band. The one-line track layout removes the title
// row in the same way, whether the seeker shares that line or sits below it. The
// edge placement also asks for inline geometry, but its bar is an overlay and
// its clock keeps a line of its own, so it keeps the stacked base and grows only
// by the edge inset -- otherwise switching from a stacked bar to the edge would
// make the strip shorter.
// Above a 9px seeker the bar's slot grows, and the strip grows with it so the
// title keeps the same breathing room instead of being pushed towards the top
// edge. Seeker as edge is different: the bar is an overlay on the strip's top
// edge, not a line inside the row, so its inset below is the whole claim.
// Growing the text row as well would leave the clock floating above a widening
// gap. The optional top pad is air above the title: it grows the band and is
// inset from the content row by the same amount, so the transport does not
// shift down.
function stripHeight(inline, seekThickness, uiScale, seekEdge, topPad, singleLine) {
    // The one-line track layout gives back the row the title used to own: 18px
    // in either arrangement, so Inline keeps one line and the stacked and edge
    // arrangements keep two. The caller only asks for it while the strip is
    // actually drawn, so no separate guard is needed here.
    var base = (inline && !seekEdge) ? (singleLine ? 48 : 66)
        : (singleLine ? 66 : 84)
    var extra = seekEdge ? 0 : Math.max(0, Math.round(asNumber(seekThickness)) - 9)
    var plain = Math.round((base + extra) * (asNumber(uiScale) || 1))
    return plain + (seekEdge ? seekEdgeInset(seekThickness, uiScale) : 0)
        + asNumber(topPad)
}

// The compositor's frame around the panel, in logical pixels. Hyprland reports
// the gap and border in physical pixels, so they are scaled by the ratio of the
// panel's logical width to its physical one. Zero when either width is unknown.
function windowInset(gap, border, logicalWidth, physicalWidth) {
    if (!(logicalWidth > 0 && physicalWidth > 0)) return 0
    return Math.round((asNumber(gap) + asNumber(border)) * logicalWidth / physicalWidth)
}

// ---- compositor readings ----
//
// hyprctl's JSON, reduced to the few numbers the layout needs. These are string
// parsing rather than geometry, but they are the *input* to windowInset and the
// cover threshold, and they fail in quiet ways (a missing hyprctl, Hyprland
// not running, a CSS-shaped option), so they are kept pure and tested beside
// the geometry they feed instead of in a binding only a live shell can reach.

// The single integer an option carries. border_size is a plain int, so it is
// read from `int`; a value given as CSS would still parse through the same
// path, which is why both keys are tried rather than assuming one shape. An
// unusable CSS answer falls through to the int instead of zeroing the inset.
function optionInt(raw) {
    try {
        var json = JSON.parse(raw || "{}")
        var css = String(json.css || "")
        var parts = css.match(/-?\d+(?:\.\d+)?/g) || []
        var n = parts.length > 0 ? Number(parts[0]) : NaN
        if (!isFinite(n) || n < 0) n = Number(json.int)
        return isFinite(n) && n >= 0 ? Math.round(n) : 0
    } catch (e) {
        return 0
    }
}

// One side of a css_gaps option, in the order Hyprland reads them:
// "top right bottom left" when four numbers are given, "top/bottom left/right"
// when two, and all four the same when one. The width a window loses is the
// left plus the right gap, so a lone number is correct for a uniform config
// and wrong for an asymmetric one -- `gaps_out = 20 40` puts 40 on the sides
// and would otherwise measure 20. Reading the horizontal pair is the whole
// point of not just taking the first number.
function gapsOutHorizontal(raw) {
    try {
        var json = JSON.parse(raw || "{}")
        var css = String(json.css || "")
        var parts = css.match(/-?\d+(?:\.\d+)?/g)
        if (!parts || parts.length === 0) {
            var n = Number(json.int)
            return isFinite(n) && n >= 0 ? Math.round(n) : 0
        }
        var v = parts.map(Number)
        var left, right
        if (v.length >= 4) { right = v[1]; left = v[3] }
        else if (v.length === 3) { right = v[1]; left = v[1] }
        else if (v.length === 2) { right = v[1]; left = v[1] }
        else { right = v[0]; left = v[0] }
        if (!isFinite(left) || !isFinite(right) || left < 0 || right < 0) return 0
        // The inset is per side, and this figure is used as one side, so the
        // two sides are averaged: an asymmetric gap has no single per-side
        // value, and the threshold only needs the window's reduction, which
        // left + right gives exactly when doubled at the call site.
        return Math.round((left + right) / 2)
    } catch (e) {
        return 0
    }
}

// The physical width of the monitor the panel is on, found by name rather
// than taken as the first entry: on a multi-monitor desk Hyprland lists the
// monitors in its own order, and the first is not necessarily the one this
// window opened on. Falling back to the first is only for the case where the
// screen has no name to match yet; the inset is then wrong on a mixed-scale
// desk, which is the same fault as before and no worse.
function monitorWidthFor(raw, name) {
    try {
        var list = JSON.parse(raw || "[]")
        if (!list || list.length === 0) return 0
        for (var i = 0; i < list.length; i++) {
            if (name !== "" && list[i].name === name && isFinite(Number(list[i].width)))
                return Math.round(Number(list[i].width))
        }
        if (isFinite(Number(list[0].width))) return Math.round(Number(list[0].width))
    } catch (e) {
        // hyprctl missing / Hyprland not running: leave the inset at zero.
    }
    return 0
}

// The scale of the monitor the panel is on, matched by name for the same
// reason as monitorWidthFor: on a mixed-scale desk the first entry is not
// necessarily the screen this window opened on. Hyprland reports `scale` as
// physical pixels per logical pixel, which is the number the divider quantum
// is derived from. Zero means "not answered"; the panel then falls back to
// the screen's own ratio.
function monitorScaleFor(raw, name) {
    try {
        var list = JSON.parse(raw || "[]")
        if (!list || list.length === 0) return 0
        for (var i = 0; i < list.length; i++) {
            if (name !== "" && list[i].name === name && Number(list[i].scale) > 0)
                return Number(list[i].scale)
        }
        if (Number(list[0].scale) > 0) return Number(list[0].scale)
    } catch (e) {
        // hyprctl missing / Hyprland not running: the fallback handles it.
    }
    return 0
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = {
        centeredOffset: centeredOffset,
        coverScalePct: coverScalePct,
        heroCover: heroCover,
        browserListMinWidth: browserListMinWidth,
        albumCoverSize: albumCoverSize,
        featureCoverSlotSize: featureCoverSlotSize,
        featureCoverX: featureCoverX,
        paneCoverRightGap: paneCoverRightGap,
        coverPaneEdgeGap: coverPaneEdgeGap,
        paneCoverSize: paneCoverSize,
        coverPaneWidth: coverPaneWidth,
        coverBandInset: coverBandInset,
        coverBandY: coverBandY,
        floatingCoverSize: floatingCoverSize,
        karaokeCoverSize: karaokeCoverSize,
        karaokeBackgroundCover: karaokeBackgroundCover,
        readoutX: readoutX,
        readoutStackY: readoutStackY,
        companionTrackWidth: companionTrackWidth,
        coverBandVisible: coverBandVisible,
        seekEdgeInset: seekEdgeInset,
        seekerOnlyHeight: seekerOnlyHeight,
        stripHeight: stripHeight,
        windowInset: windowInset,
        optionInt: optionInt,
        gapsOutHorizontal: gapsOutHorizontal,
        monitorWidthFor: monitorWidthFor,
        monitorScaleFor: monitorScaleFor
    }
}
