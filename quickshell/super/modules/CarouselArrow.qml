import QtQuick

// Flecha lateral del carrusel de módulos del notch.
Rectangle {
    id: arrow

    property var theme: null
    property string glyph: ""
    property string label: ""
    signal activated()

    width: 28
    height: 44
    radius: 10
    color: arrowMouse.containsMouse && theme
           ? theme.surfaceHover : "transparent"

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    Text {
        anchors.centerIn: parent
        text: arrow.glyph
        color: !arrow.theme ? "#ababab"
             : arrowMouse.containsMouse ? arrow.theme.colors.text
             : arrow.theme.secondaryText
        font.pixelSize: 24
    }

    MouseArea {
        id: arrowMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.name: arrow.label
        Accessible.role: Accessible.Button
        onClicked: arrow.activated()
    }
}
