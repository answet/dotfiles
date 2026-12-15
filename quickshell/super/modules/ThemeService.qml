
import QtQml
import QtQuick
import Quickshell
import Quickshell.Io

// Servicio de temas del shell. Cada tema es UN archivo JSON en
// ~/.config/quickshell/themes/ (fácil de agregar a mano). El
// servicio escanea la carpeta, hace merge de la paleta sobre
// defaults (replica la paleta actual del shell) y aplica el
// wallpaper vía hyprpaper.
//
// Restricción de UX deliberada: en el arranque se restauran solo
// los COLORES del último tema elegido, no el wallpaper — así el
// shell recargando no pisa un wallpaper cambiado a mano
// (SUPER+W). El wallpaper se aplica cuando se elige el tema en la
// página TEMAS.
QtObject {
    id: root

    // Paleta default: exactamente los colores nato del shell.
    // Un tema puede sobreescribir cualquiera de estas claves; las
    // que falten quedan con el default.
    readonly property var defaults: ({
        bg:            "#000000",
        text:          "#e6e6e6",
        muted:         "#929292",
        divider:       "#292929",
        hover:         "#1b1b1b",
        danger:        "#f38ba8",
        accent:        "#ffffff",
        notchSpecialText: "#ffffff",
        arrow:         "#777777",
        dot:           "#5e5e5e",
        field:         "#181818",
        artBg:         "#111111",
        artGlyph:      "#555555",
        workspaceText: "#666666"
    })

    // Shared geometry for the notch modules.
    readonly property var metrics: ({
        moduleWidth: 420,
        moduleVerticalPadding: 24,
        carouselWidth: 484,
        notchExpandedWidth: 560
    })

    // Colores activos: los consumen los módulos inyectando este
    // servicio: theme.colors.text, theme.colors.danger, etc.
    property var colors: defaults
    // ── Material glass ──
    // Requiere el blur de Hyprland sobre la capa "quickshell"
    // (layer_rule en ~/.config/hypr/modules/windowrules.lua): la
    // superficie es translúcida y el compositor desenfoca lo que hay
    // detrás. El tinte sale de bg + un toque de accent; el borde y el
    // brillo superior dan el canto de vidrio.
    readonly property real glassOpacity: 0.56
    readonly property color glassSurface: {
        const bg = Qt.color(colors.bg)
        const accent = Qt.color(colors.accent)
        return Qt.rgba(
            bg.r * 0.86 + accent.r * 0.14,
            bg.g * 0.86 + accent.g * 0.14,
            bg.b * 0.86 + accent.b * 0.14,
            glassOpacity)
    }
    readonly property color glassRim: {
        const text = Qt.color(colors.text)
        const accent = Qt.color(colors.accent)
        return Qt.rgba((text.r + accent.r) / 2, (text.g + accent.g) / 2,
                       (text.b + accent.b) / 2, 0.20)
    }
    readonly property color glassSheen: tint(colors.text, 0.085)

    // Capas de los módulos: se derivan de la paleta para que todo tema
    // (y el modo glass) tenga contraste sin declarar colores nuevos.
    function tint(color, alpha) {
        const c = Qt.color(color)
        return Qt.rgba(c.r, c.g, c.b, alpha)
    }

    readonly property color surface: tint(colors.text, 0.075)
    readonly property color surfaceHover: tint(colors.text, 0.14)
    readonly property color surfaceStrong: tint(colors.text, 0.22)
    readonly property color surfaceActive: tint(colors.accent, 0.18)
    readonly property color activeLine: tint(colors.accent, 0.55)
    readonly property color secondaryText: {
        const muted = Qt.color(colors.muted)
        const text = Qt.color(colors.text)
        return Qt.rgba(muted.r * 0.6 + text.r * 0.4,
                       muted.g * 0.6 + text.g * 0.4,
                       muted.b * 0.6 + text.b * 0.4, 1)
    }

    // Lista de temas disponibles.
    property var themes: []
    property string errorMessage: ""

    // Tema activo.
    property string activeName: ""
    // Preferencia visual independiente del tema activo.
    property bool glassEnabled: false

    function toggleGlass() {
        glassEnabled = !glassEnabled
        saveSelected()
    }

    function rescan() {
        scanProc.running = true
    }

    // ── Escaneo de la carpeta de temas ──
    // Mismo patrón que el escaneo de .desktop: cada archivo sale
    // como \x02 <ruta>\n <contenido>; el parseo JSON lo hace QML.
    property Process scanProc: Process {
        id: scanProc

        command: ["sh", "-c",
            "mkdir -p \"$HOME/.config/quickshell/themes\"; " +
            "find \"$HOME/.config/quickshell/themes\" -maxdepth 1 " +
            "-name \"*.json\" | sort -f | " +
            "while IFS= read -r f; do " +
            "  printf \"\\002%s\\n\" \"$f\"; cat \"$f\" 2>/dev/null; " +
            "done"]

        stdout: SplitParser {
            onRead: data => {
                if (data.charCodeAt(0) === 2) {
                    root.commitPending()
                    root.pendingFile = data.substring(1)
                    root.pendingBuf = ""
                    return
                }

                root.pendingBuf += data + "\n"
            }
        }

        onRunningChanged: {
            if (running) {
                root.pendingThemes = []
                root.pendingFile = ""
                root.pendingBuf = ""
                root.scanError = ""
            } else {
                root.commitPending()

                // La lista visible solo cambia si cambió algo.
                if (JSON.stringify(root.pendingThemes)
                    !== JSON.stringify(root.themes))
                    root.themes = root.pendingThemes
                if (root.scanError)
                    root.errorMessage = root.scanError

                // El listado está listo: probar restaurar el tema
                // persistido (colores solo).
                root.tryRestore()
            }
        }
    }

    // Estado de ensamblado del escaneo.
    property string pendingFile: ""
    property string pendingBuf: ""
    property var pendingThemes: []
    property string scanError: ""

    function commitPending() {
        if (pendingFile === "")
            return

        const file = pendingFile
        pendingFile = ""
        const base = file.substring(file.lastIndexOf("/") + 1)
                          .replace(/\.json$/, "")
        const name = base.length > 0
                     ? base.charAt(0).toUpperCase() + base.substring(1)
                     : base

        try {
            const parsed = JSON.parse(pendingBuf)

            if (!parsed || typeof parsed !== "object")
                return

            root.pendingThemes = root.pendingThemes.concat([{
                file: file,
                name: name,
                colors: parsed.colors || {}
            }])
        } catch (e) {
            root.scanError = "Tema inválido: " + base
        }
    }

    // ── Elegir tema ──
    function apply(theme) {
        if (!theme)
            return

        errorMessage = ""
        if (environmentThemeProc.running) {
            queuedTheme = theme
            return
        }
        applyingTheme = theme
        applyEnvironmentTheme(theme.name)
    }

    // Los colores se aplican recién cuando el tema global funcionó; un
    // clic durante la aplicación espera su turno.
    property var applyingTheme: null
    property var queuedTheme: null

    // Actualiza los enlaces de configuración en los dotfiles y pide
    // a las aplicaciones compatibles que recarguen sus archivos.
    property Process environmentThemeProc: Process {
        command: []

        stdout: SplitParser {
            onRead: data => {
                if (data.startsWith("ERROR:"))
                    root.errorMessage = data.substring(6)
            }
        }

        onExited: (exitCode, exitStatus) => {
            const theme = root.applyingTheme
            root.applyingTheme = null
            if (exitCode === 0) {
                root.setColors(theme)
                root.applyWallpaper("~/dotfiles/hypr/wallpaper")
                root.saveSelected()
            } else if (root.errorMessage === "") {
                root.errorMessage = "No se pudo aplicar el tema global"
            }

            const next = root.queuedTheme
            root.queuedTheme = null
            if (next)
                root.apply(next)
        }
    }

    function applyEnvironmentTheme(name) {
        environmentThemeProc.command = [
            Quickshell.env("HOME") + "/.config/quickshell/super/apply-theme.sh",
            String(name)
        ]
        environmentThemeProc.running = true
    }

    // Colores del tema (merge sobre defaults; claves faltantes
    // quedan como el shell siempre).
    function setColors(theme) {
        if (!theme)
            return

        activeName = theme.name
        const themeColors = theme.colors || {}
        const activeColors = Object.assign({}, defaults, themeColors)
        if (!Object.prototype.hasOwnProperty.call(
                themeColors, "notchSpecialText"))
            activeColors.notchSpecialText = activeColors.accent
        colors = activeColors
    }

    // ── Wallpaper vía hyprpaper ──
    // Con "," cambia en todos los monitores; ver applyWallpaper.
    property Process wallProc: Process {
        command: []

        stdout: SplitParser {
            onRead: data => {
                if (data.startsWith("ERROR:"))
                    root.errorMessage = data.substring(6)
                else if (data === "OK")
                    root.errorMessage = ""
            }
        }

        onExited: (exitCode, exitStatus) => {
            const next = root.queuedWallpaper
            root.queuedWallpaper = ""
            if (next)
                root.applyWallpaper(next)
        }
    }

    property string queuedWallpaper: ""

    function shellQuote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    function expandPath(p) {
        if (!p)
            return ""

        if (p === "~")
            return Quickshell.env("HOME")

        if (p.startsWith("~/"))
            return Quickshell.env("HOME") + p.substring(1)

        return p
    }

    function applyWallpaper(path) {
        const wall = expandPath(path)

        if (!wall)
            return

        if (wallProc.running) {
            queuedWallpaper = path
            return
        }

        // Fork de Hyprland: hyprpaper no tiene preload/unload —
        // la única request es  wallpaper [mon],[path]  (fit opcional).
        // "," = todos los monitores. Funciona contra cualquier
        // imagen existente, incluso si nunca fue precargada.
        wallProc.command = ["sh", "-c",
            "f=" + shellQuote(wall) + "; " +
            "[ -f \"$f\" ] || { echo 'ERROR:Wallpaper no encontrado'; exit 1; }; " +
            "resolved=$(readlink -f -- \"$f\") || { echo 'ERROR:No se pudo resolver el symlink del wallpaper'; exit 1; }; " +
            "[ -n \"$resolved\" ] || { echo 'ERROR:Wallpaper no encontrado'; exit 1; }; " +
            "hyprctl hyprpaper wallpaper ,\"$resolved\" >/dev/null 2>&1 " +
            "|| { echo 'ERROR:No se pudo aplicar wallpaper'; exit 1; }; " +
            "echo \"$resolved\" > \"$HOME/.cache/current-wallpaper\"; echo OK"]

        wallProc.running = true
    }

    // ── Persistencia del tema elegido ──
    // Path asignado solo tras garantizar el archivo (patrón
    // launcher-usage.json): sin warning de File-not-exist.
    property bool selectedReady: false
    property string selectedName: ""
    property bool restored: false

    property FileView selectedView: FileView {
        path: root.selectedReady
              ? Quickshell.env("HOME")
                + "/.cache/quickshell/selected-theme.json"
              : ""

        onLoaded: data => {
            try {
                const parsed = JSON.parse(text())

                if (parsed && typeof parsed === "object"
                    && parsed.name)
                    root.selectedName = String(parsed.name)

                if (parsed && typeof parsed === "object"
                    && typeof parsed.glassEnabled === "boolean")
                    root.glassEnabled = parsed.glassEnabled

                root.tryRestore()
            } catch (e) {
                // Archivo corrupto o vacío: fuente de cero.
            }
        }
    }

    property Process selectedEnsure: Process {
        command: ["sh", "-c",
            "mkdir -p \"$HOME/.cache/quickshell\"; " +
            "f=\"$HOME/.cache/quickshell/selected-theme.json\"; " +
            "[ -f \"$f\" ] || printf \"{}\\n\" > \"$f\"; " +
            "echo ok"]

        stdout: SplitParser {
            onRead: data => {
                if (data === "ok")
                    root.selectedReady = true
            }
        }
    }

    // FileView no tiene writeAdapter configurado; guardar con un
    // proceso evita depender de un adaptador y escribe el JSON tal cual.
    property Process selectedSaveProc: Process {
        command: []

        onExited: (exitCode, exitStatus) => {
            if (root.saveQueued) {
                root.saveQueued = false
                root.saveSelected()
            }
        }
    }

    property bool saveQueued: false

    function saveSelected() {
        if (selectedSaveProc.running) {
            saveQueued = true
            return
        }

        try {
            const data = JSON.stringify({
                name: activeName,
                glassEnabled: glassEnabled
            })
            selectedSaveProc.command = [
                "sh", "-c",
                "mkdir -p \"$HOME/.cache/quickshell\"; " +
                "printf '%s\\n' \"$1\" > \"$HOME/.cache/quickshell/selected-theme.json\"",
                "sh", data
            ]
            selectedSaveProc.running = true
        } catch (e) {
            // Sin persistencia el tema solo vale por sesión.
        }
    }

    // Restaura el tema elegido en una sesión previa. Solo colores:
    // el wallpaper no se toca para no pisar cambios a mano.
    function tryRestore() {
        if (restored
            || selectedName === ""
            || themes.length === 0)
            return

        const t = themes.find(x => x.name === selectedName)

        if (t) {
            restored = true
            setColors(t)
        }
    }

    Component.onCompleted: {
        scanProc.running = true
        selectedEnsure.running = true
    }
}
