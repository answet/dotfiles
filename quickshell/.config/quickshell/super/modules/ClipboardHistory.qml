import QtQuick

Item {
    id: root

    width: root.theme ? root.theme.metrics.moduleWidth : 306
    height: content.implicitHeight
            + (root.theme ? root.theme.metrics.moduleVerticalPadding : 12)

    property real preferredHeight: height
    property var service: null
    property var theme: null
    property bool notchExpanded: false
    property string query: ""
    property int selected: 0
    property string pendingRestoreId: ""

    signal chosen()
    signal escapeRequest()
    signal keyboardFocusRequested()

    function focusFilterField() {
        keyboardFocusRequested()
        Qt.callLater(() => {
            if (fieldLoader.item)
                fieldLoader.item.forceActiveFocus()
        })
    }

    Connections {
        target: root.service

        function onRestoreCompleted(id, success) {
            if (id !== root.pendingRestoreId)
                return
            root.pendingRestoreId = ""
            if (success)
                root.chosen()
        }
    }

    readonly property var results: {
        const source = service ? service.entries : []
        const q = query.trim().toLocaleLowerCase()
        if (!q)
            return source
        return source.filter(item =>
            (item.preview + " " + item.kind).toLocaleLowerCase().includes(q))
    }

    property color textColor: root.theme ? root.theme.colors.text : "#e6e6e6"
    property color mutedColor: root.theme ? root.theme.secondaryText : "#ababab"
    property color hoverColor: root.theme ? root.theme.surfaceHover : "#262626"
    property color trackColor: root.theme ? root.theme.colors.divider : "#292929"
    property color fieldColor: root.theme ? root.theme.colors.field : "#181818"
    property color dangerColor: root.theme ? root.theme.colors.danger : "#f38ba8"
    property color accentColor: root.theme ? root.theme.colors.accent : "#ffffff"
    property color surfaceColor: root.theme ? root.theme.surface : "#141414"
    property color strongColor: root.theme ? root.theme.surfaceStrong : "#333333"

    onResultsChanged: {
        if (selected >= results.length)
            selected = Math.max(0, results.length - 1)
        if (selected < 0)
            selected = 0
    }

    onNotchExpandedChanged: {
        if (notchExpanded) {
            if (service)
                service.refresh()
            Qt.callLater(() => {
                if (fieldLoader.item)
                    fieldLoader.item.forceActiveFocus()
            })
        }
    }

    function restoreAt(index) {
        if (!service || pendingRestoreId !== ""
            || index < 0 || index >= results.length)
            return
        const id = String(results[index].id)
        if (service.restore(id))
            pendingRestoreId = id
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

        Item {
            width: parent.width
            height: 26

            Text {
                anchors.centerIn: parent
                text: "PORTAPAPELES"
                color: root.textColor
                font.pixelSize: 13
                font.letterSpacing: 2
                font.weight: Font.DemiBold
            }

            Rectangle {
                width: 64
                height: 26
                radius: 8
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                color: clearMouse.containsMouse ? root.strongColor : root.hoverColor

                Text {
                    anchors.centerIn: parent
                    text: "VACIAR"
                    color: root.textColor
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    Accessible.name: "Vaciar historial del portapapeles"
                    onClicked: if (root.service) root.service.clear()
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: root.trackColor
        }

        Rectangle {
            width: parent.width
            height: 38
            radius: 10
            color: root.fieldColor
            border.width: 1
            border.color: fieldLoader.item && fieldLoader.item.activeFocus
                          ? (root.theme ? root.theme.activeLine : root.accentColor)
                          : root.trackColor

            Loader {
                id: fieldLoader
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                active: root.notchExpanded

                sourceComponent: TextInput {
                    Accessible.name: "Filtrar historial del portapapeles"
                    color: root.textColor
                    font.pixelSize: 13
                    clip: true
                    verticalAlignment: TextInput.AlignVCenter
                    cursorVisible: activeFocus
                    selectByMouse: true
                    text: root.query
                    onTextEdited: root.query = text

                    TapHandler { onTapped: root.focusFilterField() }

                    Keys.onDownPressed: {
                        if (root.selected < root.results.length - 1)
                            root.selected++
                    }
                    Keys.onUpPressed: {
                        if (root.selected > 0)
                            root.selected--
                    }
                    Keys.onReturnPressed: root.restoreAt(root.selected)
                    Keys.onEnterPressed: root.restoreAt(root.selected)
                    Keys.onEscapePressed: root.escapeRequest()
                }
            }

            Text {
                anchors {
                    left: parent.left
                    leftMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                text: "Filtrar historial..."
                color: root.mutedColor
                font.pixelSize: 13
                visible: !fieldLoader.item || fieldLoader.item.text.length === 0
                z: 1
            }
        }

        Item {
            width: parent.width
            height: 204

            ListView {
                id: historyList
                anchors.fill: parent
                model: root.results
                spacing: 4
                clip: true
                interactive: true
                currentIndex: root.selected
                boundsBehavior: Flickable.StopAtBounds

                highlight: Rectangle {
                    width: historyList.width
                    height: historyList.currentItem
                            ? historyList.currentItem.height : 0
                    radius: 10
                    color: root.hoverColor

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 22
                        radius: 2
                        color: root.accentColor
                    }
                }
                highlightMoveDuration: 60

                delegate: Item {
                    id: historyRow
                    required property var modelData
                    required property int index
                    width: historyList.width
                    height: 48

                    Text {
                        id: mimeText
                        anchors {
                            left: parent.left
                            leftMargin: 14
                            top: parent.top
                            topMargin: 6
                            right: removeButton.left
                            rightMargin: 8
                        }
                        text: historyRow.modelData.kind || "Texto"
                        color: root.mutedColor
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }

                    Text {
                        anchors {
                            left: parent.left
                            leftMargin: 14
                            bottom: parent.bottom
                            bottomMargin: 6
                            right: removeButton.left
                            rightMargin: 8
                        }
                        text: historyRow.modelData.preview || "(sin vista previa)"
                        textFormat: Text.PlainText
                        maximumLineCount: 1
                        color: root.textColor
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        id: removeButton
                        z: 2
                        width: 28
                        height: 28
                        radius: 14
                        anchors {
                            right: parent.right
                            rightMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        color: removeMouse.containsMouse ? root.strongColor : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            color: root.dangerColor
                            font.pixelSize: 18
                        }

                        MouseArea {
                            id: removeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.name: "Borrar entrada del historial"
                            onClicked: if (root.service)
                                           root.service.remove(historyRow.modelData.id)
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.rightMargin: 40
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        Accessible.name: "Restaurar " + historyRow.modelData.kind
                        Accessible.role: Accessible.Button
                        onClicked: root.restoreAt(historyRow.index)
                        onEntered: root.selected = historyRow.index
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton
                onWheel: wheel => {
                    const delta = wheel.pixelDelta.y !== 0
                        ? wheel.pixelDelta.y : wheel.angleDelta.y / 3
                    const minY = historyList.originY
                    const maxY = Math.max(minY, historyList.originY
                        + historyList.contentHeight - historyList.height)
                    historyList.contentY = Math.max(minY,
                        Math.min(maxY, historyList.contentY - delta))
                    wheel.accepted = true
                }
            }

            Text {
                anchors.centerIn: parent
                text: root.service && root.service.errorMessage
                      ? root.service.errorMessage
                      : root.query ? "Sin coincidencias" : "Historial vacío"
                color: root.service && root.service.errorMessage
                       ? root.dangerColor : root.mutedColor
                font.pixelSize: 13
                visible: root.results.length === 0
            }
        }

        Text {
            width: parent.width
            text: root.service ? root.service.errorMessage : ""
            color: root.dangerColor
            font.pixelSize: 11
            elide: Text.ElideRight
            visible: root.results.length > 0 && text.length > 0
        }
    }
}
