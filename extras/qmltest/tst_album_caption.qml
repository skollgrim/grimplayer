import QtQuick
import QtTest
import "../../" as Plugin

// The caption used to live above a Flickable whose top anchor was chosen with a
// conditional. Toggling a detail switched that anchor while the view was up, and
// the Flickable kept its old full-height geometry: the first title rows sat under
// the caption and looked as though they had vanished. These tests pin the
// geometry instead, so a caption can appear or disappear without eating the list.
TestCase {
    id: test
    name: "AlbumCaption"

    Item {
        id: host
        width: 800
        height: 600

        Plugin.AlbumView {
            id: view
            anchors.fill: parent
            model: ["one", "two", "three", "four", "five"]
            titleFor: function (item) { return item }
            isCurrent: function () { return false }
            prefs: ({ uiScale: 1, fontBody: 0, albumFont: 0, albumTrackSpacing: 0 })
            albumTitle: "An Album"
            albumArtist: "An Artist"
            albumYear: "2020"
            albumDuration: "42 min"
        }
    }

    readonly property var caption: findChild(view, "caption")
    readonly property var flick: findChild(view, "flick")
    readonly property var column: findChild(view, "column")
    readonly property var headingDetail: findChild(view, "detailHeading")
    readonly property var metaDetail: findChild(view, "detailMeta")

    function setDetails(title, artist, year, duration) {
        view.showAlbumTitle = title
        view.showArtist = artist
        view.showYear = year
        view.showDuration = duration
    }

    function test_hiding_all_details_centres_the_list_on_its_own() {
        setDetails(false, false, false, false)
        compare(view.captionVisible, false)
        compare(caption.height, 0)
        verify(flick.y > 0, "a short list should still be centred")
        verify(Math.abs(flick.y - (host.height - (flick.y + column.implicitHeight))) <= 1,
            "the list should have equal space above and below")
        verify(flick.height > 0, "the list should still be drawn")
    }

    function test_a_shown_caption_moves_the_list_down() {
        setDetails(false, false, false, false)
        var bareListTop = flick.y

        setDetails(true, false, false, false)
        compare(view.captionVisible, true)
        verify(flick.y > bareListTop, "the track list should start below the caption")
        verify(caption.y + caption.height <= flick.y,
            "the caption should not sit on top of the tracks")
        verify(flick.height > 0, "the list should still be drawn")
    }

    function test_each_detail_switch_keeps_the_list_visible() {
        var switches = ["showAlbumTitle", "showArtist", "showYear", "showDuration"]
        for (var i = 0; i < switches.length; i++) {
            setDetails(false, false, false, false)
            view[switches[i]] = true
            compare(view.captionVisible, true, switches[i] + " should show the caption")
            verify(caption.height > 0, switches[i] + " should give the caption a row")
            verify(flick.y > 0, switches[i] + " should move the list down")
            verify(flick.height > 0, switches[i] + " should keep the tracks drawn")
        }
    }

    // The caption is a heading for the titles, not a banner pinned to the top of
    // the panel. It should sit immediately above the first row, with the caption
    // and the whole list centred together so the distance never depends on how
    // many tracks the album has.
    function test_caption_and_titles_form_one_centred_block() {
        setDetails(true, true, true, true)
        compare(view.infoStyle, "heading")
        compare(view.infoSize, 12)
        verify(caption.y > 8, "the caption should not hug the top edge")
        var gap = flick.y - (caption.y + caption.height)
        verify(gap > 0, "the caption should stay clear of the titles")
        verify(gap <= 12, "the gap should read as a heading, not a separate block")
        var bottom = flick.y + column.implicitHeight
        verify(Math.abs(caption.y - (host.height - bottom)) <= 1,
            "the caption and the list should share the centring")
        verify(view.infoTitleFont >= 6, "the title should respect the 6px floor")
    }

    // The theme's JetBrains Mono draws a dot inside zero, which looks odd in a
    // year or a duration. The credit line asks the font for its slashed-zero
    // feature instead of swapping faces, so the rest of the panel keeps the
    // theme font.
    function test_details_ask_for_a_slashed_zero() {
        setDetails(false, true, true, true)
        verify(metaDetail !== null, "the credit line should be findable")
        compare(metaDetail.font.features["zero"], 1)
    }

    // The record's identity is two lines: the artist in ink, then one credit
    // line. Anything more turns the heading back into a metadata dump.
    function test_the_caption_is_an_artist_and_one_credit_line() {
        setDetails(true, true, true, true)
        compare(caption.children.length, 2)
        compare(headingDetail.text, "An Artist")
        compare(metaDetail.text, "An Album \u00b7 2020 \u00b7 42 min")
    }

    // The credit line is composed from the switches that are on, in a fixed
    // order, and a missing piece never leaves a separator behind.
    function test_each_switch_composes_the_credit_line() {
        setDetails(true, true, true, true)
        compare(view.metaText, "An Album \u00b7 2020 \u00b7 42 min")

        setDetails(true, true, true, false)
        compare(view.metaText, "An Album \u00b7 2020")

        setDetails(false, true, true, true)
        compare(view.metaText, "2020 \u00b7 42 min")

        setDetails(false, true, false, true)
        compare(view.metaText, "42 min")

        setDetails(false, true, false, false)
        compare(view.metaText, "")
        compare(view.captionVisible, true, "the artist still names the record")
    }

    // With no artist to lead with, the album takes the heading rather than
    // dropping into a credit line with no name above it.
    function test_the_album_leads_when_no_artist_is_shown() {
        setDetails(true, false, false, false)
        compare(view.headingText, "An Album")
        compare(view.metaText, "")
        compare(headingDetail.text, "An Album")
        compare(view.metaVisible, false)
        compare(view.captionVisible, true)
    }
}
