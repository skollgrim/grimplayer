pragma ComponentBehavior: Bound
// Transport control in the now-playing strip.
//
// Icons are drawn as 24x24 SVG paths (2px stroke, round caps/joins) so the set
// stays visually consistent across fonts/platforms (Unicode/emoji glyphs did not).
// Each icon is one PathSvg in one ShapePath; a Repeater can't hold ShapePath
// delegates because ShapePath is not an Item.
import QtQuick
import QtQuick.Shapes
import qs.Commons

Item {
    id: root
    // A var alias for the shell's theme font object: qmllint cannot see the
    // tokens inside Style.font, so reading them directly warns on every one.
    readonly property var themeFont: Style.font

    property string icon: ""
    property bool prominent: false
    property bool active: false

    // Which repeat mode is in force, shown as a letter on the top edge of the
    // button rather than inside the glyph; see the comment at its declaration for
    // why. Empty means off, and the letters name the two on states: "A" the whole
    // album, "S" the single track.
    property string modeBadge: ""

    signal clicked()

    // Item.enabled is the built-in, and setting it on the root would disable the
    // whole subtree including the handlers below, so interactivity is tracked
    // separately. Size has to be explicit as well: implicitWidth alone leaves a
    // bare Item at zero inside a RowLayout, which is what made the secondary
    // buttons render as slivers next to the prominent one.
    //
    // iconSize is the glyph's drawn size and the button is sized around it, so
    // one setting scales the whole control. The factors keep the default 16 at
    // the proportions the buttons already had (46/40 diameter, ~26px glyph).
    property int iconSize: 16
    property real uiScale: 1.0

    // The panel's colour tokens, injected. Fallbacks keep the button usable
    // outside the panel.
    property var theme: null
    readonly property color colBackground: theme ? theme.background : Color.background
    readonly property color colForeground: theme ? theme.foreground : Color.foreground
    readonly property color colAccent: theme ? theme.accent : Color.accent

    readonly property int glyphSize: Math.max(8, Math.round(iconSize * 1.6 * uiScale))
    readonly property int diameter: Math.max(16, Math.round(iconSize * (prominent ? 2.875 : 2.5) * uiScale))

    // RowLayout sizes children by implicit size.
    implicitWidth: diameter
    implicitHeight: diameter

    readonly property int strokeWidth: 2

    // Prominent (play/pause) inverts. Resting icons blend a bit toward accent so
    // cover palettes tint the row subtly while active state remains distinct.
    readonly property color glyphColor: prominent
        ? root.colBackground
        : (active ? root.colAccent
                  : (theme ? theme.mix(root.colForeground, root.colAccent, 0.55)
                           : root.colForeground))

    readonly property var glyph: ({
        "previous": "M18 6 L18 18 L10 12 Z M6 6 L6 18",
        "next": "M6 6 L6 18 L14 12 Z M18 6 L18 18",
        "play": "M8.5 5.5 L18.5 12 L8.5 18.5 Z",
        // Pause bars need a bit more stroke weight to match the triangles visually.
        "pause": "M9 7 L9 17 M15 7 L15 17",
        "shuffle": "M3.5 7 L8.5 7 L15.5 17 L20.5 17 M18.5 15.2 L20.5 17 L18.5 18.8 M3.5 17 L8.5 17 L15.5 7 L20.5 7 M18.5 5.2 L20.5 7 L18.5 8.8",
        "repeat": "M12 12 C9.8 8.8 8 7.5 6 7.5 C3.5 7.5 3.5 16.5 6 16.5 C8 16.5 9.8 15.2 12 12 C14.2 8.8 16 7.5 18 7.5 C20.5 7.5 20.5 16.5 18 16.5 C16 16.5 14.2 15.2 12 12"
    })

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        // The prominent (play/pause) button is filled with the cover accent, not
        // the bare foreground: a foreground fill is the same near-neutral disc on
        // every album, so only the glyph inside it ever moved. Its glyph is the
        // ground colour, which is the opposite end from the accent on both a dark
        // and a light panel, so it stays legible either way.
        color: root.prominent ? root.colAccent
            : (hover.hovered ? Util.alpha(root.colForeground, 0.06) : "transparent")
        Behavior on color { ColorAnimation { duration: Style.duration(90) } }
        // Resting controls are dimmed a little; active stays full strength.
        opacity: root.active ? 1.0 : (hover.hovered ? 0.80 : 0.66)
        Behavior on opacity { NumberAnimation { duration: Style.duration(90) } }

        // No ring for the secondary toggles. shuffle and repeat read as on/off through
        // the glyph itself -- accent when engaged, foreground when not -- so a
        // circle around them would be a third thing to look at, and the only cue
        // distinguishing those two buttons from prev/next.
        //
        // The paths are authored on a 24x24 grid in the Shape's own coordinates,
        // and PathSvg does not scale them to the Shape's box, so the box stays
        // 24x24 and is scaled to the glyph size: the cover fills it exactly and
        // stays centred at any icon size.
        Item {
            anchors.centerIn: parent
            width: 24
            height: 24
            scale: root.glyphSize / 24 * (root.icon === "shuffle" ? 0.96 : (root.icon === "repeat" ? 1.04 : 1.0))

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                visible: root.icon !== "shuffle" && root.icon !== "repeat"

                ShapePath {
                    strokeColor: root.glyphColor
                    strokeWidth: root.icon === "pause" ? root.strokeWidth * 1.3 : root.strokeWidth
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin

                    PathSvg { path: root.glyph[root.icon] || "" }
                }
            }

            // Shuffle/repeat: flatten to a layer so the parent's resting opacity
            // is applied once (prevents double-painted self-crossings).
            Item {
                anchors.fill: parent
                visible: root.icon === "shuffle" || root.icon === "repeat"
                layer.enabled: true
                layer.smooth: true
                layer.textureSize: Qt.size(96, 96)

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: root.glyphColor
                        strokeWidth: root.strokeWidth
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg { path: root.glyph[root.icon] || "" }
                    }
                }
            }
        }
    }

    // The mode's letter sits on the top edge of the button rather than inside the
    // glyph. The repeat path already runs its top rail and arrowhead through the
    // middle of the box, so a marker placed there overlapped the stroke and read as
    // a smudge -- and being a child of the button's Rectangle, it inherited that
    // Rectangle's resting opacity, so at rest it was barely distinguishable from
    // the dimmed glyph it was supposed to annotate. Both problems are solved by the
    // same move: outside the glyph box it has clear background, and outside the
    // opacity Rectangle it is drawn at full strength whether the button is engaged
    // or not.
    //
    // A letter for the single track as well as the album: "album" and "song" are
    // two equally-named things, and a bare dot only told you the mode was narrower
    // than the album if you already knew the convention.
    //
    // Sized from iconSize rather than uiScale, unlike the glyph, so it keeps its
    // proportion to the button and clears the cover by the same margin at every
    // icon size.
    Text {
        visible: root.modeBadge !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        // Lifted a little above the top edge rather than sitting on it: the glyph
        // box starts at y=0, and lifting the badge past that keeps it clear of the
        // repeat path's top rail.
        y: -Math.round(3 * root.uiScale)
        text: root.modeBadge
        color: root.active ? root.colAccent : root.colForeground
        font.family: root.themeFont.family
        font.pixelSize: Math.max(8, Math.round(root.iconSize * 0.5 * root.uiScale))
        font.weight: Font.DemiBold
    }

    HoverHandler { id: hover }
    TapHandler {
        cursorShape: Qt.PointingHandCursor
        onTapped: root.clicked()
    }
}
