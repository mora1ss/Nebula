import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Bar
import qs.modules.components.LockScreen

Item {
    id: root
    anchors.fill: parent

    readonly property string loginName: Quickshell.env("USER") || "user"
    readonly property string shownName: SettingsConfig.profileName || root.loginName
    readonly property string avatar: SettingsConfig.general.profile ?? ""
    readonly property string greetingStyle: SettingsConfig.general.greetingStyle ?? "time"
    readonly property bool lockAvatar: (SettingsConfig.lockscreen ?? ({})).showAvatar ?? true
    readonly property string displayFamily: SettingsConfig.general.displayFont ?? "Titan One"
    readonly property bool focusing: ServiceFocus.phase === "focus" || ServiceFocus.phase === "break"
    readonly property string mode: root.focusing ? "focus" : ServiceNotification.dnd ? "quiet" : "available"
    readonly property var modes: [
        { value: "available", label: I18n.t("setting.profile_settings.label_available", "Available"), icon: "check_circle", hint: I18n.t("setting.profile_settings.hint_everything_works_as_usual", "Everything works as usual"), tone: Colors.primary },
        { value: "focus", label: I18n.t("setting.profile_settings.label_focus", "Focus"), icon: "timer", hint: I18n.t("setting.profile_settings.hint_starts_a_focus_session", "Starts a focus session"), tone: Colors.tertiary },
        { value: "quiet", label: I18n.t("setting.profile_settings.label_quiet", "Quiet"), icon: "do_not_disturb_on", hint: I18n.t("setting.profile_settings.hint_turns_on_do_not_disturb", "Turns on Do not disturb"), tone: Colors.error }
    ]
    readonly property var currentMode: root.modes.find(m => m.value === root.mode) ?? root.modes[0]
    readonly property var logoIds: {
        const out = []
        for (const b of BarLayout.allBlocks)
            for (const id of b.items)
                if (BarLayout.baseId(id) === "logo")
                    out.push(id)
        return out
    }
    readonly property bool barAvatar: root.logoIds.length > 0
        && root.logoIds.every(id => (BarLayout.opt(id, "look") ?? "chip") === "avatar")
    readonly property int profileWidgets: {
        const w = SettingsConfig.widgets ?? ({})
        return ["showProfileBadge", "showProfileDay", "showProfileStatus", "showProfileMachine",
                "showProfileShape", "showProfileRings"].filter(k => w[k] === true).length
    }
    readonly property int photoPlaces: [root.lockAvatar, root.barAvatar, root.profileWidgets > 0].filter(x => x).length

    function setGeneral(patch) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, patch)
    }

    function setLock(patch) {
        SettingsConfig.lockscreen = Object.assign({}, SettingsConfig.lockscreen ?? ({}), patch)
    }

    function setMode(m) {
        if (m === "focus") {
            if (!root.focusing)
                ServiceFocus.startFocus()
            return
        }
        if (root.focusing)
            ServiceFocus.stop()
        ServiceNotification.setDnd(m === "quiet")
    }

    function setBarAvatar(on) {
        for (const id of root.logoIds)
            BarLayout.setOption(id, "look", on ? "avatar" : "chip")
    }

    function pickPhoto() {
        imagePicker.openPicker(root.avatar)
    }

    ImageFilePicker {
        id: imagePicker
        pickerTitle: "Select profile image"
        onAccepted: path => root.setGeneral({ profile: path })
    }

    StageView {
        id: stages

        StagePage {
            stageId: "front"

            Item {
                id: hero
                Layout.fillWidth: true
                Layout.preferredHeight: 210

                RoundedImage {
                    anchors.fill: parent
                    radius: 28
                    source: WallpaperTheme.wallpaperScreen
                    sourceSize: Qt.size(1280, 720)
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 28
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Qt.alpha(Colors.surface, 0.92) }
                        GradientStop { position: 0.55; color: Qt.alpha(Colors.surface, 0.72) }
                        GradientStop { position: 1; color: Qt.alpha(Colors.surface, 0.15) }
                    }
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 16
                    implicitWidth: statusRow.implicitWidth + 24
                    implicitHeight: 32
                    radius: 16
                    color: Qt.alpha(Colors.surface, 0.72)

                    RowLayout {
                        id: statusRow
                        anchors.centerIn: parent
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 8
                            Layout.preferredHeight: 8
                            radius: 4
                            color: root.currentMode.tone
                            Behavior on color { EffectsColorAnim {} }
                        }

                        CustomText { content: root.currentMode.label; size: 12; weight: 500 }
                    }
                }

                RowLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 26
                    anchors.rightMargin: 26
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 24

                    Item {
                        Layout.preferredWidth: 128
                        Layout.preferredHeight: 128

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -5
                            radius: width / 2
                            color: Colors.primary
                        }

                        LockShapeImage {
                            anchors.fill: parent
                            source: root.avatar
                            shapeName: "circle"
                            sourceSize: 256
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        CustomText {
                            content: I18n.t("setting.profile_settings.content_lock_screen_greeting", "Lock screen greeting")
                            size: 12
                            weight: 500
                            font.letterSpacing: 1.2
                            font.capitalization: Font.AllUppercase
                            customColor: Colors.primary
                        }

                        CustomText {
                            Layout.fillWidth: true
                            content: LockSession.greeting + ", " + root.shownName
                            family: root.displayFamily
                            renderType: Text.QtRendering
                            size: 30
                            elide: Text.ElideRight
                        }

                        RowLayout {
                            Layout.topMargin: 8
                            spacing: 8

                            M3Button {
                                icon: "photo_camera"
                                label: I18n.t("setting.profile_settings.label_change_photo", "Change photo")
                                onClicked: root.pickPhoto()
                            }

                            M3Button {
                                variant: "tonal"
                                icon: "edit"
                                label: I18n.t("setting.profile_settings.label_edit_name", "Edit name")
                                onClicked: stages.push("name")
                            }
                        }
                    }
                }
            }

            StageGap {}

            StageNavRow {
                icon: "badge"
                title: I18n.t("setting.profile_settings.title_display_name", "Display name")
                subtitle: I18n.t("setting.profile_settings.subtitle_shown_in_the_shell_and_on_the_lock_scree", "Shown in the shell and on the lock screen")
                value: root.shownName
                target: "name"
            }

            StageNavRow {
                icon: "waving_hand"
                title: I18n.t("setting.profile_settings.title_greeting", "Greeting")
                subtitle: I18n.t("setting.profile_settings.subtitle_how_the_lock_and_login_screens_say_hello", "How the lock and login screens say hello")
                value: ({ time: I18n.t("ui.settings.profile.time_of_day", "Time of day"),
                          hello: I18n.t("ui.lock.hello", "Hello"), custom: "Custom" })[root.greetingStyle] ?? ""
                target: "greeting"
            }

            StageNavRow {
                icon: "language"
                title: I18n.t("settings.language.title", "Language")
                subtitle: I18n.t("settings.language.subtitle", "Choose the language used in the shell")
                value: I18n.languageName(SettingsConfig.general.language)
                target: "language"
            }

            StageNavRow {
                icon: root.currentMode.icon
                title: I18n.t("setting.profile_settings.title_status", "Status")
                subtitle: root.currentMode.hint
                value: root.currentMode.label
                target: "status"
            }

            StageNavRow {
                icon: "image"
                title: I18n.t("setting.profile_settings.title_where_your_photo_shows", "Where your photo shows")
                subtitle: I18n.t("setting.profile_settings.subtitle_lock_screen_login_screen_bar_logo_widget", "Lock screen, login screen, bar logo, widgets")
                value: I18n.t("ui.settings.profile.of_four", { count: root.photoPlaces })
                target: "photo"
            }
        }

        StageLazy {
            stageId: "name"

            StagePage {
                stageId: "name"
                title: I18n.t("setting.profile_settings.title_display_name_2", "Display name")

                StageFieldRow {
                    icon: "badge"
                    title: I18n.t("setting.profile_settings.title_display_name_3", "Display name")
                    subtitle: I18n.t("setting.profile_settings.subtitle_empty_uses_your_login_name", "Empty uses your login name, ") + root.loginName
                    fieldIcon: "person"
                    allowEmpty: true
                    text: SettingsConfig.general.displayName ?? ""
                    placeholder: root.loginName
                    onSubmitted: t => root.setGeneral({ displayName: t })
                }
            }
        }

        StageLazy {
            stageId: "greeting"

            StagePage {
                stageId: "greeting"
                title: I18n.t("setting.profile_settings.title_greeting_2", "Greeting")

                StageChoiceRow {
                    title: I18n.t("setting.profile_settings.title_say", "Say")
                    options: [{ value: "time", label: I18n.t("setting.profile_settings.label_time_of_day", "Time of day"), icon: "schedule" }, { value: "hello", label: I18n.t("setting.profile_settings.label_hello", "Hello"), icon: "waving_hand" }, { value: "custom", label: I18n.t("setting.profile_settings.label_custom", "Custom"), icon: "edit" }]
                    current: root.greetingStyle
                    onPicked: v => root.setGeneral({ greetingStyle: v })
                }

                StageFieldRow {
                    visible: root.greetingStyle === "custom"
                    title: I18n.t("setting.profile_settings.title_your_greeting", "Your greeting")
                    subtitle: I18n.t("setting.profile_settings.subtitle_followed_by_your_name", "Followed by your name")
                    text: SettingsConfig.general.greetingText ?? ""
                    placeholder: I18n.t("setting.profile_settings.placeholder_welcome_back", "Welcome back")
                    onSubmitted: t => root.setGeneral({ greetingText: t })
                }
            }
        }

        StageLazy {
            stageId: "language"

            StagePage {
                stageId: "language"
                title: I18n.t("settings.language.title", "Language")

                Repeater {
                    model: I18n.languageCodes

                    StageRow {
                        required property string modelData
                        readonly property string code: modelData
                        readonly property bool current: I18n.resolvedLanguage(SettingsConfig.general.language) === code
                        icon: "language"
                        title: I18n.languageName(code)
                        subtitle: code === "en" ? I18n.t("settings.language.english", "English")
                                 : code === "pt" ? I18n.t("settings.language.portuguese", "Português")
                                 : code
                        tonal: current
                        clickable: !current
                        value: current ? "✓" : ""
                        onClicked: root.setGeneral({ language: code })
                    }
                }
            }
        }

        StageLazy {
            stageId: "status"

            StagePage {
                stageId: "status"
                title: I18n.t("setting.profile_settings.title_status_2", "Status")

                Repeater {
                    model: root.modes

                    StageRow {
                        required property var modelData
                        readonly property bool current: modelData.value === root.mode
                        icon: modelData.icon
                        title: modelData.label
                        subtitle: modelData.hint
                        tonal: current
                        clickable: !current
                        value: current ? "Now" : ""
                        onClicked: root.setMode(modelData.value)
                    }
                }
            }
        }

        StageLazy {
            stageId: "photo"

            StagePage {
                stageId: "photo"
                title: I18n.t("setting.profile_settings.title_photo", "Photo")

                StageRow {
                    icon: "image"
                    title: root.avatar !== "" ? root.avatar.split("/").pop() : "No photo"
                    subtitle: I18n.t("setting.profile_settings.subtitle_square_images_look_best", "Square images look best")

                    M3Button {
                        variant: "tonal"
                        icon: "delete"
                        label: I18n.t("setting.profile_settings.label_remove", "Remove")
                        visible: root.avatar !== ""
                        onClicked: root.setGeneral({ profile: "" })
                    }

                    M3Button {
                        icon: "folder_open"
                        label: I18n.t("setting.profile_settings.label_choose", "Choose")
                        onClicked: root.pickPhoto()
                    }
                }

                StageHeading { text: I18n.t("setting.profile_settings.text_show_my_photo_on", "Show my photo on") }

                StageSwitchRow {
                    icon: "lock"
                    title: I18n.t("setting.profile_settings.title_lock_screen", "Lock screen")
                    subtitle: I18n.t("setting.profile_settings.subtitle_next_to_the_clock_in_the_layouts_that_ha", "Next to the clock, in the layouts that have one")
                    checked: root.lockAvatar
                    onToggled: on => root.setLock({ showAvatar: on })
                }

                StageSwitchRow {
                    enabled: root.logoIds.length > 0
                    icon: "token"
                    title: I18n.t("setting.profile_settings.title_bar_logo", "Bar logo")
                    subtitle: root.logoIds.length > 0
                        ? I18n.t("ui.settings.profile.photo_sub", "Your photo instead of the Nebula logo")
                        : I18n.t("ui.settings.profile.photo_hint", "Add the Nebula logo item to your bar to use this")
                    checked: root.barAvatar
                    onToggled: on => root.setBarAvatar(on)
                }

                StageNavRow {
                    icon: "widgets"
                    title: I18n.t("setting.profile_settings.title_desktop_widgets", "Desktop widgets")
                    subtitle: root.profileWidgets === 0
                        ? I18n.t("ui.settings.profile.no_widgets", "No profile widgets on your desktop yet")
                        : I18n.tn("ui.settings.profile.widgets", root.profileWidgets)
                    value: root.profileWidgets === 0 ? "Add" : "Manage"
                    onClicked: GlobalStates.settingsPage = 3
                }
            }
        }
    }
}
