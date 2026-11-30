import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Scope {
    id: manager

    property bool dndEnabled: false
    property bool lockedMode: false
    property var popupIds: []
    property int maxVisibleToasts: 5

    readonly property var trackedList: server.trackedNotifications ? server.trackedNotifications.values : []
    readonly property int totalCount: trackedList.length

    readonly property var visibleToasts: {
        if (dndEnabled || lockedMode || popupIds.length === 0) return []
        var result = []
        for (var i = 0; i < trackedList.length; i++) {
            var n = trackedList[i]
            if (n && popupIds.indexOf(n.id) !== -1) {
                result.push(n)
            }
        }
        return result
    }

    function showToast(notifId) {
        var next = popupIds.filter(function(id) { return id !== notifId })
        next.unshift(notifId)
        if (next.length > maxVisibleToasts) {
            next = next.slice(0, maxVisibleToasts)
        }
        popupIds = next
    }

    function hideToast(notifId) {
        if (popupIds.indexOf(notifId) !== -1) {
            popupIds = popupIds.filter(function(id) { return id !== notifId })
        }
    }

    function dismissNotification(notif) {
        if (!notif) return
        hideToast(notif.id)
        try {
            notif.dismiss()
        } catch(e) {}
    }

    function clearAll() {
        popupIds = []
        var copy = [...trackedList]
        for (var i = 0; i < copy.length; i++) {
            try {
                copy[i].dismiss()
            } catch(e) {}
        }
    }

    function toggleDnd() {
        dndEnabled = !dndEnabled
        if (dndEnabled) {
            popupIds = []
        }
    }

    function setLocked(isLocked) {
        lockedMode = isLocked
        if (isLocked) {
            popupIds = []
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: false
        actionsSupported: true
        actionIconsSupported: true
        imageSupported: true

        onNotification: n => {
            n.tracked = true
            if (!manager.dndEnabled && !manager.lockedMode) {
                manager.showToast(n.id)
            }
        }
    }
}
