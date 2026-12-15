import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland._FocusGrab

PanelWindow {
    id: root

    screen: null
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    focusable: true
    color: "transparent"
    visible: false

    implicitWidth: screen ? screen.width : 1280
    implicitHeight: screen ? screen.height : 800

    property var theme: null
    readonly property string wallpaperDirectory:
        Quickshell.env("HOME") + "/Pictures/Wallpapers"
    readonly property string thumbnailCacheDirectory:
        Quickshell.env("HOME") + "/.cache/quickshell/wallpaper-thumbnails"
    readonly property color textColor:
        root.theme ? root.theme.colors.text : "#e6e6e6"
    readonly property color mutedColor:
        root.theme ? root.theme.colors.muted : "#929292"
    readonly property color hoverColor:
        root.theme ? root.theme.colors.hover : "#1b1b1b"
    readonly property color dividerColor:
        root.theme ? root.theme.colors.divider : "#292929"
    readonly property color accentColor:
        root.theme ? root.theme.colors.accent : "#ffffff"
    readonly property color dangerColor:
        root.theme ? root.theme.colors.danger : "#f38ba8"

    property var wallpapers: []
    property var pendingWallpapers: []
    property var cacheKeys: []
    property var pendingCacheKeys: []
    property var thumbnailQueue: []
    property var failedThumbnailKeys: []
    property string currentWallpaper: ""
    property string errorMessage: ""
    property string loadingMessage: ""
    property bool applying: false
    property bool userMovedSelection: false
    property bool cacheAvailable: true
    property bool thumbnailToolAvailable: false
    property bool scanFinished: false
    property bool scanSucceeded: false
    property bool cacheIndexFinished: false

    function open() {
        if (root.visible)
            return

        root.visible = true
        root.errorMessage = ""
        root.userMovedSelection = false
        root.scanWallpapers()
        currentWallpaperProc.running = true
        wallpaperGrab.active = true
        Qt.callLater(() => pickerRoot.forceActiveFocus())
    }

    function close() {
        if (!root.visible)
            return

        root.visible = false
        pickerRoot.forceActiveFocus()
        Qt.callLater(() => {
            if (!root.visible && wallpaperGrab.active)
                wallpaperGrab.active = false
        })
    }

    function toggle() {
        if (root.visible)
            root.close()
        else
            root.open()
    }

    function scanWallpapers() {
        root.wallpapers = []
        root.pendingWallpapers = []
        root.pendingCacheKeys = []
        root.thumbnailQueue = []
        root.failedThumbnailKeys = []
        root.cacheKeys = []
        root.scanFinished = false
        root.scanSucceeded = false
        root.cacheIndexFinished = false
        root.cacheAvailable = false
        root.thumbnailToolAvailable = false
        root.loadingMessage = "Buscando imágenes…"
        ensureCacheProc.running = true
    }

    function beginGalleryScan() {
        scanProc.command = ["find", root.wallpaperDirectory, "-type", "f",
                            "(", "-iname", "*.png", "-o",
                            "-iname", "*.jpg", "-o",
                            "-iname", "*.jpeg", "-o",
                            "-iname", "*.webp", ")",
                            "-printf", "%s\\t%T@\\t%p\\n"]
        scanProc.running = true

        if (root.cacheAvailable) {
            cacheIndexProc.command = ["find", root.thumbnailCacheDirectory,
                "-maxdepth", "1", "-type", "f", "-name", "*.webp",
                "-printf", "%f\\n"]
            cacheIndexProc.running = true
        } else {
            root.cacheIndexFinished = true
        }
    }

    function finishGalleryScan() {
        if (!root.scanFinished || !root.cacheIndexFinished)
            return

        root.pendingWallpapers.sort((a, b) =>
            a.path.localeCompare(b.path, undefined, {
                numeric: true, sensitivity: "base"
            }))
        root.wallpapers = root.pendingWallpapers.map(entry => ({
            path: entry.path,
            key: entry.key,
            thumbnailPath: root.thumbnailCacheDirectory
                + "/" + entry.key + ".webp"
        }))
        root.syncGallerySelection()

        if (root.errorMessage === "") {
            root.loadingMessage = root.wallpapers.length === 0
                ? "No hay imágenes en ~/Pictures/Wallpapers."
                : ""
        }

        root.removeStaleThumbnails()
    }

    // La clave incluye tamaño y fecha: una imagen borrada o editada
    // deja huérfana su miniatura anterior.
    function removeStaleThumbnails() {
        if (!root.cacheAvailable || !root.scanSucceeded
            || root.wallpapers.length === 0 || staleThumbnailsProc.running)
            return

        const validKeys = ({})
        root.wallpapers.forEach(entry => validKeys[entry.key] = true)
        const stale = root.cacheKeys.filter(key => !validKeys[key])
        if (stale.length === 0)
            return

        root.cacheKeys = root.cacheKeys.filter(key => validKeys[key])
        staleThumbnailsProc.command = ["rm", "-f", "--"].concat(stale.map(key =>
            root.thumbnailCacheDirectory + "/" + key + ".webp"))
        staleThumbnailsProc.running = true
    }

    function syncGallerySelection() {
        if (root.userMovedSelection || root.wallpapers.length === 0)
            return

        const currentIndex = root.wallpapers.findIndex(entry =>
            entry.path === root.currentWallpaper)
        gallery.currentIndex = currentIndex >= 0 ? currentIndex : 0
    }

    function moveSelection(step, vertical) {
        if (gallery.count === 0)
            return

        const columns = Math.max(1, Math.round(gallery.width / gallery.cellWidth))
        const current = gallery.currentIndex >= 0 ? gallery.currentIndex : 0
        const distance = vertical ? columns : 1
        const next = Math.max(0, Math.min(gallery.count - 1,
                                          current + step * distance))

        root.userMovedSelection = true
        gallery.currentIndex = next
        gallery.positionViewAtIndex(next, GridView.Contain)
    }

    function applySelectedWallpaper() {
        if (gallery.currentIndex < 0
            || gallery.currentIndex >= root.wallpapers.length)
            return

        root.applyWallpaper(root.wallpapers[gallery.currentIndex].path)
    }

    function queueThumbnail(entry) {
        if (!root.cacheAvailable || !root.thumbnailToolAvailable
            || root.cacheKeys.includes(entry.key)
            || root.failedThumbnailKeys.includes(entry.key)
            || thumbnailWorkerA.currentKey === entry.key
            || thumbnailWorkerB.currentKey === entry.key
            || root.thumbnailQueue.some(item => item.key === entry.key))
            return

        root.thumbnailQueue.push(entry)
        root.startThumbnailJobs()
    }

    function startThumbnailJobs() {
        root.startThumbnailWorker(thumbnailWorkerA)
        root.startThumbnailWorker(thumbnailWorkerB)
    }

    function startThumbnailWorker(worker) {
        if (worker.running || root.thumbnailQueue.length === 0)
            return

        const entry = root.thumbnailQueue.shift()
        worker.currentKey = entry.key
        worker.finalPath = entry.thumbnailPath
        worker.temporaryPath = entry.thumbnailPath + ".tmp"
        worker.stage = "generate"
        worker.command = ["magick", "-limit", "thread", "1", entry.path,
            "-auto-orient", "-thumbnail", "480x270^", "-gravity",
            "center", "-extent", "480x270", "-quality", "82",
            "webp:" + worker.temporaryPath]
        worker.running = true
    }

    function finishThumbnail(key, success) {
        if (success) {
            if (!root.cacheKeys.includes(key))
                root.cacheKeys = root.cacheKeys.concat([key])
        } else {
            root.failedThumbnailKeys = root.failedThumbnailKeys.concat([key])
        }

        root.startThumbnailJobs()
    }

    function imageUrl(path) {
        return "file://" + path.split("/")
            .map(segment => encodeURIComponent(segment)).join("/")
    }

    function applyWallpaper(path) {
        if (root.applying)
            return

        const prefix = root.wallpaperDirectory + "/"
        const extension = path.substring(path.lastIndexOf(".") + 1).toLowerCase()

        if (!path.startsWith(prefix)
            || !["png", "jpg", "jpeg", "webp"].includes(extension)) {
            root.errorMessage = "La ruta de la imagen no es válida."
            return
        }

        root.errorMessage = ""
        root.loadingMessage = "Aplicando wallpaper…"
        root.applying = true
        applyProc.command = ["hyprctl", "hyprpaper", "wallpaper",
                             "," + path]
        applyProc.running = true
    }

    HyprlandFocusGrab {
        id: wallpaperGrab
        windows: [root]
        active: false

        onCleared: {
            if (root.visible)
                root.close()
        }
    }

    Process {
        id: ensureCacheProc
        command: ["sh", "-c",
            "mkdir -p \"$1\" || exit 1; "
            + "printf 'CACHE_OK\\n'; "
            + "if command -v magick >/dev/null 2>&1; then printf 'MAGICK_OK\\n'; fi; "
            + "exit 0",
            "wallpaper-cache", root.thumbnailCacheDirectory]

        stdout: SplitParser {
            onRead: data => {
                if (data === "CACHE_OK")
                    root.cacheAvailable = true
                else if (data === "MAGICK_OK")
                    root.thumbnailToolAvailable = true
            }
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0 && root.cacheAvailable) {
                cleanupCacheProc.running = true
            } else {
                root.cacheAvailable = false
                root.cacheIndexFinished = true
                root.errorMessage = "No se pudo preparar la caché; se usarán los originales."
                root.beginGalleryScan()
            }
        }
    }

    Process {
        id: cleanupCacheProc
        command: ["find", root.thumbnailCacheDirectory, "-maxdepth", "1",
                  "-type", "f", "-name", "*.tmp", "-delete"]

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.cacheAvailable = false
            if (!root.cacheAvailable)
                root.errorMessage = "No se pudo preparar la caché; se usarán los originales."
            root.beginGalleryScan()
        }
    }

    Process {
        id: staleThumbnailsProc
    }

    Process {
        id: scanProc

        stdout: SplitParser {
            onRead: data => {
                const firstTab = data.indexOf("\t")
                const secondTab = data.indexOf("\t", firstTab + 1)
                if (firstTab < 1 || secondTab < 0)
                    return

                const size = data.substring(0, firstTab)
                const modified = data.substring(firstTab + 1, secondTab)
                const path = data.substring(secondTab + 1)
                const key = Qt.md5(path + "\n" + size + "\n" + modified)
                root.pendingWallpapers.push({ path: path, key: key })
            }
        }

        stderr: StdioCollector {}

        onExited: (exitCode, exitStatus) => {
            root.scanFinished = true
            root.scanSucceeded = exitCode === 0
            if (exitCode !== 0) {
                root.loadingMessage = ""
                root.errorMessage = "No se pudo leer ~/Pictures/Wallpapers."
            }
            root.finishGalleryScan()
        }

    }

    Process {
        id: cacheIndexProc

        stdout: SplitParser {
            onRead: data => {
                const key = data.trim().replace(/\.webp$/, "")
                if (key)
                    root.pendingCacheKeys.push(key)
            }
        }

        onExited: (exitCode, exitStatus) => {
            root.cacheKeys = exitCode === 0 ? root.pendingCacheKeys : []
            root.cacheIndexFinished = true
            root.finishGalleryScan()
        }
    }

    Process {
        id: thumbnailWorkerA
        property string currentKey: ""
        property string finalPath: ""
        property string temporaryPath: ""
        property string stage: ""

        onExited: (exitCode, exitStatus) => {
            if (stage === "generate" && exitCode === 0) {
                stage = "publish"
                command = ["mv", "-f", temporaryPath, finalPath]
                running = true
                return
            }

            const success = stage === "publish" && exitCode === 0
            const finishedKey = currentKey
            currentKey = ""
            stage = ""
            if (!success && finishedKey)
                console.warn("No se pudo crear miniatura para " + finishedKey)
            root.finishThumbnail(finishedKey, success)
        }
    }

    Process {
        id: thumbnailWorkerB
        property string currentKey: ""
        property string finalPath: ""
        property string temporaryPath: ""
        property string stage: ""

        onExited: (exitCode, exitStatus) => {
            if (stage === "generate" && exitCode === 0) {
                stage = "publish"
                command = ["mv", "-f", temporaryPath, finalPath]
                running = true
                return
            }

            const success = stage === "publish" && exitCode === 0
            const finishedKey = currentKey
            currentKey = ""
            stage = ""
            if (!success && finishedKey)
                console.warn("No se pudo crear miniatura para " + finishedKey)
            root.finishThumbnail(finishedKey, success)
        }
    }

    Process {
        id: currentWallpaperProc

        command: ["cat", Quickshell.env("HOME") + "/.cache/current-wallpaper"]

        stdout: SplitParser {
            onRead: data => {
                root.currentWallpaper = data.trim()
                root.syncGallerySelection()
            }
        }
    }

    Process {
        id: applyProc

        stderr: StdioCollector {}

        onExited: (exitCode, exitStatus) => {
            root.applying = false
            root.loadingMessage = ""
            if (exitCode === 0) {
                root.currentWallpaper = applyProc.command[3].substring(1)
                root.errorMessage = ""
                cacheProc.command = ["sh", "-c",
                    "mkdir -p \"$HOME/.cache\" && printf '%s\\n' \"$1\" > \"$HOME/.cache/current-wallpaper\"",
                    "wallpaper-picker", root.currentWallpaper]
                cacheProc.running = true
                root.close()
            } else {
                const detail = applyProc.stderr.text.trim()
                root.errorMessage = detail
                    ? "No se pudo aplicar el wallpaper: " + detail
                    : "No se pudo aplicar el wallpaper. Comprueba que hyprpaper esté activo."
            }
        }

    }

    Process {
        id: cacheProc
        command: []
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                console.warn("Wallpaper aplicado, pero no se pudo actualizar el indicador guardado.")
        }
    }

    Item {
        id: pickerRoot
        anchors.fill: parent
        focus: true
        visible: root.visible

        Keys.onEscapePressed: event => {
            root.close()
            event.accepted = true
        }
        Keys.onLeftPressed: event => {
            root.moveSelection(-1, false)
            event.accepted = true
        }
        Keys.onRightPressed: event => {
            root.moveSelection(1, false)
            event.accepted = true
        }
        Keys.onUpPressed: event => {
            root.moveSelection(-1, true)
            event.accepted = true
        }
        Keys.onDownPressed: event => {
            root.moveSelection(1, true)
            event.accepted = true
        }
        Keys.onReturnPressed: event => {
            root.applySelectedWallpaper()
            event.accepted = true
        }
        Keys.onEnterPressed: event => {
            root.applySelectedWallpaper()
            event.accepted = true
        }

        Rectangle {
            id: panel
            anchors.centerIn: parent
            width: Math.min(parent.width - 48, 1120)
            height: Math.min(parent.height - 48, 820)
            radius: 22
            color: root.theme
                   ? (root.theme.glassEnabled
                      ? root.theme.glassSurface : root.theme.colors.bg)
                   : "#000000"
            border.width: 1
            border.color: root.dividerColor
            clip: true
            opacity: root.visible ? 1 : 0
            scale: root.visible ? 1 : 0.985

            GlassSheen { theme: root.theme }

            Behavior on opacity {
                NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
            }
            Behavior on scale {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            Column {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16

                Row {
                    width: parent.width
                    height: 44
                    spacing: 12

                    Column {
                        width: parent.width - closeButton.width - parent.spacing
                        height: parent.height
                        spacing: 3

                        Text {
                            text: "FONDOS DE PANTALLA"
                            color: root.textColor
                            font.pixelSize: 12
                            font.letterSpacing: 2
                            font.weight: Font.Medium
                        }
                        Text {
                            text: "~/Pictures/Wallpapers"
                            color: root.mutedColor
                            font.pixelSize: 11
                            elide: Text.ElideMiddle
                        }
                    }

                    Item {
                        id: closeButton
                        width: 36
                        height: 36

                        Rectangle {
                            anchors.fill: parent
                            radius: 10
                            color: closeMouse.containsMouse
                                ? root.hoverColor : "transparent"
                            Behavior on color {
                                ColorAnimation { duration: 120 }
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            color: root.mutedColor
                            font.pixelSize: 22
                        }
                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.name: "Cerrar selector de wallpapers"
                            Accessible.role: Accessible.Button
                            onClicked: root.close()
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: root.dividerColor
                }

                Item {
                    width: parent.width
                    height: parent.height - 61

                    GridView {
                        id: gallery
                        anchors.fill: parent
                        clip: true
                        model: root.wallpapers
                        interactive: true
                        enabled: !root.applying
                        boundsBehavior: Flickable.StopAtBounds
                        reuseItems: true
                        cacheBuffer: cellHeight
                        cellWidth: width / (width >= 840 ? 4 : width >= 580 ? 3 : 2)
                        cellHeight: 194

                        delegate: Item {
                            id: card
                            required property var modelData
                            required property int index
                            width: gallery.cellWidth
                            height: gallery.cellHeight

                            readonly property bool isCurrent:
                                modelData.path === root.currentWallpaper
                            readonly property bool hasCachedThumbnail:
                                root.cacheKeys.includes(modelData.key)
                            readonly property bool keyboardSelected:
                                gallery.currentIndex === index
                                && pickerRoot.activeFocus

                            Component.onCompleted:
                                root.queueThumbnail(card.modelData)

                            GridView.onReused:
                                root.queueThumbnail(card.modelData)

                            Rectangle {
                                id: cardBackground
                                anchors.fill: parent
                                anchors.margins: 7
                                radius: 13
                                color: cardMouse.containsMouse
                                    ? root.hoverColor : "transparent"
                                border.width: card.keyboardSelected ? 1 : 0
                                border.color: root.accentColor
                                Behavior on color {
                                    ColorAnimation { duration: 120 }
                                }
                            }

                            Column {
                                anchors.fill: cardBackground
                                anchors.margins: 8
                                spacing: 7

                                Item {
                                    width: parent.width
                                    height: 136
                                    clip: true

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 9
                                        color: root.theme
                                            ? root.theme.colors.field : "#181818"
                                    }

                                    Image {
                                        id: thumbnail
                                        anchors.fill: parent
                                        source: root.imageUrl(
                                            card.hasCachedThumbnail
                                                ? card.modelData.thumbnailPath
                                                : card.modelData.path)
                                        sourceSize.width: 480
                                        sourceSize.height: 270
                                        asynchronous: true
                                        cache: true
                                        fillMode: Image.PreserveAspectCrop
                                        smooth: true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "No se pudo cargar la imagen"
                                        color: root.mutedColor
                                        font.pixelSize: 10
                                        visible: thumbnail.status === Image.Error
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 9
                                        color: "transparent"
                                        border.width: 1
                                        border.color: root.dividerColor
                                    }

                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 8
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: root.accentColor
                                        visible: card.isCurrent
                                    }
                                }

                                Text {
                                    width: parent.width
                                    text: card.modelData.path.substring(
                                        card.modelData.path.lastIndexOf("/") + 1)
                                    color: card.isCurrent
                                        ? root.accentColor : root.mutedColor
                                    font.pixelSize: 10
                                    elide: Text.ElideMiddle
                                    horizontalAlignment: Text.AlignHCenter
                                    textFormat: Text.PlainText
                                }
                            }

                            MouseArea {
                                id: cardMouse
                                anchors.fill: parent
                                anchors.margins: 7
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                Accessible.name: "Aplicar " + card.modelData.path
                                Accessible.role: Accessible.Button
                                onClicked: {
                                    gallery.currentIndex = card.index
                                    root.userMovedSelection = true
                                    root.applyWallpaper(card.modelData.path)
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        width: parent.width - 48
                        text: root.errorMessage || root.loadingMessage
                        color: root.errorMessage
                            ? root.dangerColor : root.mutedColor
                        font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        visible: root.wallpapers.length === 0
                            || root.errorMessage !== ""
                            || root.applying
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }
}
