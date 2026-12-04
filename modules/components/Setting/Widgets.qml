import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents
import qs.modules.components.Widgets as WM
import qs.modules.services

Item {
    id: root
    anchors.fill: parent

    readonly property var widgets: SettingsConfig.widgets ?? ({})
    readonly property var general: SettingsConfig.general ?? ({})
    readonly property bool panelOn: root.widgets.showWidgets ?? true
    readonly property bool visOn: root.general.musicVisOn ?? false
    readonly property var opacitySteps: [
        { value: 0.30, label: I18n.t("setting.widgets.label_clear", "Clear") }, { value: 0.45, label: I18n.t("setting.widgets.label_frosted", "Frosted") }, { value: 0.60, label: I18n.t("setting.widgets.label_hazy", "Hazy") },
        { value: 0.75, label: I18n.t("setting.widgets.label_light", "Light") }, { value: 0.90, label: I18n.t("setting.widgets.label_solid", "Solid") }
    ]
    readonly property real cardOpacity: {
        const cur = root.widgets.cardOpacity ?? 0.60
        let best = root.opacitySteps[0].value
        for (const s of root.opacitySteps)
            if (Math.abs(s.value - cur) < Math.abs(best - cur))
                best = s.value
        return best
    }
    readonly property int placedCount: {
        let n = 0
        const cat = WM.WidgetCatalog.catalog
        for (let i = 0; i < cat.length; i++)
            for (let j = 0; j < cat[i].items.length; j++)
                if (WM.WidgetCatalog.isActive(cat[i].items[j]))
                    n++
        return n
    }

    function patchWidgets(p) {
        SettingsConfig.widgets = Object.assign({}, SettingsConfig.widgets, p)
    }

    function patchGeneral(p) {
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, p)
    }

    function openStudio(add) {
        GlobalStates.settingsOpen = false
        GlobalStates.widgetOpenAdd = add
        GlobalStates.openEdit("desktop")
    }

    readonly property string side: root.general.notesSide ?? "L"
    readonly property bool stacked: (root.general.notesLayout ?? "stack") === "stack"
    readonly property string anchorAt: root.general.notesAnchor ?? "top"
    readonly property var widths: [300, 340, 400]
    readonly property var noteWidths: [{ value: 300, label: I18n.t("setting.widgets.label_compact", "Compact") }, { value: 340, label: I18n.t("setting.widgets.label_regular", "Regular") }, { value: 400, label: I18n.t("setting.widgets.label_wide", "Wide") }]
    readonly property int cardWidth: root.widths[root.nearest(root.widths, root.general.notesCardWidth ?? 340)]
    readonly property int offset: root.general.notesOffset ?? 200
    readonly property int gap: root.general.notesGap ?? 12
    readonly property var notes: (Features.notes ? ServiceNotes.notes : []).slice().sort((a, b) => a.y - b.y)
    readonly property string sideName: root.side === "R" ? "right" : "left"

    function set(key, value) {
        const o = {}
        o[key] = value
        SettingsConfig.general = Object.assign({}, SettingsConfig.general, o)
    }

    function nearest(list, v) {
        let best = 0
        for (let i = 1; i < list.length; i++)
            if (Math.abs(list[i] - v) < Math.abs(list[best] - v))
                best = i
        return best
    }

    function openNote(id) {
        GlobalStates.settingsOpen = false
        ServiceNotes.openId = id
    }

    StageView {
        StagePage {
            stageId: "front"

            CustomCard {
                autoRadius: false; topRadius: 28; bottomRadius: 28

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    CustomToogle {
                        isToggleOn: root.panelOn
                        onToggled: state => root.patchWidgets({ showWidgets: state })
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        CustomText {
                            Layout.fillWidth: true
                            content: I18n.t("setting.widgets.content_desktop_widgets", "Desktop widgets")
                            size: 14
                            elide: Text.ElideRight
                        }

                        CustomText {
                            Layout.fillWidth: true
                            content: (root.panelOn ? root.placedCount + (root.placedCount === 1 ? " widget" : " widgets") : "Widgets hidden")
                                + (Features.notes ? " · " + root.notes.length + (root.notes.length === 1 ? " note" : " notes") : "")
                            size: 12
                            elide: Text.ElideRight
                            customColor: Colors.outline
                        }
                    }

                    M3Button {
                        visible: root.panelOn
                        icon: "open_with"
                        label: I18n.t("setting.widgets.label_arrange", "Arrange")
                        onClicked: root.openStudio(false)
                    }

                    M3Button {
                        visible: root.panelOn
                        variant: "tonal"
                        icon: "add_circle"
                        label: I18n.t("setting.widgets.label_widget", "Widget")
                        onClicked: root.openStudio(true)
                    }

                    M3Button {
                        visible: Features.notes
                        variant: "tonal"
                        icon: "sticky_note_2"
                        label: I18n.t("setting.widgets.label_note", "Note")
                        onClicked: root.openNote(ServiceNotes.add())
                    }
                }
            }

            StageHeading { text: I18n.t("setting.widgets.text_card_look", "Card look") }

            StageDropdownRow {
                icon: "blur_on"
                title: I18n.t("setting.widgets.title_widget_cards", "Widget cards")
                subtitle: I18n.t("setting.widgets.subtitle_frost_lets_the_wallpaper_through", "Frost lets the wallpaper through")
                options: ["Solid", "Frost"]
                current: WidgetSizes.cardStyle === "flat" ? "Solid" : "Frost"
                dropdownWidth: 160
                onPicked: name => root.patchWidgets({ cardStyle: name === "Solid" ? "flat" : "frosted" })
            }

            StageDropdownRow {
                visible: WidgetSizes.cardStyle !== "flat"
                icon: "opacity"
                title: I18n.t("setting.widgets.title_how_clear", "How clear")
                subtitle: I18n.t("setting.widgets.subtitle_how_much_wallpaper_shows_through_widget", "How much wallpaper shows through widget cards")
                options: root.opacitySteps.map(o => o.label)
                current: root.opacitySteps.find(o => o.value === root.cardOpacity)?.label ?? ""
                dropdownWidth: 160
                onPicked: name => root.patchWidgets({ cardOpacity: root.opacitySteps.find(o => o.label === name).value })
            }

            StageDropdownRow {
                icon: "width"
                title: I18n.t("setting.widgets.title_note_width", "Note width")
                subtitle: root.cardWidth + " px"
                options: root.noteWidths.map(o => o.label)
                current: root.noteWidths.find(o => o.value === root.cardWidth)?.label ?? ""
                dropdownWidth: 160
                onPicked: name => root.set("notesCardWidth", root.noteWidths.find(o => o.label === name).value)
            }

            StageHeading { text: I18n.t("setting.widgets.text_also_on_the_desktop", "Also on the desktop") }

            StageRow {
                icon: "graphic_eq"
                title: I18n.t("setting.widgets.title_music_visualizer", "Music visualizer")
                subtitle: (root.general.musicVisStyle ?? "Wave") + " · " + (root.general.musicVisColor ?? "Primary") + " · " + (root.general.musicVisFps ?? "30 fps") + " · " + (root.general.musicVisBars ?? 60) + " bars · " + (root.general.musicVisEdge ?? "bottom")
                target: "visualizer"

                CustomToogle {
                    isToggleOn: root.visOn
                    onToggled: state => Features.set("visualiser", state)
                }
            }

            StageNavRow {
                visible: Features.notes
                icon: root.side === "R" ? "align_horizontal_right" : "align_horizontal_left"
                title: I18n.t("setting.widgets.title_where_notes_sit", "Where notes sit")
                subtitle: (root.side === "R" ? "Right" : "Left") + " edge · "
                    + (root.stacked ? I18n.t("ui.settings.widgets.stacked_from", { anchor: root.anchorAt, gap: root.gap })
                                    : I18n.t("ui.settings.widgets.placed_freely", "placed freely"))
                target: "notesPlacement"
            }

            StageNavRow {
                icon: "network_check"
                title: I18n.t("setting.widgets.title_network_speeds", "Network speeds")
                subtitle: I18n.t("setting.widgets.subtitle_how_often_widgets_re_read_upload_and_dow", "How often widgets re-read upload and download")
                value: root.widgets.networkGraphInterval ?? "2 s"
                target: "network"
            }
        }

        StageLazy {
            stageId: "visualizer"

            StagePage {
                stageId: "visualizer"
                title: I18n.t("setting.widgets.title_music_visualizer_2", "Music visualizer")

                StageSwitchRow {
                    icon: "graphic_eq"
                    title: I18n.t("setting.widgets.title_show_the_visualizer", "Show the visualizer")
                    subtitle: I18n.t("setting.widgets.subtitle_audio_bars_along_the_bottom_of_the_deskt", "Audio bars along the bottom of the desktop")
                    checked: root.visOn
                    onToggled: on => Features.set("visualiser", on)
                }

                StageGap {}

                StageChoiceRow {
                    enabled: root.visOn
                    title: I18n.t("setting.widgets.title_style", "Style")
                    subtitle: I18n.t("setting.widgets.subtitle_smooth_wave_glowing_line_led_blocks_bar", "Smooth wave, glowing line, LED blocks, bar chart or a vibrating string")
                    options: [
                        { value: "Wave", label: I18n.t("setting.widgets.label_wave", "Wave"), icon: "waves" },
                        { value: "Neon", label: I18n.t("setting.widgets.label_neon_line", "Neon line"), icon: "show_chart" },
                        { value: "LED", label: I18n.t("setting.widgets.label_led_blocks", "LED blocks"), icon: "grid_view" },
                        { value: "Chart", label: I18n.t("setting.widgets.label_chart", "Chart"), icon: "bar_chart" },
                        { value: "String", label: I18n.t("setting.widgets.label_string", "String"), icon: "airwave" }
                    ]
                    current: (root.general.musicVisStyle ?? "Wave") === "Mirror" ? "Wave" : (root.general.musicVisStyle ?? "Wave")
                    onPicked: v => root.patchGeneral({ musicVisStyle: v })
                }

                StageChoiceRow {
                    enabled: root.visOn
                    title: I18n.t("setting.widgets.title_edge", "Edge")
                    subtitle: I18n.t("setting.widgets.subtitle_all_sides_runs_one_wave_round_the_whole", "All sides runs one wave round the whole screen, bass at the bottom, treble at the top")
                    options: [
                        { value: "bottom", label: I18n.t("setting.widgets.label_bottom", "Bottom"), icon: "align_vertical_bottom" },
                        { value: "top", label: I18n.t("setting.widgets.label_top", "Top"), icon: "align_vertical_top" },
                        { value: "left", label: I18n.t("setting.widgets.label_left", "Left"), icon: "align_horizontal_left" },
                        { value: "right", label: I18n.t("setting.widgets.label_right", "Right"), icon: "align_horizontal_right" },
                        { value: "all", label: I18n.t("setting.widgets.label_all_sides", "All sides"), icon: "crop_free" }
                    ]
                    current: root.general.musicVisEdge ?? "bottom"
                    onPicked: v => root.patchGeneral({ musicVisEdge: v })
                }

                StageChoiceRow {
                    enabled: root.visOn
                    title: I18n.t("setting.widgets.title_layer", "Layer")
                    subtitle: I18n.t("setting.widgets.subtitle_draw_it_behind_your_desktop_widgets_or_i", "Draw it behind your desktop widgets or in front of them")
                    options: [
                        { value: "behind", label: I18n.t("setting.widgets.label_behind_widgets", "Behind widgets"), icon: "flip_to_back" },
                        { value: "front", label: I18n.t("setting.widgets.label_in_front", "In front"), icon: "flip_to_front" }
                    ]
                    current: root.general.musicVisLayer ?? "behind"
                    onPicked: v => root.patchGeneral({ musicVisLayer: v })
                }

                StageSliderRow {
                    enabled: root.visOn
                    title: I18n.t("setting.widgets.title_height", "Height")
                    subtitle: I18n.t("setting.widgets.subtitle_how_far_it_reaches_in_from_the_edge_in_p", "How far it reaches in from the edge, in pixels")
                    from: 60
                    to: 500
                    step: 10
                    current: root.general.musicVisHeight ?? 200
                    onCommitted: v => root.patchGeneral({ musicVisHeight: Math.round(v) })
                }

                StageSliderRow {
                    enabled: root.visOn && (root.general.musicVisStyle ?? "Wave") === "String"
                    title: I18n.t("setting.widgets.title_string_spacing", "String spacing")
                    subtitle: I18n.t("setting.widgets.subtitle_distance_between_the_zig_zag_strokes_of", "Distance between the zig-zag strokes of the String style, in pixels")
                    from: 4
                    to: 60
                    step: 1
                    current: root.general.musicVisStringGap ?? 12
                    onCommitted: v => root.patchGeneral({ musicVisStringGap: Math.round(v) })
                }

                StageSliderRow {
                    enabled: root.visOn
                    title: I18n.t("setting.widgets.title_brightness", "Brightness")
                    subtitle: I18n.t("setting.widgets.subtitle_how_strongly_it_shows_over_the_wallpaper", "How strongly it shows over the wallpaper, in percent")
                    from: 15
                    to: 100
                    step: 5
                    current: root.general.musicVisBrightness ?? 75
                    onCommitted: v => root.patchGeneral({ musicVisBrightness: Math.round(v) })
                }

                StageDropdownRow {
                    enabled: root.visOn
                    title: I18n.t("setting.widgets.title_colour", "Colour")
                    subtitle: I18n.t("setting.widgets.subtitle_theme_role_for_the_bars_and_their_ghost", "Theme role for the bars and their ghost cap")
                    options: ["Primary", "Secondary", "Tertiary", "Two-tone", "Deep", "Warm"]
                    current: root.general.musicVisColor ?? "Primary"
                    onPicked: name => root.patchGeneral({ musicVisColor: name })
                }

                StageDropdownRow {
                    enabled: root.visOn
                    title: I18n.t("setting.widgets.title_frame_rate", "Frame rate")
                    subtitle: I18n.t("setting.widgets.subtitle_higher_is_smoother_and_costs_more_cpu", "Higher is smoother and costs more CPU")
                    options: ["15 fps", "30 fps", "60 fps", "90 fps", "120 fps"]
                    current: root.general.musicVisFps ?? "30 fps"
                    onPicked: name => root.patchGeneral({ musicVisFps: name })
                }

                StageSliderRow {
                    enabled: root.visOn
                    title: I18n.t("setting.widgets.title_bars", "Bars")
                    subtitle: I18n.t("setting.widgets.subtitle_number_of_frequency_bands_to_render", "Number of frequency bands to render")
                    from: 10
                    to: 256
                    step: 2
                    current: root.general.musicVisBars ?? 60
                    onCommitted: v => root.patchGeneral({ musicVisBars: Math.round(v) })
                }

                StageGap {}

                StageSwitchRow {
                    enabled: root.visOn && (root.general.musicVisEdge ?? "bottom") !== "all"
                    icon: "flip"
                    title: I18n.t("setting.widgets.title_mirror", "Mirror")
                    subtitle: (root.general.musicVisEdge ?? "bottom") === "all"
                        ? I18n.t("ui.settings.widgets.all_mirrored", "All sides is already mirrored: bass at the bottom, treble at the top")
                        : I18n.t("ui.settings.widgets.bass_centre", "Bass in the centre, treble out to both ends")
                    checked: root.general.musicVisMirror === true || root.general.musicVisStyle === "Mirror"
                    onToggled: on => root.patchGeneral(root.general.musicVisStyle === "Mirror"
                        ? { musicVisMirror: on, musicVisStyle: "Wave" } : { musicVisMirror: on })
                }

                StageSwitchRow {
                    enabled: root.visOn
                    icon: "bolt"
                    title: I18n.t("setting.widgets.title_beat_pulse", "Beat pulse")
                    subtitle: I18n.t("setting.widgets.subtitle_flashes_brighter_and_jumps_a_little_on_e", "Flashes brighter and jumps a little on each bass hit")
                    checked: root.general.musicVisBeat ?? true
                    onToggled: on => root.patchGeneral({ musicVisBeat: on })
                }

                StageSwitchRow {
                    enabled: root.visOn
                    icon: "gradient"
                    title: I18n.t("setting.widgets.title_colour_by_frequency", "Colour by frequency")
                    subtitle: I18n.t("setting.widgets.subtitle_bass_in_your_colour_fading_to_a_second_a", "Bass in your colour, fading to a second accent towards the treble")
                    checked: root.general.musicVisFreqColors ?? true
                    onToggled: on => root.patchGeneral({ musicVisFreqColors: on })
                }

                StageSwitchRow {
                    enabled: root.visOn
                    icon: "volume_off"
                    title: I18n.t("setting.widgets.title_fade_when_quiet", "Fade when quiet")
                    subtitle: I18n.t("setting.widgets.subtitle_sinks_away_after_two_seconds_of_silence", "Sinks away after two seconds of silence and rises when sound comes back")
                    checked: root.general.musicVisFade ?? true
                    onToggled: on => root.patchGeneral({ musicVisFade: on })
                }
            }
        }

        StageLazy {
            stageId: "network"

            StagePage {
                stageId: "network"
                title: I18n.t("setting.widgets.title_network_speeds_2", "Network speeds")

                StageDropdownRow {
                    title: I18n.t("setting.widgets.title_update_every", "Update every")
                    subtitle: I18n.t("setting.widgets.subtitle_how_often_the_speeds_are_re_read", "How often the speeds are re-read")
                    options: ["1 s", "2 s", "5 s", "10 s", "30 s"]
                    current: root.widgets.networkGraphInterval ?? "2 s"
                    onPicked: name => root.patchWidgets({ networkGraphInterval: name })
                }
            }
        }

        StageLazy {
            stageId: "notesPlacement"

            StagePage {
                stageId: "notesPlacement"
                title: I18n.t("setting.widgets.title_placement", "Placement")

                StageDropdownRow {
                    icon: root.side === "R" ? "align_horizontal_right" : "align_horizontal_left"
                    title: I18n.t("setting.widgets.title_screen_edge", "Screen edge")
                    options: ["Left", "Right"]
                    current: root.side === "R" ? "Right" : "Left"
                    dropdownWidth: 160
                    onPicked: name => {
                        const v = name === "Right" ? "R" : "L"
                        root.set("notesSide", v)
                        ServiceNotes.moveAll(v)
                    }
                }

                StageDropdownRow {
                    icon: root.stacked ? "view_agenda" : "open_with"
                    title: I18n.t("setting.widgets.title_arrangement", "Arrangement")
                    options: ["Stacked", "Free"]
                    current: root.stacked ? "Stacked" : "Free"
                    dropdownWidth: 160
                    onPicked: name => root.set("notesLayout", name === "Stacked" ? "stack" : "free")
                }

                StageDropdownRow {
                    visible: root.stacked
                    icon: root.anchorAt === "bottom" ? "vertical_align_bottom" : root.anchorAt === "middle" ? "vertical_align_center" : "vertical_align_top"
                    title: I18n.t("setting.widgets.title_position", "Position")
                    options: ["Top", "Middle", "Bottom"]
                    current: root.anchorAt.charAt(0).toUpperCase() + root.anchorAt.slice(1)
                    dropdownWidth: 160
                    onPicked: name => root.set("notesAnchor", name.toLowerCase())
                }

                StageSpinRow {
                    visible: root.stacked && root.anchorAt !== "middle"
                    icon: "height"
                    title: I18n.t("setting.widgets.title_distance_from_the", "Distance from the ") + root.anchorAt
                    subtitle: I18n.t("setting.widgets.subtitle_from_the_screen", "From the screen ") + root.anchorAt
                    from: 0
                    to: 800
                    step: 20
                    suffix: " px"
                    current: root.offset
                    onStepped: v => root.set("notesOffset", v)
                }

                StageSpinRow {
                    visible: root.stacked
                    icon: "density_medium"
                    title: I18n.t("setting.widgets.title_gap_between_notes", "Gap between notes")
                    subtitle: I18n.t("setting.widgets.subtitle_space_between_stacked_notes", "Space between stacked notes")
                    from: 0
                    to: 48
                    step: 2
                    suffix: " px"
                    current: root.gap
                    onStepped: v => root.set("notesGap", v)
                }
            }
        }
    }
}
