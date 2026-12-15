import QtQuick
import Quickshell

Item {
    id: root

    property var service: null
    property var timerService: null
    property var theme: null

    readonly property color dangerColor: theme ? theme.colors.danger : "#f38ba8"
    readonly property color hoverColor: theme ? theme.colors.hover : "#303030"

    width: 380
    height: column.implicitHeight

    Column {
        id: column
        width: parent.width
        spacing: 6

        Repeater {
            model: ScriptModel {
                values: root.service ? root.service.priorityPopups : []
                objectProp: "key"
            }

            delegate: Rectangle {
                id: card
                required property var modelData

                width: column.width
                height: leaving ? 0 : 94
                radius: 12
                color: root.theme
                       ? (root.theme.glassEnabled
                          ? root.theme.glassSurface : root.theme.colors.bg)
                       : "#202020"
                border.color: root.theme ? root.theme.colors.divider : "#444"
                opacity: entered && !leaving ? 1 : 0

                GlassSheen { theme: root.theme }

                property bool entered: false
                property bool leaving: false
                property string pendingAction: ""
                property int pendingSnoozeMinutes: 0

                transform: Translate {
                    y: card.entered && !card.leaving ? 0 : -10
                    Behavior on y {
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on height {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.InCubic
                    }
                }

                Component.onCompleted: Qt.callLater(() => card.entered = true)

                Text {
                    anchors {
                        left: parent.left
                        leftMargin: 14
                        top: parent.top
                        topMargin: 10
                    }
                    text: card.modelData.appName || "Aviso"
                    color: root.theme ? root.theme.colors.muted : "#aaa"
                    font.pixelSize: 10
                    textFormat: Text.PlainText
                }

                Text {
                    anchors {
                        left: parent.left
                        leftMargin: 14
                        right: parent.right
                        rightMargin: 14
                        top: parent.top
                        topMargin: 27
                    }
                    text: card.modelData.summary || card.modelData.body || ""
                    color: root.theme ? root.theme.colors.text : "white"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }

                Text {
                    anchors {
                        left: parent.left
                        leftMargin: 14
                        right: parent.right
                        rightMargin: 14
                        top: parent.top
                        topMargin: 46
                    }
                    text: card.modelData.body || ""
                    color: root.theme ? root.theme.colors.muted : "#aaa"
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }

                Row {
                    anchors {
                        right: parent.right
                        rightMargin: 10
                        bottom: parent.bottom
                        bottomMargin: 7
                    }
                    spacing: 4

                    Repeater {
                        model: card.modelData.alertKind === "alarm"
                            ? ["DETENER", "5 min", "10 min", "15 min"]
                            : ["DESCARTAR"]
                        delegate: Rectangle {
                            required property int index
                            required property string modelData
                            width: modelData === "DETENER" ? 54
                                 : modelData === "DESCARTAR" ? 68 : 42
                            height: 20
                            radius: 5
                            color: alertAction.containsMouse
                                ? (index === 0
                                   ? Qt.rgba(root.dangerColor.r, root.dangerColor.g,
                                             root.dangerColor.b, 0.25)
                                   : root.hoverColor)
                                : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: index === 0 ? root.dangerColor
                                    : (root.theme ? root.theme.colors.text : "white")
                                font.pixelSize: 8
                            }
                            MouseArea {
                                id: alertAction
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const kind = card.modelData.alertKind
                                    if (kind === "timer")
                                        card.resolveAlertAfterExit("done", 0)
                                    else if (kind === "pomodoro" || kind === "notification")
                                        card.resolveAlertAfterExit("dismiss", 0)
                                    else if (index === 0)
                                        card.resolveAlertAfterExit("stop", 0)
                                    else
                                        card.resolveAlertAfterExit("snooze", index * 5)
                                }
                            }
                        }
                    }
                }

                function leave() {
                    if (leaving)
                        return
                    leaving = true
                    removeAfterExit.start()
                }

                function resolveAlertAfterExit(action, snoozeMinutes) {
                    pendingAction = action
                    pendingSnoozeMinutes = snoozeMinutes
                    leave()
                }

                Timer {
                    id: removeAfterExit
                    interval: 190
                    onTriggered: {
                        if (card.pendingAction && root.timerService
                            && card.modelData.alertKind !== "notification")
                            root.timerService.resolveAlert(
                                card.modelData.key,
                                card.pendingAction,
                                card.pendingSnoozeMinutes)
                        else
                            root.service.removePriorityAlert(card.modelData.key)
                    }
                }
            }
        }
    }
}
