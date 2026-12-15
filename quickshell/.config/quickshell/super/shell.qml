
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Hyprland._FocusGrab
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "modules"

ShellRoot {
    id: shell

    // La barra vive en un solo monitor: DP-1 o, si no está
    // conectado, la primera pantalla disponible.
    readonly property var targetScreen: {
        const screens = Quickshell.screens
        const requested = "DP-1"
        return screens.find(s => s.name === requested) ?? screens[0] ?? null
    }

    PanelWindow {
        id: barWindow

        screen: shell.targetScreen

        anchors {
            top: true
            left: true
            right: true
        }

        implicitHeight: 520
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 48
        color: "transparent"

        // Solo las zonas con contenido aceptan input: la barra de
        // workspaces y el notch. El resto es click-through.
        mask: Region {
            regions: [
                Region { item: leftBar },
                Region { item: hoverZone }
            ]
        }

        Item {
            id: root
            anchors.fill: parent
            focus: true

            Keys.onLeftPressed: root.previousModule()
            Keys.onRightPressed: root.nextModule()

            Rectangle {
                id: leftBar

                anchors {
                    left: parent.left
                    top: parent.top
                    leftMargin: 12
                    topMargin: 12
                }

                width: leftContent.implicitWidth + 32
                height: 36
                color: themeService.glassEnabled
                       ? themeService.glassSurface : themeService.colors.bg
                radius: 18

                GlassSheen { theme: themeService }

                Row {
                    id: leftContent
                    anchors.centerIn: parent
                    spacing: 14

                    WorkspaceBar { theme: themeService }
                }
            }

            property bool expanded: false
            // Un campo de texto de un módulo pidió el teclado.
            property bool moduleInputFocused: false
            property int noticePhase: 0
            property var displayNotice: null
            property real activeNoticeWidth: 440
            readonly property real noticeHeight: 42
            readonly property bool noticeVisible: noticePhase !== 0
            readonly property real noticeMaxWidth: shell.targetScreen
                ? Math.max(220, Math.min(720, shell.targetScreen.width - 48))
                : 640
            readonly property real noticeMinWidth: Math.min(440, noticeMaxWidth)
            readonly property real noticeDesiredWidth: Math.max(noticeMinWidth,
                Math.min(noticeMaxWidth,
                    noticeText.implicitWidth + 48))
            readonly property real displayedNotchWidth: {
                if (noticePhase === 0 || noticePhase === 6)
                    return expanded ? themeService.metrics.notchExpandedWidth : 220
                return activeNoticeWidth
            }
            readonly property real displayedNotchHeight: {
                if (noticePhase === 0 || noticePhase === 5 || noticePhase === 6)
                    return expanded ? currentModuleHeight : 42
                return noticeHeight
            }
            property int currentModule: 0
            // Posición continua del carrusel; las páginas se ubican con
            // módulo, así que no hace falta duplicarlas ni saltar.
            property int visualIndex: 0
            property bool carouselInstant: false
            property real carouselPos: visualIndex

            Behavior on carouselPos {
                enabled: !root.carouselInstant

                NumberAnimation {
                    duration: 280
                    easing.type: Easing.OutCubic
                }
            }

            property real currentModuleHeight: 42

            // Single source of truth for page order, labels and content.
            property var modules: [
                { name: "CENTRAL", component: controlComponent },
                { name: "AVISOS", component: notifComponent },
                { name: "PORTAPAPELES", component: clipboardComponent },
                { name: "RELOJ", component: clockComponent },
                { name: "APPS", component: launcherComponent },
                { name: "TEMAS", component: themeComponent }
            ]

            function moduleIndex(name) {
                return modules.findIndex(module => module.name === name)
            }

            // La ventana no es enfocable: los campos de los módulos
            // reciben teclado solo mediante el FocusGrab, a pedido,
            // para que pasar el mouse no se lo robe a otras ventanas.
            function requestModuleKeyboard() {
                root.moduleInputFocused = true
                root.expanded = true
                launcherGrab.active = true
            }

            function releaseModuleKeyboard() {
                if (!root.moduleInputFocused)
                    return

                root.moduleInputFocused = false
                root.forceActiveFocus()
                Qt.callLater(() => {
                    if (!root.moduleInputFocused
                        && root.currentModule !== root.moduleIndex("APPS")
                        && launcherGrab.active)
                        launcherGrab.active = false
                })
                if (!notchHover.hovered)
                    closeTimer.restart()
            }

            function jumpToModule(name) {
                const index = moduleIndex(name)
                root.carouselInstant = true
                root.currentModule = index
                root.visualIndex = index

                Qt.callLater(() => {
                    root.carouselInstant = false
                })
            }

            function openModule(name) {
                if (!root.expanded)
                    jumpToModule(name)

                root.expanded = true
            }

            // Corta el aviso en pantalla para dejar paso al notch.
            function stopNotice() {
                noticeStageTimer.stop()
                noticeDurationTimer.stop()
                root.noticePhase = 0
                root.displayNotice = null
                notifService.interruptNotice()
            }

            // Pasar el mouse por un aviso abre AVISOS, donde se ven
            // este y los que estaban en cola, con sus acciones.
            function openFromNotice() {
                stopNotice()
                notifService.clearNoticeQueue()
                openModule("AVISOS")
            }

            function noticeLine(value) {
                return String(value || "").replace(/\s+/g, " ").trim()
            }

            // Salta al módulo APPS expanding el notch; toggle con el
            // atajo global: si ya está abierto en APPS, cierra.
            function openLauncher() {
                const index = moduleIndex("APPS")

                if (root.expanded && root.currentModule === index) {
                    root.expanded = false
                    return
                }

                jumpToModule("APPS")

                // El teclado via FocusGrab PRIMERO: cuando el input
                // pida foco, el teclado ya es de la barra.
                launcherGrab.active = true

                root.expanded = true
            }

            // Al colapsar el notch: el TextInput pierde focus
            // (o se destruye con el loader) mientras el grab sigue
            // vivo; recién después se libera el grab. Si se libera
            // antes, Wayland loguea "Trying to disable ... but 0x0
            // is focused" al desactivar el text input sin teclado.
            onExpandedChanged: {
                notifService.notchExpanded = expanded
                if (expanded) {
                    if (noticeVisible || notifService.currentNotice)
                        stopNotice()
                    if (currentModule === moduleIndex("AVISOS"))
                        notifService.markAllRead()
                    return
                }

                moduleInputFocused = false

                if (launcherGrab.active) {
                    root.forceActiveFocus()

                    Qt.callLater(() => {
                        if (!root.expanded && launcherGrab.active)
                            launcherGrab.active = false
                    })
                } else {
                    // El grab ya se liberó por fuera (click en otra
                    // ventana): no forzar foco en una surface sin
                    // teclado, eso loguea el mismo warning.
                }
            }

            // Dejar de agarrar el teclado si el usuario rueda a otro
            // módulo. Llegar a APPS rodando no lo captura: eso lo hacen
            // el atajo global o un clic en el campo de búsqueda.
            onCurrentModuleChanged: {
                const appsIndex = moduleIndex("APPS")
                if (expanded && currentModule === moduleIndex("AVISOS"))
                    notifService.markAllRead()
                moduleInputFocused = false

                if (currentModule !== appsIndex && launcherGrab.active) {
                    root.forceActiveFocus()

                    Qt.callLater(() => {
                        if (root.currentModule !== appsIndex
                            && !root.moduleInputFocused
                            && launcherGrab.active)
                            launcherGrab.active = false
                    })
                }
            }

            function nextModule() {
                currentModule = (currentModule + 1) % modules.length
                visualIndex++
            }

            function previousModule() {
                currentModule =
                    (currentModule - 1 + modules.length) % modules.length

                visualIndex--
            }

            MouseArea {
                id: wheelArea

                anchors {
                    top: parent.top
                    horizontalCenter: parent.horizontalCenter
                }

                width: root.expanded ? themeService.metrics.notchExpandedWidth : 220
                height:
                    root.expanded
                        ? 40
                        : 45

                acceptedButtons: Qt.NoButton
                scrollGestureEnabled: true
                hoverEnabled: false
                z: -1

                // Un cambio de módulo por "detent" (~120 unidades):
                // el gesto fluido del trackpad no pasa varios de
                // corrido; el cooldown evita que los ticks de un
                // mismo click de rueda cuenten dos veces.
                property real wheelAccum: 0
                property real lastStepTime: 0

                onWheel: wheel => {
                    const now = Date.now()

                    if (now - lastStepTime < 150) {
                        wheelAccum = 0
                        wheel.accepted = true
                        return
                    }

                    wheelAccum += wheel.angleDelta.y

                    if (wheelAccum <= -120) {
                        wheelAccum = 0
                        lastStepTime = now
                        root.nextModule()
                    } else if (wheelAccum >= 120) {
                        wheelAccum = 0
                        lastStepTime = now
                        root.previousModule()
                    }

                    wheel.accepted = true
                }
            }

            NotchShape {
                id: notch

                anchors {
                    top: parent.top
                    horizontalCenter: parent.horizontalCenter
                }

                notchColor: themeService.glassEnabled
                            ? themeService.glassSurface : themeService.colors.bg
                rimColor: themeService.glassEnabled
                          ? themeService.glassRim : "transparent"
                notchWidth: root.displayedNotchWidth
                notchHeight: root.displayedNotchHeight

                cornerWing: 18

                Behavior on notchWidth {
                    NumberAnimation {
                        duration: 300
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on notchHeight {
                    NumberAnimation {
                        duration: 280
                        easing.type: Easing.OutCubic
                    }
                }
            }

            // Reloj visible cuando el notch está contraído.
            Text {
                id: clock

                    property string wallClockText:
                        Qt.formatDateTime(new Date(), "HH:mm")

                    function pomodoroText(milliseconds) {
                        const totalSeconds = Math.max(0,
                            Math.floor(milliseconds / 1000))
                        const minutes = Math.floor(totalSeconds / 60)
                        const seconds = totalSeconds % 60
                        return String(minutes).padStart(2, "0") + ":"
                            + String(seconds).padStart(2, "0")
                    }

                anchors {
                    horizontalCenter: notch.horizontalCenter
                    top: notch.top
                    topMargin: 8
                }

                    text: clockService.pomodoroState === "running"
                          ? pomodoroText(clockService.pomodoroRemainingMs)
                          : wallClockText
                color: clockService.pomodoroState === "running"
                       ? themeService.colors.notchSpecialText
                       : themeService.colors.text
                font.pixelSize: 16
                font.weight: Font.Medium
                font.family: "sans-serif"

                opacity: root.expanded || root.noticeVisible ? 0 : 1

                Behavior on opacity {
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutCubic
                    }
                }

                Timer {
                    interval: 1000
                    running: true
                    repeat: true

                    onTriggered: {
                        clock.wallClockText =
                            Qt.formatDateTime(new Date(), "HH:mm")
                    }
                }
            }

            Rectangle {
                id: unreadIndicator
                width: 7
                height: 7
                radius: 4
                anchors {
                    left: clock.right
                    leftMargin: 7
                    verticalCenter: clock.verticalCenter
                }
                color: notifService.hasUnreadUrgent
                    ? themeService.colors.danger : themeService.colors.accent
                visible: notifService.unreadCount > 0
                opacity: root.expanded || root.noticeVisible ? 0 : 1
                Behavior on opacity {
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Item {
                id: noticeBanner
                anchors {
                    top: notch.top
                    horizontalCenter: notch.horizontalCenter
                }
                width: root.activeNoticeWidth
                height: root.noticeHeight
                clip: true
                visible: root.noticeVisible
                opacity: root.noticePhase === 3 ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: 140
                        easing.type: Easing.OutCubic
                    }
                }

                Item {
                    id: noticeViewport
                    anchors.fill: parent
                    anchors.leftMargin: 24
                    anchors.rightMargin: 24
                    clip: true

                    Row {
                    id: noticeText
                    anchors {
                            verticalCenter: parent.verticalCenter
                    }
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.displayNotice
                                ? root.noticeLine(root.displayNotice.appName) || "Aviso" : ""
                            color: themeService.secondaryText
                            font.pixelSize: 12
                            textFormat: Text.PlainText
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.displayNotice
                                ? root.noticeLine(root.displayNotice.summary) || "Aviso" : ""
                            color: themeService.colors.text
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            textFormat: Text.PlainText
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.displayNotice
                                ? root.noticeLine(root.displayNotice.body) : ""
                            color: themeService.secondaryText
                            font.pixelSize: 12
                            textFormat: Text.PlainText
                        }

                        x: noticeText.implicitWidth > noticeViewport.width
                            ? noticeTextScroll.from : Math.max(0,
                                (noticeViewport.width - noticeText.implicitWidth) / 2)

                        onImplicitWidthChanged: noticeTextScroll.restart()
                        onWidthChanged: noticeTextScroll.restart()
                    }

                    NumberAnimation {
                        id: noticeTextScroll
                        target: noticeText
                        property: "x"
                        from: 0
                        to: -Math.max(0, noticeText.implicitWidth - noticeViewport.width)
                        duration: Math.max(3000,
                            (noticeText.implicitWidth - noticeViewport.width) * 35)
                        loops: Animation.Infinite
                        running: noticeText.implicitWidth > noticeViewport.width
                    }
                }
            }

            // Carrusel horizontal de módulos.
            Item {
                id: carousel

                anchors {
                    top: parent.top
                    horizontalCenter: parent.horizontalCenter
                }

                width: themeService.metrics.carouselWidth
                height:
                    root.expanded && !root.noticeVisible
                        ? Math.max(32, root.currentModuleHeight)
                        : 32

                clip: true
                opacity: root.expanded && !root.noticeVisible ? 1 : 0
                enabled: root.expanded && !root.noticeVisible

                Behavior on height {
                    NumberAnimation {
                        duration: 320
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }

                // Una sola instancia por módulo: conservan su estado al
                // navegar y se cargan en segundo plano al iniciar.
                Repeater {
                    model: root.modules

                    Item {
                        id: modulePage

                        required property var modelData
                        required property int index

                        readonly property real offset: {
                            const count = root.modules.length
                            const distance = ((index - root.carouselPos) % count
                                              + count) % count
                            return distance > count / 2
                                ? distance - count : distance
                        }

                        x: offset * carousel.width
                        width: carousel.width
                        height: carousel.height
                        visible: Math.abs(offset) < 1

                        Loader {
                            id: moduleLoader
                            anchors.top: parent.top
                            anchors.horizontalCenter: parent.horizontalCenter
                            asynchronous: true
                            sourceComponent: modulePage.modelData.component

                            onLoaded: {
                                if (modulePage.index === root.currentModule)
                                    root.currentModuleHeight = item.preferredHeight

                                // El Component vive en el scope raíz y no
                                // ve modulePage: el binding se hace acá.
                                if (item.notchExpanded !== undefined) {
                                    item.notchExpanded =
                                        Qt.binding(function() {
                                            return root.expanded
                                                   && Math.abs(modulePage.x) < 1
                                        })
                                }
                            }
                        }

                        Connections {
                            target: root

                            function onCurrentModuleChanged() {
                                if (modulePage.index === root.currentModule
                                    && moduleLoader.item)
                                    root.currentModuleHeight = moduleLoader.item.preferredHeight
                            }
                        }

                        Connections {
                            target: moduleLoader.item

                            function onPreferredHeightChanged() {
                                if (modulePage.index === root.currentModule
                                    && moduleLoader.item)
                                    root.currentModuleHeight = moduleLoader.item.preferredHeight
                            }
                        }
                    }
                }

                CarouselArrow {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    z: 2
                    theme: themeService
                    glyph: "‹"
                    label: "Módulo anterior"
                    onActivated: root.previousModule()
                }

                CarouselArrow {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    z: 2
                    theme: themeService
                    glyph: "›"
                    label: "Módulo siguiente"
                    onActivated: root.nextModule()
                }
            }

            // Componentes independientes.
            Component {
                id: controlComponent

                ControlPanel {
                    theme: themeService
                    service: quickControlsService

                    onKeyboardFocusRequested: root.requestModuleKeyboard()
                    onKeyboardFocusReleased: root.releaseModuleKeyboard()
                }
            }

            Component {
                id: notifComponent

                NotifCentre {
                    service: notifService
                    theme: themeService

                    onKeyboardFocusRequested: root.requestModuleKeyboard()
                    onKeyboardFocusReleased: root.releaseModuleKeyboard()
                }
            }

            Component {
                id: clockComponent

                TimerCentre {
                    service: clockService
                    theme: themeService

                    onKeyboardFocusRequested: root.requestModuleKeyboard()
                    onKeyboardFocusReleased: root.releaseModuleKeyboard()
                }
            }

            Component {
                id: clipboardComponent

                ClipboardHistory {
                    service: clipboardService
                    theme: themeService
                    onChosen: root.expanded = false
                    onEscapeRequest: root.expanded = false
                    onKeyboardFocusRequested: root.requestModuleKeyboard()
                }
            }

            Component {
                id: launcherComponent

                Launcher {
                    service: appService
                    theme: themeService

                    // notchExpanded se enlaza imperativamente en el
                    // onLoaded del Loader (el Component no ve el id
                    // modulePage del delegate).

                    onLaunched: root.expanded = false
                    onEscapeRequest: root.expanded = false
                    onKeyboardFocusRequested: root.requestModuleKeyboard()
                }
            }

            Component {
                id: themeComponent

                Themes {
                    theme: themeService
                }
            }

            Item {
                id: hoverZone

                anchors {
                    top: notch.top
                    horizontalCenter: notch.horizontalCenter
                }

                width: root.displayedNotchWidth
                height: root.displayedNotchHeight

                HoverHandler {
                    id: notchHover

                    onHoveredChanged: {
                        if (hovered) {
                            closeTimer.stop()
                            if (root.noticeVisible)
                                root.openFromNotice()
                            else
                                root.openModule("CENTRAL")
                        } else {
                            closeTimer.restart()
                        }
                    }
                }
            }

            Timer {
                id: closeTimer
                interval: 350
                repeat: false

                onTriggered: {
                    // Con el launcher abierto por teclado el notch no
                    // se cierra por hover-out: Esc o el atajo lo cierran.
                    if (root.currentModule === root.moduleIndex("APPS")
                        && root.expanded && launcherGrab.active)
                        return

                    // Tampoco mientras se escribe en un campo de módulo.
                    if (root.moduleInputFocused && root.expanded)
                        return

                    if (!notchHover.hovered)
                        root.expanded = false
                }
            }

            Timer {
                id: noticeStageTimer
                interval: 260
                repeat: false
                onTriggered: {
                    switch (root.noticePhase) {
                    case 1:
                        root.noticePhase = 2
                        interval = 280
                        restart()
                        break
                    case 2:
                        root.noticePhase = 3
                        interval = 140
                        restart()
                        break
                    case 3:
                        noticeDurationTimer.start()
                        break
                    case 4:
                        root.noticePhase = 5
                        interval = 280
                        restart()
                        break
                    case 5:
                        root.noticePhase = 6
                        interval = 300
                        restart()
                        break
                    case 6:
                        root.noticePhase = 0
                        root.displayNotice = null
                        notifService.finishCurrentNotice()
                        break
                    }
                }
            }

            Timer {
                id: noticeDurationTimer
                interval: root.displayNotice
                          && root.displayNotice.urgency === NotificationUrgency.Critical
                          ? 10000 : 5000
                repeat: false
                onTriggered: {
                    root.noticePhase = 4
                    noticeStageTimer.interval = 140
                    noticeStageTimer.restart()
                }
            }

            Connections {
                target: notifService

                function onCurrentNoticeChanged() {
                    noticeStageTimer.stop()
                    noticeDurationTimer.stop()

                    if (notifService.currentNotice) {
                        root.displayNotice = notifService.currentNotice
                        Qt.callLater(() => {
                            if (!notifService.currentNotice
                                || root.displayNotice !== notifService.currentNotice)
                                return
                            root.activeNoticeWidth = root.noticeDesiredWidth
                            root.noticePhase = 1
                            noticeStageTimer.interval = 300
                            noticeStageTimer.start()
                        })
                    } else if (root.noticePhase > 0) {
                        // Si ya se estaba cerrando, retoma desde su fase.
                        if (root.noticePhase < 4)
                            root.noticePhase = 4
                        noticeStageTimer.interval = 140
                        noticeStageTimer.start()
                    }
                }
            }

        }
    }

    PanelWindow {
        id: notificationWindow

        // Capa superior: las alertas se ven sobre apps a pantalla completa.
        WlrLayershell.layer: WlrLayer.Overlay
        screen: shell.targetScreen
        anchors {
            bottom: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        color: "transparent"
        implicitWidth: 400
        implicitHeight: shell.targetScreen ? shell.targetScreen.height : 900
        mask: Region {
            item: popupLayer
        }

        NotifPopups {
            id: popupLayer
            anchors {
                bottom: parent.bottom
                right: parent.right
                bottomMargin: 16
                rightMargin: 16
            }
            service: notifService
            timerService: clockService
            theme: themeService
        }
    }
    
    NotifService { id: notifService }
    TimerService {
        id: clockService
        notificationService: notifService
    }

    // Servicio de temas: escanea ~/.config/quickshell/themes,
    // define theme.colors (paleta activa) y aplica wallpapers.
    ThemeService { id: themeService }

    // System controls live outside the lazy-loaded carousel so an
    // active night-light process survives while CONTROL is off-screen.
    QuickControlsService { id: quickControlsService }

    // Grab de teclado de Hyprland hacia la barra: al abrir el
    // launcher la ventana recibe TODO el input del teclado aunque
    // el foco global esté en otra surface. Cuando el grab se libera
    // (click fuera, Esc, Enter) se cierra el launcher.
    HyprlandFocusGrab {
        id: launcherGrab

        windows: [barWindow]
        active: false

        onCleared: {
            if (root.expanded
                && root.currentModule === root.moduleIndex("APPS"))
                root.expanded = false
            else if (root.expanded && root.moduleInputFocused) {
                root.moduleInputFocused = false
                root.expanded = false
            }
        }
    }

    AppService {
        id: appService

        onLauncherToggled: root.openLauncher()
    }

    ClipboardService { id: clipboardService }

    PowerMenu {
        screen: shell.targetScreen
        theme: themeService
    }

    WallpaperPicker {
        id: wallpaperPicker
        screen: shell.targetScreen
        theme: themeService
    }

    IpcHandler {
        target: "wallpaperPicker"

        function toggle() {
            wallpaperPicker.toggle()
        }

        function open() {
            wallpaperPicker.open()
        }

        function close() {
            wallpaperPicker.close()
        }
    }

    // Página TEMAS del notch (SUPER+SHIFT+T):
    // qs -p ~/.config/quickshell/super ipc call themes toggle
    IpcHandler {
        target: "themes"

        function toggle() {
            const index = root.moduleIndex("TEMAS")
            if (root.expanded && root.currentModule === index) {
                root.expanded = false
                return
            }
            root.jumpToModule("TEMAS")
            root.expanded = true
        }

        function open() {
            root.jumpToModule("TEMAS")
            root.expanded = true
        }

        function close() {
            root.expanded = false
        }
    }
}

