// A program's own icon; without one (or without an icon theme) its first letter on a tile
// (Dashboard v2 step 1: shared by Main.qml and MainV2.qml)
import QtQuick
import QtQuick.Effects
import "../../qml/Goblin" as G

Item {
    id: appIcon
    property string icon
    property string name
    property int side: 52
    // Stil: Levande (step 5): under the mouse the program lifts 4 px and glows in its own colour
    property bool lifted: false
    readonly property bool living: typeof look !== "undefined" && !!look && look.living === true
    readonly property string tone: living && lifted ? (backend.iconColor(icon) || accent.color) : accent.color
    width: side
    height: side
    transform: Translate {
        y: appIcon.living && appIcon.lifted ? -4 : 0
        G.Glide on y { duration: 160 }
    }
    // The glow: the icon's own shape, blurred and in its colour, behind the icon (Levande, under the mouse) –
    // follows round icons too (12 Nov – the three square rings looked like a double frame)
    MultiEffect {
        source: face
        anchors.fill: face
        visible: appIcon.living
        opacity: appIcon.lifted ? 1 : 0
        Behavior on opacity { enabled: typeof look !== "undefined" && !!look && look.motion === true; NumberAnimation { duration: 180 } }
        autoPaddingEnabled: true
        blurMax: 32
        shadowEnabled: true
        shadowColor: appIcon.tone
        shadowOpacity: 1
        shadowBlur: 1
        shadowScale: 1.12
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
    }
    Item {
        id: face
        anchors.fill: parent
        Image {
            id: img
            anchors.fill: parent
            readonly property bool has: backend.hasIcon(appIcon.icon)
            source: has ? "image://icon/" + appIcon.icon : ""
            sourceSize: Qt.size(appIcon.side * 2, appIcon.side * 2)
            smooth: true
            visible: has && status === Image.Ready
        }
        Rectangle {
            G.Light {}
            anchors.fill: parent
            visible: !img.visible
            color: "#12203A"
            border.width: 1
            antialiasing: true   // a 1-unit border at 90–94 % is < 1 px: without this a side vanishes (22 Nov)
            border.color: "#1E2A40"
            Text {
                anchors.centerIn: parent
                text: appIcon.name.charAt(0).toUpperCase()
                color: "#E6ECF5"
                font.family: "Chakra Petch"
                font.weight: Font.Bold
                font.pixelSize: Math.round(appIcon.side * 0.42)
            }
        }
    }
}
