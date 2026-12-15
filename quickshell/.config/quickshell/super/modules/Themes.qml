
import QtQuick

// Página TEMAS del carrusel del notch. La lista es exactamente el
// contenido de ~/.config/quickshell/themes/*.json, así que agregar
// un tema es escribir un archivo y reaparecer la página (la
// página pide rescaneo al abrir).
Item {
    id: root

    width: root.theme ? root.theme.metrics.moduleWidth : 306
    height: content.implicitHeight
            + (root.theme ? root.theme.metrics.moduleVerticalPadding : 12)

    property real preferredHeight: height

    // Servicio (ThemeService) inyectado por el shell.
    property var theme: null

    // El shell enlaza esta propiedad imperativamente (como en
    // Launcher): true solo si la página es la actual y el notch
    // está expandido. Es el trigger del rescaneo.
    property bool notchExpanded: false

    // ── Paleta (bindings vivos del servicio) ──
    property color textColor: root.theme ? root.theme.colors.text : "#e6e6e6"
    property color mutedColor: root.theme ? root.theme.secondaryText : "#ababab"
    property color hoverColor: root.theme ? root.theme.surfaceHover : "#262626"
    property color trackColor: root.theme ? root.theme.colors.divider : "#292929"
    property color accentColor: root.theme ? root.theme.colors.accent : "#ffffff"
    property color surfaceColor: root.theme ? root.theme.surface : "#141414"
    property color activeColor: root.theme ? root.theme.surfaceActive : "#303030"
    property color activeLineColor: root.theme ? root.theme.activeLine : "#8c8c8c"

    function rescanIfNeeded() {
        if (root.theme)
            root.theme.rescan()
    }

    Column {
        id: content

        anchors {
            top: parent.top
            topMargin: 10
            left: parent.left
            right: parent.right
        }

        spacing: 8

        // ── Header ──
        Item {
            width: parent.width
            height: 26

            Text {
                anchors.centerIn: parent
                width: parent.width - 12
                text: root.theme && root.theme.errorMessage
                      ? root.theme.errorMessage
                      : "TEMAS"
                color: root.theme && root.theme.errorMessage
                       ? root.theme.colors.danger
                       : root.textColor
                font.pixelSize: root.theme && root.theme.errorMessage ? 11 : 13
                font.letterSpacing: root.theme && root.theme.errorMessage ? 0 : 2
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: root.trackColor
        }

        // ── Lista de temas (1 por fila) ──
        Item {
            id: themesContainer

            width: parent.width
            // Crece con la cantidad de temas, hasta cuatro filas visibles.
            readonly property int visibleRows: Math.max(1, Math.min(4,
                root.theme ? root.theme.themes.length : 0))
            height: visibleRows * 46 + (visibleRows - 1) * 4
            property int hoveredThemeIndex: -1

            function updateHoveredTheme(x, y) {
                if (!hoverArea.containsMouse) {
                    hoveredThemeIndex = -1
                    return
                }

                hoveredThemeIndex = themesList.indexAt(
                    x + themesList.contentX,
                    y + themesList.contentY)
            }

            ListView {
                id: themesList

                anchors.fill: parent

                model: root.theme ? root.theme.themes : []
                spacing: 4
                clip: true
                interactive: true

                boundsBehavior: Flickable.StopAtBounds

                onContentYChanged: {
                    if (hoverArea.containsMouse)
                        Qt.callLater(() => themesContainer.updateHoveredTheme(
                            hoverArea.mouseX, hoverArea.mouseY))
                }

                delegate: Item {
                    id: themeRow

                    required property var modelData
                    required property int index

                    width: ListView.view ? ListView.view.width : 0
                    height: 46

                    readonly property bool active:
                        root.theme
                        && root.theme.activeName === modelData.name

                    Rectangle {
                        anchors.fill: parent
                        radius: 10

                        color: themesContainer.hoveredThemeIndex === themeRow.index
                               ? root.hoverColor
                               : themeRow.active
                                 ? root.activeColor : root.surfaceColor
                        border.width: themeRow.active ? 1 : 0
                        border.color: root.activeLineColor

                        Behavior on color {
                            ColorAnimation {
                                duration: 120
                            }
                        }
                    }

                    Text {
                        text: themeRow.modelData.name
                        color: root.textColor
                        font.pixelSize: 14
                        font.weight: themeRow.active
                                     ? Font.DemiBold
                                     : Font.Medium

                        textFormat: Text.PlainText
                        elide: Text.ElideRight

                        anchors {
                            left: parent.left
                            leftMargin: 12
                            right: swatches.left
                            rightMargin: 10
                            verticalCenter: parent.verticalCenter
                        }
                    }

                    // Muestra de la paleta del tema.
                    Row {
                        id: swatches

                        spacing: 4

                        anchors {
                            right: activeMark.left
                            rightMargin: 10
                            verticalCenter: parent.verticalCenter
                        }

                        Repeater {
                            model: ["bg", "text", "accent"]

                            delegate: Rectangle {
                                required property string modelData

                                width: 14
                                height: 14
                                radius: 7
                                color: themeRow.modelData.colors[modelData]
                                       || (root.theme
                                           ? root.theme.defaults[modelData]
                                           : "#000000")
                                border.width: 1
                                border.color: root.trackColor
                            }
                        }
                    }

                    Text {
                        id: activeMark

                        text: themeRow.active ? "●" : ""
                        color: root.accentColor
                        font.pixelSize: 11
                        width: 10
                        horizontalAlignment: Text.AlignHCenter

                        anchors {
                            right: parent.right
                            rightMargin: 14
                            verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: themeMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.name:
                            "Aplicar tema " + themeRow.modelData.name
                            + (themeRow.active ? ", activo" : "")
                        Accessible.role: Accessible.Button

                        onClicked: {
                            if (root.theme)
                                root.theme.apply(themeRow.modelData)
                        }
                    }
                }
            }

            // ── Rueda sobre la lista (overlay, no roba clicks) ──
            MouseArea {
                id: hoverArea

                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                hoverEnabled: true
                cursorShape: themesContainer.hoveredThemeIndex >= 0
                             ? Qt.PointingHandCursor
                             : Qt.ArrowCursor

                onEntered: {
                    themesContainer.updateHoveredTheme(mouseX, mouseY)
                }

                onPositionChanged: mouse => {
                    themesContainer.updateHoveredTheme(mouse.x, mouse.y)
                }

                onExited: {
                    themesContainer.hoveredThemeIndex = -1
                }

                onWheel: wheel => {
                    const delta =
                        wheel.pixelDelta.y !== 0
                            ? wheel.pixelDelta.y
                            : wheel.angleDelta.y / 3

                    const minY = themesList.originY
                    const maxY = Math.max(minY,
                        themesList.originY
                        + themesList.contentHeight
                        - themesList.height)

                    themesList.contentY = Math.max(minY,
                        Math.min(maxY, themesList.contentY - delta))

                    wheel.accepted = true
                }
            }

            Text {
                anchors.centerIn: parent
                text: "Sin temas en ~/.config/quickshell/themes"
                color: root.mutedColor
                font.pixelSize: 13
                visible: !root.theme || root.theme.themes.length === 0
            }
        }

        // Apariencia translúcida con tinte tomado de la paleta activa.
        Rectangle {
            width: parent.width
            height: 44
            radius: 10
            color: glassMouse.containsMouse ? root.hoverColor
                 : root.theme && root.theme.glassEnabled
                   ? root.activeColor : root.surfaceColor
            border.width: root.theme && root.theme.glassEnabled ? 1 : 0
            border.color: root.activeLineColor

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: "Glass tinted"
                color: root.textColor
                font.pixelSize: 14
                font.weight: Font.Medium
            }

            Text {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: root.theme && root.theme.glassEnabled ? "ACTIVO" : "DESACTIVADO"
                color: root.theme && root.theme.glassEnabled ? root.accentColor : root.mutedColor
                font.pixelSize: 11
                font.weight: Font.Medium
            }

            MouseArea {
                id: glassMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.name: "Glass tinted, "
                    + (root.theme && root.theme.glassEnabled ? "desactivar" : "activar")
                Accessible.role: Accessible.Button
                onClicked: {
                    if (root.theme)
                        root.theme.toggleGlass()
                }
            }
        }


    }

    // Al abrir la página TEMAS: rescaneo de la carpeta (un
    // .json escrito a mano hace fila sin recargar el shell).
    onNotchExpandedChanged: {
        if (notchExpanded)
            rescanIfNeeded()
    }
}
