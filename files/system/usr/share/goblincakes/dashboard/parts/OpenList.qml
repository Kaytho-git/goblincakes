// (Dashboard v2: out of Main.qml – shared by Main.qml and MainV2.qml)
// The open programs as chips. Too many for the room (15 Dec, the user: "det går inte att scrolla bland öppna
// program") → ‹ › at the ends (the user's choice: arrows, clearest) and the wheel moves the row sideways;
// when they all fit, the wheel goes on as before (Klassisk: a sideways swipe changes the view – passSideways)
import QtQuick
import "../../qml/Goblin" as G

Item {
    id: openList
    property var win   // the dashboard window
    property Item menuLayer   // the window's scaled layer (zoomer.layer): the right-click menu is placed in it
    // Klassisk: a sideways swipe that the row cannot take (at its end) changes the view, as over the rest of the
    // window – its WheelHandler does not get the wheel once the row's handler has had it
    property bool passSideways: false
    // "Inga program är öppna" when the row is empty – v2 sets false: its row is as wide as its chips (0 when
    // empty), so the text ran in under Byggen (16 Dec, the user chose no text in v2, as before the arrows)
    property bool showEmpty: true
    readonly property real contentWidth: list.contentWidth   // MainV2 sizes the row after it
    readonly property bool overflow: list.contentWidth > openList.width + 1
    readonly property int arrowW: 28
    readonly property bool moving: typeof look !== "undefined" && !!look && look.motion === true
    readonly property real maxX: Math.max(0, list.contentWidth - list.width)

    // move the row by `by` pixels (clamped); false when it could not move
    function scrollBy(by, animate) {
        const x = Math.max(0, Math.min(openList.maxX, list.contentX + by));
        if (Math.abs(x - list.contentX) < 0.5)
            return false;
        list.cancelFlick();
        slide.stop();
        if (animate && openList.moving) {
            slide.to = x;
            slide.start();
        } else {
            list.contentX = x;
        }
        return true;
    }
    NumberAnimation { id: slide; target: list; property: "contentX"; duration: 220; easing.type: Easing.OutCubic }

    component Arrow: Rectangle {
        id: arrow
        property int dir: 1   // -1 = ‹ (to the left), 1 = › (to the right)
        readonly property bool can: dir < 0 ? list.contentX > 0.5 : list.contentX < openList.maxX - 0.5
        visible: openList.overflow
        width: openList.arrowW
        height: 44
        anchors.verticalCenter: parent.verticalCenter
        color: arrowArea.containsMouse && can ? accent.dim : "#0E1420"
        border.width: 1
        antialiasing: true
        border.color: arrowArea.containsMouse && can ? accent.color : "#1E2A40"
        opacity: can ? 1 : 0.35
        G.Light { hovered: arrowArea.containsMouse && arrow.can }
        Glyph {
            anchors.centerIn: parent
            path: arrow.dir < 0 ? "M15 5 L8 12 L15 19" : "M9 5 L16 12 L9 19"
            stroke: arrow.can ? "#E6ECF5" : "#5C6880"
        }
        MouseArea {
            id: arrowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: arrow.can ? Qt.PointingHandCursor : Qt.ArrowCursor
            // a press = most of a row's width, so the chip cut at the edge comes in whole
            onClicked: openList.scrollBy(arrow.dir * Math.max(120, list.width - 120), true)
        }
    }

    Arrow { id: prevArrow; dir: -1; anchors.left: parent.left }
    Arrow { id: nextArrow; dir: 1; anchors.right: parent.right }

    ListView {
        id: list
        anchors {
            left: prevArrow.visible ? prevArrow.right : parent.left; leftMargin: prevArrow.visible ? 6 : 0
            right: nextArrow.visible ? nextArrow.left : parent.right; rightMargin: nextArrow.visible ? 6 : 0
            top: parent.top; bottom: parent.bottom
        }
        orientation: ListView.Horizontal
        spacing: 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: openList.win.windows
        // the wheel (up/down or a sideways swipe) moves the row; only when it is too long (otherwise the window
        // has the wheel as before)
        WheelHandler {
            target: null
            enabled: openList.overflow
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                // the angle, not the pixels: the user's mouse comes as a "touchpad" with tiny pixel steps (2 px and
                // 15 angle units an event – the pixels crawled, 15 Dec); a wheel notch (120) ≈ one chip (×2 was too fast)
                const side = event.angleDelta.x !== 0 ? event.angleDelta.x : event.pixelDelta.x;
                const down = event.angleDelta.y !== 0 ? event.angleDelta.y : event.pixelDelta.y;
                const d = Math.abs(side) > Math.abs(down) ? side : down;
                if (!openList.scrollBy(-d, false) && openList.passSideways
                        && Math.abs(side) > Math.abs(down))
                    openList.win.nudgeView(side);
            }
        }
        delegate: Rectangle {
            G.Light { hovered: chipArea.containsMouse }
            required property var modelData
            required property int index
            width: Math.min(260, chipRow.implicitWidth + 24)
            height: 44
            color: chipArea.containsMouse ? accent.dim : "#0E1420"
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: index === 0 || chipArea.containsMouse ? accent.color : "#1E2A40"
            opacity: modelData.min ? 0.6 : 1
            Row {
                id: chipRow
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                AppIcon { side: 24; icon: modelData.icon; name: modelData.name; anchors.verticalCenter: parent.verticalCenter }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 200)
                    elide: Text.ElideRight
                    text: modelData.name
                    color: "#E6ECF5"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: G.Type.body
                }
            }
            MouseArea {
                id: chipArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        // the small menu under the chip (10 Nov, the user's wish: close a program from here)
                        const at = mapToItem(openList.menuLayer, 0, height);
                        openList.win.winMenu = {id: modelData.id, name: modelData.name,
                                                x: Math.min(at.x, openList.menuLayer.width - 220), y: at.y + 4};
                    } else {
                        openList.win.winMenu = null;
                        backend.activate(modelData.id);
                    }
                }
            }
        }
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        visible: openList.showEmpty && openList.win.windows.length === 0
        text: "Inga program är öppna"
        color: "#5C6880"
        font.family: "IBM Plex Sans"
        font.pixelSize: G.Type.small
    }
}
