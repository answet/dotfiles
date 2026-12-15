
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Item {
    id: root

    width: root.theme ? root.theme.metrics.moduleWidth : 306
    height: content.implicitHeight
            + (root.theme ? root.theme.metrics.moduleVerticalPadding : 12)

    // La altura que declara el módulo al carrusel/notch.
    property real preferredHeight: height

    // Servicio compartido (instanciado una vez en shell.qml).
    property var service: null

    signal keyboardFocusRequested()
    signal keyboardFocusReleased()

    readonly property var server:
        service && service.server ? service.server : null

    // Historial en orden más nuevo primero: copia invertida
    // del ObjectModel que mantiene el server.
    readonly property var list: service ? service.entries : []

    // Datos vigentes por clave: las filas se conservan entre cambios
    // (scroll y texto escrito) y leen de acá su contenido actual.
    readonly property var entriesByKey: {
        const result = ({})
        list.forEach(item => result[item.key] = item)
        return result
    }

    // Tick para refrescar los "hace Xm" sin re-parsear nada:
    // los bindings que pasan por stampTick se re-evalúan.
    property real stampTick: Date.now()

    // ── Paleta (viva: el servicio de temas puede cambiarla) ──
    property var theme: null

    property color textColor: root.theme ? root.theme.colors.text : "#e6e6e6"
    property color mutedColor: root.theme ? root.theme.secondaryText : "#ababab"
    property color hoverColor: root.theme ? root.theme.surfaceHover : "#262626"
    property color trackColor: root.theme ? root.theme.colors.divider : "#292929"
    property color dangerColor: root.theme ? root.theme.colors.danger : "#f38ba8"
    property color dotColor: root.theme ? root.theme.colors.dot : "#5e5e5e"
    property color fieldColor: root.theme ? root.theme.colors.field : "#181818"
    property color accentColor: root.theme ? root.theme.colors.accent : "#ffffff"
    property color surfaceColor: root.theme ? root.theme.surface : "#141414"
    property color strongColor: root.theme ? root.theme.surfaceStrong : "#333333"

    function stampText(notification) {
        if (!notification)
            return ""

        // Lectura de stampTick: mantiene el binding dependiente
        // de este timer para que la marca no quede congelada.
        const _tick = root.stampTick

        const t = notification.timestamp

        if (!t)
            return ""

        const mins = Math.floor((Date.now() - t) / 60000)
        if (mins < 1)
            return "ahora"
        if (mins < 60)
            return mins + "m"

        const hours = Math.floor(mins / 60)
        if (hours < 24)
            return hours + "h"

        return Math.floor(hours / 24) + "d"
    }

    Timer {
        interval: 30000
        repeat: true
        running: true

        onTriggered: root.stampTick = Date.now()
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

        // ── Header con No molestar y vaciar ──
        Item {
            width: parent.width
            height: 26

            Text {
                anchors.centerIn: parent
                text: "AVISOS"
                color: root.textColor
                font.pixelSize: 13
                font.letterSpacing: 2
                font.weight: Font.DemiBold
            }

            Rectangle {
                readonly property bool dndOn: !!(service && service.doNotDisturb)

                width: 56
                height: 26
                radius: 8
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                }
                color: dndMouse.containsMouse ? root.strongColor : root.hoverColor
                border.width: dndOn ? 1 : 0
                border.color: root.dangerColor

                Text {
                    anchors.centerIn: parent
                    text: "DND"
                    color: parent.dndOn ? root.dangerColor : root.textColor
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
                MouseArea {
                    id: dndMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    Accessible.name: "Alternar No molestar"
                    Accessible.role: Accessible.Button
                    onClicked: if (service)
                                   service.doNotDisturb = !service.doNotDisturb
                }
            }

            Rectangle {
                id: clearButton

                width: 64
                height: 26
                radius: 8

                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }

                color: clearMouse.containsMouse
                       ? root.strongColor
                       : root.hoverColor

                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }
                }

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
                    Accessible.name: "Vaciar todas las notificaciones"
                    Accessible.role: Accessible.Button

                    onClicked: {
                        if (!service)
                            return
                        service.clear()
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: root.trackColor
        }

        // ── Lista: crece con su contenido hasta un máximo ──
        Item {
            width: parent.width
            height: root.list.length === 0
                    ? 96 : Math.max(72, Math.min(296, notifList.contentHeight))

            ListView {
                id: notifList

                anchors.fill: parent

                model: ScriptModel {
                    values: root.list
                    objectProp: "key"
                }
                spacing: 8
                clip: true
                interactive: true
                boundsBehavior: Flickable.StopAtBounds

                visible: root.list.length > 0

                delegate: Rectangle {
                    id: notifRow

                    required property var modelData
                    readonly property var entry:
                        root.entriesByKey[modelData.key] || modelData
                    readonly property bool hasControls: !!notifRow.entry.active
                        && ((notifRow.entry.actions || []).length > 0
                            || !!notifRow.entry.hasInlineReply)
                    readonly property bool critical: notifRow.entry.urgency
                        === NotificationUrgency.Critical

                    width: notifList.width
                    height: hasControls ? 102 : 72
                    radius: 12
                    color: root.surfaceColor
                    border.width: critical ? 1 : 0
                    border.color: root.dangerColor

                    // ── Dot de urgencia ──
                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4

                        anchors {
                            left: parent.left
                            leftMargin: 12
                            top: parent.top
                            topMargin: 14
                        }

                        color: notifRow.critical
                               ? root.dangerColor
                               : notifRow.entry.read !== false
                                 ? root.dotColor : root.accentColor
                    }

                    // ── App + hora ──
                    Text {
                        text: notifRow.entry.appName || "—"
                        color: root.mutedColor
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        textFormat: Text.PlainText
                        elide: Text.ElideRight

                        anchors {
                            left: parent.left
                            leftMargin: 28
                            right: stampLabel.left
                            rightMargin: 8
                            top: parent.top
                            topMargin: 10
                        }
                    }

                    Text {
                        id: stampLabel
                        text: root.stampText(notifRow.entry)
                        color: root.mutedColor
                        font.pixelSize: 11

                        anchors {
                            right: parent.right
                            rightMargin: 38
                            top: parent.top
                            topMargin: 10
                        }
                    }

                    // ── Título ──
                    Text {
                        text: notifRow.entry.summary
                              || notifRow.entry.body
                              || "—"
                        color: root.textColor
                        font.pixelSize: 14
                        font.weight: Font.DemiBold

                        textFormat: Text.PlainText
                        elide: Text.ElideRight

                        width: parent.width - (notifImage.visible ? 112 : 66)
                        anchors {
                            left: parent.left
                            leftMargin: 28
                            top: parent.top
                            topMargin: 27
                        }
                    }

                    // ── Cuerpo ──
                    Text {
                        text: notifRow.entry.body || ""
                        color: root.mutedColor
                        font.pixelSize: 12

                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        maximumLineCount: 1

                        width: parent.width - (notifImage.visible ? 112 : 66)
                        anchors {
                            left: parent.left
                            leftMargin: 28
                            top: parent.top
                            topMargin: 46
                        }
                    }

                    Image {
                        id: notifImage
                        anchors {
                            right: parent.right
                            top: parent.top
                            rightMargin: 38
                            topMargin: 27
                        }
                        width: 34
                        height: 34
                        fillMode: Image.PreserveAspectCrop
                        source: notifRow.entry.image || ""
                        visible: source.toString().length > 0
                                 && status !== Image.Error
                    }

                    Row {
                        visible: notifRow.hasControls
                        anchors {
                            left: parent.left
                            leftMargin: 28
                            bottom: parent.bottom
                            bottomMargin: 8
                        }
                        spacing: 6
                        Repeater {
                            model: notifRow.entry.active ? notifRow.entry.actions : []
                            delegate: Rectangle {
                                required property var modelData
                                width: actionLabel.implicitWidth + 18
                                height: 24
                                radius: 7
                                color: actionMouse.containsMouse ? root.strongColor : root.hoverColor
                                Text {
                                    id: actionLabel
                                    anchors.centerIn: parent
                                    text: modelData.text || "Abrir"
                                    color: root.textColor
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    textFormat: Text.PlainText
                                }
                                MouseArea {
                                    id: actionMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: modelData.invoke()
                                }
                            }
                        }
                        TextInput {
                            id: replyInput
                            visible: notifRow.entry.active && notifRow.entry.hasInlineReply
                            width: visible ? 150 : 0
                            height: 24
                            leftPadding: 8
                            rightPadding: 8
                            color: root.textColor
                            font.pixelSize: 12
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            selectByMouse: true
                            property string placeholderText: notifRow.entry.replyPlaceholder || "Responder…"

                            function send() {
                                if (!text.length)
                                    return
                                notifRow.entry.notification.sendInlineReply(text)
                                text = ""
                                root.keyboardFocusReleased()
                            }

                            FieldBackground {
                                fill: root.fieldColor
                                line: root.trackColor
                                focusLine: root.theme ? root.theme.activeLine : root.accentColor
                            }

                            TapHandler {
                                onTapped: {
                                    root.keyboardFocusRequested()
                                    Qt.callLater(() => replyInput.forceActiveFocus())
                                }
                            }
                            Keys.onReturnPressed: send()
                            Keys.onEnterPressed: send()
                            Keys.onEscapePressed: root.keyboardFocusReleased()
                            // La lista puede recrear la fila mientras se escribe.
                            Component.onDestruction: {
                                if (activeFocus)
                                    root.keyboardFocusReleased()
                            }

                            Text {
                                anchors.fill: parent
                                leftPadding: 8
                                rightPadding: 8
                                verticalAlignment: Text.AlignVCenter
                                text: replyInput.placeholderText
                                color: root.mutedColor
                                font: replyInput.font
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                visible: !replyInput.text && !replyInput.activeFocus
                            }
                        }
                        Rectangle {
                            visible: notifRow.entry.active && notifRow.entry.hasInlineReply
                            width: visible ? 58 : 0
                            height: 24
                            radius: 7
                            color: sendMouse.containsMouse ? root.strongColor : root.hoverColor
                            Text {
                                anchors.centerIn: parent
                                text: "ENVIAR"
                                color: root.textColor
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                            MouseArea {
                                id: sendMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: replyInput.send()
                            }
                        }
                    }

                    // ── Cerrar ──
                    Rectangle {
                        width: 24
                        height: 24
                        radius: 12

                        anchors {
                            right: parent.right
                            rightMargin: 8
                            top: parent.top
                            topMargin: 6
                        }

                        color: notifClose.containsMouse
                               ? root.strongColor
                               : "transparent"

                        Behavior on color {
                            ColorAnimation {
                                duration: 120
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: notifClose.containsMouse
                                   ? root.textColor
                                   : root.mutedColor
                            font.pixelSize: 11

                            Behavior on color {
                                ColorAnimation {
                                    duration: 120
                                }
                            }
                        }

                        MouseArea {
                            id: notifClose

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.name:
                                "Cerrar aviso de "
                                + (notifRow.entry.appName || "aplicación")
                            Accessible.role: Accessible.Button

                            onClicked: service.remove(notifRow.entry.key)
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

                    const minY = notifList.originY
                    const maxY = Math.max(minY,
                        notifList.originY
                        + notifList.contentHeight
                        - notifList.height)

                    notifList.contentY = Math.max(minY,
                        Math.min(maxY, notifList.contentY - delta))

                    wheel.accepted = true
                }
            }

            Text {
                anchors.centerIn: parent
                text: "Sin avisos"
                color: root.mutedColor
                font.pixelSize: 13
                visible: root.list.length === 0
            }
        }
    }
}
