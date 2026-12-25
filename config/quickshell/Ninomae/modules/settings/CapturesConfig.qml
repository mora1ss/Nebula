import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Settings → Captures: screenshots (where they're saved) and recordings
ContentPage {
    ContentSection {
        title: Translation.tr("Screenshots")
        icon: "screenshot_region"
        spacing: 10
        ConfigSwitch {
            text: Translation.tr("Also save them to a folder")
            option: "regionSelector.save"
            tooltip: Translation.tr("They're always copied to the clipboard")
        }
        SettingRow {
            visible: Config.options.regionSelector.save
            text: Translation.tr("Folder")
            description: Translation.tr("Where screenshots are saved")
            ChipField {
                icon: "folder"
                Layout.preferredWidth: 320
                text: Config.options.regionSelector.saveDir
                onTextChanged: Config.options.regionSelector.saveDir = text
            }
            RippleButtonWithIcon {
                materialIcon: "folder_open"
                mainText: Translation.tr("Open")
                onClicked: Qt.openUrlExternally(`file://${Config.expandHome(Config.options.regionSelector.saveDir)}`)
            }
        }
    }
    ContentSection {
        title: Translation.tr("Recordings")
        icon: "radio_button_checked"
        spacing: 10
        SettingRow {
            text: Translation.tr("Folder")
            description: Translation.tr("Where screen recordings are saved")
            ChipField {
                icon: "folder"
                Layout.preferredWidth: 320
                text: Config.options.recorder.folder
                onTextChanged: Config.options.recorder.folder = text
            }
            RippleButtonWithIcon {
                materialIcon: "folder_open"
                mainText: Translation.tr("Open")
                onClicked: Qt.openUrlExternally(`file://${Config.expandHome(Config.options.recorder.folder)}`)
            }
        }
        ConfigSpinBox {
            text: Translation.tr("Count before it starts")
            description: Translation.tr("Seconds to get ready after you press Start, 0 for none")
            option: "recorder.countdown"
            from: 0
            to: 60
            suffix: "s"
        }
        ConfigComboBox {
            text: Translation.tr("Frame rate")
            description: ScreenRecorder.fpsLine(Config.options.recorder.fps)
            icon: "speed"
            options: ScreenRecorder.frameRates
            currentValue: Config.options.recorder.fps
            fallbackText: Translation.tr("%1 fps").arg(Config.options.recorder.fps)
            onSelected: v => Config.options.recorder.fps = v
        }
        ConfigSwitch {
            text: Translation.tr("Show the pointer")
            option: "recorder.cursor"
        }
    }
}
