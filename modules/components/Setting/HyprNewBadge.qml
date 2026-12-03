import QtQuick
import qs.modules.utils
import qs.modules.customComponents
import qs.modules.settings

Rectangle {
    implicitWidth: badgeText.implicitWidth + 12
    implicitHeight: 18
    radius: 9
    color: Colors.tertiaryContainer

    CustomText {
        id: badgeText
        anchors.centerIn: parent
        content: I18n.t("setting.hypr_new_badge.content_new", "New")
        size: 10
        weight: 600
        customColor: Colors.tertiaryContainerText
    }
}
