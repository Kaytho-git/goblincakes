// A flat slider 0–100 (no Qt Quick Controls) – SNABBREGLAGE's volume and microphone (Dashboard v2 step 2, 5 Dec).
// In qml/Goblin since 6 Dec (Config → Utseende → Glasets toning uses it too).
// Dragging moves it at once; `moved(percent)` is sent while dragging (at most every 120 ms) and on release.
import QtQuick

Item {
    id: sl
    property real value: 0             // 0–100, from the computer
    property bool muted: false
    signal moved(int percent)
    // after a release the new place stays until the computer's value has been read again (~½ s)
    readonly property real shown: drag.pressed || hold.running ? drag.at : value
    height: 24
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        color: "#1E2A40"
        Rectangle {
            width: parent.width * Math.max(0, Math.min(100, sl.shown)) / 100
            height: parent.height
            color: sl.muted ? "#4A5870" : accent.color
        }
    }
    Rectangle {
        x: (parent.width - width) * Math.max(0, Math.min(100, sl.shown)) / 100
        anchors.verticalCenter: parent.verticalCenter
        width: 12
        height: 12
        color: sl.muted ? "#8B98AD" : "#E6ECF5"
    }
    MouseArea {
        id: drag
        property real at: 0
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function place(x) { at = Math.round(Math.max(0, Math.min(1, x / width)) * 100); }
        onPressed: mouse => { place(mouse.x); sl.moved(at); }
        onPositionChanged: mouse => { place(mouse.x); if (!throttle.running) { sl.moved(at); throttle.start(); } }
        onReleased: { sl.moved(at); hold.restart(); }
        Timer { id: throttle; interval: 120 }
        Timer { id: hold; interval: 1500 }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse
        onWheel: event => sl.moved(Math.max(0, Math.min(100, Math.round(sl.value + (event.angleDelta.y > 0 ? 5 : -5)))))
    }
}
