// v2 on the glass: a popup shows the glass under it, a little darker, with V2PopTop's accent line on top (the user
// 5 Dec: "Den kan följa samma mörka som ytterramen har med accenten kvar i top") – first in the popup.
//   G.V2PopGlass { glass: glassBg; on: win.glassOn; tone: win.softColor; zoom: zoomer.zoom }
import QtQuick
import "glass.js" as Glass

Item {
    id: popGlass
    property Item glass       // the window's G.V2Glass
    property bool on: false
    property color tone: Qt.rgba(0.043, 0.063, 0.094, Glass.a(0.42, typeof look !== "undefined" ? look : null))
    property real zoom: 1     // read again when the window's zoom changes
    readonly property Item box: parent
    visible: on && !!box && box.visible && !!glass
    anchors.fill: parent
    ShaderEffectSource {
        anchors.fill: parent
        sourceItem: popGlass.glass
        // where the popup is on the window (it moves: read again with its place and size)
        sourceRect: {
            if (!popGlass.visible)
                return Qt.rect(0, 0, 1, 1);
            popGlass.box.x; popGlass.box.y; popGlass.box.width; popGlass.box.height; popGlass.zoom;
            const p = popGlass.box.mapToItem(popGlass.glass, 0, 0);
            const q = popGlass.box.mapToItem(popGlass.glass, popGlass.box.width, popGlass.box.height);
            return Qt.rect(p.x, p.y, q.x - p.x, q.y - p.y);
        }
    }
    Rectangle { anchors.fill: parent; color: popGlass.tone }
}
