import QtQuick
import Quickshell.Hyprland

Row {
    id: root

    spacing: 14
    leftPadding: 18
    rightPadding: 18

    property var theme: null

    property color textColor: root.theme ? root.theme.colors.workspaceText : "#666666"
    property color activeColor: root.theme ? root.theme.colors.accent : "#ffffff"

    Repeater {
        model: Hyprland.workspaces

        delegate: Text {
            required property var modelData

            activeFocusOnTab: true
            Accessible.name: "Espacio de trabajo " + modelData.id
            Accessible.role: Accessible.Button

            text: modelData.id

            color: Hyprland.focusedWorkspace
                   && Hyprland.focusedWorkspace.id === modelData.id
                   ? root.activeColor
                   : root.textColor

            font.pixelSize: 13
            font.weight: Hyprland.focusedWorkspace
                         && Hyprland.focusedWorkspace.id === modelData.id
                         ? Font.Bold
                         : Font.Normal

            Keys.onReturnPressed: modelData.activate()
            Keys.onEnterPressed: modelData.activate()
            Keys.onSpacePressed: modelData.activate()

            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: 4
                color: "transparent"
                border.width: parent.activeFocus ? 1 : 0
                border.color: root.activeColor
                z: -1
            }

            MouseArea {
                anchors.fill: parent
                anchors.margins: -5
                onClicked: modelData.activate()
            }
        }
    }
}
