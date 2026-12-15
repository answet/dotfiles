
import QtQuick

Item {
    id: root

    width: root.theme ? root.theme.metrics.moduleWidth : 306
    height: content.implicitHeight
            + (root.theme ? root.theme.metrics.moduleVerticalPadding : 12)

    // La altura que declara el módulo al carrusel/notch.
    property real preferredHeight: height

    // Servicio compartido (instanciado una vez en shell.qml).
    property var service: null

    signal launched()
    signal escapeRequest()
    signal keyboardFocusRequested()

    // Estado del notch: para agarrar el foco del input al abrir.
    property bool notchExpanded: false

    property string query: ""
    property int selected: 0
    property point lastHoverPoint: Qt.point(-1, -1)

    // La lista del servicio ya está ordenada; solo se filtra al teclear.
    readonly property var results: {
        if (!service)
            return []

        return service.search(query, service.sortedEntries)
    }

    // ── Paleta (viva: el servicio de temas puede cambiarla) ──
    property var theme: null

    property color textColor: root.theme ? root.theme.colors.text : "#e6e6e6"
    property color mutedColor: root.theme ? root.theme.secondaryText : "#ababab"
    property color hoverColor: root.theme ? root.theme.surfaceHover : "#262626"
    property color trackColor: root.theme ? root.theme.colors.divider : "#292929"
    property color fieldColor: root.theme ? root.theme.colors.field : "#181818"
    property color accentColor: root.theme ? root.theme.colors.accent : "#ffffff"
    property color strongColor: root.theme ? root.theme.surfaceStrong : "#333333"

    onResultsChanged: {
        if (selected >= results.length)
            selected = Math.max(0, results.length - 1)
        if (selected < 0)
            selected = 0
    }

    onNotchExpandedChanged: {
        if (notchExpanded) {
            // callLater: focus lo más pronto posible, y un re-afirmado
            // por si el FocusGrab de Hyprland llegó después.
            Qt.callLater(() => {
                if (fieldLoader.item)
                    fieldLoader.item.forceActiveFocus()
            })

            focusAssertTimer.restart()
            return
        }

        // Al cerrar, el loader destruye el input y el teclado vuelve
        // desde el grab; la búsqueda se limpia para la próxima vez.
        query = ""
        selected = 0
    }

    Timer {
        id: focusAssertTimer

        interval: 150
        repeat: false

        onTriggered: {
            if (root.notchExpanded && fieldLoader.item
                && !fieldLoader.item.activeFocus)
                fieldLoader.item.forceActiveFocus()
        }
    }

    Component.onCompleted: {
        if (notchExpanded && fieldLoader.item)
            fieldLoader.item.forceActiveFocus()
    }

    function launchAt(index) {
        if (index < 0 || index >= results.length
            || !results[index].command.length)
            return

        const entry = results[index]
        service.launch(entry)

        // Reset para la próxima apertura.
        if (fieldLoader.item)
            fieldLoader.item.clear()

        query = ""
        launched()
    }

    function launchSelected() {
        launchAt(selected)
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
                text: "APPS"
                color: root.textColor
                font.pixelSize: 13
                font.letterSpacing: 2
                font.weight: Font.DemiBold
            }

        }

        Rectangle {
            width: parent.width
            height: 1
            color: root.trackColor
        }

        // ── Campo de búsqueda ──
        Rectangle {
            width: parent.width
            height: 38
            radius: 10
            color: root.fieldColor

            // Focus visual: el borde toma el acento cuando está activo.
            border.width: 1
            border.color: fieldLoader.item && fieldLoader.item.activeFocus
                          ? (root.theme ? root.theme.activeLine : root.accentColor)
                          : root.trackColor

            // Placeholder atenuado cuando no hay texto.
            Text {
                anchors {
                    left: parent.left
                    leftMargin: 12
                    verticalCenter: parent.verticalCenter
                }

                text: "Ejecutar..."
                color: root.mutedColor
                font.pixelSize: 13
                visible: !fieldLoader.item
                         || fieldLoader.item.length === 0
            }

            // La entrada real (TextInput directo, sin estilos
            // de fondo del control). Se instancia únicamente
            // mientras el launcher está abierto: crear/destruir
            // TextInput al vuelo genera el warning de
            // zwp_text_input_v3 en QtWayland.
            Loader {
                id: fieldLoader

                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12

                active: root.notchExpanded

                sourceComponent: TextInput {
                    id: searchField

                    Accessible.name: "Buscar aplicaciones"
                    color: root.textColor
                    font.pixelSize: 13
                    clip: true
                    verticalAlignment: TextInput.AlignVCenter
                    cursorVisible: activeFocus
                    selectByMouse: true

                    onTextEdited: {
                        root.query = text
                        root.selected = 0
                        resultsList.positionViewAtBeginning()
                    }

                    TapHandler {
                        onTapped: {
                            root.keyboardFocusRequested()
                            Qt.callLater(() => searchField.forceActiveFocus())
                        }
                    }

                    Keys.onDownPressed: {
                        if (root.selected < root.results.length - 1)
                            root.selected += 1
                    }

                    Keys.onUpPressed: {
                        if (root.selected > 0)
                            root.selected -= 1
                    }

                    Keys.onReturnPressed: root.launchSelected()
                    Keys.onEnterPressed: root.launchSelected()

                    Keys.onEscapePressed: root.escapeRequest()
                }
            }
        }

        // ── Lista de resultados (1 app por fila) ──
        Item {
            width: parent.width
            height: 196

            ListView {
                id: resultsList

                anchors.fill: parent

                model: root.results
                spacing: 4
                clip: true
                interactive: true

                currentIndex: root.selected

                boundsBehavior: Flickable.StopAtBounds

                // ── Highlight de la selección (también teclado) ──
                // El ListView lo posiciona sobre el currentItem.
                highlight: Rectangle {
                    width: resultsList.width
                    height: resultsList.currentItem
                            ? resultsList.currentItem.height : 0
                    radius: 10
                    color: root.hoverColor

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 20
                        radius: 2
                        color: root.accentColor
                    }
                }

                highlightMoveDuration: 60

                delegate: Item {
                    id: appRow

                    required property var modelData
                    required property int index

                    width: ListView.view ? ListView.view.width : 0
                    height: 46
                    opacity: modelData.command.length > 0 ? 1 : 0.55

                    // Relleno de hover (clickeable aún sin selección).
                    Rectangle {
                        anchors.fill: parent
                        radius: 10

                        color: appMouse.containsMouse
                               && root.selected !== appRow.index
                               ? root.hoverColor
                               : "transparent"

                        Behavior on color {
                            ColorAnimation {
                                duration: 120
                            }
                        }
                    }

                    // ── Inicial: da un punto de anclaje a cada fila ──
                    Rectangle {
                        id: appBadge

                        anchors {
                            left: parent.left
                            leftMargin: 12
                            verticalCenter: parent.verticalCenter
                        }

                        width: 30
                        height: 30
                        radius: 9
                        color: root.selected === appRow.index
                               ? root.strongColor : root.hoverColor

                        Text {
                            anchors.centerIn: parent
                            text: (appRow.modelData.name || "?")
                                  .charAt(0).toLocaleUpperCase()
                            color: root.textColor
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            textFormat: Text.PlainText
                        }
                    }

                    // ── Nombre ──
                    Text {
                        text: appRow.modelData.name || "—"
                        color: root.textColor
                        font.pixelSize: 14
                        font.weight: Font.Medium

                        textFormat: Text.PlainText
                        elide: Text.ElideRight

                        anchors {
                            left: appBadge.right
                            leftMargin: 10
                            verticalCenter: parent.verticalCenter
                            right: commentText.left
                            rightMargin: 10
                        }
                    }

                    // ── Comentario, a la derecha ──
                    Text {
                        id: commentText

                        text: appRow.modelData.comment || ""
                        color: root.mutedColor
                        font.pixelSize: 12

                        textFormat: Text.PlainText
                        elide: Text.ElideRight

                        anchors {
                            right: parent.right
                            rightMargin: 12
                            verticalCenter: parent.verticalCenter
                        }

                        // Cap para que el nombre respire solo si
                        // el comentario tiene contenido.
                        width: Math.min(
                            implicitWidth,
                            parent.width / 2)
                    }

                    MouseArea {
                        id: appMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        enabled: appRow.modelData.command.length > 0
                        Accessible.name: appRow.modelData.name || "Abrir aplicación"
                        Accessible.role: Accessible.Button

                        onClicked: root.launchAt(appRow.index)

                        // Solo un movimiento real selecciona: si la lista
                        // cambia bajo el cursor quieto, Enter no se desvía.
                        onPositionChanged: mouse => {
                            const point = mapToGlobal(mouse.x, mouse.y)
                            if (point.x === root.lastHoverPoint.x
                                && point.y === root.lastHoverPoint.y)
                                return
                            root.lastHoverPoint = point
                            root.selected = appRow.index
                        }
                    }
                }
            }

            // ── Rueda sobre la lista (overlay, no roba clicks) ──
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton

                onWheel: wheel => {
                    const delta =
                        wheel.pixelDelta.y !== 0
                            ? wheel.pixelDelta.y
                            : wheel.angleDelta.y / 3

                    const minY = resultsList.originY
                    const maxY = Math.max(minY,
                        resultsList.originY
                        + resultsList.contentHeight
                        - resultsList.height)

                    resultsList.contentY = Math.max(minY,
                        Math.min(maxY, resultsList.contentY - delta))

                    wheel.accepted = true
                }
            }

            Text {
                anchors.centerIn: parent
                text: "Sin coincidencias"
                color: root.mutedColor
                font.pixelSize: 13
                visible: root.results.length === 0
            }
        }
    }
}
