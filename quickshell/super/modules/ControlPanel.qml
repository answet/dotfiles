import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Widgets

FocusScope {
    id: root

    width: theme ? theme.metrics.moduleWidth : 420
    implicitWidth: width
    implicitHeight: content.implicitHeight
                    + (theme ? theme.metrics.moduleVerticalPadding : 24)
    height: implicitHeight
    property real preferredHeight: implicitHeight
    property var theme: null
    property var service: null
    property string expandedSection: ""
    property var pendingWifiNetwork: null
    property string wifiError: ""
    property string wifiPassword: ""
    // El shell lo enlaza: true si esta página está visible y abierta.
    property bool notchExpanded: false

    signal keyboardFocusRequested()
    signal keyboardFocusReleased()

    // Oculta, la página no escanea redes ni conserva la clave; el
    // shell ya liberó el teclado.
    onNotchExpandedChanged: {
        if (!notchExpanded) {
            cancelPasswordEntry(false)
            if (wifiDevice && wifiDevice.scannerEnabled)
                wifiDevice.scannerEnabled = false
        } else if (expandedSection === "wifi" && wifiDevice
                   && Networking.wifiEnabled) {
            wifiDevice.scannerEnabled = true
        }
    }

    readonly property color textColor: theme ? theme.colors.text : "#e6e6e6"
    readonly property color mutedColor: theme ? theme.secondaryText : "#ababab"
    readonly property color bgColor: theme ? theme.colors.bg : "#000000"
    readonly property color hoverColor: theme ? theme.surfaceHover : "#262626"
    readonly property color dividerColor: theme ? theme.colors.divider : "#292929"
    readonly property color accentColor: theme ? theme.colors.accent : "#ffffff"
    readonly property color dangerColor: theme ? theme.colors.danger : "#f38ba8"
    readonly property color fieldColor: theme ? theme.colors.field : "#181818"
    readonly property color surfaceColor: theme ? theme.surface : "#141414"
    readonly property color strongColor: theme ? theme.surfaceStrong : "#333333"
    readonly property color activeColor: theme ? theme.surfaceActive : "#303030"
    readonly property color activeLineColor: theme ? theme.activeLine : "#8c8c8c"

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var player: Mpris.players.values.find(p => p.isPlaying)
                                   || Mpris.players.values[0] || null
    readonly property var wifiDevice: Networking.devices.values.find(device => device.type === DeviceType.Wifi) || null
    readonly property var wiredDevices: Networking.devices.values.filter(device => device.type === DeviceType.Wired)
    readonly property var ethernetDevice: wiredDevices.length > 0 ? wiredDevices[0] : null
    readonly property var wifiNetworks: wifiDevice ? wifiDevice.networks.values.slice().sort((a, b) => {
        if (a.connected !== b.connected)
            return a.connected ? -1 : 1
        return b.signalStrength - a.signalStrength
    }) : []
    readonly property var audioSinks: Pipewire.nodes.values.filter(node => node.isSink && !node.isStream && node.audio)
    readonly property var audioSources: Pipewire.nodes.values.filter(node => !node.isSink && !node.isStream && node.audio)

    function toggleWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled
        if (!Networking.wifiEnabled && wifiDevice)
            wifiDevice.scannerEnabled = false
        else if (expandedSection === "wifi")
            startWifiScan()
    }

    function toggleEthernet(device) {
        const target = device || ethernetDevice
        if (!target || !target.hasLink || !target.network)
            return
        if (target.connected)
            target.disconnect()
        else
            target.network.connect()
    }

    function toggleMute(node) {
        if (node && node.audio)
            node.audio.muted = !node.audio.muted
    }

    function openSection(name) {
        expandedSection = expandedSection === name ? "" : name
        cancelPasswordEntry(true)
        wifiError = ""
        if (expandedSection === "wifi" && wifiDevice && Networking.wifiEnabled)
            wifiDevice.scannerEnabled = true
        else if (wifiDevice && wifiDevice.scannerEnabled)
            wifiDevice.scannerEnabled = false
    }

    function wifiSecurityLabel(security) {
        switch (security) {
        case WifiSecurityType.Open: return "Abierta"
        case WifiSecurityType.Sae: return "WPA3"
        case WifiSecurityType.Wpa2Psk: return "WPA2"
        case WifiSecurityType.WpaPsk: return "WPA"
        case WifiSecurityType.Owe: return "Enhanced Open"
        case WifiSecurityType.Wpa2Eap: return "WPA2 empresa"
        case WifiSecurityType.WpaEap: return "WPA empresa"
        case WifiSecurityType.StaticWep:
        case WifiSecurityType.DynamicWep: return "WEP"
        default: return "Segura"
        }
    }

    function wifiNeedsPassword(security) {
        return security === WifiSecurityType.WpaPsk
            || security === WifiSecurityType.Wpa2Psk
            || security === WifiSecurityType.Sae
    }

    function connectWifi(network) {
        if (!network || network.stateChanging)
            return
        wifiError = ""
        if (!network.connected && !network.known
            && wifiNeedsPassword(network.security)) {
            wifiPassword = ""
            pendingWifiNetwork = network
            focusPasswordField()
            return
        }

        cancelPasswordEntry(true)
        if (network.connected)
            network.disconnect()
        else
            network.connect()
    }

    function focusPasswordField() {
        keyboardFocusRequested()
        Qt.callLater(() => {
            if (pendingWifiNetwork)
                passwordInput.forceActiveFocus()
        })
    }

    function cancelPasswordEntry(releaseKeyboard) {
        const wasEntering = pendingWifiNetwork !== null
        pendingWifiNetwork = null
        wifiPassword = ""
        if (wasEntering && releaseKeyboard)
            keyboardFocusReleased()
    }

    function submitWifiPassword() {
        if (!pendingWifiNetwork || wifiPassword.length === 0)
            return
        pendingWifiNetwork.connectWithPsk(wifiPassword)
        cancelPasswordEntry(true)
    }

    function formatTime(seconds) {
        if (!Number.isFinite(seconds) || seconds < 0)
            return "0:00"
        // Los streams en vivo informan duraciones absurdas.
        if (seconds >= 360000)
            return "--:--"
        const secs = String(Math.floor(seconds % 60)).padStart(2, "0")
        if (seconds >= 3600)
            return Math.floor(seconds / 3600) + ":"
                + String(Math.floor(seconds / 60) % 60).padStart(2, "0") + ":" + secs
        return Math.floor(seconds / 60) + ":" + secs
    }

    function seekPlayer(x, width) {
        if (player && player.positionSupported && player.length > 0 && width > 0)
            player.position = player.length * Math.max(0, Math.min(1, x / width))
    }

    Component.onDestruction: {
        if (wifiDevice && wifiDevice.scannerEnabled)
            wifiDevice.scannerEnabled = false
    }

    PwObjectTracker {
        objects: root.audioSinks.concat(root.audioSources)
    }

    Timer {
        interval: 1000
        repeat: true
        running: !!root.player && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }

    component QuickTile: Item {
        id: tile
        property string icon: ""
        property string title: ""
        property string subtitle: ""
        property bool selected: false
        property bool expandable: false
        signal clicked()
        signal detailClicked()

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: tileMouse.containsMouse ? root.hoverColor
                 : tile.selected ? root.activeColor : root.surfaceColor
            border.width: tile.selected ? 1 : 0
            border.color: root.activeLineColor
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Rectangle {
            id: tileIcon
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            height: 32
            radius: 16
            color: tile.selected ? root.accentColor : root.strongColor
            Text {
                anchors.centerIn: parent
                text: tile.icon
                color: tile.selected ? root.bgColor
                     : tile.enabled ? root.textColor : root.mutedColor
                font.pixelSize: 17
            }
        }
        Column {
            anchors.left: tileIcon.right
            anchors.leftMargin: 9
            anchors.right: tile.expandable ? detailButton.left : parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Text {
                width: parent.width
                text: tile.title
                color: tile.enabled ? root.textColor : root.mutedColor
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: tile.subtitle
                textFormat: Text.PlainText
                color: root.mutedColor
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }
        MouseArea {
            id: tileMouse
            anchors.fill: parent
            anchors.rightMargin: tile.expandable ? 32 : 0
            hoverEnabled: true
            enabled: tile.enabled
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: tile.clicked()
        }
        Rectangle {
            id: detailButton
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 36
            radius: 8
            visible: tile.expandable
            color: detailMouse.containsMouse ? root.strongColor : "transparent"
            Text { anchors.centerIn: parent; text: "›"; color: root.textColor; font.pixelSize: 18 }
            MouseArea {
                id: detailMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tile.detailClicked()
            }
        }
    }

    component ValueSlider: Item {
        id: slider
        property string icon: ""
        property string label: ""
        property string valueText: ""
        property real value: 0
        property bool available: true
        signal moved(real value)
        property bool dragging: false
        property real dragValue: 0
        readonly property real shownValue: dragging ? dragValue : value
        readonly property real textInset: icon ? 28 : 0
        height: 36

        Text { anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: slider.icon; color: slider.available ? root.textColor : root.mutedColor; font.pixelSize: 18 }
        Text { anchors.left: parent.left; anchors.leftMargin: slider.textInset; anchors.top: parent.top; text: slider.label; color: root.mutedColor; font.pixelSize: 11 }
        Text { anchors.right: parent.right; anchors.top: parent.top; text: slider.available ? slider.valueText : "No disponible"; color: root.textColor; font.pixelSize: 11; font.weight: Font.DemiBold }
        Rectangle {
            id: track
            anchors.left: parent.left
            anchors.leftMargin: slider.textInset
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            height: 6
            radius: 3
            color: root.strongColor
            Rectangle {
                width: track.width * Math.max(0, Math.min(1, slider.shownValue))
                height: parent.height
                radius: parent.radius
                color: slider.available ? root.accentColor : root.mutedColor
            }
            Rectangle {
                width: 14
                height: 14
                radius: 7
                x: Math.max(0, Math.min(track.width - width, track.width * slider.shownValue - width / 2))
                anchors.verticalCenter: parent.verticalCenter
                color: slider.available ? root.accentColor : root.mutedColor
                visible: slider.available
            }
            MouseArea {
                anchors.fill: parent
                anchors.topMargin: -8
                anchors.bottomMargin: -8
                enabled: slider.available
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                function setValue(mouseX) {
                    const next = Math.max(0, Math.min(1, mouseX / track.width))
                    slider.dragValue = next
                    slider.moved(next)
                }
                onPressed: mouse => { slider.dragging = true; setValue(mouse.x) }
                onPositionChanged: mouse => { if (pressed) setValue(mouse.x) }
                onReleased: slider.dragging = false
                onCanceled: slider.dragging = false
            }
        }
    }

    Column {
        id: content
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 10
        spacing: 8

        Item {
            width: parent.width
            height: 26
            Text {
                anchors.centerIn: parent
                text: root.expandedSection ? root.sectionTitle(root.expandedSection) : "CENTRAL"
                color: root.textColor
                font.pixelSize: 13
                font.letterSpacing: 2
                font.weight: Font.DemiBold
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                height: 26
                radius: 13
                visible: root.expandedSection !== ""
                color: closeSectionMouse.containsMouse ? root.strongColor : root.hoverColor
                Text { anchors.centerIn: parent; text: "×"; color: root.textColor; font.pixelSize: 17 }
                MouseArea {
                    id: closeSectionMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    Accessible.name: "Volver a Central"
                    Accessible.role: Accessible.Button
                    onClicked: root.openSection(root.expandedSection)
                }
            }
        }

        Grid {
            width: parent.width
            columns: 2
            columnSpacing: 8
            rowSpacing: 8
            visible: root.expandedSection === ""

            QuickTile {
                width: (parent.width - parent.columnSpacing) / 2
                height: 52
                icon: "󰤨"
                title: "Wi-Fi"
                subtitle: root.wifiNetworks.find(network => network.connected)?.name || (Networking.wifiEnabled ? "Activado" : "Desactivado")
                selected: Networking.wifiEnabled
                expandable: true
                onClicked: root.openSection("wifi")
                onDetailClicked: root.openSection("wifi")
            }
            QuickTile {
                width: (parent.width - parent.columnSpacing) / 2
                height: 52
                icon: "󰈀"
                title: "Ethernet"
                subtitle: root.ethernetDevice
                          ? (root.ethernetDevice.connected ? "Conectado" : (root.ethernetDevice.hasLink ? "Cable conectado" : "Sin cable"))
                          : "No detectado"
                selected: !!(root.ethernetDevice && root.ethernetDevice.connected)
                enabled: !!root.ethernetDevice
                expandable: true
                onClicked: root.toggleEthernet()
                onDetailClicked: root.openSection("ethernet")
            }
            QuickTile {
                width: (parent.width - parent.columnSpacing) / 2
                height: 52
                icon: root.source && root.source.audio && root.source.audio.muted ? "󰍭" : "󰍬"
                title: "Entrada"
                subtitle: root.source ? (root.source.description || root.source.nickname || "Entrada de audio") : "Sin micrófono"
                selected: !!(root.source && root.source.audio && !root.source.audio.muted)
                expandable: true
                onClicked: root.toggleMute(root.source)
                onDetailClicked: root.openSection("input")
            }
            QuickTile {
                width: (parent.width - parent.columnSpacing) / 2
                height: 52
                icon: root.sink && root.sink.audio && root.sink.audio.muted ? "󰝟" : "󰕾"
                title: "Salida"
                subtitle: root.sink ? (root.sink.description || root.sink.nickname || "Salida de audio") : "Sin salida de audio"
                selected: !!(root.sink && root.sink.audio && !root.sink.audio.muted)
                expandable: true
                onClicked: root.toggleMute(root.sink)
                onDetailClicked: root.openSection("output")
            }
        }

        QuickTile {
            readonly property bool gameOn: !!(root.service && root.service.gameModeActive)
            width: parent.width
            height: 52
            visible: root.expandedSection === ""
            enabled: !!root.service && !root.service.gameModeBusy
            icon: "󰊴"
            title: "Game Mode"
            subtitle: gameOn ? "Activado · sin efectos, GameMode y sin bloqueo"
                             : "Desactivado · SUPER + G"
            selected: gameOn
            onClicked: root.service.toggleGameMode()
        }

        // El atajo SUPER + G cambia el estado desde afuera: se relee
        // mientras la Central está abierta.
        Timer {
            interval: 2000
            repeat: true
            running: root.notchExpanded && !!root.service
            triggeredOnStart: true
            onTriggered: root.service.refreshGameMode()
        }

        Rectangle {
            width: parent.width
            height: slidersColumn.implicitHeight + 20
            radius: 12
            color: root.surfaceColor
            visible: root.expandedSection === ""

            Column {
                id: slidersColumn
                x: 12
                y: 10
                width: parent.width - 24
                spacing: 8

                ValueSlider {
                    width: parent.width
                    icon: "󰕾"
                    label: "Volumen"
                    value: root.sink && root.sink.audio ? root.sink.audio.volume : 0
                    valueText: Math.round(value * 100) + "%"
                    available: !!(root.sink && root.sink.audio)
                    onMoved: value => {
                        if (root.sink && root.sink.audio) {
                            root.sink.audio.volume = value
                            root.sink.audio.muted = false
                        }
                    }
                }
                Row {
                    id: nightRow
                    width: parent.width
                    height: 36
                    spacing: 12
                    readonly property bool nightOn: !!(root.service && root.service.nightLightEnabled)
                    Rectangle {
                        width: 122
                        height: 34
                        anchors.verticalCenter: parent.verticalCenter
                        radius: 9
                        color: nightMouse.containsMouse ? root.strongColor
                             : nightRow.nightOn ? root.activeColor : root.hoverColor
                        border.width: nightRow.nightOn ? 1 : 0
                        border.color: root.activeLineColor
                        Text { anchors.centerIn: parent; text: "󰖔  Luz nocturna"; color: root.textColor; font.pixelSize: 12; font.weight: Font.Medium }
                        MouseArea {
                            id: nightMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.name: "Luz nocturna"
                            Accessible.role: Accessible.Button
                            onClicked: root.service && root.service.setNightLightEnabled(!root.service.nightLightEnabled)
                        }
                    }
                    ValueSlider {
                        width: parent.width - 134
                        icon: ""
                        label: "Temperatura"
                        value: root.service ? (root.service.nightLightTemperature - 2500) / 3500 : 0.43
                        valueText: root.service ? root.service.nightLightTemperature + " K" : ""
                        available: !!root.service
                        onMoved: value => root.service.setNightLightTemperature(2500 + value * 3500)
                    }
                }
                Text {
                    width: parent.width
                    visible: !!(root.service && root.service.nightLightError)
                    text: root.service ? root.service.nightLightError : ""
                    color: root.dangerColor
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        Rectangle {
            id: detailPanel
            width: parent.width
            // Crece con la lista, hasta cuatro filas visibles.
            readonly property int visibleRows: Math.max(1, Math.min(4, root.detailModel.length))
            height: root.expandedSection
                    ? 54 + visibleRows * 41 + (root.pendingWifiNetwork ? 44 : 0) : 0
            visible: root.expandedSection !== ""
            radius: 12
            color: root.surfaceColor
            clip: true

            Row {
                id: detailActions
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                height: 28
                spacing: 6
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - toggleButton.width - scanButton.width - 12
                    text: root.detailSubtitle
                    color: root.mutedColor
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
                ChipButton {
                    theme: root.theme
                    id: scanButton
                    width: root.expandedSection === "wifi" ? 62 : 0
                    visible: width > 0
                    label: "Buscar"
                    onClicked: root.startWifiScan()
                }
                ChipButton {
                    theme: root.theme
                    id: toggleButton
                    width: root.expandedSection === "wifi" ? 74 : 0
                    visible: width > 0
                    label: Networking.wifiEnabled ? "Apagar" : "Encender"
                    onClicked: root.toggleWifi()
                }
            }

            ListView {
                id: detailList
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: detailActions.bottom
                anchors.bottom: passwordRow.top
                anchors.margins: 8
                clip: true
                spacing: 3
                boundsBehavior: Flickable.StopAtBounds
                model: root.detailModel
                delegate: Item {
                    id: deviceRow
                    required property var modelData
                    width: detailList.width
                    height: 38
                    readonly property var device: modelData
                    readonly property bool wifiMode: root.expandedSection === "wifi"
                    readonly property bool ethernetMode: root.expandedSection === "ethernet"
                    readonly property bool audioMode: root.expandedSection === "input" || root.expandedSection === "output"
                    readonly property bool current: ((wifiMode || ethernetMode) && device.connected)
                                                    || (audioMode && root.isCurrentAudio(device))
                    Rectangle {
                        anchors.fill: parent
                        radius: 9
                        color: rowMouse.containsMouse ? root.hoverColor
                             : deviceRow.current ? root.activeColor : "transparent"
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.right: rowAction.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: deviceRow.wifiMode
                              ? (deviceRow.device.name + "  ·  " + root.wifiSecurityLabel(deviceRow.device.security))
                              : deviceRow.ethernetMode
                                ? (deviceRow.device.network ? deviceRow.device.network.name : deviceRow.device.name)
                                : (deviceRow.device.description || deviceRow.device.nickname || deviceRow.device.name)
                        textFormat: Text.PlainText
                        color: root.textColor
                        font.pixelSize: 13
                        font.weight: deviceRow.current ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }
                    Text {
                        id: rowAction
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: deviceRow.wifiMode ? (deviceRow.device.connected ? "Desconectar" : "Conectar")
                              : deviceRow.ethernetMode
                                ? (deviceRow.device.connected ? "Conectado" : (deviceRow.device.hasLink ? "Conectar" : "Sin cable"))
                                : root.isCurrentAudio(deviceRow.device) ? "Activo" : "Elegir"
                        color: deviceRow.current ? root.accentColor : root.mutedColor
                        font.pixelSize: 11
                    }
                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (deviceRow.wifiMode) root.connectWifi(deviceRow.device)
                            else if (deviceRow.ethernetMode) root.toggleEthernet(deviceRow.device)
                            else if (root.expandedSection === "input") Pipewire.preferredDefaultAudioSource = deviceRow.device
                            else if (root.expandedSection === "output") Pipewire.preferredDefaultAudioSink = deviceRow.device
                        }
                    }
                    Connections {
                        target: deviceRow.device
                        ignoreUnknownSignals: true
                        function onConnectionFailed(reason) {
                            if (deviceRow.wifiMode)
                                root.wifiError = "No se pudo conectar a " + deviceRow.device.name
                        }
                    }
                }
            }

            Rectangle {
                id: passwordRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: root.pendingWifiNetwork ? 8 : 0
                height: root.pendingWifiNetwork ? 36 : 0
                visible: height > 0
                radius: 9
                color: root.fieldColor
                border.width: 1
                border.color: passwordInput.activeFocus ? root.activeLineColor : root.dividerColor
                TextInput {
                    id: passwordInput
                    anchors.left: parent.left
                    anchors.right: connectButton.left
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    color: root.textColor
                    font.pixelSize: 13
                    verticalAlignment: TextInput.AlignVCenter
                    echoMode: TextInput.Password
                    text: root.wifiPassword
                    onTextChanged: root.wifiPassword = text
                    Keys.onReturnPressed: root.submitWifiPassword()
                    Keys.onEnterPressed: root.submitWifiPassword()
                    Keys.onEscapePressed: root.cancelPasswordEntry(true)
                    TapHandler { onTapped: root.focusPasswordField() }
                    Text { anchors.verticalCenter: parent.verticalCenter; visible: !parent.text; text: "Contraseña de red"; color: root.mutedColor; font.pixelSize: 12 }
                }
                ChipButton {
                    theme: root.theme
                    id: connectButton
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: 72
                    label: "Conectar"
                    onClicked: root.submitWifiPassword()
                }
            }
        }

        Text {
            width: parent.width
            visible: root.expandedSection === "wifi" && !!root.wifiError
            text: root.wifiError
            color: root.dangerColor
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
        }

        Rectangle {
            id: mediaCard
            width: parent.width
            height: root.expandedSection === "" ? 94 : 0
            visible: height > 0
            radius: 12
            color: root.surfaceColor

            ClippingRectangle {
                id: mediaArt
                x: 10
                y: 10
                width: 48
                height: 48
                radius: 9
                color: root.theme ? root.theme.colors.artBg : "#111111"

                Text {
                    anchors.centerIn: parent
                    visible: artImage.status !== Image.Ready
                    text: "󰝚"
                    color: root.mutedColor
                    font.pixelSize: 22
                }
                Image {
                    id: artImage
                    anchors.fill: parent
                    source: root.player ? root.player.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                }
            }
            Column {
                anchors.left: mediaArt.right
                anchors.leftMargin: 10
                anchors.right: mediaControls.left
                anchors.rightMargin: 8
                anchors.verticalCenter: mediaArt.verticalCenter
                spacing: 2
                Text { width: parent.width; textFormat: Text.PlainText; text: root.player ? (root.player.trackTitle || "Título desconocido") : "Nada en reproducción"; color: root.textColor; font.pixelSize: 13; font.weight: Font.DemiBold; elide: Text.ElideRight }
                Text { width: parent.width; textFormat: Text.PlainText; text: root.player ? (root.player.trackArtist || root.player.identity || "") : "Abre un reproductor para empezar"; color: root.mutedColor; font.pixelSize: 11; elide: Text.ElideRight }
            }
            Row {
                id: mediaControls
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: mediaArt.verticalCenter
                spacing: 4
                Repeater {
                    model: ["previous", "play", "next"]
                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool primary: modelData === "play"
                        anchors.verticalCenter: parent.verticalCenter
                        width: primary ? 38 : 30
                        height: primary ? 38 : 30
                        radius: height / 2
                        color: primary ? root.accentColor
                             : mediaButtonMouse.containsMouse ? root.strongColor : "transparent"
                        opacity: root.player ? 1 : 0.45
                        Text {
                            anchors.centerIn: parent
                            text: modelData === "previous" ? "󰒮" : modelData === "next" ? "󰒭" : (root.player && root.player.isPlaying ? "󰏤" : "󰐊")
                            color: parent.primary ? root.bgColor : root.textColor
                            font.pixelSize: parent.primary ? 18 : 16
                        }
                        MouseArea {
                            id: mediaButtonMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: root.player ? Qt.PointingHandCursor : Qt.ArrowCursor
                            Accessible.name: modelData === "previous" ? "Pista anterior"
                                           : modelData === "next" ? "Pista siguiente" : "Reproducir o pausar"
                            Accessible.role: Accessible.Button
                            onClicked: {
                                if (!root.player) return
                                if (modelData === "previous" && root.player.canGoPrevious) root.player.previous()
                                else if (modelData === "next" && root.player.canGoNext) root.player.next()
                                else if (modelData === "play" && root.player.canTogglePlaying) root.player.togglePlaying()
                            }
                        }
                    }
                }
            }
            Row {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.bottomMargin: 9
                height: 14
                spacing: 8
                Text { width: 46; anchors.verticalCenter: parent.verticalCenter; text: root.player ? root.formatTime(root.player.position) : "0:00"; color: root.mutedColor; font.pixelSize: 11 }
                Rectangle {
                    id: progressTrack
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 108
                    height: 4
                    radius: 2
                    color: root.strongColor
                    Rectangle { width: parent.width * (root.player && root.player.length > 0 ? Math.max(0, Math.min(1, root.player.position / root.player.length)) : 0); height: parent.height; radius: parent.radius; color: root.accentColor }
                    MouseArea {
                        anchors.fill: parent
                        anchors.topMargin: -6
                        anchors.bottomMargin: -6
                        enabled: !!(root.player && root.player.positionSupported && root.player.length > 0)
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onPressed: mouse => root.seekPlayer(mouse.x, width)
                    }
                }
                Text { width: 46; anchors.verticalCenter: parent.verticalCenter; horizontalAlignment: Text.AlignRight; text: root.player ? root.formatTime(root.player.length) : "0:00"; color: root.mutedColor; font.pixelSize: 11 }
            }
        }

    }

    readonly property var detailModel: {
        if (expandedSection === "wifi") return wifiNetworks
        if (expandedSection === "ethernet") return wiredDevices
        if (expandedSection === "input") return audioSources
        if (expandedSection === "output") return audioSinks
        return []
    }
    readonly property string detailSubtitle: {
        if (expandedSection === "wifi") return Networking.wifiEnabled ? "Redes disponibles" : "Wi-Fi está apagado"
        if (expandedSection === "ethernet") return ethernetDevice && ethernetDevice.hasLink ? "Conexión por cable" : "Conecta un cable Ethernet"
        if (expandedSection === "input") return "Elegir dispositivo de entrada"
        if (expandedSection === "output") return "Elegir dispositivo de salida"
        return ""
    }

    function sectionTitle(section) {
        if (section === "wifi") return "WI-FI"
        if (section === "ethernet") return "ETHERNET"
        if (section === "input") return "ENTRADA"
        if (section === "output") return "SALIDA"
        return "CENTRAL"
    }

    function startWifiScan() {
        if (wifiDevice && Networking.wifiEnabled) {
            wifiDevice.scannerEnabled = false
            Qt.callLater(() => {
                if (root.expandedSection === "wifi" && root.wifiDevice)
                    root.wifiDevice.scannerEnabled = true
            })
        }
    }

    function isCurrentAudio(node) {
        return expandedSection === "input"
            ? source && source.id === node.id
            : sink && sink.id === node.id
    }
}
