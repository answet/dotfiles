import QtQuick

// Botón compacto de texto para las acciones de los módulos.
Rectangle {
    id: chip

    property var theme: null
    property string label: ""
    signal clicked()

    height: 28
    radius: 8
    color: chipMouse.containsMouse
           ? (theme ? theme.surfaceStrong : "#333333")
           : (theme ? theme.surfaceHover : "#262626")

    Text {
        anchors.centerIn: parent
        text: chip.label
        color: chip.theme ? chip.theme.colors.text : "#e6e6e6"
        font.pixelSize: 11
        font.weight: Font.Medium
    }

    MouseArea {
        id: chipMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.name: chip.label
        Accessible.role: Accessible.Button
        onClicked: chip.clicked()
    }
}
