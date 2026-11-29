import QtQuick
import QtTest
import "../../" as Plugin

// Clicking the volume slider must not strand the panel's keys.
//
// The panel handles every key on one catcher, so a control that takes active
// focus on press silently takes over the keyboard: the browser stops moving
// and the hotkeys stop firing. The slider is a stock Qt Quick Control, which
// grabs focus by default, so this pins the policy that keeps it out of the
// focus chain while still checking that clicking the track works.
Item {
    id: host
    width: 300
    height: 100

    // Stands in for the panel's keyCatcher.
    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.onPressed: function (event) { event.accepted = true }
    }

    // Injected as the panel injects its theme. Under qmltestrunner Qt's own
    // Color type shadows the stubs' singleton, so the no-theme fallback is not
    // usable here.
    QtObject {
        id: testTheme
        property color background: "#181825"
        property color foreground: "#cdd6f4"
        property color muted: "#a6adc8"
        property color accent: "#89b4fa"
        function mix(a, b, amount) { return a }
    }

    Plugin.VolumeControl {
        id: volume
        anchors.centerIn: parent
        theme: testTheme
    }

    TestCase {
        name: "VolumeFocus"
        when: windowShown

        function test_the_slider_does_not_take_focus() {
            var slider = findChild(volume, "volumeSlider")
            verify(slider !== null, "the volume control has no slider")
            compare(slider.focusPolicy, Qt.NoFocus)

            keyCatcher.forceActiveFocus()
            verify(keyCatcher.activeFocus)

            mouseClick(slider, Math.round(slider.width / 2), Math.round(slider.height / 2))
            verify(keyCatcher.activeFocus, "a slider click took focus off the key catcher")
            verify(!slider.activeFocus, "the slider took active focus")
        }

        function test_the_slider_still_responds_to_clicks() {
            var slider = findChild(volume, "volumeSlider")
            var before = slider.value
            mouseClick(slider, Math.round(slider.width * 0.8), Math.round(slider.height / 2))
            verify(slider.value > before, "the slider no longer moves when clicked")
        }

        function test_a_drag_still_moves_the_slider_without_taking_focus() {
            var slider = findChild(volume, "volumeSlider")
            var y = Math.round(slider.height / 2)
            mouseClick(slider, Math.round(slider.width * 0.2), y)
            var before = slider.value
            mousePress(slider, Math.round(slider.width * 0.2), y)
            mouseMove(slider, Math.round(slider.width * 0.7), y)
            mouseRelease(slider, Math.round(slider.width * 0.7), y)
            verify(slider.value > before, "the slider no longer follows a drag")
            verify(keyCatcher.activeFocus, "a drag took focus off the key catcher")
        }
    }
}
