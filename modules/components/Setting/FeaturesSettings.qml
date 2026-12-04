import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root
    anchors.fill: parent

    readonly property int onCount: Features.list.filter(f => Features.on(f.id)).length
    readonly property var general: SettingsConfig.general ?? ({})
    readonly property var genieInfo: Features.byId.genie
    readonly property bool genieOpenOn: root.general.genieOpen ?? true
    readonly property bool genieCloseOn: root.general.genieClose ?? true
    readonly property int genieOpenMs: root.general.genieOpenMs ?? 600
    readonly property int genieCloseMs: root.general.genieCloseMs ?? 520
    readonly property bool genieWsOn: root.general.genieWorkspace ?? true
    readonly property string genieWsStyle: ["glide", "carousel"].includes(root.general.genieWorkspaceStyle) ? root.general.genieWorkspaceStyle : "dot"
    readonly property bool geniePluginMissing: Features.genie && ServiceGenie.missing

    readonly property string genieSummary: {
        if (!Features.genie)
            return root.genieInfo.description
        const parts = []
        if (root.genieOpenOn)
            parts.push(I18n.t("ui.settings.features.opens_in", { ms: root.genieOpenMs }))
        if (root.genieCloseOn)
            parts.push(I18n.t("ui.settings.features.closes_in", { ms: root.genieCloseMs }))
        if (parts.length === 0)
            return I18n.t("ui.settings.features.both_off", "Opening and closing are both off")
        const s = parts.join(" · ")
        return s.charAt(0).toUpperCase() + s.slice(1)
    }

    function subtitleOf(f) {
        if (Features.missingTool(f.id))
            return I18n.t("ui.settings.features.needs_install", { pkg: f.pkg })
        return f.description
    }

    function patchGeneral(p) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
    }

    StageView {
        StagePage {
            stageId: "front"

            StageNote {
                content: I18n.t("ui.features.settings.note", {
                    on: root.onCount,
                    total: Features.list.length
                })
            }

            Repeater {
                model: Features.groups

                ColumnLayout {
                    id: group
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: 3

                    StageHeading { text: Features.groupLabel(group.modelData) }

                    Repeater {
                        model: Features.list.filter(f => f.group === group.modelData && f.id !== "genie")

                        StageSwitchRow {
                            required property var modelData
                            icon: modelData.icon
                            title: modelData.name
                            subtitle: root.subtitleOf(modelData)
                            tonal: Features.on(modelData.id)
                            checked: Features.on(modelData.id)
                            onToggled: on => Features.set(modelData.id, on)
                        }
                    }

                    StageRow {
                        visible: group.modelData === root.genieInfo.group
                        icon: root.genieInfo.icon
                        title: root.genieInfo.name
                        subtitle: root.genieSummary
                        tonal: Features.genie
                        target: "genie"

                        CustomToogle {
                            isToggleOn: Features.genie
                            onToggled: state => Features.set("genie", state)
                        }
                    }
                }
            }
        }

        StageLazy {
            stageId: "genie"

            StagePage {
                stageId: "genie"
                title: I18n.t("setting.features_settings.title_dock_genie", "Dock genie")

                StageHero {
                    tone: Features.genie ? "primary" : "plain"
                    icon: "auto_awesome"
                    title: Features.genie ? I18n.t("ui.settings.features.genie_on", "Dock genie is on")
                                          : I18n.t("ui.settings.features.genie_off", "Dock genie is off")
                    subtitle: I18n.t("setting.features_settings.subtitle_apps_pour_out_of_their_dock_icon_when_th", "Apps pour out of their dock icon when they open and back into it when they close")

                    M3Button {
                        icon: Features.genie ? "stop" : "play_arrow"
                        label: Features.genie ? "Turn off" : I18n.t("ui.settings.features.turn_on", "Turn on")
                        onClicked: Features.set("genie", !Features.genie)
                    }
                }

                StageNote {
                    visible: root.geniePluginMissing
                    content: I18n.t("setting.features_settings.content_the_genie_hyprland_plugin_is_not_install", "The genie Hyprland plugin is not installed. Build it with plugins/HyprGenie/build.sh, then turn Dock genie off and on again.")
                }

                StageChoiceRow {
                    enabled: Features.genie
                    title: I18n.t("setting.features_settings.title_style", "Style")
                    options: [{ value: "genie", label: I18n.t("setting.features_settings.label_genie", "Genie"), icon: "water_drop" }, { value: "shape", label: I18n.t("setting.features_settings.label_shape_morph", "Shape morph"), icon: "interests" }]
                    current: root.general.genieStyle ?? "genie"
                    onPicked: v => root.patchGeneral({ genieStyle: v })
                }

                StageHeading { text: I18n.t("setting.features_settings.text_opening", "Opening") }

                StageSwitchRow {
                    enabled: Features.genie
                    icon: "open_in_new"
                    title: I18n.t("setting.features_settings.title_open_from_the_dock", "Open from the dock")
                    subtitle: I18n.t("setting.features_settings.subtitle_apps_you_start_from_the_dock_pour_out_of", "Apps you start from the dock pour out of their icon")
                    checked: root.genieOpenOn
                    onToggled: on => root.patchGeneral({ genieOpen: on })
                }

                StageSwitchRow {
                    enabled: Features.genie && root.genieOpenOn
                    icon: "dashboard"
                    title: I18n.t("setting.features_settings.title_tiled_windows_rise_from_the_dock", "Tiled windows rise from the dock")
                    subtitle: I18n.t("setting.features_settings.subtitle_new_tiled_windows_opened_any_other_way_c", "New tiled windows opened any other way come out of their dock icon")
                    checked: root.general.genieTiled ?? true
                    onToggled: on => root.patchGeneral({ genieTiled: on })
                }

                StageSliderRow {
                    enabled: Features.genie && root.genieOpenOn
                    title: I18n.t("setting.features_settings.title_opening_time", "Opening time")
                    subtitle: I18n.t("setting.features_settings.subtitle_how_long_the_pour_out_of_the_icon_takes", "How long the pour out of the icon takes")
                    from: 200
                    to: 1500
                    step: 50
                    current: root.genieOpenMs
                    format: v => Math.round(v) + " ms"
                    onCommitted: v => root.patchGeneral({ genieOpenMs: Math.round(v) })
                }

                StageHeading { text: I18n.t("setting.features_settings.text_workspaces_and_moves", "Workspaces and moves") }

                StageSwitchRow {
                    enabled: Features.genie
                    icon: "view_carousel"
                    title: I18n.t("setting.features_settings.title_workspace_switch", "Workspace switch")
                    subtitle: I18n.t("setting.features_settings.subtitle_animate_changing_workspace_in_the_style", "Animate changing workspace in the style below")
                    checked: root.genieWsOn
                    onToggled: on => root.patchGeneral({ genieWorkspace: on })
                }

                StageChoiceRow {
                    enabled: Features.genie && root.genieWsOn
                    title: I18n.t("setting.features_settings.title_workspace_style", "Workspace style")
                    options: [{ value: "dot", label: I18n.t("setting.features_settings.label_into_the_bar", "Into the bar"), icon: "trip_origin" }, { value: "glide", label: I18n.t("setting.features_settings.label_glide", "Glide"), icon: "swipe" }, { value: "carousel", label: I18n.t("setting.features_settings.label_carousel_hop", "Carousel hop"), icon: "view_carousel" }]
                    current: root.genieWsStyle
                    onPicked: v => root.patchGeneral({ genieWorkspaceStyle: v })
                }

                StageNote {
                    visible: root.genieWsStyle === "dot"
                    content: I18n.t("setting.features_settings.content_windows_pour_into_the_old_workspace_dot", "Windows pour into the old workspace dot and out of the new one in your genie style. This needs a workspaces item in the bar.")
                }

                StageNote {
                    visible: root.genieWsStyle === "glide"
                    content: I18n.t("setting.features_settings.content_each_window_slides_on_its_own_spring_the", "Each window slides on its own spring, the leading window first, then settles.")
                }

                StageNote {
                    visible: root.genieWsStyle === "carousel"
                    content: I18n.t("setting.features_settings.content_the_desktop_zooms_out_to_show_workspaces", "The desktop zooms out to show workspaces side by side, glides to the next one and zooms back in.")
                }

                StageSliderRow {
                    enabled: Features.genie && root.genieWsOn
                    title: I18n.t("setting.features_settings.title_workspace_switch_time", "Workspace switch time")
                    subtitle: root.genieWsStyle === "dot"
                        ? "How long each window takes; new windows start a third of the way in"
                        : I18n.t("ui.settings.features.switch_time", "How long the whole switch takes")
                    from: 200
                    to: 1500
                    step: 50
                    current: root.general.genieWorkspaceMs ?? 500
                    format: v => Math.round(v) + " ms"
                    onCommitted: v => root.patchGeneral({ genieWorkspaceMs: Math.round(v) })
                }

                StageSwitchRow {
                    visible: root.genieWsStyle === "glide"
                    enabled: Features.genie && root.genieWsOn
                    icon: "rotate_right"
                    title: I18n.t("setting.features_settings.title_lean_in_flight", "Lean in flight")
                    subtitle: I18n.t("setting.features_settings.subtitle_windows_tilt_away_and_shrink_a_little_wh", "Windows tilt away and shrink a little while they travel")
                    checked: root.general.genieGlideLean ?? true
                    onToggled: on => root.patchGeneral({ genieGlideLean: on })
                }

                StageSliderRow {
                    visible: root.genieWsStyle === "carousel"
                    enabled: Features.genie && root.genieWsOn
                    title: I18n.t("setting.features_settings.title_zoom_out", "Zoom out")
                    subtitle: I18n.t("setting.features_settings.subtitle_how_far_the_desktop_pulls_back_mid_switc", "How far the desktop pulls back mid-switch")
                    from: 10
                    to: 45
                    step: 1
                    current: root.general.genieCarouselZoom ?? 27
                    format: v => Math.round(v) + "%"
                    onCommitted: v => root.patchGeneral({ genieCarouselZoom: Math.round(v) })
                }

                StageSwitchRow {
                    visible: root.genieWsStyle === "carousel"
                    enabled: Features.genie && root.genieWsOn
                    icon: "label"
                    title: I18n.t("setting.features_settings.title_workspace_cards", "Workspace cards")
                    subtitle: I18n.t("setting.features_settings.subtitle_show_a_card_and_the_workspace_name_behin", "Show a card and the workspace name behind each workspace while zoomed out")
                    checked: root.general.genieCarouselCards ?? true
                    onToggled: on => root.patchGeneral({ genieCarouselCards: on })
                }

                StageSwitchRow {
                    enabled: Features.genie
                    icon: "swap_horiz"
                    title: I18n.t("setting.features_settings.title_window_moves", "Window moves")
                    subtitle: I18n.t("setting.features_settings.subtitle_tiled_windows_that_swap_or_move_travel_i", "Tiled windows that swap or move travel in your style")
                    checked: root.general.genieMove ?? true
                    onToggled: on => root.patchGeneral({ genieMove: on })
                }

                StageSliderRow {
                    enabled: Features.genie && (root.general.genieMove ?? true)
                    title: I18n.t("setting.features_settings.title_move_time", "Move time")
                    subtitle: I18n.t("setting.features_settings.subtitle_how_long_a_window_takes_to_reach_its_new", "How long a window takes to reach its new tile")
                    from: 150
                    to: 1500
                    step: 50
                    current: root.general.genieMoveMs ?? 450
                    format: v => Math.round(v) + " ms"
                    onCommitted: v => root.patchGeneral({ genieMoveMs: Math.round(v) })
                }

                StageHeading { text: I18n.t("setting.features_settings.text_minimize", "Minimize") }

                StageSwitchRow {
                    enabled: Features.genie
                    icon: "minimize"
                    title: I18n.t("setting.features_settings.title_minimize_into_the_dock", "Minimize into the dock")
                    subtitle: I18n.t("setting.features_settings.subtitle_minimized_windows_pour_into_their_dock_i", "Minimized windows pour into their dock icon and back out when you click it")
                    checked: root.general.genieMinimize ?? true
                    onToggled: on => root.patchGeneral({ genieMinimize: on })
                }

                StageSwitchRow {
                    enabled: Features.genie
                    icon: "ads_click"
                    title: I18n.t("setting.features_settings.title_click_a_focused_app_to_minimize_it", "Click a focused app to minimize it")
                    subtitle: I18n.t("setting.features_settings.subtitle_clicking_the_dock_icon_of_the_window_you", "Clicking the dock icon of the window you're using hides it, like a taskbar")
                    checked: root.general.genieClickMinimize ?? true
                    onToggled: on => root.patchGeneral({ genieClickMinimize: on })
                }

                StageNote {
                    content: I18n.t("setting.features_settings.content_for_a_shortcut_bind_a_key_to_quickshell", "For a shortcut, bind a key to quickshell:minimize, for example hl.bind(\"SUPER + M\", hl.dsp.global(\"quickshell:minimize\")).")
                }

                StageHeading { text: I18n.t("setting.features_settings.text_overview_and_edit_mode", "Overview and edit mode") }

                StageSwitchRow {
                    enabled: Features.genie
                    icon: "overview"
                    title: I18n.t("setting.features_settings.title_fly_windows_into_the_overview", "Fly windows into the overview")
                    subtitle: I18n.t("setting.features_settings.subtitle_your_windows_shrink_into_the_overviews_p", "Your windows shrink into the overview's preview when it opens and fly back out when it closes")
                    checked: root.general.genieOverview ?? true
                    onToggled: on => root.patchGeneral({ genieOverview: on })
                }

                StageSwitchRow {
                    enabled: Features.genie
                    icon: "edit"
                    title: I18n.t("setting.features_settings.title_step_windows_back_in_edit_mode", "Step windows back in edit mode")
                    subtitle: I18n.t("setting.features_settings.subtitle_windows_shrink_toward_the_middle_and_dim", "Windows shrink toward the middle and dim while you edit the bar, dock and widgets")
                    checked: root.general.genieRecede ?? true
                    onToggled: on => root.patchGeneral({ genieRecede: on })
                }

                StageHeading { text: I18n.t("setting.features_settings.text_closing", "Closing") }

                StageSwitchRow {
                    enabled: Features.genie
                    icon: "move_to_inbox"
                    title: I18n.t("setting.features_settings.title_close_into_the_dock", "Close into the dock")
                    subtitle: I18n.t("setting.features_settings.subtitle_closing_an_apps_window_pours_it_back_int", "Closing an app's window pours it back into its dock icon")
                    checked: root.genieCloseOn
                    onToggled: on => root.patchGeneral({ genieClose: on })
                }

                StageSliderRow {
                    enabled: Features.genie && root.genieCloseOn
                    title: I18n.t("setting.features_settings.title_closing_time", "Closing time")
                    subtitle: I18n.t("setting.features_settings.subtitle_how_long_the_pour_back_into_the_icon_tak", "How long the pour back into the icon takes")
                    from: 200
                    to: 1500
                    step: 50
                    current: root.genieCloseMs
                    format: v => Math.round(v) + " ms"
                    onCommitted: v => root.patchGeneral({ genieCloseMs: Math.round(v) })
                }
            }
        }
    }
}
