import QtQml
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

QtObject {
    id: root

    // Segundos de vida cuando la app no indica una expiración.
    readonly property int defaultExpireSeconds: 300
    readonly property int transientExpireSeconds: 15

    property var history: []
    property var timeStamps: ({})
    property bool doNotDisturb: false
    property var notchQueue: []
    property var currentNotice: null
    property bool notchExpanded: false
    property var priorityPopups: []
    property var internalNotifications: []
    property var expiries: []
    property int revision: 0

    readonly property int unreadCount:
        history.filter(item => item && item.read === false).length
    readonly property bool hasUnreadUrgent:
        history.some(item => item && item.read === false
            && item.urgency === NotificationUrgency.Critical)

    // No molestar silencia todo menos lo crítico.
    onDoNotDisturbChanged: {
        if (!doNotDisturb)
            return
        notchQueue = notchQueue.filter(isCritical)
        if (currentNotice && !isCritical(currentNotice))
            currentNotice = null
    }

    onNotchExpandedChanged: {
        if (!notchExpanded)
            presentNextNotice()
    }

    readonly property var server: notificationServer
    readonly property var entries: {
        const _revision = revision
        const active = notificationServer.trackedNotifications.values.slice()
        const keys = active.map(n => root.keyFor(n))
        const archived = root.history.filter(item => keys.indexOf(item.key) < 0)
        return active.map(n => ({ key: root.keyFor(n),
            notification: n, appName: n.appName, summary: n.summary, body: n.body,
            urgency: n.urgency, image: n.image, timestamp: root.timestampFor(n),
            active: true, actions: n.actions, hasInlineReply: n.hasInlineReply,
            replyPlaceholder: n.inlineReplyPlaceholder }))
            .concat(archived.map(item => Object.assign({}, item,
                { active: false, actions: [], hasInlineReply: false })))
            .sort((a, b) => b.timestamp - a.timestamp)
    }

    function keyFor(n) { return n.appName + "|" + n.id }
    function timestampFor(n) { return timeStamps[keyFor(n)] || Date.now() }
    function isCritical(item) { return item.urgency === NotificationUrgency.Critical }
    function popupKeyFor(key) { return "critical|" + key }

    function persist() {
        const rows = history.slice(0, 100).map(item => ({
            key: item.key, appName: item.appName, summary: item.summary,
            body: item.body, urgency: item.urgency, timestamp: item.timestamp,
            image: item.image || "", read: item.read !== false
        }))
        history = rows
        historyFile.setText(JSON.stringify(rows))
    }

    function remove(key) {
        const notification = notificationServer.trackedNotifications.values
            .find(n => keyFor(n) === key)
        if (notification) notification.dismiss()
        history = history.filter(item => item.key !== key)
        notchQueue = notchQueue.filter(item => item.key !== key)
        removePriorityAlert(popupKeyFor(key))
        if (currentNotice && currentNotice.key === key)
            finishCurrentNotice()
        revision++
        persist()
    }

    function clear() {
        const all = notificationServer.trackedNotifications.values.slice()
        all.forEach(n => n.dismiss())
        history = []
        notchQueue = []
        currentNotice = null
        priorityPopups = priorityPopups.filter(item => item.alertKind !== "notification")
        revision++
        persist()
    }

    function presentNextNotice() {
        if (notchExpanded || currentNotice || !notchQueue.length)
            return
        currentNotice = notchQueue[0]
        notchQueue = notchQueue.slice(1)
    }

    function finishCurrentNotice() {
        if (notchExpanded || !notchQueue.length) {
            currentNotice = null
            return
        }
        currentNotice = notchQueue[0]
        notchQueue = notchQueue.slice(1)
    }

    function interruptNotice() {
        currentNotice = null
    }

    function clearNoticeQueue() {
        notchQueue = []
    }

    // La app o el usuario la cerraron: ya no hay nada que anunciar.
    function forgetClosedNotice(key) {
        expiries = expiries.filter(item => item.key !== key)
        removePriorityAlert(popupKeyFor(key))
        notchQueue = notchQueue.filter(item => item.key !== key)
        if (currentNotice && currentNotice.key === key)
            finishCurrentNotice()
    }

    function showPriorityAlert(alert) {
        priorityPopups = priorityPopups.filter(item => item.key !== alert.key)
        priorityPopups = priorityPopups.concat([alert])
    }

    function removePriorityAlert(key) {
        priorityPopups = priorityPopups.filter(item => item.key !== key)
    }

    function markAllRead() {
        if (unreadCount === 0)
            return
        history = history.map(item => Object.assign({}, item, { read: true }))
        revision++
        persist()
    }

    function markInternalNotification(summary, body) {
        internalNotifications = internalNotifications.concat([{
            summary: summary,
            body: body,
            expiresAt: Date.now() + 10000
        }])
    }

    // Lo crítico y lo residente quedan hasta que se descarten; 0 es
    // "no expira" en el protocolo y un valor negativo es "sin indicar".
    function scheduleExpiry(notification) {
        const key = keyFor(notification)
        const others = expiries.filter(item => item.key !== key)
        const timeout = notification.expireTimeout
        if (isCritical(notification) || notification.resident || timeout === 0) {
            expiries = others
            return
        }
        const seconds = timeout > 0 ? timeout
            : notification.transient ? transientExpireSeconds
            : defaultExpireSeconds
        expiries = others.concat([{
            key: key,
            notification: notification,
            at: Date.now() + seconds * 1000
        }])
    }

    property Timer expiryTimer: Timer {
        interval: 1000
        repeat: true
        running: root.expiries.length > 0
        onTriggered: {
            const now = Date.now()
            const due = root.expiries.filter(item => item.at <= now)
            root.expiries = root.expiries.filter(item => item.at > now)
            due.forEach(item => item.notification.expire())
        }
    }

    property FileView historyFile: FileView {
        path: Quickshell.dataPath("avisos.json")
        blockLoading: true
        onLoaded: {
            try {
                const data = JSON.parse(text())
                if (Array.isArray(data)) {
                    root.history = data.filter(item =>
                        item && typeof item === "object").slice(0, 100).map(item =>
                        Object.assign({}, item, { read: item.read !== false }))
                    root.revision++
                }
            } catch (e) { root.history = [] }
        }
    }

    property NotificationServer notificationServer: NotificationServer {
        bodySupported: true
        imageSupported: true
        actionsSupported: true
        inlineReplySupported: true

        onNotification: notification => {
            const now = Date.now()
            const key = root.keyFor(notification)
            const carriedOver = notification.lastGeneration
            const pendingInternal = root.internalNotifications.filter(item =>
                item.expiresAt > now)
            const internalIndex = pendingInternal.findIndex(item =>
                item.summary === notification.summary && item.body === notification.body)
            const isInternal = internalIndex >= 0
                || notification.appName === "Quickshell Timers"
            const previous = root.history.find(item => item.key === key)
            const isRead = carriedOver && previous
                ? previous.read !== false : false
            const timestamp = carriedOver && previous ? previous.timestamp : now
            // Tras reiniciar los ids vuelven a empezar: la entrada vieja
            // con la misma clave se conserva con otra clave.
            const recycledId = previous && !carriedOver && !root.timeStamps[key]
            const critical = root.isCritical(notification)
            if (internalIndex >= 0)
                pendingInternal.splice(internalIndex, 1)
            root.internalNotifications = pendingInternal
            root.timeStamps[key] = timestamp
            notification.tracked = true

            const others = root.history
                .map(item => recycledId && item.key === key
                    ? Object.assign({}, item, { key: key + "#" + item.timestamp })
                    : item)
                .filter(item => item.key !== key)
            root.history = notification.transient ? others
                : [{ key: key, appName: notification.appName,
                     summary: notification.summary, body: notification.body,
                     urgency: notification.urgency, timestamp: timestamp,
                     image: notification.image || "", read: isRead }]
                  .concat(others).slice(0, 100)
            root.revision++
            root.persist()
            root.scheduleExpiry(notification)
            notification.closed.connect(() => root.forgetClosedNotice(key))

            if (isInternal || carriedOver)
                return

            if (critical) {
                const popupKey = root.popupKeyFor(key)
                root.showPriorityAlert({
                    key: popupKey,
                    appName: notification.appName,
                    summary: notification.summary,
                    body: notification.body,
                    image: notification.image || "",
                    persistent: true,
                    alertKind: "notification"
                })
            }

            if (!root.doNotDisturb || critical) {
                root.notchQueue = root.notchQueue.concat([{
                    key: key, appName: notification.appName,
                    summary: notification.summary, body: notification.body,
                    urgency: notification.urgency,
                    image: notification.image || "", notification: notification
                }])
                root.presentNextNotice()
            }
        }
    }
}
