import QtQml
import Quickshell
import Quickshell.Io

// This service outlives the lazily loaded carousel page.
QtObject {
    id: root

    property bool nightLightEnabled: false
    property int nightLightTemperature: 4000
    property string nightLightError: ""
    property bool nightLightRestarting: false

    function setNightLightEnabled(enabled) {
        nightLightError = ""
        nightLightEnabled = enabled
        if (!enabled) {
            nightLightRestarting = false
            nightLightProc.running = false
            return
        }
        startNightLight()
    }

    function setNightLightTemperature(value) {
        nightLightTemperature = Math.round(Math.max(2500, Math.min(6000, value)))
        if (nightLightEnabled)
            nightLightRestartTimer.restart()
    }

    // wlsunset exige una temperatura alta mayor que la baja. Con un
    // "día" de 00:00 a 23:59 se mantiene fija en la alta todo el día.
    function startNightLight() {
        if (nightLightProc.running) {
            nightLightRestarting = true
            nightLightProc.running = false
            return
        }
        nightLightProc.command = ["wlsunset",
            "-t", String(nightLightTemperature),
            "-T", String(nightLightTemperature + 1),
            "-S", "00:00", "-s", "23:59", "-d", "1"]
        nightLightProc.running = true
    }

    property Process nightLightProc: Process {
        id: nightLightProc
        command: []
        onExited: (exitCode, exitStatus) => {
            if (root.nightLightRestarting) {
                root.nightLightRestarting = false
                if (root.nightLightEnabled)
                    root.startNightLight()
            } else if (root.nightLightEnabled) {
                root.nightLightEnabled = false
                root.nightLightError = "No se pudo iniciar wlsunset"
            }
        }
    }

    property Timer nightLightRestartTimer: Timer {
        id: nightLightRestartTimer
        interval: 180
        onTriggered: if (root.nightLightEnabled) root.startNightLight()
    }

    // ── Game Mode (~/.local/bin/scripts/game-mode.sh) ──
    // El estado real lo guarda el script; acá solo se refleja.
    readonly property string gameModeScript: Quickshell.env("HOME") + "/.local/bin/scripts/game-mode.sh"
    property bool gameModeActive: false
    property bool gameModeBusy: false

    function refreshGameMode() {
        if (!gameModeStatusProc.running)
            gameModeStatusProc.running = true
    }

    function toggleGameMode() {
        if (gameModeBusy)
            return
        gameModeBusy = true
        gameModeActive = !gameModeActive   // respuesta inmediata en la UI
        gameModeToggleProc.running = true
    }

    property Process gameModeStatusProc: Process {
        command: [root.gameModeScript, "status"]
        stdout: StdioCollector {
            onStreamFinished: root.gameModeActive = text.trim() === "on"
        }
    }

    property Process gameModeToggleProc: Process {
        command: [root.gameModeScript, "toggle"]
        onExited: {
            root.gameModeBusy = false
            root.refreshGameMode()
        }
    }

    Component.onCompleted: refreshGameMode()
    Component.onDestruction: nightLightProc.running = false
}
