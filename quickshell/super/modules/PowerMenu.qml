
import QtQuick
import Quickshell

// Mismo patrón que el notch central: la ventana es fija
// y todo se anima con Items internos, para que el compositor
// nunca tenga que redimensionar la superficie durante la animación.
PanelWindow {
    id: root

    anchors {
        top: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"

    // Ventana fija: solo el panel animado acepta input,
    // la zona transparente restante es click-through.
    mask: Region {
        item: panelWrapper
    }

    // ── Ventana fija (tamaño máximo) ──
    // El panel expandido mide 280 px y conserva 12 px de margen
    // derecho; la surface debe incluir ambos para no recortar el
    // borde izquierdo del panel.
    implicitWidth: 292
    implicitHeight: 260

    // ── Duraciones y easings (centralizados) ──
    readonly property real durExpand: 260
    readonly property real durCollapse: 180
    readonly property real durFade: 150
    readonly property real durMicro: 120

    readonly property int expandEasing: Easing.OutQuart
    readonly property int collapseEasing: Easing.OutCubic

    // ── Paleta (viva: el servicio de temas puede cambiarla) ──
    property var theme: null

    readonly property color textColor: root.theme ? root.theme.colors.text : "#e6e6e6"
    readonly property color mutedColor: root.theme ? root.theme.colors.muted : "#929292"
    readonly property color hoverColor: root.theme ? root.theme.colors.hover : "#1b1b1b"
    readonly property color dividerColor: root.theme ? root.theme.colors.divider : "#292929"
    readonly property color dangerColor: root.theme ? root.theme.colors.danger : "#f38ba8"
    readonly property color bgColor: root.theme ? root.theme.colors.bg : "#000000"

    property bool expanded: false
    property bool confirmationVisible: false
    property string pendingAction: ""

    function resetAndClose() {
        root.confirmationVisible = false
        root.pendingAction = ""
        root.expanded = false
    }

    function confirmAction() {
        let command = []

        switch (root.pendingAction) {
        case "suspend":
            command = ["systemctl", "suspend"]
            break
        case "logout":
            command = ["hyprctl", "dispatch", "exit"]
            break
        case "reboot":
            command = ["systemctl", "reboot"]
            break
        case "shutdown":
            command = ["systemctl", "poweroff"]
            break
        }

        if (command.length > 0)
            Quickshell.execDetached(command)

        root.resetAndClose()
    }

    // ── Panel animado, equivalente al NotchShape ──
    Item {
        id: panelWrapper

        anchors {
            top: parent.top
            right: parent.right
            topMargin: 12
            rightMargin: 12
        }

        width: root.expanded ? 280 : 112
        height: root.expanded
                ? (root.confirmationVisible ? 232 : 192)
                : 36

        Behavior on width {
            NumberAnimation {
                duration: root.expanded ? root.durExpand : root.durCollapse
                easing.type: root.expanded
                             ? root.expandEasing
                             : root.collapseEasing
            }
        }

        Behavior on height {
            NumberAnimation {
                duration: root.expanded ? root.durExpand : root.durCollapse
                easing.type: root.expanded
                             ? root.expandEasing
                             : root.collapseEasing
            }
        }

        Rectangle {
            id: panel

            anchors.fill: parent
            clip: true

            color: root.theme
                   ? (root.theme.glassEnabled
                      ? root.theme.glassSurface : root.theme.colors.bg)
                   : "#000000"

            radius: 22

            GlassSheen { theme: root.theme }

            // Hover solo sobre la zona visible del panel,
            // nunca sobre la parte transparente de la ventana.
            HoverHandler {
                id: hover

                onHoveredChanged: {
                    if (hovered) {
                        closeTimer.stop()
                        root.expanded = true
                    } else {
                        closeTimer.restart()
                    }
                }
            }

            Timer {
                id: closeTimer
                // Con una confirmación abierta da más margen para volver.
                interval: root.confirmationVisible ? 4000 : 350
                repeat: false

                onTriggered: {
                    if (!hover.hovered)
                        root.resetAndClose()
                }
            }

            Column {
                id: content

                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: 12
                    rightMargin: 12
                }

                spacing: 6

                Item {
                    width: parent.width
                    height: 36

                    Text {
                        anchors.centerIn: parent
                        text: "󰐥"
                        color: root.textColor
                        font.pixelSize: 18
                        font.family: "Symbols Nerd Font"
                    }
                }

                Rectangle {
                    width: parent.width
                    height: root.expanded ? 1 : 0
                    color: root.dividerColor
                    opacity: root.expanded ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root.durFade
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Grid {
                    id: optionsGrid

                    width: parent.width
                    columns: 2
                    spacing: 6

                    height: root.expanded ? 126 : 0
                    opacity: root.expanded ? 1 : 0
                    enabled: root.expanded
                    clip: true

                    Behavior on height {
                        NumberAnimation {
                            duration: root.expanded
                                       ? root.durExpand
                                       : root.durCollapse
                            easing.type: root.expanded
                                         ? root.expandEasing
                                         : root.collapseEasing
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root.durFade
                            easing.type: Easing.OutCubic
                        }
                    }

                    Repeater {
                        model: [
                            { label: "Bloquear", action: "lock" },
                            { label: "Suspender", action: "suspend" },
                            { label: "Cerrar sesión", action: "logout" },
                            { label: "Reiniciar", action: "reboot" },
                            { label: "Apagar", action: "shutdown" }
                        ]

                        delegate: Rectangle {
                            required property var modelData

                            width: (optionsGrid.width - optionsGrid.spacing) / 2
                            height: 38
                            radius: 8

                            color: optionMouse.containsMouse
                                   ? root.hoverColor
                                   : "transparent"

                            Behavior on color {
                                ColorAnimation {
                                    duration: root.durMicro
                                }
                            }

                            scale: optionMouse.pressed ? 0.97 : 1

                            Behavior on scale {
                                NumberAnimation {
                                    duration: root.durMicro
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: modelData.action === "shutdown"
                                       ? root.dangerColor
                                       : root.textColor
                                font.pixelSize: 11
                            }

                            MouseArea {
                                id: optionMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor

                                onClicked: {
                                    root.pendingAction = modelData.action

                                    if (modelData.action === "lock") {
                                        Quickshell.execDetached([
                                            "loginctl", "lock-session"
                                        ])
                                        root.resetAndClose()
                                    } else {
                                        root.confirmationVisible = true
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    id: confirmArea

                    width: parent.width
                    height: root.confirmationVisible ? 37 : 0
                    opacity: root.confirmationVisible ? 1 : 0
                    clip: true

                    Behavior on height {
                        NumberAnimation {
                            duration: root.expanded ? 220 : 160
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root.durFade
                            easing.type: Easing.OutCubic
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: root.dividerColor
                    }

                    Row {
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            topMargin: 8
                        }

                        spacing: 6

                        Text {
                            width: parent.width - 171
                            text: {
                                switch (root.pendingAction) {
                                case "suspend": return "¿Suspender?"
                                case "logout": return "¿Cerrar sesión?"
                                case "reboot": return "¿Reiniciar?"
                                case "shutdown": return "¿Apagar?"
                                default: return "¿Confirmar?"
                                }
                            }
                            color: root.textColor
                            font.pixelSize: 10
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Rectangle {
                            width: 72
                            height: 28
                            radius: 7
                            anchors.verticalCenter: parent.verticalCenter

                            color: cancelMouse.containsMouse
                                   ? root.hoverColor
                                   : "transparent"

                            Behavior on color {
                                ColorAnimation {
                                    duration: root.durMicro
                                }
                            }

                            scale: cancelMouse.pressed ? 0.97 : 1

                            Behavior on scale {
                                NumberAnimation {
                                    duration: root.durMicro
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "Cancelar"
                                color: root.mutedColor
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: cancelMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor

                                onClicked: root.confirmationVisible = false
                            }
                        }

                        Rectangle {
                            width: 80
                            height: 28
                            radius: 7
                            anchors.verticalCenter: parent.verticalCenter

                            color: confirmMouse.containsMouse
                                   ? Qt.lighter(root.dangerColor, 1.1)
                                   : root.dangerColor

                            Behavior on color {
                                ColorAnimation {
                                    duration: root.durMicro
                                }
                            }

                            scale: confirmMouse.pressed ? 0.97 : 1

                            Behavior on scale {
                                NumberAnimation {
                                    duration: root.durMicro
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: "Confirmar"
                                color: root.bgColor
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: confirmMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor

                                onClicked: root.confirmAction()
                            }
                        }
                    }
                }
            }
        }
    }
}
