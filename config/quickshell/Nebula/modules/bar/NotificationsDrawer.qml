import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.sidebarRight.notifications
import qs.services
import QtQuick
import QtQuick.Layouts
import Quickshell

/**
 * Notifications drawer (Option A): anchored to the notifications icon.
 * Shows only notifications (separate from system/network dashboard).
 */
BarDrawerPopup {
    id: root
    openOnHover: false
    wanted: GlobalStates.notificationsPanelOpen

    Item {
        id: wrap
        implicitWidth: 420
        implicitHeight: Math.min(notifList.implicitHeight + 24, 620)

        GlassWell {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: wrap.implicitHeight
        }

        NotificationList {
            id: notifList
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12; topMargin: 12 }
            height: wrap.implicitHeight - 24
            animateHeightChanges: false
            animateCards: false
        }
    }
}
