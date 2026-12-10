// Blood Moon Clock: big outlined time, the day in a script font across it,
// and the date in spaced serif capitals underneath.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore

PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    property date now: new Date()

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    fullRepresentation: Item {
        id: face

        Layout.minimumWidth: 280
        Layout.minimumHeight: 160
        Layout.preferredWidth: 560
        Layout.preferredHeight: 300

        // hollow, outlined time
        Text {
            id: time
            anchors.right: parent.right
            anchors.top: parent.top
            text: Qt.formatTime(root.now, "hh:mm")
            font.family: "Inter"
            font.weight: Font.Light
            font.pixelSize: face.height * 0.56
            color: "#26E8D3D6"
            style: Text.Outline
            styleColor: "#B3E8D3D6"
            renderType: Text.QtRendering
        }

        // day name in script, laid across the time
        Text {
            id: day
            anchors.right: parent.right
            anchors.rightMargin: face.width * 0.02
            anchors.verticalCenter: time.verticalCenter
            anchors.verticalCenterOffset: time.height * 0.08
            text: Qt.formatDate(root.now, "dddd")
            font.family: "TeX Gyre Chorus"
            font.pixelSize: face.height * 0.30
            color: "#F0DADC"
            rotation: -6
            style: Text.Raised
            styleColor: "#661B1418"
            renderType: Text.QtRendering
        }

        // date in spaced serif capitals
        Text {
            id: date
            anchors.right: parent.right
            anchors.top: time.bottom
            anchors.topMargin: -face.height * 0.02
            text: Qt.formatDate(root.now, "dd MMMM yyyy").toUpperCase()
            font.family: "TeX Gyre Pagella"
            font.italic: true
            font.bold: true
            font.pixelSize: face.height * 0.10
            font.letterSpacing: face.height * 0.012
            color: "#A6E8D3D6"
            renderType: Text.QtRendering
        }
    }
}
