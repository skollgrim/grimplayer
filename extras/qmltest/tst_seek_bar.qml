import QtQuick
import QtTest
import "../../" as Plugin

// The reduced footer's seek bar is the whole strip: two square rectangles and
// nothing else, with a larger invisible grab area so a thin band stays usable.
// The normal arrangements keep the handle and clock, so those stay opt-in.
Item {
    id: host
    width: 400
    height: 9

    QtObject {
        id: testTheme
        property color background: "#181825"
        property color foreground: "#cdd6f4"
        property color accent: "#89b4fa"
        function mix(a, b, amount) { return a }
    }

    Plugin.SeekBar {
        id: pure
        anchors.fill: parent
        theme: testTheme
        uiScale: 1
        progress: 0.5
        duration: 120
        thickness: host.height
        square: true
        showHandle: false
        showPreview: false
        hitHeight: 16
    }

    TestCase {
        name: "SeekBarPure"
        when: windowShown

        function test_the_bar_fills_the_strip_squarely_with_accent_progress() {
            var track = findChild(host, "seekTrack")
            var fill = findChild(host, "seekFill")
            verify(track !== null && fill !== null, "the pure bar has no paint")
            compare(track.width, host.width)
            compare(track.height, host.height)
            compare(track.radius, 0)
            compare(fill.width, Math.round(host.width * 0.5))
            compare(fill.height, host.height)
            compare(fill.radius, 0)
            compare(fill.color, testTheme.accent)
        }

        function test_the_height_follows_the_shared_seeker_height() {
            var track = findChild(host, "seekTrack")
            var fill = findChild(host, "seekFill")
            pure.thickness = 25
            compare(track.height, 25)
            compare(fill.height, 25)
            pure.thickness = host.height
            compare(track.height, host.height)
        }

        function test_the_handle_and_clock_are_suppressed() {
            var handle = findChild(host, "seekHandle")
            var preview = findChild(host, "seekPreview")
            verify(handle !== null && preview !== null)
            mouseMove(pure, Math.round(host.width / 2), Math.round(host.height / 2))
            verify(!handle.visible, "a round handle broke the square bar")
            verify(!preview.visible, "a clock bubble broke the pure bar")
        }

        function test_the_grab_area_grows_around_the_thin_bar() {
            var area = findChild(host, "seekArea")
            verify(area !== null)
            compare(area.width, host.width)
            compare(area.height, 16)
            verify(area.height > host.height, "the thin bar should still be easy to grab")
        }

        function test_a_click_still_seeks() {
            var fractions = []
            pure.seekRequested.connect(function (f) { fractions.push(f) })
            mouseClick(pure, Math.round(host.width * 0.8), Math.round(host.height / 2))
            compare(fractions.length, 1, "the pure bar should report one seek")
            verify(Math.abs(fractions[0] - 0.8) < 0.02,
                "the click should land where the pointer did")
        }
    }
}
