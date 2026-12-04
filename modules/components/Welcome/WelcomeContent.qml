import Quickshell
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt.labs.platform
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import "../../MatrialShapes/" as MaterialShapes
import "../../MatrialShapes/material-shapes.js" as MaterialShapeFn

Item {
    id: root
    anchors.fill: parent

    signal closed

    property int step: 0
    property bool appsVisited: false
    property string appliedKey: ""

    readonly property int lastStep: root.steps.length - 1
    readonly property bool done: root.step === root.lastStep
    readonly property Item page: stack.children[root.step] ?? null

    readonly property var steps: [
        { shape: MaterialShapeFn.getCookie9Sided(), icon: "wallpaper",
          title: I18n.t("welcome.welcome_content.title_which_wallpaper_feels_like_home", "Which wallpaper feels like home?"),
          sub: I18n.t("ui.welcome.step_wallpaper_sub", "Every colour in Nebula comes from it, and you can swap it any time.") },
        { shape: MaterialShapeFn.getSunny(), icon: "contrast",
          title: I18n.t("welcome.welcome_content.title_light_or_dark", "Light or dark?"),
          sub: I18n.t("ui.welcome.step_contrast_sub", "The shell and the apps you pick next switch together.") },
        { shape: MaterialShapeFn.getFlower(), icon: "palette",
          title: I18n.t("welcome.welcome_content.title_how_much_colour", "How much colour?"),
          sub: I18n.t("ui.welcome.step_colour_sub", "Calm keeps things mostly grey. Vivid lets the wallpaper's colour run through everything.") },
        { shape: MaterialShapeFn.getClover4Leaf(), icon: "apps",
          title: I18n.t("welcome.welcome_content.title_which_apps_should_match", "Which apps should match?"),
          sub: I18n.t("ui.welcome.step_apps_sub", "Picked apps get new colours every time the wallpaper changes.") },
        { shape: MaterialShapeFn.getBurst(), icon: "interests",
          title: I18n.t("welcome.welcome_content.title_what_do_you_do_here_most", "What do you do here most?"),
          sub: I18n.t("ui.welcome.step_interests_sub", "Pick any. Each one turns on the parts of Nebula that help with it.") },
        { shape: MaterialShapeFn.getPuffy(), icon: "person",
          title: I18n.t("welcome.welcome_content.title_whos_this_desktop_for", "Who's this desktop for?"),
          sub: I18n.t("ui.welcome.step_profile_sub", "A picture and name for the lock screen, and a city for the weather. All optional.") },
        { shape: MaterialShapeFn.getCookie6Sided(), icon: "keyboard",
          title: I18n.t("welcome.welcome_content.title_last_one_your_shortcuts", "Last one: your shortcuts"),
          sub: I18n.t("ui.welcome.step_shortcuts_sub", "These four open the parts of Nebula you'll reach for every day.") },
        { shape: MaterialShapeFn.getCookie12Sided(), icon: "check",
          title: "", sub: "" }
    ]

    readonly property string prettyDir: {
        const home = Quickshell.env("HOME") ?? ""
        const dir = SettingsConfig.general.wallpaperDir ?? (home + "/Pictures/Wallpapers")
        return home !== "" && dir.startsWith(home) ? "~" + dir.slice(home.length) : dir
    }

    readonly property string colourName: {
        const s = SettingsConfig.theme.matugenScheme ?? "scheme-content"
        const named = { "scheme-neutral": "Calm", "scheme-content": "Balanced", "scheme-vibrant": "Vivid" }
        if (named[s])
            return named[s]
        const t = s.replace("scheme-", "").replace(/-/g, " ")
        return t.charAt(0).toUpperCase() + t.slice(1)
    }

    readonly property string finishTitle: {
        if (!root.appsVisited || !themeApps.scanned)
            return I18n.t("ui.welcome.all_set", "You're all set")
        if (themeApps.applying || !themeApps.applied)
            return I18n.t("ui.welcome.applying_colours", "Applying your colours")
        const n = themeApps.failed.length
        if (n > 0)
            return I18n.t("ui.welcome.apps_follow_wallpaper", { ok: themeApps.okCount, total: themeApps.resultList.length })
        return I18n.t("ui.welcome.all_set", "You're all set")
    }

    readonly property string finishSub: {
        if (root.appsVisited && themeApps.scanned && (themeApps.applying || !themeApps.applied))
            return I18n.t("ui.welcome.finish_writing", "Writing a colour file for each app you picked.")
        const n = themeApps.failed.length
        if (root.appsVisited && n > 0)
            return I18n.tn("ui.welcome.finish_needs_help", n)
        return I18n.t("ui.welcome.finish_default", "Change anything later in Settings, or run nebula setup to answer these again.")
    }

    readonly property var summary: {
        const mode = SettingsConfig.theme.matugenTheme ?? "dark"
        const on = Features.list.filter(f => Features.on(f.id)).length
        return [
            { icon: "wallpaper", text: root.fileName(Colors.sourceWallpaper || Colors.wallpaper) },
            { icon: "contrast",  text: I18n.t("ui.welcome.summary_colour", { mode: mode === "light" ? I18n.t("ui.welcome.light", "Light") : I18n.t("ui.welcome.dark", "Dark"), colour: root.colourName.toLowerCase() }) },
            !root.appsVisited
                ? { icon: "apps", text: I18n.t("welcome.welcome_content.text_apps_left_as_they_were", "Apps left as they were"), ok: false }
                : themeApps.applied && themeApps.failed.length > 0
                    ? { icon: "apps", text: I18n.t("ui.welcome.apps_follow", { ok: themeApps.okCount, total: themeApps.resultList.length }), ok: false }
                    : { icon: "apps", text: I18n.tn("ui.welcome.apps_follow_count", themeApps.pickedApps.length) },
            { icon: "widgets", text: I18n.t("ui.welcome.features_on", { on: on, total: Features.list.length }) },
            keybindStore.active || keybindStore.coveredByUser
                ? { icon: "keyboard", text: keybindStore.active ? I18n.t("ui.welcome.shortcuts_on", "Nebula's shortcuts are on") : I18n.t("ui.welcome.shortcuts_from_config", "Shortcuts come from your config") }
                : keybindStore.adding
                    ? { icon: "keyboard", text: I18n.t("welcome.welcome_content.text_adding_nebulas_shortcuts", "Adding Nebula's shortcuts"), ok: false }
                    : { icon: "keyboard", text: I18n.t("welcome.welcome_content.text_shortcuts_left_to_your_config", "Shortcuts left to your config"), ok: false }
        ]
    }

    function fileName(path) {
        const s = String(path ?? "")
        return s.substring(s.lastIndexOf("/") + 1)
    }

    function go(i) {
        const next = Math.max(0, Math.min(root.lastStep, i))
        if (next === root.step)
            return
        if (next === 3)
            root.appsVisited = true
        root.step = next
        root.forceActiveFocus()
        if (next === root.lastStep) {
            root.maybeApply()
            keybindStore.apply()
        }
    }

    function maybeApply() {
        if (!root.appsVisited || !themeApps.scanned)
            return
        const key = themeApps.pickedIds.slice().sort().join(",")
        if (key === root.appliedKey && themeApps.applied)
            return
        root.appliedKey = key
        themeApps.apply()
    }

    Connections {
        target: themeApps
        function onScannedChanged() {
            if (root.done)
                root.maybeApply()
        }
    }

    SetupApps {
        id: themeApps
    }

    SetupPalettes {
        id: paletteStore
    }

    SetupKeybinds {
        id: keybindStore
    }

    Component.onCompleted: {
        themeApps.scan()
        paletteStore.load()
        root.forceActiveFocus()
    }

    focus: true

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (root.done)
                root.closed()
            else
                root.go(root.step + 1)
            event.accepted = true
            return
        }
        if (event.key === Qt.Key_Escape) {
            if (root.step > 0 && !root.done)
                root.go(root.step - 1)
            else
                root.closed()
            event.accepted = true
            return
        }
        const n = event.key - Qt.Key_0
        if (n >= 1 && n <= 9 && root.page && root.page.pick && root.page.pick(n))
            event.accepted = true
    }

    onStepChanged: pageIn.restart()

    opacity: 0
    NumberAnimation on opacity { from: 0; to: 1; duration: 220; running: true }

    FolderDialog {
        id: folderPicker
        title: I18n.t("welcome.welcome_content.title_select_wallpaper_directory", "Select wallpaper directory")
        onAccepted: {
            SettingsConfig.general = Object.assign({}, SettingsConfig.general, {
                wallpaperDir: folder.toString().replace(/^file:\/\//, "")
            })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    Rectangle {
        anchors.fill: parent
        radius: 26
        color: Colors.surface
        border.width: 1
        border.color: Colors.outlineVariant
        Behavior on color { EffectsColorAnim {} }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 1
            spacing: 0

            Rectangle {
                id: art

                Layout.fillHeight: true
                Layout.preferredWidth: 380
                color: Colors.surfaceContainerLow
                topLeftRadius: 25
                bottomLeftRadius: 25
                Behavior on color { EffectsColorAnim {} }

                RowLayout {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.leftMargin: 28
                    anchors.topMargin: 26
                    spacing: 10

                    NebulaLogo {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 26
                        color: Colors.primary
                    }

                    CustomText {
                        content: I18n.t("welcome.welcome_content.content_nebula", "Nebula")
                        size: 19
                        weight: Font.Normal
                        family: SettingsConfig.general.displayFont ?? "Titan One"
                    }
                }

                MaterialShapes.ShapeCanvas {
                    id: shape
                    anchors.centerIn: parent
                    width: 280
                    height: 280
                    roundedPolygon: root.steps[root.step].shape
                    color: Colors.primaryContainer
                    rotation: root.step * 24
                    animation: SpatialAnim { speed: "slow" }
                    Behavior on rotation { SpatialAnim { speed: "slow" } }
                }

                MaterialIconSymbol {
                    anchors.centerIn: shape
                    content: root.steps[root.step].icon
                    iconSize: 92
                    fill: 1
                    customColor: Colors.primaryContainerText
                }

                Row {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 28
                    anchors.bottomMargin: 26
                    spacing: 6
                    visible: !root.done

                    KeyCap {
                        visible: (root.page?.keyTo ?? 0) > 0
                        key: (root.page?.keyFrom ?? 1) === (root.page?.keyTo ?? 1) ? String(root.page?.keyTo ?? 1) : (root.page?.keyFrom ?? 1) + "–" + (root.page?.keyTo ?? 1)
                    }

                    CustomText {
                        visible: (root.page?.keyTo ?? 0) > 0
                        anchors.verticalCenter: parent.verticalCenter
                        content: I18n.t("welcome.welcome_content.content_pick", "pick   ")
                        size: 12
                        customColor: Colors.outline
                    }

                    KeyCap { key: "Enter" }

                    CustomText {
                        anchors.verticalCenter: parent.verticalCenter
                        content: I18n.t("welcome.welcome_content.content_next", "next   ")
                        size: 12
                        customColor: Colors.outline
                    }

                    KeyCap { key: "Esc" }

                    CustomText {
                        anchors.verticalCenter: parent.verticalCenter
                        content: root.step === 0 ? "close" : "back"
                        size: 12
                        customColor: Colors.outline
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.topMargin: 28
                Layout.bottomMargin: 24
                Layout.leftMargin: 44
                Layout.rightMargin: 32
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    M3WavyProgressBar {
                        Layout.preferredWidth: 300
                        Layout.preferredHeight: 12
                        progress: (root.step + 1) / (root.lastStep + 1)
                        Behavior on progress { SpatialAnim {} }
                    }

                    CustomText {
                        content: root.done ? "Done" : (root.step + 1) + " of " + root.lastStep
                        size: 13
                        weight: 400
                        customColor: Colors.outline
                    }

                    Item { Layout.fillWidth: true }

                    M3Button {
                        visible: !root.done
                        size: "small"
                        variant: "text"
                        label: I18n.t("welcome.welcome_content.label_skip_setup", "Skip setup")
                        onClicked: root.closed()
                    }
                }

                ColumnLayout {
                    id: pageColumn

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: 26
                    spacing: 8

                    transform: Translate { id: shift }

                    CustomText {
                        Layout.fillWidth: true
                        content: root.done ? root.finishTitle : root.steps[root.step].title
                        size: 36
                        weight: Font.Normal
                        family: SettingsConfig.general.displayFont ?? "Titan One"
                        renderType: Text.QtRendering
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                    }

                    CustomText {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 14
                        content: root.done ? root.finishSub : root.steps[root.step].sub
                        size: 15
                        weight: 400
                        customColor: Colors.surfaceVariantText
                        wrapMode: Text.WordWrap
                    }

                    StackLayout {
                        id: stack

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        currentIndex: root.step

                        QuestionWallpaper {
                            folderLabel: root.prettyDir
                            onFolderRequested: {
                                GlobalStates.fileDialogOpen = true
                                folderPicker.open()
                            }
                        }

                        QuestionMode {
                            palettes: paletteStore
                        }

                        QuestionColour {
                            palettes: paletteStore
                        }

                        QuestionApps {
                            store: themeApps
                        }

                        QuestionInterests {}

                        QuestionYou {}

                        QuestionShortcuts {
                            keybinds: keybindStore
                        }

                        SetupFinishPage {
                            store: themeApps
                            appsVisited: root.appsVisited
                            summary: root.summary
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 14
                    spacing: 8

                    Item { Layout.fillWidth: true }

                    M3Button {
                        visible: root.step > 0 && !root.done
                        size: "small"
                        variant: "outlined"
                        label: I18n.t("welcome.welcome_content.label_back", "Back")
                        onClicked: root.go(root.step - 1)
                    }

                    M3Button {
                        visible: root.done
                        size: "small"
                        variant: "outlined"
                        label: I18n.t("welcome.welcome_content.label_start_over", "Start over")
                        onClicked: root.go(0)
                    }

                    M3Button {
                        size: "medium"
                        variant: "filled"
                        icon: root.done ? "rocket_launch" : root.step === root.lastStep - 1 ? "check" : "arrow_forward"
                        label: root.done ? I18n.t("ui.welcome.open_desktop", "Open my desktop")
                             : root.step === root.lastStep - 1 ? I18n.t("ui.welcome.finish", "Finish")
                             : I18n.t("ui.welcome.continue", "Continue")
                        onClicked: root.done ? root.closed() : root.go(root.step + 1)
                    }
                }
            }
        }
    }

    ParallelAnimation {
        id: pageIn
        NumberAnimation { target: pageColumn; property: "opacity"; from: 0; to: 1; duration: M3Motion.effects.defaultDuration; easing.type: Easing.OutCubic }
        NumberAnimation { target: shift; property: "y"; from: 16; to: 0; duration: M3Motion.effects.defaultDuration + 120; easing.type: Easing.OutCubic }
    }
}
