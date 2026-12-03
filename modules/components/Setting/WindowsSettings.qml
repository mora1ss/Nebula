import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.services
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: root
    anchors.fill: parent

    readonly property string layout: String(ServiceHyprConfig.value("general.layout", "dwindle"))
    readonly property var gapsOut: {
        const g = ServiceHyprConfig.value("general.gaps_out", 20)
        return typeof g === "object" ? g : { top: g, right: g, bottom: g, left: g }
    }
    readonly property string layoutName: ({ dwindle: "Dwindle", master: "Master", scrolling: "Scrolling", monocle: "Monocle" })[root.layout] ?? root.layout

    StageView {
        StagePage {
            stageId: "front"

            WindowPreview {
                Layout.fillWidth: true
                Layout.preferredHeight: 200
            }

            HyprTargetRow { area: "windows" }

            HyprChoiceRow {
                title: I18n.t("setting.windows_settings.title_tiling", "Tiling")
                subtitle: I18n.t("setting.windows_settings.subtitle_how_new_windows_share_the_screen", "How new windows share the screen")
                path: "general.layout"
                fallback: "dwindle"
                model: [
                    { value: "dwindle", label: I18n.t("setting.windows_settings.label_dwindle", "Dwindle"), icon: "splitscreen_right" },
                    { value: "master", label: I18n.t("setting.windows_settings.label_master", "Master"), icon: "view_quilt" },
                    { value: "scrolling", label: I18n.t("setting.windows_settings.label_scrolling", "Scrolling"), icon: "view_carousel" },
                    { value: "monocle", label: I18n.t("setting.windows_settings.label_monocle", "Monocle"), icon: "crop_square" }
                ]
            }

            StageGap {}

            StageNavRow {
                icon: "space_bar"
                title: I18n.t("setting.windows_settings.title_gaps", "Gaps")
                subtitle: I18n.t("setting.windows_settings.subtitle_between_windows_floating_windows_and_the", "Between windows, floating windows and the screen edges")
                value: ServiceHyprConfig.value("general.gaps_in", 5) + " px"
                target: "gaps"
            }

            StageNavRow {
                icon: "view_quilt"
                title: root.layoutName + " details"
                subtitle: I18n.t("setting.windows_settings.subtitle_split_direction_columns_snapping_and_res", "Split direction, columns, snapping and resizing")
                target: "layout"
            }

            StageNavRow {
                icon: "rounded_corner"
                title: I18n.t("setting.windows_settings.title_borders_and_corners", "Borders and corners")
                subtitle: I18n.t("setting.windows_settings.subtitle_border", "Border ") + ServiceHyprConfig.value("general.border_size", 0) + " px · radius " + ServiceHyprConfig.value("decoration.rounding", 0) + " px"
                target: "look"
            }

            StageNavRow {
                icon: "blur_on"
                title: I18n.t("setting.windows_settings.title_effects", "Effects")
                subtitle: I18n.t("setting.windows_settings.subtitle_blur_shadows_glow_dimming_and_animations", "Blur, shadows, glow, dimming and animations")
                target: "effects"
            }

            StageNavRow {
                icon: "ads_click"
                title: I18n.t("setting.windows_settings.title_focus", "Focus")
                subtitle: I18n.t("setting.windows_settings.subtitle_whether_apps_can_pull_focus_to_themselve", "Whether apps can pull focus to themselves")
                target: "focus"
            }
        }

        StageLazy {
            stageId: "gaps"

            StagePage {
                stageId: "gaps"
                title: I18n.t("setting.windows_settings.title_gaps_2", "Gaps")

                HyprSliderRow {
                    title: I18n.t("setting.windows_settings.title_between_windows", "Between windows")
                    path: "general.gaps_in"
                    from: 0; to: 40; unit: " px"
                }

                HyprSliderRow {
                    title: I18n.t("setting.windows_settings.title_floating_windows", "Floating windows")
                    subtitle: I18n.t("setting.windows_settings.subtitle_gap_kept_from_the_screen_edge_when_a_flo", "Gap kept from the screen edge when a floating window is moved")
                    path: "general.float_gaps"
                    from: 0; to: 40; unit: " px"
                }

                SidesEditor {
                    barSide: ["right", "bottom", "left"].reduce((a, k) => (ServiceGaps.occupied[k] ?? 0) > (ServiceGaps.occupied[a] ?? 0) ? k : a, "top")
                    maxValue: 40
                    values: ({
                        top: ServiceGaps.gapFor("top"),
                        right: ServiceGaps.gapFor("right"),
                        bottom: ServiceGaps.gapFor("bottom"),
                        left: ServiceGaps.gapFor("left")
                    })
                    onChanged: patch => {
                        const g = Object.assign({}, ServiceGaps.windowGaps, patch)
                        SettingsConfig.general = Object.assign({}, SettingsConfig.general, { windowGaps: g })
                    }
                }

                StageNote { content: I18n.t("setting.windows_settings.content_gap_between_windows_and_the_bar_the_dock", "Gap between windows and the bar, the dock and the screen border. Sides you haven't changed follow the border thickness.") }
            }
        }

        StageLazy {
            stageId: "layout"

            StagePage {
                stageId: "layout"
                title: I18n.t("setting.windows_settings.title_layout_details", "Layout details")

                HyprToggleRow {
                    visible: root.layout === "dwindle"
                    title: I18n.t("setting.windows_settings.title_keep_the_split_direction", "Keep the split direction")
                    subtitle: I18n.t("setting.windows_settings.subtitle_splits_stay_put_when_windows_close", "Splits stay put when windows close")
                    path: "dwindle.preserve_split"
                }
                HyprToggleRow {
                    visible: root.layout === "master"
                    title: I18n.t("setting.windows_settings.title_focus_the_master_on_close", "Focus the master on close")
                    subtitle: I18n.t("setting.windows_settings.subtitle_closing_a_window_moves_focus_to_the_mast", "Closing a window moves focus to the master window")
                    path: "master.focus_master_on_close"
                    isNew: true
                }
                HyprSliderRow {
                    visible: root.layout === "scrolling"
                    title: I18n.t("setting.windows_settings.title_column_width", "Column width")
                    subtitle: I18n.t("setting.windows_settings.subtitle_share_of_the_screen_a_new_column_takes", "Share of the screen a new column takes")
                    path: "scrolling.column_width"
                    from: 0.1; to: 1; step: 0.05; displayScale: 100; unit: "%"
                }
                HyprToggleRow {
                    visible: root.layout === "scrolling"
                    title: I18n.t("setting.windows_settings.title_scroll_to_the_focused_window", "Scroll to the focused window")
                    path: "scrolling.follow_focus"
                }
                HyprToggleRow {
                    title: I18n.t("setting.windows_settings.title_snap_floating_windows", "Snap floating windows")
                    subtitle: I18n.t("setting.windows_settings.subtitle_floating_windows_snap_to_each_other_and", "Floating windows snap to each other and to the screen edges")
                    path: "general.snap.enabled"
                }
                HyprToggleRow {
                    title: I18n.t("setting.windows_settings.title_resize_from_borders_and_gaps", "Resize from borders and gaps")
                    path: "general.resize_on_border"
                }

            }
        }

        StageLazy {
            stageId: "look"

            StagePage {
                stageId: "look"
                title: I18n.t("setting.windows_settings.title_borders_and_corners_2", "Borders and corners")

                HyprSliderRow {
                    title: I18n.t("setting.windows_settings.title_border_width", "Border width")
                    path: "general.border_size"
                    from: 0; to: 10; unit: " px"
                }
                HyprSliderRow {
                    title: I18n.t("setting.windows_settings.title_corner_radius", "Corner radius")
                    path: "decoration.rounding"
                    from: 0; to: 20; unit: " px"
                }
                HyprSliderRow {
                    title: I18n.t("setting.windows_settings.title_corner_shape", "Corner shape")
                    subtitle: I18n.t("setting.windows_settings.subtitle_2_is_a_circle_higher_values_give_a_softe", "2 is a circle; higher values give a softer squircle")
                    path: "decoration.rounding_power"
                    from: 2; to: 10; step: 0.5; decimals: 1
                }

            }
        }

        StageLazy {
            stageId: "effects"

            StagePage {
                stageId: "effects"
                title: I18n.t("setting.windows_settings.title_effects_2", "Effects")

                HyprToggleRow {
                    title: I18n.t("setting.windows_settings.title_blur_behind_see_through_windows", "Blur behind see-through windows")
                    path: "decoration.blur.enabled"
                }
                HyprSliderRow {
                    visible: !!ServiceHyprConfig.value("decoration.blur.enabled", true)
                    title: I18n.t("setting.windows_settings.title_blur_strength", "Blur strength")
                    path: "decoration.blur.size"
                    from: 1; to: 20
                }
                HyprSliderRow {
                    visible: !!ServiceHyprConfig.value("decoration.blur.enabled", true)
                    title: I18n.t("setting.windows_settings.title_blur_passes", "Blur passes")
                    subtitle: I18n.t("setting.windows_settings.subtitle_more_passes_look_smoother_and_cost_more", "More passes look smoother and cost more GPU time")
                    path: "decoration.blur.passes"
                    from: 1; to: 4
                }
                HyprToggleRow {
                    title: I18n.t("setting.windows_settings.title_shadows", "Shadows")
                    path: "decoration.shadow.enabled"
                }
                HyprToggleRow {
                    title: I18n.t("setting.windows_settings.title_inner_glow", "Inner glow")
                    subtitle: I18n.t("setting.windows_settings.subtitle_a_soft_glow_along_the_inside_edge_of_eac", "A soft glow along the inside edge of each window")
                    path: "decoration.glow.enabled"
                    isNew: true
                }
                HyprToggleRow {
                    title: I18n.t("setting.windows_settings.title_motion_blur", "Motion blur")
                    subtitle: I18n.t("setting.windows_settings.subtitle_blurs_windows_while_they_move_or_resize", "Blurs windows while they move or resize")
                    path: "decoration.motion_blur.enabled"
                    isNew: true
                }
                HyprSliderRow {
                    title: I18n.t("setting.windows_settings.title_inactive_window_opacity", "Inactive window opacity")
                    path: "decoration.inactive_opacity"
                    from: 0.3; to: 1; step: 0.05; displayScale: 100; unit: "%"
                }
                HyprToggleRow {
                    title: I18n.t("setting.windows_settings.title_dim_inactive_windows", "Dim inactive windows")
                    path: "decoration.dim_inactive"
                }
                HyprSliderRow {
                    visible: !!ServiceHyprConfig.value("decoration.dim_inactive", false)
                    title: I18n.t("setting.windows_settings.title_dim_strength", "Dim strength")
                    path: "decoration.dim_strength"
                    from: 0; to: 1; step: 0.05; displayScale: 100; unit: "%"
                }
                HyprToggleRow {
                    title: I18n.t("setting.windows_settings.title_animations", "Animations")
                    path: "animations.enabled"
                }

            }
        }

        StageLazy {
            stageId: "focus"

            StagePage {
                stageId: "focus"
                title: I18n.t("setting.windows_settings.title_focus_2", "Focus")

                HyprToggleRow {
                    title: I18n.t("setting.windows_settings.title_let_apps_take_focus", "Let apps take focus")
                    subtitle: I18n.t("setting.windows_settings.subtitle_focus_a_window_when_its_app_asks_for_att", "Focus a window when its app asks for attention")
                    path: "misc.focus_on_activate"
                }

            }
        }
    }

    component WindowPreview: Rectangle {
        id: pv
        radius: 20
        color: Colors.surfaceContainerLowest
        clip: true

        readonly property real k: pv.width / 1280
        readonly property real gin: Number(ServiceHyprConfig.value("general.gaps_in", 5)) * pv.k * 2
        readonly property real gt: Number(root.gapsOut.top ?? 0) * pv.k
        readonly property real gr: Number(root.gapsOut.right ?? 0) * pv.k
        readonly property real gb: Number(root.gapsOut.bottom ?? 0) * pv.k
        readonly property real gl: Number(root.gapsOut.left ?? 0) * pv.k
        readonly property real rad: Number(ServiceHyprConfig.value("decoration.rounding", 0)) * pv.k * 1.6
        readonly property real bw: Math.min(4, Number(ServiceHyprConfig.value("general.border_size", 0)))
        readonly property real dim: Number(ServiceHyprConfig.value("decoration.inactive_opacity", 1))
        readonly property real areaW: pv.width - pv.gl - pv.gr
        readonly property real areaH: pv.height - pv.gt - pv.gb
        readonly property real leftW: (pv.areaW - pv.gin) * 0.55

        PreviewWindow {
            x: pv.gl; y: pv.gt
            width: pv.leftW; height: pv.areaH
            active: true
            radius: pv.rad; borderW: pv.bw; dimOpacity: pv.dim
        }
        PreviewWindow {
            x: pv.gl + pv.leftW + pv.gin; y: pv.gt
            width: pv.areaW - pv.leftW - pv.gin; height: (pv.areaH - pv.gin) / 2
            radius: pv.rad; borderW: pv.bw; dimOpacity: pv.dim
        }
        PreviewWindow {
            x: pv.gl + pv.leftW + pv.gin; y: pv.gt + (pv.areaH - pv.gin) / 2 + pv.gin
            width: pv.areaW - pv.leftW - pv.gin; height: (pv.areaH - pv.gin) / 2
            radius: pv.rad; borderW: pv.bw; dimOpacity: pv.dim
        }
    }

    component PreviewWindow: Rectangle {
        id: w
        property bool active: false
        property real dimOpacity: 1
        property real borderW: 0
        opacity: w.active ? 1 : w.dimOpacity
        color: w.active ? Colors.surfaceContainerHigh : Colors.surfaceContainer
        border.width: w.borderW
        border.color: w.active ? Colors.primary : Colors.outlineVariant

        Column {
            x: 12; y: 12
            spacing: 6
            Rectangle { width: w.width * 0.4; height: 6; radius: 3; color: w.active ? Colors.primary : Colors.surfaceContainerHighest }
            Rectangle { width: w.width * 0.7; height: 6; radius: 3; color: Colors.surfaceContainerHighest }
            Rectangle { width: w.width * 0.55; height: 6; radius: 3; color: Colors.surfaceContainerHighest }
        }
    }
}
