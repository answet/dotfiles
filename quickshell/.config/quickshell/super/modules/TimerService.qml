import QtQml
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property var notificationService: null
    property var timers: []
    property bool stopwatchRunning: false
    property double stopwatchAccumulated: 0
    property double stopwatchStartedAt: 0
    property int lapCount: 0
    property var laps: []
    property var alarms: []
    property var alertRecords: []
    property int heartbeat: 0
    property double lastAlarmCheckAt: 0
    property bool clockStateLoaded: false
    property int pomodoroWorkMinutes: 25
    property int pomodoroShortBreakMinutes: 5
    property int pomodoroLongBreakMinutes: 15
    property int pomodoroLongBreakEvery: 4
    property string pomodoroPhase: "work"
    property string pomodoroState: "idle"
    property int pomodoroCompletedWork: 0
    property double pomodoroRemaining: 0
    property double pomodoroDeadline: 0

    readonly property string alarmSound:
        "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"
    readonly property string pomodoroSound:
        "/usr/share/sounds/freedesktop/stereo/complete.oga"

    // Suena mientras haya una alarma o temporizador sin atender.
    readonly property bool ringing: alertRecords.some(item =>
        item.kind === "alarm" || item.kind === "timer")

    // Estado que sobrevive a un reinicio de la barra. Las alarmas se
    // guardan aparte; los plazos son absolutos y siguen corriendo.
    readonly property var clockState: ({
        timers: timers,
        stopwatch: {
            running: stopwatchRunning,
            accumulated: stopwatchAccumulated,
            startedAt: stopwatchStartedAt,
            lapCount: lapCount,
            laps: laps
        },
        pomodoro: {
            workMinutes: pomodoroWorkMinutes,
            shortBreakMinutes: pomodoroShortBreakMinutes,
            longBreakMinutes: pomodoroLongBreakMinutes,
            longBreakEvery: pomodoroLongBreakEvery,
            phase: pomodoroPhase,
            state: pomodoroState,
            completedWork: pomodoroCompletedWork,
            remaining: pomodoroRemaining,
            deadline: pomodoroDeadline
        }
    })

    onClockStateChanged: {
        if (clockStateLoaded)
            clockSaveTimer.restart()
    }

    readonly property double stopwatchElapsed: {
        const _beat = heartbeat
        return stopwatchRunning
                ? stopwatchAccumulated + Date.now() - stopwatchStartedAt
                : stopwatchAccumulated
    }

    readonly property double pomodoroRemainingMs: {
        const _beat = heartbeat
        return pomodoroState === "running"
                ? Math.max(0, pomodoroDeadline - Date.now())
                : pomodoroRemaining
    }

    function remainingMs(timer) {
        const _beat = heartbeat
        if (timer.completed)
            return 0
        return timer.running
                ? Math.max(0, timer.deadline - Date.now())
                : timer.remaining
    }

    function startTimer(id) {
        timers = timers.map(timer => timer.id === id
            ? Object.assign({}, timer, {
                running: true,
                completed: false,
                deadline: Date.now() + timer.remaining
            }) : timer)
    }

    function pauseTimer(id) {
        timers = timers.map(timer => timer.id === id && timer.running
            ? Object.assign({}, timer, {
                running: false,
                remaining: Math.max(0, timer.deadline - Date.now())
            }) : timer)
    }

    function addTimer(label, minutes, seconds) {
        const duration = (minutes * 60 + seconds) * 1000
        if (!Number.isFinite(duration) || duration <= 0)
            return false
        const id = "timer-" + Date.now() + "-" + Math.floor(Math.random() * 100000)
        timers = timers.concat([{
            id: id,
            label: label || "Temporizador",
            remaining: duration,
            deadline: Date.now() + duration,
            running: true,
            completed: false
        }])
        return true
    }

    function removeTimer(id) {
        timers = timers.filter(timer => timer.id !== id)
        const records = alertRecords.filter(item => item.kind === "timer" && item.id === id)
        records.forEach(item => notificationService && notificationService.removePriorityAlert(item.key))
        alertRecords = alertRecords.filter(item => !(item.kind === "timer" && item.id === id))
    }

    function configurePomodoro(workMinutes, shortBreakMinutes,
                               longBreakMinutes, longBreakEvery) {
        const values = [workMinutes, shortBreakMinutes,
                        longBreakMinutes, longBreakEvery]
        if (pomodoroState !== "idle"
            || !values.every(value => Number.isInteger(value)
                && value > 0 && value <= 9999))
            return false
        pomodoroWorkMinutes = workMinutes
        pomodoroShortBreakMinutes = shortBreakMinutes
        pomodoroLongBreakMinutes = longBreakMinutes
        pomodoroLongBreakEvery = longBreakEvery
        return true
    }

    function pomodoroDuration(phase) {
        if (phase === "shortBreak")
            return pomodoroShortBreakMinutes * 60000
        if (phase === "longBreak")
            return pomodoroLongBreakMinutes * 60000
        return pomodoroWorkMinutes * 60000
    }

    function beginPomodoroPhase(phase) {
        pomodoroPhase = phase
        pomodoroRemaining = pomodoroDuration(phase)
        pomodoroDeadline = Date.now() + pomodoroRemaining
        pomodoroState = "running"
    }

    function startPomodoro() {
        if (pomodoroState !== "idle")
            return false
        pomodoroCompletedWork = 0
        beginPomodoroPhase("work")
        return true
    }

    function pausePomodoro() {
        if (pomodoroState !== "running")
            return false
        pomodoroRemaining = Math.max(0, pomodoroDeadline - Date.now())
        pomodoroState = "paused"
        return true
    }

    function resumePomodoro() {
        if (pomodoroState !== "paused")
            return false
        pomodoroDeadline = Date.now() + pomodoroRemaining
        pomodoroState = "running"
        return true
    }

    function clearPomodoroAlerts() {
        const alerts = alertRecords.filter(item => item.kind === "pomodoro")
        alerts.forEach(item => notificationService
            && notificationService.removePriorityAlert(item.key))
        alertRecords = alertRecords.filter(item => item.kind !== "pomodoro")
    }

    function nextPomodoroPhase() {
        if (pomodoroState !== "waiting")
            return false
        clearPomodoroAlerts()
        if (pomodoroPhase === "work") {
            const phase = pomodoroCompletedWork % pomodoroLongBreakEvery === 0
                ? "longBreak" : "shortBreak"
            beginPomodoroPhase(phase)
        } else {
            beginPomodoroPhase("work")
        }
        return true
    }

    function resetPomodoro() {
        clearPomodoroAlerts()
        pomodoroState = "idle"
        pomodoroPhase = "work"
        pomodoroCompletedWork = 0
        pomodoroRemaining = 0
        pomodoroDeadline = 0
    }

    function startStopwatch() {
        if (stopwatchRunning)
            return
        stopwatchStartedAt = Date.now()
        stopwatchRunning = true
    }

    function pauseStopwatch() {
        if (!stopwatchRunning)
            return
        stopwatchAccumulated += Date.now() - stopwatchStartedAt
        stopwatchRunning = false
    }

    function resetStopwatch() {
        stopwatchRunning = false
        stopwatchAccumulated = 0
        stopwatchStartedAt = 0
        lapCount = 0
        laps = []
    }

    function addLap() {
        if (!stopwatchRunning)
            return
        const lapTime = stopwatchElapsed
        const previous = laps.length ? laps[0].total : 0
        lapCount++
        laps = [{ number: lapCount, total: lapTime, split: lapTime - previous }]
            .concat(laps).slice(0, 20)
    }

    function persistAlarms() {
        const rows = alarms.map(alarm => Object.assign({}, alarm))
        alarmFile.setText(JSON.stringify(rows))
    }

    function addAlarm(label, hour, minute, days) {
        const id = "alarm-" + Date.now() + "-" + Math.floor(Math.random() * 100000)
        const now = new Date()
        let nextAt = 0
        if (!days.length) {
            const next = new Date(now)
            next.setHours(hour, minute, 0, 0)
            if (next.getTime() <= now.getTime())
                next.setDate(next.getDate() + 1)
            nextAt = next.getTime()
        }
        alarms = alarms.concat([{
            id: id,
            label: label || "Alarma",
            hour: hour,
            minute: minute,
            days: days.slice(),
            nextAt: nextAt,
            enabled: true,
            completed: false,
            snoozeUntil: 0,
            lastFiredAt: 0,
            enabledAt: Date.now()
        }])
        persistAlarms()
        return true
    }

    function updateAlarm(id, label, hour, minute, days) {
        const now = new Date()
        let nextAt = 0
        if (!days.length) {
            const next = new Date(now)
            next.setHours(hour, minute, 0, 0)
            if (next.getTime() <= now.getTime())
                next.setDate(next.getDate() + 1)
            nextAt = next.getTime()
        }
        alarms = alarms.map(alarm => alarm.id === id ? Object.assign({}, alarm, {
            label: label || "Alarma",
            hour: hour,
            minute: minute,
            days: days.slice(),
            nextAt: nextAt,
            enabled: true,
            completed: false,
            snoozeUntil: 0,
            lastFiredAt: 0,
            enabledAt: Date.now()
        }) : alarm)
        persistAlarms()
    }

    function deleteAlarm(id) {
        alarms = alarms.filter(alarm => alarm.id !== id)
        const records = alertRecords.filter(item => item.kind === "alarm" && item.id === id)
        records.forEach(item => notificationService && notificationService.removePriorityAlert(item.key))
        alertRecords = alertRecords.filter(item => !(item.kind === "alarm" && item.id === id))
        persistAlarms()
    }

    function toggleAlarm(id) {
        alarms = alarms.map(alarm => {
            if (alarm.id !== id)
                return alarm
            if (alarm.enabled && !alarm.completed)
                return Object.assign({}, alarm, { enabled: false })
            let nextAt = alarm.nextAt
            if (!alarm.days.length) {
                const now = new Date()
                const next = new Date(now)
                next.setHours(alarm.hour, alarm.minute, 0, 0)
                if (next.getTime() <= now.getTime())
                    next.setDate(next.getDate() + 1)
                nextAt = next.getTime()
            }
            return Object.assign({}, alarm, {
                enabled: true,
                completed: false,
                nextAt: nextAt,
                snoozeUntil: 0,
                enabledAt: Date.now()
            })
        })
        persistAlarms()
    }

    // Última vez que debió sonar una alarma semanal, hasta `now`.
    function latestOccurrence(alarm, now) {
        for (let daysBack = 0; daysBack <= 7; daysBack++) {
            const date = new Date(now)
            date.setDate(date.getDate() - daysBack)
            date.setHours(alarm.hour, alarm.minute, 0, 0)
            if (date.getTime() <= now
                && alarm.days.indexOf(date.getDay()) >= 0)
                return date.getTime()
        }
        return 0
    }

    // Más de dos minutos tarde: la PC estaba suspendida o apagada.
    function alarmWithBody(alarm, dueAt, now) {
        const body = now - dueAt > 120000
            ? "Alarma perdida de las " + String(alarm.hour).padStart(2, "0")
              + ":" + String(alarm.minute).padStart(2, "0")
            : "Es hora"
        return Object.assign({}, alarm, { body: body })
    }

    function fire(kind, item) {
        const alertKey = "clock-alert-" + Date.now() + "-" + Math.floor(Math.random() * 100000)
        const title = kind === "pomodoro" ? "Pomodoro" : item.label
        const body = kind === "alarm" ? (item.body || "Es hora")
                   : kind === "pomodoro" ? item.body
                   : "El temporizador terminó"
        const alert = {
            key: alertKey,
            appName: kind === "alarm" ? "Alarma"
                    : kind === "pomodoro" ? "Pomodoro" : "Temporizador",
            summary: title,
            body: body,
            image: "",
            persistent: true,
            alertKind: kind,
            alertId: item.id
        }
        if (notificationService)
            notificationService.showPriorityAlert(alert)
        alertRecords = alertRecords.concat([{
            key: alertKey,
            id: item.id,
            kind: kind
        }])
        if (notificationService)
            notificationService.markInternalNotification(title, body)
        Quickshell.execDetached([
            "notify-send", "-a", "Quickshell Timers", title, body
        ])
        if (kind === "pomodoro")
            Quickshell.execDetached(["pw-play", pomodoroSound])
    }

    function resolveAlert(key, action, snoozeMinutes) {
        const record = alertRecords.find(item => item.key === key)
        if (!record)
            return
        if (record.kind === "timer") {
            if (action === "done")
                removeTimer(record.id)
        } else if (record.kind === "alarm") {
            const alarm = alarms.find(item => item.id === record.id)
            if (alarm) {
                if (action === "snooze") {
                    alarms = alarms.map(item => item.id === record.id
                        ? Object.assign({}, item, {
                            snoozeUntil: Date.now() + snoozeMinutes * 60000,
                            completed: false
                        }) : item)
                    persistAlarms()
                } else if (alarm.days.length === 0) {
                    deleteAlarm(record.id)
                }
            }
        } else if (record.kind === "pomodoro") {
            // Descartar el aviso no avanza la fase; el reloj espera
            // la acción SIGUIENTE del usuario.
        }
        if (notificationService)
            notificationService.removePriorityAlert(key)
        alertRecords = alertRecords.filter(item => item.key !== key)
    }

    function checkAlarms(now) {
        let changed = false
        const rows = alarms.slice()
        for (let i = 0; i < rows.length; i++) {
            let alarm = rows[i]
            if (!alarm.enabled)
                continue

            if (alarm.snoozeUntil > 0 && now >= alarm.snoozeUntil) {
                alarm = Object.assign({}, alarm, {
                    snoozeUntil: 0,
                    completed: alarm.days.length === 0
                })
                rows[i] = alarm
                root.fire("alarm", alarm)
                changed = true
                continue
            }

            if (alarm.snoozeUntil > 0 || alarm.completed)
                continue

            if (!alarm.days.length) {
                if (alarm.nextAt > 0 && now >= alarm.nextAt) {
                    alarm = Object.assign({}, alarm, { completed: true })
                    rows[i] = alarm
                    root.fire("alarm", root.alarmWithBody(alarm, alarm.nextAt, now))
                    changed = true
                }
                continue
            }

            const dueAt = root.latestOccurrence(alarm, now)
            if (dueAt > 0 && dueAt >= (alarm.enabledAt || 0)
                && dueAt > (alarm.lastFiredAt || 0)) {
                alarm = Object.assign({}, alarm, { lastFiredAt: dueAt })
                rows[i] = alarm
                root.fire("alarm", root.alarmWithBody(alarm, dueAt, now))
                changed = true
            }
        }
        if (changed) {
            alarms = rows
            persistAlarms()
        }
    }

    function update() {
        const now = Date.now()
        // Sin nada corriendo no hay textos que refrescar.
        if (stopwatchRunning || pomodoroState === "running"
            || timers.some(timer => timer.running))
            heartbeat++

        const expired = timers.filter(timer => timer.running && now >= timer.deadline)
        if (expired.length) {
            const expiredIds = expired.map(timer => timer.id)
            timers = timers.map(timer => expiredIds.indexOf(timer.id) >= 0
                ? Object.assign({}, timer, {
                    running: false,
                    remaining: 0,
                    completed: true
                }) : timer)
            expired.forEach(timer => root.fire("timer", timer))
        }

        if (pomodoroState === "running" && now >= pomodoroDeadline) {
            pomodoroRemaining = 0
            pomodoroState = "waiting"
            if (pomodoroPhase === "work") {
                pomodoroCompletedWork++
                root.fire("pomodoro", {
                    id: "pomodoro",
                    body: "Bloque de trabajo terminado. Cuando quieras, inicia el descanso."
                })
            } else {
                root.fire("pomodoro", {
                    id: "pomodoro",
                    body: "Descanso terminado. Cuando quieras, inicia el próximo bloque."
                })
            }
        }

        if (now - lastAlarmCheckAt >= 1000) {
            lastAlarmCheckAt = now
            checkAlarms(now)
        }
    }

    function restoreClockState(data) {
        if (!data || typeof data !== "object")
            return

        if (Array.isArray(data.timers))
            timers = data.timers.filter(timer => timer
                && typeof timer.id === "string"
                && Number.isFinite(timer.remaining)
                && Number.isFinite(timer.deadline))

        const watch = data.stopwatch
        if (watch && Number.isFinite(watch.accumulated)) {
            stopwatchAccumulated = watch.accumulated
            stopwatchStartedAt = Number(watch.startedAt) || 0
            stopwatchRunning = watch.running === true && stopwatchStartedAt > 0
            lapCount = Number(watch.lapCount) || 0
            laps = Array.isArray(watch.laps) ? watch.laps : []
        }

        const pomodoro = data.pomodoro
        if (pomodoro && ["idle", "running", "paused", "waiting"]
                .indexOf(pomodoro.state) >= 0
            && ["work", "shortBreak", "longBreak"].indexOf(pomodoro.phase) >= 0) {
            pomodoroWorkMinutes = pomodoro.workMinutes > 0 ? pomodoro.workMinutes : 25
            pomodoroShortBreakMinutes = pomodoro.shortBreakMinutes > 0
                ? pomodoro.shortBreakMinutes : 5
            pomodoroLongBreakMinutes = pomodoro.longBreakMinutes > 0
                ? pomodoro.longBreakMinutes : 15
            pomodoroLongBreakEvery = pomodoro.longBreakEvery > 0
                ? pomodoro.longBreakEvery : 4
            pomodoroPhase = pomodoro.phase
            pomodoroCompletedWork = Number(pomodoro.completedWork) || 0
            pomodoroRemaining = Number(pomodoro.remaining) || 0
            pomodoroDeadline = Number(pomodoro.deadline) || 0
            pomodoroState = pomodoro.state
        }
    }

    property Timer clockSaveTimer: Timer {
        interval: 300
        onTriggered: clockFile.setText(JSON.stringify(root.clockState))
    }

    property FileView clockFile: FileView {
        id: clockFile
        path: Quickshell.dataPath("reloj.json")
        blockLoading: true
        onLoaded: {
            try {
                root.restoreClockState(JSON.parse(text()))
            } catch (e) {
                // Archivo dañado: se empieza de cero.
            }
            root.clockStateLoaded = true
        }
        onLoadFailed: {
            root.clockStateLoaded = true
            root.clockSaveTimer.restart()
        }
    }

    // timeout corta el sonido si nadie atiende la alerta.
    property Process alertSoundProc: Process {
        command: ["timeout", "120", "sh", "-c",
            "while :; do pw-play \"$1\"; sleep 1; done",
            "alert-sound", root.alarmSound]
        running: root.ringing
    }

    property Timer ticker: Timer {
        interval: 250
        repeat: true
        running: true
        onTriggered: root.update()
    }

    property FileView alarmFile: FileView {
        path: Quickshell.dataPath("alarmas.json")
        blockLoading: true
        onLoaded: {
            try {
                const data = JSON.parse(text())
                if (!Array.isArray(data)) {
                    root.alarms = []
                    return
                }
                const now = Date.now()
                const valid = data.filter(alarm => alarm
                    && typeof alarm.id === "string"
                    && Number.isInteger(alarm.hour)
                    && alarm.hour >= 0 && alarm.hour <= 23
                    && Number.isInteger(alarm.minute)
                    && alarm.minute >= 0 && alarm.minute <= 59
                    && Array.isArray(alarm.days)
                    && alarm.days.every(day => Number.isInteger(day)
                        && day >= 0 && day <= 6))
                    .map(alarm => Object.assign({}, alarm, {
                        label: typeof alarm.label === "string" ? alarm.label : "Alarma",
                        enabled: alarm.enabled !== false,
                        completed: alarm.completed === true,
                        nextAt: Number(alarm.nextAt) || 0,
                        snoozeUntil: Number(alarm.snoozeUntil) || 0,
                        lastFiredAt: Number(alarm.lastFiredAt) || 0,
                        enabledAt: Number(alarm.enabledAt) || now
                    }))
                    // Una alarma única pendiente se conserva aunque haya
                    // vencido: sonará al iniciar como alarma perdida.
                    .filter(alarm => alarm.days.length > 0
                        || !alarm.completed
                        || alarm.snoozeUntil > 0)
                root.alarms = valid
                if (valid.length !== data.length)
                    root.persistAlarms()
            } catch (e) {
                root.alarms = []
            }
        }
    }
}
