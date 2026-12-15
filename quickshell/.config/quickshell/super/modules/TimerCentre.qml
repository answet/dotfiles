import QtQuick

Item {
    id: root

    property var service: null
    property var theme: null
    property int activeTab: 0
    property var selectedDays: []
    property string editingAlarmId: ""
    property string formError: ""

    signal keyboardFocusRequested()
    signal keyboardFocusReleased()

    width: root.theme ? root.theme.metrics.moduleWidth : 306
    height: content.implicitHeight
            + (root.theme ? root.theme.metrics.moduleVerticalPadding : 24)
    property real preferredHeight: height

    readonly property color textColor: root.theme ? root.theme.colors.text : "#e6e6e6"
    readonly property color mutedColor: root.theme ? root.theme.secondaryText : "#ababab"
    readonly property color trackColor: root.theme ? root.theme.colors.divider : "#292929"
    readonly property color hoverColor: root.theme ? root.theme.surfaceHover : "#262626"
    readonly property color accentColor: root.theme ? root.theme.colors.accent : "#ffffff"
    readonly property color dangerColor: root.theme ? root.theme.colors.danger : "#f38ba8"
    readonly property color fieldColor: root.theme ? root.theme.colors.field : "#181818"
    readonly property color surfaceColor: root.theme ? root.theme.surface : "#141414"
    readonly property color strongColor: root.theme ? root.theme.surfaceStrong : "#333333"
    readonly property color activeColor: root.theme ? root.theme.surfaceActive : "#303030"
    readonly property color activeLineColor: root.theme ? root.theme.activeLine : "#8c8c8c"
    readonly property var weekdayNames: ["D", "L", "M", "X", "J", "V", "S"]

    function formatTime(milliseconds, precise) {
        const total = Math.max(0, Math.floor(milliseconds))
        const centiseconds = Math.floor((total % 1000) / 10)
        const seconds = Math.floor(total / 1000) % 60
        const minutes = Math.floor(total / 60000) % 60
        const hours = Math.floor(total / 3600000)
        const base = hours > 0
            ? String(hours).padStart(2, "0") + ":"
                + String(minutes).padStart(2, "0")
            : String(Math.floor(total / 60000)).padStart(2, "0")
        return base + ":" + String(seconds).padStart(2, "0")
            + (precise ? "." + String(centiseconds).padStart(2, "0") : "")
    }

    function createTimer() {
        const min = Number(timerMinutes.text)
        const sec = Number(timerSeconds.text)
        if (!Number.isInteger(min) || min < 0 || !Number.isInteger(sec)
            || sec < 0 || sec > 59 || min * 60 + sec <= 0) {
            formError = "Usá minutos y segundos válidos"
            return
        }
        formError = ""
        service.addTimer(timerLabel.text.trim(), min, sec)
        timerLabel.text = ""
        timerMinutes.text = ""
        timerSeconds.text = ""
        releaseTextFocus()
    }

    function loadPomodoroDrafts() {
        if (!service)
            return
        pomodoroWorkField.text = String(service.pomodoroWorkMinutes)
        pomodoroShortField.text = String(service.pomodoroShortBreakMinutes)
        pomodoroLongField.text = String(service.pomodoroLongBreakMinutes)
        pomodoroEveryField.text = String(service.pomodoroLongBreakEvery)
    }

    function savePomodoroDrafts() {
        if (!service)
            return
        const values = [Number(pomodoroWorkField.text),
                        Number(pomodoroShortField.text),
                        Number(pomodoroLongField.text),
                        Number(pomodoroEveryField.text)]
        if (!values.every(value => Number.isInteger(value)
            && value > 0 && value <= 9999)) {
            formError = "Usá valores enteros entre 1 y 9999"
            return
        }
        if (!service.configurePomodoro(values[0], values[1], values[2], values[3])) {
            formError = "Reiniciá la sesión para cambiar el ciclo"
            return
        }
        formError = ""
        loadPomodoroDrafts()
        releaseTextFocus()
    }

    function pomodoroPhaseName() {
        if (!service)
            return "TRABAJO"
        if (service.pomodoroPhase === "shortBreak")
            return "DESCANSO CORTO"
        if (service.pomodoroPhase === "longBreak")
            return "DESCANSO LARGO"
        return "TRABAJO"
    }

    Component.onCompleted: loadPomodoroDrafts()

    onActiveTabChanged: {
        formError = ""
        if (activeTab === 3)
            loadPomodoroDrafts()
    }

    function toggleDay(day) {
        let days = selectedDays.slice()
        days = days.indexOf(day) >= 0
            ? days.filter(value => value !== day)
            : days.concat([day])
        selectedDays = days.sort((a, b) => a - b)
    }

    function saveAlarm() {
        const hour = Number(alarmHour.text)
        const minute = Number(alarmMinute.text)
        if (!alarmHour.text.length || !alarmMinute.text.length
            || !Number.isInteger(hour) || hour < 0 || hour > 23
            || !Number.isInteger(minute) || minute < 0 || minute > 59) {
            formError = "Ingresá una hora entre 00:00 y 23:59"
            return
        }
        formError = ""
        if (editingAlarmId)
            service.updateAlarm(editingAlarmId, alarmLabel.text.trim(),
                                hour, minute, selectedDays)
        else
            service.addAlarm(alarmLabel.text.trim(), hour, minute, selectedDays)
        clearAlarmForm()
        releaseTextFocus()
    }

    function editAlarm(alarm) {
        editingAlarmId = alarm.id
        alarmLabel.text = alarm.label
        alarmHour.text = String(alarm.hour).padStart(2, "0")
        alarmMinute.text = String(alarm.minute).padStart(2, "0")
        selectedDays = alarm.days.slice()
        formError = ""
    }

    function clearAlarmForm() {
        editingAlarmId = ""
        alarmLabel.text = ""
        alarmHour.text = ""
        alarmMinute.text = ""
        selectedDays = []
        formError = ""
    }

    function focusField(field) {
        keyboardFocusRequested()
        Qt.callLater(() => field.forceActiveFocus())
    }

    function releaseTextFocus() {
        keyboardFocusReleased()
        root.forceActiveFocus()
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
                text: "RELOJ"
                color: root.textColor
                font.pixelSize: 13
                font.letterSpacing: 2
                font.weight: Font.DemiBold
            }
        }

        // Selector de pestañas: un único bloque con la activa resaltada.
        Rectangle {
            width: parent.width
            height: 34
            radius: 10
            color: root.surfaceColor

            Row {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 2
                Repeater {
                    model: ["TEMPORIZADOR", "CRONÓMETRO", "ALARMAS", "POMODORO"]
                    delegate: Rectangle {
                        required property int index
                        required property string modelData
                        readonly property bool active: root.activeTab === index
                        // Proporcional al largo de cada etiqueta.
                        width: (parent.width - 6) * [0.3, 0.27, 0.205, 0.225][index]
                        height: parent.height
                        radius: 8
                        color: active ? root.activeColor
                             : tabMouse.containsMouse ? root.hoverColor : "transparent"
                        border.width: active ? 1 : 0
                        border.color: root.activeLineColor
                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            color: parent.active ? root.textColor : root.mutedColor
                            font.pixelSize: 11
                            font.weight: parent.active ? Font.DemiBold : Font.Medium
                        }
                        MouseArea {
                            id: tabMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.name: modelData
                            Accessible.role: Accessible.PageTab
                            onClicked: {
                                root.activeTab = index
                                root.formError = ""
                                root.releaseTextFocus()
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: page
            width: parent.width
            height: root.activeTab === 0 ? timerPane.implicitHeight
                   : root.activeTab === 1 ? stopwatchPane.implicitHeight
                   : root.activeTab === 2 ? alarmPane.implicitHeight
                   : pomodoroPane.implicitHeight
            implicitHeight: height

            Column {
                id: timerPane
                width: parent.width
                spacing: 8
                visible: root.activeTab === 0

                Row {
                    width: parent.width
                    height: 36
                    spacing: 6
                    TextInput {
                        id: timerLabel
                        width: parent.width - 54 - 8 - 54 - 96 - 24
                        height: 36
                        leftPadding: 10
                        rightPadding: 10
                        color: root.textColor
                        font.pixelSize: 13
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        Text {
                            anchors.fill: parent
                            leftPadding: 10
                            verticalAlignment: Text.AlignVCenter
                            text: "Nombre"
                            color: root.mutedColor
                            font: timerLabel.font
                            visible: !timerLabel.text && !timerLabel.activeFocus
                        }
                        FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                        TapHandler { onTapped: root.focusField(timerLabel) }
                        KeyNavigation.tab: timerMinutes
                        Keys.onReturnPressed: root.createTimer()
                        Keys.onEnterPressed: root.createTimer()
                        Keys.onEscapePressed: root.releaseTextFocus()
                    }
                    TextInput {
                        id: timerMinutes
                        width: 54
                        height: 36
                        color: root.textColor
                        font.pixelSize: 14
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        validator: IntValidator { bottom: 0; top: 9999 }
                        Text { anchors.fill: parent; text: "min"; color: root.mutedColor; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; visible: !timerMinutes.text && !timerMinutes.activeFocus }
                        FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                        TapHandler { onTapped: root.focusField(timerMinutes) }
                        KeyNavigation.tab: timerSeconds
                        Keys.onReturnPressed: root.createTimer()
                        Keys.onEnterPressed: root.createTimer()
                        Keys.onEscapePressed: root.releaseTextFocus()
                    }
                    Text { width: 8; height: 36; text: ":"; color: root.mutedColor; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font.pixelSize: 14 }
                    TextInput {
                        id: timerSeconds
                        width: 54
                        height: 36
                        color: root.textColor
                        font.pixelSize: 14
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        validator: IntValidator { bottom: 0; top: 59 }
                        Text { anchors.fill: parent; text: "seg"; color: root.mutedColor; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; visible: !timerSeconds.text && !timerSeconds.activeFocus }
                        FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                        TapHandler { onTapped: root.focusField(timerSeconds) }
                        KeyNavigation.tab: timerLabel
                        Keys.onReturnPressed: root.createTimer()
                        Keys.onEnterPressed: root.createTimer()
                        Keys.onEscapePressed: root.releaseTextFocus()
                    }
                    ToolButton {
                        width: 96
                        height: 36
                        label: "INICIAR"
                        highlighted: true
                        onClicked: root.createTimer()
                    }
                }

                Text {
                    width: parent.width
                    height: root.formError ? 16 : 0
                    visible: root.formError.length > 0
                    text: root.formError
                    color: root.dangerColor
                    font.pixelSize: 11
                }

                ListView {
                    width: parent.width
                    height: Math.min(3, service ? service.timers.length : 0) * 42
                    clip: true
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    model: service ? service.timers.slice().reverse() : []
                    visible: model.length > 0
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        height: 40
                        radius: 9
                        color: root.surfaceColor
                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            spacing: 6
                            Text {
                                width: parent.width - 92 - 66 - 30 - 18
                                height: parent.height
                                text: modelData.label
                                color: root.textColor
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }
                            Text {
                                width: 92
                                height: parent.height
                                text: modelData.completed ? "FINALIZADO"
                                    : root.formatTime(service.remainingMs(modelData), false)
                                color: modelData.completed ? root.accentColor : root.textColor
                                font.pixelSize: modelData.completed ? 11 : 14
                                font.family: modelData.completed ? "sans-serif" : "monospace"
                                horizontalAlignment: Text.AlignRight
                                verticalAlignment: Text.AlignVCenter
                            }
                            Item {
                                width: 66
                                height: parent.height
                                ToolButton {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: 28
                                    label: modelData.running ? "PAUSA" : "SEGUIR"
                                    onClicked: modelData.running
                                        ? service.pauseTimer(modelData.id)
                                        : service.startTimer(modelData.id)
                                    visible: !modelData.completed
                                }
                            }
                            ToolButton {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 30
                                height: 28
                                label: "×"
                                onClicked: service.removeTimer(modelData.id)
                            }
                        }
                    }
                }
                Text {
                    width: parent.width
                    height: 40
                    visible: !service || service.timers.length === 0
                    text: "Sin temporizadores"
                    color: root.mutedColor
                    font.pixelSize: 12
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            Column {
                id: stopwatchPane
                width: parent.width
                spacing: 8
                visible: root.activeTab === 1
                Text {
                    width: parent.width
                    height: 62
                    text: root.formatTime(service ? service.stopwatchElapsed : 0, true)
                    color: root.textColor
                    font.pixelSize: 42
                    font.family: "monospace"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                Row {
                    id: stopwatchActions
                    width: parent.width
                    height: 34
                    spacing: 6
                    readonly property int buttonCount: service && service.stopwatchRunning ? 3 : 2
                    readonly property real buttonWidth:
                        (width - spacing * (buttonCount - 1)) / buttonCount
                    ToolButton {
                        width: stopwatchActions.buttonWidth
                        height: 34
                        label: service && service.stopwatchRunning ? "PAUSAR" : "INICIAR"
                        highlighted: true
                        onClicked: {
                            if (!service) return
                            if (service.stopwatchRunning) service.pauseStopwatch()
                            else service.startStopwatch()
                        }
                    }
                    ToolButton {
                        width: stopwatchActions.buttonWidth
                        height: 34
                        label: "VUELTA"
                        onClicked: if (service) service.addLap()
                        visible: !!(service && service.stopwatchRunning)
                    }
                    ToolButton {
                        width: stopwatchActions.buttonWidth
                        height: 34
                        label: "REINICIAR"
                        onClicked: if (service) service.resetStopwatch()
                    }
                }
                ListView {
                    width: parent.width
                    height: Math.min(3, service ? service.laps.length : 0) * 26
                    model: service ? service.laps : []
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: Row {
                        required property var modelData
                        width: ListView.view.width
                        height: 26
                        Text {
                            width: 110
                            height: parent.height
                            text: "Vuelta " + modelData.number
                            color: root.mutedColor
                            font.pixelSize: 12
                            verticalAlignment: Text.AlignVCenter
                        }
                        Text {
                            width: (parent.width - 110) / 2
                            height: parent.height
                            text: root.formatTime(modelData.split, true)
                            color: root.textColor
                            font.pixelSize: 12
                            font.family: "monospace"
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                        }
                        Text {
                            width: (parent.width - 110) / 2
                            height: parent.height
                            text: root.formatTime(modelData.total, true)
                            color: root.mutedColor
                            font.pixelSize: 12
                            font.family: "monospace"
                            horizontalAlignment: Text.AlignRight
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }

            Column {
                id: alarmPane
                width: parent.width
                spacing: 8
                visible: root.activeTab === 2

                Row {
                    width: parent.width
                    height: 36
                    spacing: 6
                    TextInput {
                        id: alarmLabel
                        width: parent.width - 50 - 8 - 50 - 96 - 24
                        height: 36
                        leftPadding: 10
                        rightPadding: 10
                        color: root.textColor
                        font.pixelSize: 13
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        Text { anchors.fill: parent; leftPadding: 10; text: "Nombre"; color: root.mutedColor; font: alarmLabel.font; verticalAlignment: Text.AlignVCenter; visible: !alarmLabel.text && !alarmLabel.activeFocus }
                        FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                        TapHandler { onTapped: root.focusField(alarmLabel) }
                        KeyNavigation.tab: alarmHour
                        Keys.onReturnPressed: root.saveAlarm()
                        Keys.onEnterPressed: root.saveAlarm()
                        Keys.onEscapePressed: root.releaseTextFocus()
                    }
                    TextInput {
                        id: alarmHour
                        width: 50
                        height: 36
                        color: root.textColor
                        font.pixelSize: 14
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        validator: IntValidator { bottom: 0; top: 23 }
                        Text { anchors.fill: parent; text: "hh"; color: root.mutedColor; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; visible: !alarmHour.text && !alarmHour.activeFocus }
                        FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                        TapHandler { onTapped: root.focusField(alarmHour) }
                        KeyNavigation.tab: alarmMinute
                        Keys.onReturnPressed: root.saveAlarm()
                        Keys.onEnterPressed: root.saveAlarm()
                        Keys.onEscapePressed: root.releaseTextFocus()
                    }
                    Text { width: 8; height: 36; text: ":"; color: root.mutedColor; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font.pixelSize: 14 }
                    TextInput {
                        id: alarmMinute
                        width: 50
                        height: 36
                        color: root.textColor
                        font.pixelSize: 14
                        horizontalAlignment: TextInput.AlignHCenter
                        verticalAlignment: TextInput.AlignVCenter
                        validator: IntValidator { bottom: 0; top: 59 }
                        Text { anchors.fill: parent; text: "mm"; color: root.mutedColor; font.pixelSize: 12; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; visible: !alarmMinute.text && !alarmMinute.activeFocus }
                        FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                        TapHandler { onTapped: root.focusField(alarmMinute) }
                        KeyNavigation.tab: alarmLabel
                        Keys.onReturnPressed: root.saveAlarm()
                        Keys.onEnterPressed: root.saveAlarm()
                        Keys.onEscapePressed: root.releaseTextFocus()
                    }
                    ToolButton {
                        width: 96
                        height: 36
                        label: root.editingAlarmId ? "GUARDAR" : "AÑADIR"
                        highlighted: true
                        onClicked: root.saveAlarm()
                    }
                }

                Row {
                    width: parent.width
                    height: 30
                    spacing: 4
                    Repeater {
                        model: root.weekdayNames
                        delegate: Rectangle {
                            required property int index
                            required property string modelData
                            readonly property bool chosen: root.selectedDays.indexOf(index) >= 0
                            width: (parent.width - 24) / 7
                            height: 30
                            radius: 8
                            color: chosen ? root.activeColor
                                 : dayMouse.containsMouse ? root.hoverColor : root.surfaceColor
                            border.width: chosen ? 1 : 0
                            border.color: root.activeLineColor
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                color: parent.chosen ? root.textColor : root.mutedColor
                                font.pixelSize: 12
                                font.weight: parent.chosen ? Font.DemiBold : Font.Medium
                            }
                            MouseArea {
                                id: dayMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.releaseTextFocus()
                                    root.toggleDay(index)
                                }
                            }
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 16
                    Text {
                        width: parent.width - cancelEdit.width
                        text: root.formError || (root.selectedDays.length
                            ? "Repetir cada semana" : "Una vez, a la próxima hora")
                        color: root.formError ? root.dangerColor : root.mutedColor
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                    Text {
                        id: cancelEdit
                        width: root.editingAlarmId ? 70 : 0
                        visible: root.editingAlarmId.length > 0
                        text: "CANCELAR"
                        color: root.textColor
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        horizontalAlignment: Text.AlignRight
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.releaseTextFocus()
                                root.clearAlarmForm()
                            }
                        }
                    }
                }

                ListView {
                    width: parent.width
                    height: Math.min(2, service ? service.alarms.length : 0) * 42
                    clip: true
                    spacing: 2
                    boundsBehavior: Flickable.StopAtBounds
                    model: service ? service.alarms.slice().reverse() : []
                    visible: model.length > 0
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool armed: modelData.enabled && !modelData.completed
                        width: ListView.view.width
                        height: 40
                        radius: 9
                        color: root.surfaceColor
                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 6
                            spacing: 6
                            Text {
                                width: 54
                                height: parent.height
                                text: String(modelData.hour).padStart(2, "0") + ":"
                                    + String(modelData.minute).padStart(2, "0")
                                color: modelData.enabled ? root.textColor : root.mutedColor
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                                verticalAlignment: Text.AlignVCenter
                            }
                            Text {
                                width: parent.width - 54 - 92 - 48 - 30 - 24
                                height: parent.height
                                text: modelData.label
                                color: modelData.enabled ? root.textColor : root.mutedColor
                                font.pixelSize: 13
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.editAlarm(modelData)
                                        root.focusField(alarmHour)
                                    }
                                }
                            }
                            Text {
                                width: 92
                                height: parent.height
                                text: modelData.completed ? "LISTA"
                                    : modelData.days.length
                                      ? modelData.days.map(day => root.weekdayNames[day]).join(" ")
                                      : "Una vez"
                                color: root.mutedColor
                                font.pixelSize: 11
                                horizontalAlignment: Text.AlignRight
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }
                            ToolButton {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 48
                                height: 28
                                label: parent.parent.armed ? "ON" : "OFF"
                                highlighted: parent.parent.armed
                                onClicked: service.toggleAlarm(modelData.id)
                            }
                            ToolButton {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 30
                                height: 28
                                label: "×"
                                onClicked: service.deleteAlarm(modelData.id)
                            }
                        }
                    }
                }
                Text {
                    width: parent.width
                    height: 32
                    visible: !service || service.alarms.length === 0
                    text: "Sin alarmas"
                    color: root.mutedColor
                    font.pixelSize: 12
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Column {
                id: pomodoroPane
                width: parent.width
                spacing: 6
                visible: root.activeTab === 3

                Text {
                    width: parent.width
                    height: 16
                    text: !service ? "POMODORO"
                        : service.pomodoroState === "waiting"
                          ? "FASE COMPLETADA · " + root.pomodoroPhaseName()
                          : root.pomodoroPhaseName()
                    color: service && service.pomodoroState === "waiting"
                           ? root.accentColor : root.mutedColor
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                Text {
                    width: parent.width
                    height: 54
                    text: root.formatTime(service
                        ? (service.pomodoroState === "idle"
                           ? service.pomodoroWorkMinutes * 60000
                           : service.pomodoroRemainingMs) : 25 * 60000, false)
                    color: root.textColor
                    font.pixelSize: 42
                    font.family: "monospace"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                Text {
                    width: parent.width
                    height: 16
                    text: service
                        ? "Bloques: " + service.pomodoroCompletedWork
                          + " · descanso largo cada "
                          + service.pomodoroLongBreakEvery
                        : "Bloques: 0"
                    color: root.mutedColor
                    font.pixelSize: 11
                    horizontalAlignment: Text.AlignHCenter
                }

                Row {
                    width: parent.width
                    height: 34
                    spacing: 6
                    ToolButton {
                        width: parent.width - 126
                        height: 34
                        highlighted: true
                        label: !service || service.pomodoroState === "idle"
                            ? "INICIAR"
                            : service.pomodoroState === "running" ? "PAUSAR"
                            : service.pomodoroState === "paused" ? "SEGUIR"
                            : "SIGUIENTE"
                        onClicked: {
                            if (!service) return
                            if (service.pomodoroState === "idle")
                                service.startPomodoro()
                            else if (service.pomodoroState === "running")
                                service.pausePomodoro()
                            else if (service.pomodoroState === "paused")
                                service.resumePomodoro()
                            else
                                service.nextPomodoroPhase()
                        }
                    }
                    ToolButton {
                        width: 120
                        height: 34
                        label: "REINICIAR"
                        onClicked: if (service) service.resetPomodoro()
                    }
                }

                // Ajustes del ciclo, agrupados para separarlos de los controles.
                Rectangle {
                    width: parent.width
                    height: 80
                    radius: 10
                    color: root.surfaceColor

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 20
                        spacing: 4

                        Row {
                            width: parent.width
                            height: 30
                            spacing: 8
                            Text {
                                width: 72
                                height: parent.height
                                text: "TRABAJO"
                                color: root.mutedColor
                                font.pixelSize: 11
                                verticalAlignment: Text.AlignVCenter
                            }
                            TextInput {
                                id: pomodoroWorkField
                                width: 54
                                height: 30
                                enabled: service && service.pomodoroState === "idle"
                                text: service ? String(service.pomodoroWorkMinutes) : "25"
                                color: root.textColor
                                font.pixelSize: 13
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                validator: IntValidator { bottom: 1; top: 9999 }
                                FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                                TapHandler { onTapped: root.focusField(pomodoroWorkField) }
                                KeyNavigation.tab: pomodoroShortField
                                Keys.onReturnPressed: root.savePomodoroDrafts()
                                Keys.onEnterPressed: root.savePomodoroDrafts()
                                Keys.onEscapePressed: root.releaseTextFocus()
                            }
                            Text {
                                width: 56
                                height: parent.height
                                text: "CORTO"
                                color: root.mutedColor
                                font.pixelSize: 11
                                horizontalAlignment: Text.AlignRight
                                verticalAlignment: Text.AlignVCenter
                            }
                            TextInput {
                                id: pomodoroShortField
                                width: 54
                                height: 30
                                enabled: service && service.pomodoroState === "idle"
                                text: service ? String(service.pomodoroShortBreakMinutes) : "5"
                                color: root.textColor
                                font.pixelSize: 13
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                validator: IntValidator { bottom: 1; top: 9999 }
                                FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                                TapHandler { onTapped: root.focusField(pomodoroShortField) }
                                KeyNavigation.tab: pomodoroLongField
                                Keys.onReturnPressed: root.savePomodoroDrafts()
                                Keys.onEnterPressed: root.savePomodoroDrafts()
                                Keys.onEscapePressed: root.releaseTextFocus()
                            }
                            Text {
                                height: parent.height
                                text: "min"
                                color: root.mutedColor
                                font.pixelSize: 11
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        Row {
                            width: parent.width
                            height: 30
                            spacing: 8
                            Text {
                                width: 72
                                height: parent.height
                                text: "LARGO"
                                color: root.mutedColor
                                font.pixelSize: 11
                                verticalAlignment: Text.AlignVCenter
                            }
                            TextInput {
                                id: pomodoroLongField
                                width: 54
                                height: 30
                                enabled: service && service.pomodoroState === "idle"
                                text: service ? String(service.pomodoroLongBreakMinutes) : "15"
                                color: root.textColor
                                font.pixelSize: 13
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                validator: IntValidator { bottom: 1; top: 9999 }
                                FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                                TapHandler { onTapped: root.focusField(pomodoroLongField) }
                                KeyNavigation.tab: pomodoroEveryField
                                Keys.onReturnPressed: root.savePomodoroDrafts()
                                Keys.onEnterPressed: root.savePomodoroDrafts()
                                Keys.onEscapePressed: root.releaseTextFocus()
                            }
                            Text {
                                width: 56
                                height: parent.height
                                text: "CADA"
                                color: root.mutedColor
                                font.pixelSize: 11
                                horizontalAlignment: Text.AlignRight
                                verticalAlignment: Text.AlignVCenter
                            }
                            TextInput {
                                id: pomodoroEveryField
                                width: 54
                                height: 30
                                enabled: service && service.pomodoroState === "idle"
                                text: service ? String(service.pomodoroLongBreakEvery) : "4"
                                color: root.textColor
                                font.pixelSize: 13
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                validator: IntValidator { bottom: 1; top: 9999 }
                                FieldBackground { fill: root.fieldColor; line: root.trackColor; focusLine: root.activeLineColor }
                                TapHandler { onTapped: root.focusField(pomodoroEveryField) }
                                KeyNavigation.tab: pomodoroWorkField
                                Keys.onReturnPressed: root.savePomodoroDrafts()
                                Keys.onEnterPressed: root.savePomodoroDrafts()
                                Keys.onEscapePressed: root.releaseTextFocus()
                            }
                            Text {
                                height: parent.height
                                text: "bloques"
                                color: root.mutedColor
                                font.pixelSize: 11
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }

                Text {
                    width: parent.width
                    height: root.formError ? 16 : 0
                    visible: root.activeTab === 3 && root.formError.length > 0
                    text: root.formError
                    color: root.dangerColor
                    font.pixelSize: 11
                }

                ToolButton {
                    width: parent.width
                    height: 30
                    label: "GUARDAR CICLO"
                    visible: !!(service && service.pomodoroState === "idle")
                    onClicked: root.savePomodoroDrafts()
                }
            }
        }
    }

    component ToolButton: Rectangle {
        id: button
        property string label: ""
        property bool highlighted: false
        signal clicked()
        height: 28
        radius: 8
        color: buttonMouse.containsMouse ? root.strongColor
             : highlighted ? root.activeColor : root.hoverColor
        border.width: highlighted ? 1 : 0
        border.color: root.activeLineColor
        Behavior on color { ColorAnimation { duration: 100 } }
        Text {
            anchors.centerIn: parent
            text: button.label
            color: root.textColor
            font.pixelSize: button.label.length === 1 ? 16 : 11
            font.weight: button.highlighted ? Font.DemiBold : Font.Medium
        }
        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.name: button.label === "×" ? "Eliminar" : button.label
            Accessible.role: Accessible.Button
            onClicked: {
                root.releaseTextFocus()
                button.clicked()
            }
        }
    }
}
