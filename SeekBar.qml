pragma ComponentBehavior: Bound
// The progress bar, as one control.
//
// Same reason as TransportRow and VolumeControl: the panel places the seek bar
// in four arrangements (on the artist's line, stacked in the thin strip's
// column, as the strip's own top boundary, and as the reduced footer's whole
// band), and this is the one definition all of them use. It owns no state of
// its own -- it draws whatever progress it is handed and reports the fraction a
// drag lands on -- so the panel keeps its scrub-then-release model (one MPD
// command per drag instead of one per pixel) and all placements behave
// identically.
import QtQuick
import qs.Commons

Item {
    id: root

    property var theme: null
    property real uiScale: 1.0
    // 0..1. Where the fill should sit, from the panel's own elapsed/duration.
    property real progress: 0
    // Seconds. Zero (nothing playing, or an unknown length) disables scrubbing,
    // so a drag on a dead bar does nothing rather than seeking to zero.
    property real duration: 0
    // The bar's thickness in logical pixels, like every other size setting.
    // Scaling happens here rather than in each placement, so the drawn bar and
    // the slot reserved for it (implicitHeight) never disagree when uiScale is
    // not 1.
    property real thickness: 3
    // The strip-edge placement wants square ends so the bar meets both window
    // edges; the other placements keep the usual rounded caps.
    property bool square: false
    // On the strip's top edge the pointer's clock belongs below the bar, inside
    // the strip, rather than floating over the panes and their notices.
    property bool previewBelow: false
    // The reduced footer draws only the two square rectangles. The handle and
    // its clock are useful on a normal seek line but would spoil a bar that is
    // meant to be nothing but progress.
    property bool showHandle: true
    property bool showPreview: true
    // Only mode: show elapsed/total only while hovering or scrubbing.
    property bool showEdgeTimes: false
    // A thin visual bar still needs a comfortable grab target. Zero keeps the
    // mouse area exactly on the drawn bar; a positive value grows it without
    // changing what is painted, centred on the bar unless hitBelow is set.
    property real hitHeight: 0
    // Grow the grab area downwards from the bar's top instead of around its
    // centre. The strip-edge placement wants this: above it is pane content, so
    // a centred target would steal clicks from the list behind the strip.
    property bool hitBelow: false
    // Grow the grab area upwards (used for bottom edge).
    property bool hitAbove: false
    // Injected by the panel: the one clock format used everywhere else, so the
    // preview reads "1:23" rather than a second implementation of it.
    property var formatTime: function (seconds) { return String(Math.floor(seconds || 0)) }

    // The fraction the user dropped the handle on. The panel decides what to do
    // with it, so the release path stays in one place.
    signal seekRequested(real fraction)

    // While dragging, preview the position under the pointer rather than the
    // progress coming back from the service, which would lag a round trip behind
    // and yank the fill out from under the drag.
    readonly property real shown: seekArea.pressed
        ? seekArea.scrubFraction
        : Math.max(0, Math.min(1, progress))

    // The thickness actually painted. Everything inside the bar uses this
    // rather than the raw setting, so a scaled interface draws and reserves the
    // same bar.
    readonly property int thicknessPx: Math.max(1, Math.round(root.thickness * root.uiScale))

    // The bar's slot. The thickness sets it once the bar is thick enough to
    // need the room: a thick bar keeps a couple of pixels of air above and
    // below so it never crowds the elapsed time above it, while the thin rungs
    // still sit in the original 14px slot rather than shrinking it.
    implicitHeight: Math.max(Math.round(14 * uiScale), root.thicknessPx + Math.round(4 * uiScale))

    // The fill's drawn width. A rounded fill narrower than its own cap turns
    // into a one-pixel hairline at the start of a track, which reads as a
    // rendering glitch; hold it at one cap's width so one second is a dot
    // rather than a line. Square placements keep the exact fraction, since a
    // thin rectangle there is the intended look.
    readonly property real fillWidth: {
        var exact = Math.max(0, Math.min(1, root.shown)) * root.width
        if (root.square || exact <= 0) return exact
        return Math.min(root.width, Math.max(root.thicknessPx, exact))
    }

    Rectangle {
        objectName: "seekTrack"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: root.thicknessPx
        radius: root.square ? 0 : root.thicknessPx / 2
        color: root.theme ? Util.alpha(root.theme.foreground, 0.14) : Util.alpha(Color.foreground, 0.14)
    }
    Rectangle {
        objectName: "seekFill"
        anchors.verticalCenter: parent.verticalCenter
        width: root.fillWidth
        height: root.thicknessPx
        radius: root.square ? 0 : root.thicknessPx / 2
        color: root.theme ? root.theme.accent : Color.accent
    }

    // Handle, shown on hover or while dragging, so the bar reads as draggable
    // rather than as a progress display.
    Rectangle {
        objectName: "seekHandle"
        anchors.verticalCenter: parent.verticalCenter
        visible: root.showHandle && (seekArea.containsMouse || seekArea.pressed)
        width: Math.round(11 * root.uiScale)
        height: Math.round(11 * root.uiScale)
        radius: Math.round(5.5 * root.uiScale)
        color: root.theme ? root.theme.accent : Color.accent
        x: Math.max(0, Math.min(root.width - width,
            root.width * root.shown - width / 2))
    }

    // A small clock bubble under the pointer, so a scrub is aimed rather than
    // guessed at. It only exists on hover or drag; the strip-edge placement
    // flips it below the bar so it never covers the notices above the strip.
    Item {
        id: preview
        objectName: "seekPreview"
        visible: root.showPreview && root.duration > 0
            && (seekArea.containsMouse || seekArea.pressed)
        width: previewLabel.implicitWidth + Math.round(14 * root.uiScale)
        height: Math.round(20 * root.uiScale)
        z: 2
        x: Math.max(0, Math.min(root.width - width,
            root.width * (seekArea.pressed ? seekArea.scrubFraction : seekArea.pointerFraction) - width / 2))
        y: root.previewBelow
            ? parent.height + Math.round(6 * root.uiScale)
            : -height - Math.round(6 * root.uiScale)

        Rectangle {
            anchors.fill: parent
            radius: Math.round(5 * root.uiScale)
            color: root.theme ? Util.alpha(root.theme.background, 0.96) : Util.alpha(Color.background, 0.96)
            border.width: 1
            border.color: root.theme ? Util.alpha(root.theme.foreground, 0.18) : Util.alpha(Color.foreground, 0.18)
        }

        Text {
            id: previewLabel
            anchors.centerIn: parent
            text: root.formatTime(root.duration * (seekArea.pressed ? seekArea.scrubFraction : seekArea.pointerFraction))
            color: root.theme ? root.theme.foreground : Color.foreground
            font.pixelSize: Math.round(11 * root.uiScale)
        }
    }

    // Only-mode edge times: appear on hover/drag so the pure-bar mode can still
    // show position without permanently cluttering the strip.
    Text {
        visible: root.showEdgeTimes && root.duration > 0 && (seekArea.containsMouse || seekArea.pressed)
        anchors.left: parent.left
        anchors.leftMargin: Math.round(8 * root.uiScale)
        anchors.verticalCenter: parent.verticalCenter
        z: 3
        text: root.formatTime(root.duration * (seekArea.pressed ? seekArea.scrubFraction : seekArea.pointerFraction))
        color: root.theme ? root.theme.foreground : Color.foreground
        font.pixelSize: Math.round(10 * root.uiScale)
        style: Text.Outline
        styleColor: root.theme ? Util.alpha(root.theme.background, 0.85) : Util.alpha(Color.background, 0.85)
    }
    Text {
        visible: root.showEdgeTimes && root.duration > 0 && (seekArea.containsMouse || seekArea.pressed)
        anchors.right: parent.right
        anchors.rightMargin: Math.round(8 * root.uiScale)
        anchors.verticalCenter: parent.verticalCenter
        z: 3
        text: root.formatTime(root.duration)
        color: root.theme ? root.theme.muted : Color.muted
        font.pixelSize: Math.round(10 * root.uiScale)
        style: Text.Outline
        styleColor: root.theme ? Util.alpha(root.theme.background, 0.85) : Util.alpha(Color.background, 0.85)
    }

    MouseArea {
        id: seekArea
        objectName: "seekArea"
        anchors.left: parent.left
        anchors.right: parent.right
        // Placed by hand rather than centred with an anchor, so hitBelow/hitAbove
        // can flip the growth direction without toggling anchors at runtime.
        y: root.hitBelow ? 0 : (root.hitAbove ? (parent.height - height) : (parent.height - height) / 2)
        height: root.hitHeight > 0
            ? Math.max(parent.height, Math.round(root.hitHeight * root.uiScale))
            : parent.height
        enabled: root.duration > 0
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

        property real scrubFraction: 0
        // Where the pointer is while merely hovering; the bubble follows this,
        // and the fill ignores it so the bar does not twitch on mouse-over.
        property real pointerFraction: 0

        function fractionAt(x) {
            return Math.max(0, Math.min(1, x / Math.max(1, root.width)))
        }

        onPressed: function (mouse) { scrubFraction = fractionAt(mouse.x) }
        onEntered: pointerFraction = fractionAt(mouseX)
        onPositionChanged: function (mouse) {
            pointerFraction = fractionAt(mouse.x)
            if (pressed) scrubFraction = pointerFraction
        }
        onReleased: function (mouse) {
            root.seekRequested(fractionAt(mouse.x))
        }
        onCanceled: scrubFraction = root.shown
        onWheel: function (wheel) {
            if (root.duration <= 0) return
            var delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
            if (delta === 0) return
            var stepSeconds = delta > 0 ? 5 : -5
            var current = root.shown * root.duration
            var next = Math.max(0, Math.min(root.duration, current + stepSeconds))
            root.seekRequested(next / root.duration)
            wheel.accepted = true
        }
    }
}
