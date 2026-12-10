// Blood Moon splash: the moon fades in over the dark background while Plasma starts.
import QtQuick

Rectangle {
    id: root
    color: "#1B1418"

    // set by ksplash as startup progresses (Breeze's splash uses the same property)
    property int stage

    onStageChanged: {
        if (stage === 2) {
            fadeIn.running = true
        }
        if (stage === 5) {
            pulse.running = true
        }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: 0

        Image {
            id: moon
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -height * 0.15
            width: Math.min(root.width, root.height) * 0.20
            height: width
            source: "images/moon.png"
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: moon.bottom
            anchors.topMargin: moon.height * 0.15
            text: "E_DX"
            color: "#E8D3D6"
            font.family: "Inter"
            font.weight: Font.Light
            font.pixelSize: Math.max(18, moon.height * 0.16)
            font.letterSpacing: font.pixelSize * 0.5
        }
    }

    OpacityAnimator {
        id: fadeIn
        target: content
        from: 0
        to: 1
        duration: 700
        easing.type: Easing.InOutQuad
    }

    SequentialAnimation {
        id: pulse
        loops: Animation.Infinite
        NumberAnimation { target: moon; property: "scale"; to: 1.04; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { target: moon; property: "scale"; to: 1.0; duration: 900; easing.type: Easing.InOutSine }
    }
}
