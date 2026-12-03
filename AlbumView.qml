pragma ComponentBehavior: Bound
// The album view's track column.
//
// This is deliberately not a PaneColumn. Album view is a now-playing surface,
// not a browser: the titles are the content, so there are no track numbers, no
// durations, no heading, no rules and no row fills. The column is centred in the
// space beside the cover, the playing title is the one full-strength line, and
// everything else is held back so the record reads at a glance.
//
// When lyrics join the surface, the column narrows but keeps its own scale and
// vertical centring; the stored alignment decides whether the titles are
// centred or drawn from the left margin.
//
// It is a Flickable rather than a ListView because an album is short -- a few
// dozen rows at most -- and the positioner makes it easy to centre the whole
// column when it fits. The parent still owns the selection: currentIndex and
// isCurrent are read, never written.
import QtQuick
import "Scroll.js" as Scroll
import "Layout.js" as LayoutMath
import "Credits.js" as Credits
import qs.Commons

Item {
    id: root
    // A var alias for the shell's theme font object: qmllint cannot see the
    // tokens inside Style.font, so reading them directly warns on every one.
    readonly property var themeFont: Style.font

    property var theme: null
    property var prefs: null
    property var model: []
    property int currentIndex: 0

    // Where the titles and caption sit. The words beside them have their own
    // alignment, so the two columns can be lined up independently.
    property string align: "center"
    readonly property bool alignLeft: root.align === "left"
    readonly property int textAlignment: root.alignLeft
        ? Text.AlignLeft : Text.AlignHCenter

    // Injected by the panel. isCurrent identifies the track MPD is playing;
    // the panel always supplies it now that the tint has no off switch.
    property var isCurrent: null
    property var titleFor: null

    // The album this column belongs to. A now-playing surface that shows only
    // titles leaves the record unnamed; the panel supplies each piece of the
    // identity so this file stays free of library shape. Every piece has its own
    // switch, as karaoke's header does, instead of arriving pre-joined as one
    // caption that can only be turned on or off as a whole.
    property string albumTitle: ""
    property string albumArtist: ""
    property string albumYear: ""
    property string albumDuration: ""
    property bool showAlbumTitle: true
    property bool showArtist: true
    property bool showYear: true
    property bool showDuration: true
    // How large the caption is. It follows the titles' alignment and sits just
    // above them. The caption is always drawn as a label: every line is bold,
    // with the artist in the panel's ink and the credit line beneath muted, so
    // the heading stands apart from the titles it introduces.
    property int infoSize: 12
    // Where the caption sits. "titles" keeps it directly above the centred
    // titles as one block, so it moves with the album's length. "top" pins it to
    // the top of the column at the reading margin, where it holds still and
    // lines up with the artwork's frame; the titles then centre in the room it
    // leaves. The panel supplies the margin so the two surfaces use one frame.
    property string infoPlace: "titles"
    property int infoTop: 0
    readonly property bool infoPinned: root.infoPlace === "top" && root.captionVisible

    // Shown when the column has no rows. The panel supplies the reason -- still
    // connecting, loading, or an album with no tracks -- so the empty surface
    // says what is happening rather than just "empty".
    property string emptyText: ""

    // The playing title's ink. The panel passes the accent when it clears the
    // background, the foreground otherwise, so a pale sleeve still gets a
    // readable line.
    property color playingColor: colAccent

    signal activated(int index)
    signal folderRequested(int index)

    // Whether the pointer is "live". The compositor hides the cursor on a key
    // press (Hyprland's cursor:hide_on_key_press), so the row under a hidden
    // pointer should stop glowing too: otherwise the last hovered row stays lit
    // while the keyboard moves the caret. The panel clears this on any key and
    // sets it again on pointer movement.
    property bool pointerActive: true

    readonly property color colBackground: theme ? theme.background : Color.background
    readonly property color colForeground: theme ? theme.foreground : Color.foreground
    readonly property color colMuted: theme ? theme.muted : Color.muted
    readonly property color colAccent: theme ? theme.accent : Color.accent

    readonly property real uiScale: prefs ? prefs.uiScale : 1

    // Bigger than a browser row, but not karaoke-sized: this is read at a glance
    // while the record plays, not from across the room. The offset follows the
    // same theme-plus-stored-delta rule as every other font in the panel, but it
    // is album view's own -- changing the browser's "Rows" no longer resizes
    // these titles.
    readonly property int fontSize: Math.round((root.themeFont.subtitle
        + (root.prefs ? root.prefs.albumFont : 0)) * 1.9 * uiScale)
    readonly property int rowHeight: Math.round(fontSize * 2.0)
    // The gap still scales with the title font; the stored spacing is extra
    // headroom on top, so zero is exactly the rhythm the view opened with.
    readonly property int rowGap: Math.round(fontSize * 0.45)
        + Math.round((root.prefs ? root.prefs.albumTrackSpacing : 0) * uiScale)
    readonly property int rowPitch: rowHeight + rowGap
    readonly property int sideMargin: Math.round(24 * uiScale)

    // A single line of titles does not want to run the full width of a large
    // window, so the text block is capped and centred inside the column. It
    // narrows with the column when lyrics join, without changing its type.
    readonly property int textWidth: Math.max(0, Math.min(
        root.width - root.sideMargin * 2, Math.round(520 * root.uiScale)))
    // The block is centred by its anchor. Left alignment shifts it by however
    // far that centring put its edge from the column's margin, so a left-aligned
    // record starts at the same margin on a wide window as on a narrow one.
    readonly property int textOffset: root.sideMargin
        - (root.width - root.textWidth) / 2

    // The record's identity is a name and one credit line. The artist leads --
    // it takes the panel's ink -- and the album, year and length are cited under
    // it as one muted run, the way a record is credited. If there is no artist
    // to lead with, the album name takes the heading instead of dropping to the
    // credit line. Credits.compose owns that composition for karaoke too, so the
    // two surfaces cannot drift apart.
    readonly property var plate: Credits.compose(
        { text: root.albumArtist, shown: root.showArtist },
        { text: root.albumTitle, shown: root.showAlbumTitle },
        [
            { text: root.albumYear, shown: root.showYear },
            { text: root.albumDuration, shown: root.showDuration }
        ])
    readonly property string headingText: root.plate.heading
    readonly property bool metaVisible: root.plate.metaVisible
    readonly property string metaText: root.plate.meta

    // The caption lives outside the Flickable so it holds still while the titles
    // scroll. It is drawn only while at least one of its switches has something
    // to say; a switched-on piece with no tag behind it stays out of the layout.
    readonly property bool captionVisible: root.headingText !== "" || root.metaVisible

    // Size is an absolute pixel choice, not a theme offset: 12px by default,
    // with a 6px floor. The last row stays a step below the title, but never
    // smaller than the floor. Style and size stay independent choices.
    readonly property int infoTitleFont: Math.max(6,
        Math.round(root.infoSize * root.uiScale))
    readonly property int infoRowFont: Math.max(6,
        Math.round((root.infoSize - 1) * root.uiScale))

    // The caption and the titles are one block: the details sit immediately
    // above the first row, and the whole block is centred in the column. Pinning
    // the caption to the top and centring the list on its own left a misleading
    // gap that changed with the length of the album.
    // The credit line sits close to the title above it and further from the
    // first track below, so the two read as one heading for the list rather
    // than as another row in it.
    readonly property int detailGap: Math.round(10 * root.uiScale)
    readonly property int blockHeight: (root.captionVisible
        ? caption.height + root.detailGap : 0) + column.implicitHeight
    readonly property int blockTop: LayoutMath.centeredOffset(root.height, root.blockHeight)
    // The pinned caption takes the panel's reading margin instead of the block's
    // centred top; the list still hangs from the caption's bottom in both modes.
    readonly property int captionTop: root.infoPinned ? root.infoTop : root.blockTop
    readonly property int listTop: root.captionTop
        + (root.captionVisible ? caption.height + root.detailGap : 0)
    // A pinned caption is a fixed header, so a short album centres in the room
    // below it rather than hanging from the top of that room. When the album is
    // longer than the room the offset falls to zero and the list scrolls.
    readonly property int listOffset: root.infoPinned
        ? Math.max(0, Math.round((root.height - root.listTop - column.implicitHeight) / 2))
        : 0

    // The playing row is the anchor; the caret is the row the user is about to
    // act on. Both are stronger than the rest, and the caret is the stronger of
    // the two when it is somewhere else.
    readonly property real dimOpacity: 0.38
    readonly property real selectedOpacity: 0.80

    // Centre the whole column when it fits, and the caret row when it does not.
    // The row pitch is the same gap the Column uses, so the arithmetic and the
    // drawing can never disagree.
    function followCurrent(animated) {
        if (root.model.length === 0) return
        var index = Math.max(0, Math.min(root.currentIndex, root.model.length - 1))
        var rowCenter = column.y + index * root.rowPitch + root.rowHeight / 2
        var maxY = Math.max(0, flick.contentHeight - flick.height)
        var target = Math.max(0, Math.min(rowCenter - flick.height / 2, maxY))
        if (animated && root.visible) {
            scrollAnim.stop()
            scrollAnim.to = target
            scrollAnim.start()
        } else {
            scrollAnim.stop()
            flick.contentY = target
        }
    }

    // Whole-row steps, the same rule the browser panes use (see Scroll.js).
    function scrollRows(rows) {
        if (rows === 0) return
        flick.contentY = Scroll.rowScrollTarget(flick.contentY, flick.contentHeight,
            flick.height, root.rowPitch, rows)
    }

    onCurrentIndexChanged: root.followCurrent(true)
    onModelChanged: {
        scrollAnim.stop()
        flick.contentY = 0
        // The column's height is only known after the new delegates exist.
        Qt.callLater(function () { root.followCurrent(false) })
    }
    onVisibleChanged: {
        if (root.visible) Qt.callLater(function () { root.followCurrent(false) })
    }

    // The record's identity. The panel supplies each word; this file only draws
    // them, elided rather than wrapped when the column is narrow. It is two
    // lines: the artist (or the album when there is no artist) and one credit
    // line. It keeps karaoke's header rhythm: close to the top and close to the
    // list below, following the titles' alignment rather than floating.
    Column {
        id: caption
        objectName: "caption"
        y: root.captionTop
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.alignLeft ? root.textOffset : 0
        width: root.textWidth
        height: root.captionVisible ? implicitHeight : 0
        spacing: Math.round(2 * root.uiScale)
        visible: root.captionVisible

        Text {
            objectName: "detailHeading"
            width: parent.width
            visible: root.headingText !== ""
            text: root.headingText
            textFormat: Text.PlainText
            // The artist names the record first, so it takes the panel's ink at
            // the heading's bold weight; the credit line below stays muted but
            // shares that weight, so all the heading details read as one label.
            color: root.colForeground
            opacity: 0.92
            font.family: root.themeFont.family
            // Keep the theme's face but ask it for the slashed zero: JetBrains
            // Mono's resting zero has a dot in the middle, which reads oddly in
            // a year or a duration. Other faces without the feature ignore it.
            font.features: { "zero": 1 }
            font.pixelSize: root.infoTitleFont
            font.weight: Font.Bold
            font.letterSpacing: 0.4
            horizontalAlignment: root.textAlignment
            elide: Text.ElideRight
        }

        // Album, year and playing time on one line: a record is cited as a
        // single credit, not as three stacked labels. It is the artist's
        // subtitle, so it stays muted and one step smaller but keeps the bold
        // weight of the heading above it.
        Text {
            objectName: "detailMeta"
            width: parent.width
            visible: root.metaVisible
            text: root.metaText
            textFormat: Text.PlainText
            color: root.colMuted
            opacity: 0.85
            font.family: root.themeFont.family
            font.features: { "zero": 1 }
            font.pixelSize: root.infoRowFont
            font.weight: Font.Bold
            font.letterSpacing: 0.4
            horizontalAlignment: root.textAlignment
            elide: Text.ElideRight
        }
    }

    Flickable {
        id: flick
        objectName: "flick"
        anchors.left: parent.left
        anchors.right: parent.right
        // Explicit geometry, not anchors that switch between the caption and the
        // panel: a conditional top anchor kept the old full-height bounds when a
        // caption was enabled, so the first title rows sat underneath it. The
        // caption and the list now share the same centred block, or the list
        // hangs from a pinned caption.
        y: root.listTop
        height: Math.max(0, parent.height - y)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: Math.max(column.implicitHeight + root.listOffset, height)

        Column {
            id: column
            objectName: "column"
            width: flick.width
            // The surrounding block is centred as a whole, so the rows start at
            // the top here and the first one sits just below the caption. With
            // the caption pinned, a short album is centred in the room below it
            // by listOffset. When the album is too tall the offset is zero and
            // the list scrolls.
            y: root.listOffset
            spacing: root.rowGap

            Repeater {
                model: root.model

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index

                    width: column.width
                    height: root.rowHeight

                    readonly property bool playing: root.isCurrent !== null
                        && root.isCurrent(modelData)
                    readonly property bool selected: index === root.currentIndex
                    // The pointer lights a row exactly as the caret does, and
                    // only while the pointer is live. The compositor hides the
                    // cursor on a key press, so a key also takes this highlight
                    // away; moving the pointer brings it back.
                    readonly property bool hovered: root.pointerActive && rowArea.containsMouse
                    readonly property bool lit: selected || hovered

                    Text {
                        id: title
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.horizontalCenterOffset: root.alignLeft ? root.textOffset : 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.textWidth
                        horizontalAlignment: root.textAlignment
                        verticalAlignment: Text.AlignVCenter
                        text: root.titleFor ? root.titleFor(row.modelData) : ""
                        color: row.playing ? root.playingColor : root.colForeground
                        opacity: row.playing ? 1.0
                            : (row.lit ? root.selectedOpacity : root.dimOpacity)
                        font.pixelSize: root.fontSize
                        font.weight: row.playing ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        // The pointer's own liveness, read from the row it is
                        // over rather than from a handler above the whole
                        // window: Qt delivers hover to the topmost hover target
                        // only, so a window-wide HoverHandler kept every row
                        // from ever seeing the pointer. Any movement over the
                        // column re-arms the highlight a key press cleared.
                        onEntered: root.pointerActive = true
                        onPositionChanged: root.pointerActive = true
                        onClicked: function (mouse) {
                            if (mouse.button === Qt.RightButton) root.folderRequested(row.index)
                            else root.activated(row.index)
                        }
                    }
                }
            }
        }
    }

    // Soft edges on the scroll area, as in the browser panes: a list that
    // hard-clips reads as cut off. They only appear while content is actually
    // hidden past that edge, and carry no input handlers, so the rows underneath
    // stay clickable.
    Rectangle {
        anchors.top: flick.top
        anchors.left: flick.left
        anchors.right: flick.right
        height: Math.round(root.rowHeight * 0.7)
        visible: flick.contentY > 0.5
        gradient: Gradient {
            GradientStop { position: 0.0; color: Util.alpha(root.colBackground, 0.98) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
    Rectangle {
        anchors.bottom: flick.bottom
        anchors.left: flick.left
        anchors.right: flick.right
        height: Math.round(root.rowHeight * 0.7)
        visible: flick.contentY < flick.contentHeight - flick.height - 0.5
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 1.0; color: Util.alpha(root.colBackground, 0.98) }
        }
    }

    // Whole-row wheel steps, matching the browser panes: the area sits above the
    // list because a handler on the Flickable itself never sees events aimed at
    // the row under the pointer, and it takes no clicks of its own.
    RowWheelArea {
        anchors.fill: flick
        rowPitch: root.rowPitch
        onScrolled: function (rows) { root.scrollRows(rows) }
    }

    NumberAnimation {
        id: scrollAnim
        target: flick
        property: "contentY"
        duration: 240
        easing.type: Easing.OutCubic
    }

    Text {
        anchors.centerIn: flick
        width: Math.max(0, Math.min(flick.width - Math.round(48 * root.uiScale),
            Math.round(420 * root.uiScale)))
        visible: root.model.length === 0
        text: root.emptyText !== "" ? root.emptyText : "No tracks"
        color: root.colMuted
        font.family: root.themeFont.family
        font.pixelSize: Math.round((root.themeFont.bodySmall
            + (root.prefs ? root.prefs.fontBodySmall : 0)) * root.uiScale)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
    }
}
