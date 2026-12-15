import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland._GlobalShortcuts

// Atajo y acceso a las entradas que indexa Quickshell.
QtObject {
    id: root

    signal launcherToggled()

    property var usageById: ({})
    property bool usageReady: false

    // DesktopEntries mantiene el índice y avisa de cambios en tiempo real.
    readonly property var entries: DesktopEntries.applications.values

    // Terminal para las apps con Terminal=true.
    readonly property string terminal: "kitty"

    // Primero lo usado más recientemente; el resto, alfabético.
    readonly property var sortedEntries: entries.slice().sort((a, b) => {
        const usageA = root.usageById[a.id] || { count: 0, lastUsed: 0 }
        const usageB = root.usageById[b.id] || { count: 0, lastUsed: 0 }
        return usageB.lastUsed - usageA.lastUsed
            || usageB.count - usageA.count
            || String(a.name || "").localeCompare(String(b.name || ""))
    })

    property GlobalShortcut shortcut: GlobalShortcut {
        appid: "quickshell"
        name: "launcher"
        description: "Abrir/cerrar el launcher"

        onPressed: root.launcherToggled()
    }

    // Carga el historial solo después de garantizar que el archivo existe.
    property Process usageEnsure: Process {
        command: ["sh", "-c",
            "mkdir -p \"$HOME/.cache/quickshell\"; " +
            "f=\"$HOME/.cache/quickshell/launcher-usage.json\"; " +
            "[ -f \"$f\" ] || printf '{}' > \"$f\"; echo ok"]

        stdout: SplitParser {
            onRead: data => {
                if (data === "ok")
                    root.usageReady = true
            }
        }
    }

    property FileView usageFile: FileView {
        path: root.usageReady
              ? Quickshell.env("HOME")
                + "/.cache/quickshell/launcher-usage.json"
              : ""

        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                if (!parsed || typeof parsed !== "object"
                    || Array.isArray(parsed))
                    return

                const clean = ({})
                Object.keys(parsed).forEach(id => {
                    const record = parsed[id]
                    if (record && typeof record === "object") {
                        const count = Number(record.count)
                        const lastUsed = Number(record.lastUsed)
                        if (Number.isFinite(count) && count > 0)
                            clean[id] = {
                                count: Math.floor(count),
                                lastUsed: Number.isFinite(lastUsed)
                                           ? lastUsed : 0
                            }
                    }
                })
                root.usageById = clean
            } catch (e) {
                root.usageById = ({})
            }
        }
    }

    Component.onCompleted: usageEnsure.running = true

    function normalize(value) {
        return String(value || "").toLocaleLowerCase().trim()
    }

    function editDistance(a, b, limit) {
        if (Math.abs(a.length - b.length) > limit)
            return limit + 1

        let previous = []
        for (let j = 0; j <= b.length; j++)
            previous[j] = j

        for (let i = 1; i <= a.length; i++) {
            const current = [i]
            let rowMin = i
            for (let j = 1; j <= b.length; j++) {
                current[j] = Math.min(
                    current[j - 1] + 1,
                    previous[j] + 1,
                    previous[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1))
                rowMin = Math.min(rowMin, current[j])
            }
            if (rowMin > limit)
                return limit + 1
            previous = current
        }
        return previous[b.length]
    }

    function subsequenceGap(text, query) {
        let cursor = 0
        let first = -1
        let last = -1
        for (let i = 0; i < query.length; i++) {
            const found = text.indexOf(query[i], cursor)
            if (found < 0)
                return -1
            if (first < 0)
                first = found
            last = found
            cursor = found + 1
        }
        return last - first + 1 - query.length
    }

    // Puntuación menor = mejor. La coincidencia directa en el nombre
    // siempre gana; fuzzy tolera typos y letras omitidas/separadas.
    function textScore(value, query, isName) {
        const text = normalize(value)
        if (!text)
            return Infinity
        if (text === query)
            return isName ? 0 : 40
        if (text.startsWith(query))
            return (isName ? 10 : 50) + Math.min(20, text.length - query.length)

        const at = text.indexOf(query)
        if (at >= 0)
            return (isName ? 20 : 60) + Math.min(20, at)

        if (isName && query.length >= 3) {
            const words = text.split(/[^a-z0-9]+/i).filter(Boolean)
            const maxDistance = query.length <= 5 ? 1 : 2
            let best = Infinity
            for (let i = 0; i < words.length; i++) {
                const word = words[i]
                const distance = editDistance(query, word, maxDistance)
                if (distance <= maxDistance)
                    best = Math.min(best, 70 + distance * 5
                                    + Math.abs(word.length - query.length))
            }

            const gap = subsequenceGap(text.replace(/[^a-z0-9]/gi, ""), query)
            if (gap >= 0)
                best = Math.min(best, 80 + Math.min(20, gap))
            return best
        }
        return Infinity
    }

    function search(query, sortedEntries) {
        const q = normalize(query)
        if (!q)
            return sortedEntries

        return sortedEntries.map(entry => {
            const nameScore = textScore(entry.name, q, true)
            const otherFields = [entry.genericName, entry.comment,
                Array.isArray(entry.command) ? entry.command.join(" ") : ""]
                .concat(Array.isArray(entry.keywords) ? entry.keywords : [])
            let score = nameScore
            for (let i = 0; i < otherFields.length; i++)
                score = Math.min(score, textScore(otherFields[i], q, false))
            return { entry: entry, score: score,
                     usage: root.usageById[entry.id] || { count: 0, lastUsed: 0 } }
        }).filter(item => Number.isFinite(item.score))
          .sort((a, b) => a.score - b.score
              || b.usage.lastUsed - a.usage.lastUsed
              || b.usage.count - a.usage.count
              || String(a.entry.name || "").localeCompare(String(b.entry.name || ""))
              || String(a.entry.id || "").localeCompare(String(b.entry.id || "")))
          .map(item => item.entry)
    }

    function launch(entry) {
        recordLaunch(entry)
        if (!entry.runInTerminal) {
            entry.execute()
            return
        }

        // Los códigos %f, %U, etc. no aplican sin archivos que abrir.
        const command = entry.command.filter(arg => !/^%[a-zA-Z]$/.test(arg))
        const context = { command: [terminal, "-e"].concat(command) }
        if (entry.workingDirectory)
            context.workingDirectory = entry.workingDirectory
        Quickshell.execDetached(context)
    }

    function recordLaunch(entry) {
        if (!entry || !entry.id)
            return
        const previous = root.usageById[entry.id] || { count: 0, lastUsed: 0 }
        const updated = Object.assign({}, root.usageById)
        updated[entry.id] = {
            count: previous.count + 1,
            lastUsed: Date.now()
        }
        root.usageById = updated
        if (!usageReady)
            return
        try {
            usageFile.setText(JSON.stringify(updated))
        } catch (e) {
            // El ranking de la sesión sigue funcionando sin persistencia.
        }
    }

}
