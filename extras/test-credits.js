#!/usr/bin/env node
// Exercises the identity plate shared by album view and karaoke without a
// running shell:
//   node extras/test-credits.js
"use strict"

const assert = require("node:assert/strict")
const Credits = require("../Credits.js")

let failed = 0
function check(name, actual, expected) {
    try {
        assert.deepEqual(actual, expected)
        console.log("ok   " + name)
    } catch (err) {
        failed++
        console.log("FAIL " + name + "\n     expected: " + JSON.stringify(expected)
            + "\n     actual:   " + JSON.stringify(actual))
    }
}

const lead = { text: "Håkon Brunborg", shown: true }
const album = { text: "Little Weight", shown: true }
const title = { text: "Bed of Nails", shown: true }
const year = { text: "1973", shown: true }
const length = { text: "38 min", shown: true }

// Karaoke names the performance, so the artist and title share the byline and
// the album and length sit under it. Album view still names the record with
// the artist alone above the credit line.
check("artist and title share karaoke's byline",
    Credits.composeTrack(lead, title, [album, length]),
    { heading: "Håkon Brunborg \u2013 Bed of Nails",
      meta: "Little Weight · 38 min", metaVisible: true })

// Either half of the byline can stand alone: a hidden artist lets the title
// head the line, and a hidden title leaves the artist without a dangling dash.
check("the title leads karaoke when there is no artist",
    Credits.composeTrack({ text: "", shown: true }, title, [album, length]),
    { heading: "Bed of Nails", meta: "Little Weight · 38 min", metaVisible: true })

check("a hidden artist leaves the title alone on the byline",
    Credits.composeTrack({ text: "Håkon Brunborg", shown: false }, title,
        [album, length]),
    { heading: "Bed of Nails", meta: "Little Weight · 38 min", metaVisible: true })

check("a hidden title leaves the artist alone on the byline",
    Credits.composeTrack(lead, { text: "Bed of Nails", shown: false },
        [album, length]),
    { heading: "Håkon Brunborg", meta: "Little Weight · 38 min", metaVisible: true })

check("an empty title leaves no trailing dash",
    Credits.composeTrack(lead, { text: "", shown: true }, [album, length]),
    { heading: "Håkon Brunborg", meta: "Little Weight · 38 min", metaVisible: true })

check("the album can stand under a byline with no credits",
    Credits.composeTrack(lead, title, []),
    { heading: "Håkon Brunborg \u2013 Bed of Nails", meta: "", metaVisible: false })

check("karaoke without a byline keeps the album as a credit",
    Credits.composeTrack({ text: "", shown: true }, { text: "", shown: true },
        [album, length]),
    { heading: "", meta: "Little Weight · 38 min", metaVisible: true })

check("karaoke with nothing shown is an empty plate",
    Credits.composeTrack({ text: "", shown: false }, { text: "", shown: false }, []),
    { heading: "", meta: "", metaVisible: false })

// Album view's shape: the album is the fallback and the year and length follow.
check("artist leads, album and year are credited below",
    Credits.compose(lead, album, [year, length]),
    { heading: "Håkon Brunborg", meta: "Little Weight · 1973 · 38 min",
      metaVisible: true })

// With no artist, the fallback takes the heading and is not repeated below.
check("album leads when there is no artist",
    Credits.compose({ text: "", shown: true }, album, [year, length]),
    { heading: "Little Weight", meta: "1973 · 38 min", metaVisible: true })

check("track title leads when there is no artist",
    Credits.compose({ text: "", shown: true }, title, [album, length]),
    { heading: "Bed of Nails", meta: "Little Weight · 38 min", metaVisible: true })

// A switched-off lead is the same as a missing one.
check("a hidden artist lets the fallback lead",
    Credits.compose({ text: "Håkon Brunborg", shown: false }, album, [year, length]),
    { heading: "Little Weight", meta: "1973 · 38 min", metaVisible: true })

// A switched-off or empty piece drops out with no dangling separator.
check("empty pieces leave no separators",
    Credits.compose(lead, { text: "", shown: true },
        [{ text: "", shown: true }, { text: "38 min", shown: true }]),
    { heading: "Håkon Brunborg", meta: "38 min", metaVisible: true })

// A single credit can stand on its own without a heading.
check("a lone year does not become a heading",
    Credits.compose({ text: "", shown: true }, { text: "", shown: true }, [year]),
    { heading: "", meta: "1973", metaVisible: true })

check("nothing shown is an empty plate",
    Credits.compose({ text: "", shown: false }, { text: "", shown: false }, []),
    { heading: "", meta: "", metaVisible: false })

// The artist alone keeps a heading and an empty credit line.
check("the artist can stand alone",
    Credits.compose(lead, { text: "", shown: false }, []),
    { heading: "Håkon Brunborg", meta: "", metaVisible: false })

if (failed > 0) {
    console.log("\n" + failed + " failed")
    process.exit(1)
}
console.log("\nall passed")
