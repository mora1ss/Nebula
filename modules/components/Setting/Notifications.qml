import QtQuick
import QtQuick.Layouts
import Qt.labs.platform
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import qs.modules.components.Bar

Item {
    id: root
    anchors.fill: parent

    readonly property var notif: SettingsConfig.notifications ?? ({})
    readonly property var game: SettingsConfig.gameMode ?? ({})
    readonly property bool popupsOn: root.notif.showBanners ?? true
    readonly property bool soundOn: root.notif.playSound ?? false
    readonly property string edgeMode: root.notif.edgeLight ?? "important"
    readonly property string soundName: (root.notif.soundPath ?? "") === "" ? "" : root.notif.soundPath.split("/").pop()
    readonly property bool popupItemPlaced: BarLayout.baseId(BarLayout.popupHostItem) === "popups"
    readonly property string popupWhere: {
        const mode = BarLayout.popupMode
        const host = BarLayout.popupHostItem
        if (mode === "island") {
            if (host === "")
                return I18n.t("ui.settings.notifications.island_clock", "An island under the clock")
            return root.popupItemPlaced ? I18n.t("ui.settings.notifications.island_item", "An island beside the Popups item")
                                        : I18n.t("ui.settings.notifications.island_bell", "An island beside the bell")
        }
        if (mode === "item") {
            const b = BarLayout.allBlocks.find(x => x.items.indexOf(host) >= 0)
            const where = b && b.edge === "bottom" ? I18n.t("ui.settings.notifications.dock", "the dock")
                                                   : I18n.t("ui.settings.notifications.bar", "the bar")
            return root.popupItemPlaced ? I18n.t("ui.settings.notifications.item_placed", { where: where })
                                        : I18n.t("ui.settings.notifications.bell_on", { where: where })
        }
        if (mode === "icon")
            return "Dock icons"
        return I18n.t("ui.settings.notifications.screen_corner", "The screen corner")
    }

    function patch(p) {
        SettingsConfig.notifications = Object.assign({}, SettingsConfig.notifications, p)
    }

    function patchGame(p) {
        SettingsConfig.gameMode = Object.assign({}, SettingsConfig.gameMode, p)
    }

    FileDialog {
        id: soundPicker
        title: I18n.t("setting.notifications.title_select_a_notification_sound_file", "Select a notification sound file")
        nameFilters: ["WAV files (*.wav)"]
        onAccepted: {
            root.patch({ soundPath: soundPicker.file.toString().replace(/^file:\/\//, "") })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    StageView {
        StagePage {
            stageId: "front"

            StageSwitchRow {
                icon: "do_not_disturb_on"
                title: I18n.t("setting.notifications.title_do_not_disturb", "Do not disturb")
                subtitle: I18n.t("setting.notifications.subtitle_hold_back_popups_they_still_reach_the_no", "Hold back popups; they still reach the notification center")
                checked: root.notif.doNotDisturb ?? false
                onToggled: on => root.patch({ doNotDisturb: on })
            }

            StageRow {
                icon: "sports_esports"
                title: I18n.t("setting.notifications.title_game_mode", "Game mode")
                subtitle: I18n.t("setting.notifications.subtitle_hides_the_bar_and_widgets_holds_back_pop", "Hides the bar and widgets, holds back popups")
                target: "game"

                CustomToogle {
                    isToggleOn: ServiceGameMode.active
                    onToggled: state => ServiceGameMode.active = state
                }
            }

            StageGap {}

            StageNavRow {
                icon: "chat_bubble"
                title: I18n.t("setting.notifications.title_popups", "Popups")
                subtitle: root.popupsOn ? root.popupWhere + " · " + (root.notif.popupTimeout ?? 5) + " s · " + (root.notif.maxVisible ?? 3) + " at once" : "Off"
                target: "popups"
            }

            StageNavRow {
                icon: "music_note"
                title: I18n.t("setting.notifications.title_sound", "Sound")
                subtitle: root.soundOn && root.soundName !== "" ? root.soundName : "No sound when something arrives"
                value: root.soundOn ? "On" : "Off"
                target: "sound"
            }

            StageNavRow {
                icon: "inbox"
                title: I18n.t("setting.notifications.title_notification_center", "Notification center")
                subtitle: I18n.t("setting.notifications.subtitle_where_every_notification_is_kept", "Where every notification is kept")
                value: (root.notif.showInCenter ?? true) ? "On" : "Off"
                target: "center"
            }

            StageNavRow {
                icon: "light_mode"
                title: I18n.t("setting.notifications.title_edge_light", "Edge light")
                subtitle: I18n.t("setting.notifications.subtitle_glow_the_screen_edge_when_something_arri", "Glow the screen edge when something arrives")
                value: ({ off: I18n.t("ui.settings.notifications.edge_off", "Off"),
                          important: I18n.t("ui.settings.notifications.edge_important", "Important"),
                          all: I18n.t("ui.settings.notifications.edge_all", "All") })[root.edgeMode]
                    ?? I18n.t("ui.settings.notifications.edge_off", "Off")
                target: "edge"
            }
        }

        StageLazy {
            stageId: "popups"

            StagePage {
                stageId: "popups"
                title: I18n.t("setting.notifications.title_popups_2", "Popups")

                StageSwitchRow {
                    title: I18n.t("setting.notifications.title_show_popups", "Show popups")
                    subtitle: I18n.t("setting.notifications.subtitle_new_notifications_pop_up_they_always_lan", "New notifications pop up; they always land in the center too")
                    checked: root.popupsOn
                    onToggled: on => root.patch({ showBanners: on })
                }

                StageRow {
                    enabled: root.popupsOn
                    title: I18n.t("setting.notifications.title_popups_open_from", "Popups open from")
                    subtitle: root.popupWhere

                    M3Button {
                        icon: "edit"
                        label: root.popupItemPlaced ? I18n.t("ui.settings.notifications.move_it", "Move it")
                                                    : I18n.t("ui.settings.notifications.place_it", "Place it")
                        onClicked: {
                            GlobalStates.settingsOpen = false
                            GlobalStates.openEdit("edges")
                        }
                    }
                }

                StageChoiceRow {
                    visible: !root.popupItemPlaced
                    enabled: root.popupsOn
                    title: I18n.t("setting.notifications.title_without_a_popups_item", "Without a Popups item")
                    subtitle: I18n.t("setting.notifications.subtitle_add_the_popups_item_to_a_bar_block_in_ed", "Add the Popups item to a bar block in edit mode to open them from there")
                    options: [{ value: "item", label: I18n.t("setting.notifications.label_from_the_bell", "From the bell"), icon: "notifications" }, { value: "icon", label: I18n.t("setting.notifications.label_dock_icons", "Dock icons"), icon: "apps" }]
                    current: (SettingsConfig.general?.notifPopupStyle ?? "item") === "icon" ? "icon" : "item"
                    onPicked: v => SettingsConfig.general = Object.assign({}, SettingsConfig.general, { notifPopupStyle: v })
                }

                StageChoiceRow {
                    enabled: root.popupsOn
                    title: I18n.t("setting.notifications.title_look", "Look")
                    options: [{ value: "cards", label: I18n.t("setting.notifications.label_cards", "Cards"), icon: "view_agenda" }, { value: "island", label: I18n.t("setting.notifications.label_island", "Island"), icon: "pill" }]
                    current: root.notif.popupLook ?? "cards"
                    onPicked: v => root.patch({ popupLook: v })
                }

                StageGap {}

                StageSliderRow {
                    enabled: root.popupsOn
                    title: I18n.t("setting.notifications.title_seconds_on_screen", "Seconds on screen")
                    subtitle: I18n.t("setting.notifications.subtitle_hovering_pauses_it", "Hovering pauses it")
                    from: 1
                    to: 30
                    step: 1
                    current: root.notif.popupTimeout ?? 5
                    format: v => Math.round(v) + " s"
                    onCommitted: v => root.patch({ popupTimeout: Math.round(v) })
                }

                StageSliderRow {
                    enabled: root.popupsOn
                    title: I18n.t("setting.notifications.title_cards_at_once", "Cards at once")
                    subtitle: I18n.t("setting.notifications.subtitle_the_rest_wait_behind_a_n_more_row", "The rest wait behind a +N more row")
                    from: 1
                    to: 5
                    step: 1
                    current: root.notif.maxVisible ?? 3
                    onCommitted: v => root.patch({ maxVisible: Math.round(v) })
                }

                StageGap {}

                StageSwitchRow {
                    enabled: root.popupsOn
                    title: I18n.t("setting.notifications.title_group_by_app", "Group by app")
                    subtitle: I18n.t("setting.notifications.subtitle_several_from_one_app_share_a_card_with_a", "Several from one app share a card with a count")
                    checked: root.notif.groupPopups ?? true
                    onToggled: on => root.patch({ groupPopups: on })
                }

                StageSwitchRow {
                    enabled: root.popupsOn
                    title: I18n.t("setting.notifications.title_keep_urgent_ones_until_dismissed", "Keep urgent ones until dismissed")
                    subtitle: I18n.t("setting.notifications.subtitle_like_low_battery", "Like low battery")
                    checked: root.notif.urgentSticky ?? true
                    onToggled: on => root.patch({ urgentSticky: on })
                }
            }
        }

        StageLazy {
            stageId: "sound"

            StagePage {
                stageId: "sound"
                title: I18n.t("setting.notifications.title_sound_2", "Sound")

                StageSwitchRow {
                    title: I18n.t("setting.notifications.title_play_a_sound", "Play a sound")
                    subtitle: I18n.t("setting.notifications.subtitle_when_a_notification_arrives", "When a notification arrives")
                    checked: root.soundOn
                    onToggled: on => root.patch({ playSound: on })
                }

                StageNavRow {
                    enabled: root.soundOn
                    icon: "audio_file"
                    title: I18n.t("setting.notifications.title_sound_file", "Sound file")
                    subtitle: I18n.t("setting.notifications.subtitle_wav_only_uncompressed_pcm", "WAV only (uncompressed PCM)")
                    value: root.soundName !== "" ? root.soundName : "Not set"
                    onClicked: {
                        GlobalStates.fileDialogOpen = true
                        soundPicker.open()
                    }
                }
            }
        }

        StageLazy {
            stageId: "center"

            StagePage {
                stageId: "center"
                title: I18n.t("setting.notifications.title_notification_center_2", "Notification center")

                StageSwitchRow {
                    title: I18n.t("setting.notifications.title_keep_notifications_in_the_center", "Keep notifications in the center")
                    subtitle: I18n.t("setting.notifications.subtitle_open_it_from_the_bell_in_the_bar", "Open it from the bell in the bar")
                    checked: root.notif.showInCenter ?? true
                    onToggled: on => root.patch({ showInCenter: on })
                }
            }
        }

        StageLazy {
            stageId: "edge"

            StagePage {
                stageId: "edge"
                title: I18n.t("setting.notifications.title_edge_light_2", "Edge light")

                StageNote { content: I18n.t("setting.notifications.content_the_screen_edge_glows_briefly_when_a_not", "The screen edge glows briefly when a notification arrives, handy when popups are hidden.") }

                StageChoiceRow {
                    title: I18n.t("setting.notifications.title_glow_for", "Glow for")
                    options: [{ value: "off", label: I18n.t("setting.notifications.label_off", "Off") }, { value: "important", label: I18n.t("setting.notifications.label_important", "Important"), icon: "priority_high" }, { value: "all", label: I18n.t("setting.notifications.label_all", "All") }]
                    current: root.edgeMode
                    onPicked: v => root.patch({ edgeLight: v })
                }

                StageFieldRow {
                    visible: root.edgeMode === "important"
                    icon: "star"
                    title: I18n.t("setting.notifications.title_important_apps", "Important apps")
                    subtitle: I18n.t("setting.notifications.subtitle_comma_separated_e_g_discord_telegram", "Comma separated, e.g. discord, telegram")
                    fieldIcon: "apps"
                    fieldWidth: 240
                    allowEmpty: true
                    text: Array.from(root.notif.edgeLightApps ?? []).join(", ")
                    placeholder: I18n.t("setting.notifications.placeholder_discord_telegram", "discord, telegram")
                    onSubmitted: t => root.patch({ edgeLightApps: t.split(",").map(x => x.trim()).filter(x => x.length > 0) })
                }
            }
        }

        StageLazy {
            stageId: "game"

            StagePage {
                stageId: "game"
                title: I18n.t("setting.notifications.title_game_mode_2", "Game mode")

                StageHero {
                    tone: ServiceGameMode.active ? "primary" : "plain"
                    icon: "sports_esports"
                    title: ServiceGameMode.active ? I18n.t("ui.settings.notifications.game_on", "Game mode is on")
                                                  : I18n.t("ui.settings.notifications.game_off", "Game mode is off")
                    subtitle: I18n.t("setting.notifications.subtitle_turn_it_off_again_with_your_settings_sho", "Turn it off again with your settings shortcut")

                    M3Button {
                        icon: ServiceGameMode.active ? "stop" : "play_arrow"
                        label: ServiceGameMode.active ? "Turn off" : I18n.t("ui.settings.notifications.turn_on", "Turn on")
                        onClicked: ServiceGameMode.active = !ServiceGameMode.active
                    }
                }

                StageHeading { text: I18n.t("setting.notifications.text_while_it_is_on", "While it is on") }



                StageSwitchRow {
                    title: I18n.t("setting.notifications.title_hide_widgets_and_dock", "Hide widgets and dock")
                    subtitle: I18n.t("setting.notifications.subtitle_desktop_widgets_the_dock_and_the_music_v", "Desktop widgets, the dock and the music visualizer")
                    checked: root.game.hideWidgets ?? true
                    onToggled: on => root.patchGame({ hideWidgets: on })
                }

                StageSwitchRow {
                    title: I18n.t("setting.notifications.title_do_not_disturb_2", "Do not disturb")
                    subtitle: I18n.t("setting.notifications.subtitle_popups_wait_they_still_reach_the_notific", "Popups wait; they still reach the notification center")
                    checked: root.game.dnd ?? true
                    onToggled: on => root.patchGame({ dnd: on })
                }

                StageSwitchRow {
                    title: I18n.t("setting.notifications.title_performance_tweaks", "Performance tweaks")
                    subtitle: I18n.t("setting.notifications.subtitle_no_blur_shadows_or_animations_your_hyprl", "No blur, shadows or animations; your Hyprland config reloads on exit")
                    checked: root.game.hyprPerf ?? true
                    onToggled: on => root.patchGame({ hyprPerf: on })
                }
            }
        }
    }
}
