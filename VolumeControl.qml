pragma ComponentBehavior: Bound
// The volume glyph and its slider, as one control.
//
// Same reason as TransportRow: the panel places the playback controls in two
// different arrangements (the thin strip and the cover band), and this is the one
// definition both use. It reports the level it came from when dragged off
// zero -- the panel remembers that for its mute model -- and asks the panel to
// handle the mute tap, since mute is modelled at the panel level (MPD has no mute
// command).
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Commons

Item {
    id: root

    property var mpd: null
    property var theme: null
    property int iconSize: 16
    property int sliderWidth: 120
    // A narrow strip keeps the speaker but drops the track: mute still works,
    // and the RowLayout then measures the control as the icon alone.
    property bool sliderVisible: true
    property real uiScale: 1.0

    signal muteToggled()
    signal audibleVolumeChanged(real volume)

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    // A drag moves the slider through every step between the two ends, and
    // sending one `setvol` per step would put a hundred commands and a hundred
    // mixer events on the wire for one gesture. The handle already follows the
    // pointer locally, so only the latest value is sent, coalesced into one
    // command per 60ms, with the final value flushed on release.
    property int pendingVolume: -1
    property bool wheelActive: false
    function flushVolume() {
        volumeSend.stop()
        if (root.pendingVolume < 0) return
        var value = root.pendingVolume
        root.pendingVolume = -1
        if (root.mpd) root.mpd.setVolume(value)
    }
    function stepVolume(delta) {
        if (!root.mpd || !root.mpd.status || root.mpd.status.volume === undefined) return
        var step = delta > 0 ? 5 : -5
        var next = Math.max(0, Math.min(100, Number(root.mpd.status.volume) + step))
        if (next > 0) root.audibleVolumeChanged(next)
        root.pendingVolume = next
        volumeSlider.value = next
        if (!volumeSend.running) volumeSend.start()
        root.wheelActive = true
        wheelHintTimer.restart()
    }
    Timer {
        id: volumeSend
        interval: 60
        repeat: false
        onTriggered: root.flushVolume()
    }
    Timer {
        id: wheelHintTimer
        interval: 700
        repeat: false
        onTriggered: root.wheelActive = false
    }

    readonly property color colBackground: theme ? theme.background : Color.background
    readonly property color colForeground: theme ? theme.foreground : Color.foreground
    readonly property color colAccent: theme ? theme.accent : Color.accent

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: Math.round(8 * root.uiScale)

        VolumeIcon {
            theme: root.theme
            iconSize: root.iconSize
            uiScale: root.uiScale
            level: root.mpd && root.mpd.status && root.mpd.status.volume !== undefined
                ? root.mpd.status.volume : 0
            onClicked: root.muteToggled()
        }

        Slider {
            id: volumeSlider
            objectName: "volumeSlider"
            focusPolicy: Qt.NoFocus
            visible: root.sliderVisible
            Layout.preferredWidth: Math.round(root.sliderWidth * root.uiScale)
            implicitHeight: Math.round(22 * root.uiScale)
            from: 0
            to: 100
            stepSize: 1

            readonly property real reported: root.mpd && root.mpd.status
                && root.mpd.status.volume !== undefined ? root.mpd.status.volume : 0
            property bool dragging: false

            onReportedChanged: if (!dragging) value = reported
            onPressedChanged: {
                dragging = pressed
                if (!pressed) root.flushVolume()
            }

            onMoved: {
                if (value > 0) root.audibleVolumeChanged(value)
                root.pendingVolume = value
                if (!volumeSend.running) volumeSend.start()
            }

            Component.onCompleted: value = reported

            background: Rectangle {
                x: volumeSlider.leftPadding
                y: volumeSlider.topPadding + volumeSlider.availableHeight / 2 - height / 2
                width: volumeSlider.availableWidth
                height: Math.max(2, Math.round(4 * root.uiScale))
                radius: height / 2
                color: Util.alpha(root.colForeground, 0.12)

                Rectangle {
                    width: parent.width * volumeSlider.visualPosition
                    height: parent.height
                    radius: parent.radius
                    color: root.colAccent
                }
            }

            handle: Rectangle {
                x: volumeSlider.leftPadding
                    + volumeSlider.visualPosition * (volumeSlider.availableWidth - width)
                y: volumeSlider.topPadding + (volumeSlider.availableHeight - height) / 2
                width: Math.round(13 * root.uiScale)
                height: width
                radius: width / 2
                color: root.colForeground
                border.width: 2
                border.color: root.colBackground
                visible: volumeSlider.pressed || volumeSlider.hovered || root.wheelActive
            }

            HoverHandler { cursorShape: Qt.PointingHandCursor }
        }
    }

    // Percent indicator shown while pressing/dragging or scrolling.
    Rectangle {
        id: volumeHint
        visible: volumeSlider.pressed || root.wheelActive
        z: 20
        radius: Math.round(5 * root.uiScale)
        color: root.theme ? Util.alpha(root.theme.background, 0.96) : Util.alpha(Color.background, 0.96)
        border.width: 1
        border.color: root.theme ? Util.alpha(root.theme.foreground, 0.18) : Util.alpha(Color.foreground, 0.18)
        width: hintText.implicitWidth + Math.round(12 * root.uiScale)
        height: Math.round(20 * root.uiScale)
        x: {
            var sliderX = row.x + volumeSlider.x
            var center = sliderX + volumeSlider.leftPadding
                + volumeSlider.visualPosition * Math.max(1, volumeSlider.availableWidth)
            return Math.max(0, Math.min(root.width - width, center - width / 2))
        }
        y: -height - Math.round(6 * root.uiScale)

        Text {
            id: hintText
            anchors.centerIn: parent
            text: Math.round(volumeSlider.value) + "%"
            color: root.theme ? root.theme.foreground : Color.foreground
            font.pixelSize: Math.round(11 * root.uiScale)
        }
    }

    // Wheel over icon or slider adjusts volume.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: false
        onWheel: function (wheel) {
            var delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
            if (delta === 0) return
            root.stepVolume(delta)
            wheel.accepted = true
        }
    }
}
