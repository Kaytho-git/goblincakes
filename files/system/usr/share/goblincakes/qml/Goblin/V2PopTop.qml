// v2: a popup has no frame – a thin accent line on top instead (Goblin AI v2 5 Dec).  G.V2PopTop { visible: win.v2 }
import QtQuick

Rectangle {
    width: parent ? parent.width : 0
    height: 2
    z: 2
    color: accent.color
}
