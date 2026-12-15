import QtQuick

// Fondo de un TextInput: se declara como hijo y queda detrás del texto.
Rectangle {
    property color fill: "#181818"
    property color line: "#292929"
    property color focusLine: "#ffffff"

    anchors.fill: parent
    z: -1
    radius: 8
    color: fill
    border.width: 1
    border.color: parent && parent.activeFocus ? focusLine : line
}
