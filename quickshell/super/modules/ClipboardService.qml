import QtQml
import Quickshell.Io

QtObject {
    id: root

    property var entries: []
    property var pendingEntries: []
    property string errorMessage: ""
    property bool watcherRunning: false
    property bool refreshPending: false
    property string pendingRestoreId: ""

    signal restoreCompleted(string id, bool success)

    function refresh() {
        if (listProc.running) {
            refreshPending = true
            return
        }
        refreshPending = false
        pendingEntries = []
        listProc.running = true
    }

    function restore(id) {
        const safeId = String(id || "")
        if (!/^\d+$/.test(safeId) || restoreProc.running)
            return false
        errorMessage = ""
        pendingRestoreId = safeId
        restoreProc.command = ["bash", "-o", "pipefail", "-c",
            "cliphist decode \"$1\" | wl-copy",
            "clipboard-restore", safeId]
        restoreProc.running = true
        return true
    }

    function remove(id) {
        const safeId = String(id || "")
        if (!/^\d+$/.test(safeId) || deleteProc.running)
            return
        deleteProc.command = ["sh", "-c",
            "printf '%s\\n' \"$1\" | cliphist delete",
            "clipboard-delete", safeId]
        deleteProc.running = true
    }

    function clear() {
        if (clearProc.running)
            return
        clearProc.running = true
    }

    property Timer refreshTimer: Timer {
        interval: 300
        repeat: false
        onTriggered: root.refresh()
    }

    property Timer watcherRestart: Timer {
        interval: 2000
        repeat: false
        onTriggered: watcherProc.running = true
    }

    property Process watcherProc: Process {
        command: ["wl-paste", "--watch", "sh", "-c",
            "cliphist store && printf 'CLIPBOARD_STORED\\n'"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                if (data === "CLIPBOARD_STORED")
                    root.refreshTimer.start()
            }
        }

        onExited: (exitCode, exitStatus) => {
            root.watcherRunning = false
            if (exitCode !== 0)
                root.errorMessage = "No se pudo iniciar la captura del portapapeles"
            root.watcherRestart.start()
        }

        onRunningChanged: {
            root.watcherRunning = running
            if (running
                && root.errorMessage === "No se pudo iniciar la captura del portapapeles")
                root.errorMessage = ""
        }
    }

    property Process listProc: Process {
        command: ["cliphist", "list"]
        stdout: SplitParser {
            onRead: data => {
                const tab = data.indexOf("\t")
                if (tab <= 0)
                    return
                const id = data.substring(0, tab).trim()
                if (!/^\d+$/.test(id))
                    return
                const preview = data.substring(tab + 1).trim()
                root.pendingEntries.push({
                    id: id,
                    preview: preview,
                    kind: /^\[\[?\s*binary data\b/i.test(preview)
                          ? "Contenido binario" : "Texto"
                })
            }
        }
        stderr: StdioCollector {}
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                root.errorMessage = "No se pudo leer el historial del portapapeles"
            } else {
                root.entries = root.pendingEntries.slice()
                root.errorMessage = ""
            }
            if (root.refreshPending)
                root.refreshTimer.start()
        }
    }

    property Process restoreProc: Process {
        command: []
        stderr: StdioCollector {}
        onExited: (exitCode, exitStatus) => {
            const id = root.pendingRestoreId
            const success = exitCode === 0
            if (exitCode !== 0)
                root.errorMessage = "No se pudo restaurar la entrada"
            else
                root.errorMessage = ""
            root.pendingRestoreId = ""
            root.refreshTimer.start()
            root.restoreCompleted(id, success)
        }
    }

    property Process deleteProc: Process {
        command: []
        stderr: StdioCollector {}
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.errorMessage = "No se pudo borrar la entrada"
            else
                root.errorMessage = ""
            root.refreshTimer.start()
        }
    }

    property Process clearProc: Process {
        command: ["cliphist", "wipe"]
        stderr: StdioCollector {}
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.errorMessage = "No se pudo vaciar el historial"
            else {
                root.errorMessage = ""
                root.entries = []
                root.refreshTimer.start()
            }
        }
    }

    Component.onCompleted: refresh()
}
