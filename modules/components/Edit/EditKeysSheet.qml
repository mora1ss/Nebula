pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

Item {
    id: sheet
    anchors.fill: parent
    property bool desktop: false

    readonly property bool open: GlobalStates.editKeysOpen && GlobalStates.editMode
    property real openT: sheet.open ? 1 : 0
    Behavior on openT { SpatialAnim { speed: "fast" } }
    visible: sheet.openT > 0.01

    readonly property var groups: sheet.desktop ? [
        { title: I18n.t("edit.edit_keys_sheet.title_select", "Select"), rows: [
            { keys: ["Tab", "⇧ Tab"], text: I18n.t("edit.edit_keys_sheet.text_next_previous_widget", "Next / previous widget") },
            { keys: ["←", "↑", "→", "↓"], text: I18n.t("edit.edit_keys_sheet.text_nearest_widget_that_way", "Nearest widget that way") },
            { keys: ["1", "2"], text: I18n.t("edit.edit_keys_sheet.text_edges_desktop", "Edges / Desktop") }
        ] },
        { title: I18n.t("edit.edit_keys_sheet.title_change", "Change"), rows: [
            { keys: ["Alt", "arrows"], text: I18n.t("edit.edit_keys_sheet.text_move_one_cell", "Move one cell") },
            { keys: ["Enter"], text: I18n.t("edit.edit_keys_sheet.text_options", "Options") },
            { keys: ["Del"], text: I18n.t("edit.edit_keys_sheet.text_remove_undo_brings_it_back", "Remove (undo brings it back)") },
            { keys: ["L"], text: I18n.t("edit.edit_keys_sheet.text_lock_or_unlock", "Lock or unlock") },
            { keys: ["T"], text: I18n.t("edit.edit_keys_sheet.text_turn_portrait_or_landscape", "Turn portrait or landscape") },
            { keys: ["A"], text: I18n.t("edit.edit_keys_sheet.text_add_sheet", "Add sheet") }
        ] },
        { title: I18n.t("edit.edit_keys_sheet.title_session", "Session"), rows: [
            { keys: ["Ctrl", "Z"], text: I18n.t("edit.edit_keys_sheet.text_undo_with_redo", "Undo · with ⇧ redo") },
            { keys: ["Space"], text: I18n.t("edit.edit_keys_sheet.text_hold_to_peek", "Hold to peek") },
            { keys: ["Esc"], text: I18n.t("edit.edit_keys_sheet.text_close_card_deselect_leave", "Close card → deselect → leave") },
            { keys: ["Ctrl", "S"], text: I18n.t("edit.edit_keys_sheet.text_done", "Done") }
        ] }
    ] : [
        { title: I18n.t("edit.edit_keys_sheet.title_select_2", "Select"), rows: [
            { keys: ["Tab", "⇧ Tab"], text: I18n.t("edit.edit_keys_sheet.text_next_previous_part", "Next / previous part") },
            { keys: ["arrows"], text: I18n.t("edit.edit_keys_sheet.text_along_the_edge", "Along the edge") },
            { keys: ["Backspace"], text: I18n.t("edit.edit_keys_sheet.text_up_a_level_part_block_edge", "Up a level: part → block → edge") },
            { keys: ["1", "2"], text: I18n.t("edit.edit_keys_sheet.text_edges_desktop_2", "Edges / Desktop") }
        ] },
        { title: I18n.t("edit.edit_keys_sheet.title_change_2", "Change"), rows: [
            { keys: ["Alt", "arrows"], text: I18n.t("edit.edit_keys_sheet.text_move_within_the_block", "Move within the block") },
            { keys: ["Alt", "⇧", "arrows"], text: I18n.t("edit.edit_keys_sheet.text_move_to_the_next_block", "Move to the next block") },
            { keys: ["Enter"], text: I18n.t("edit.edit_keys_sheet.text_open_its_settings", "Open its settings") },
            { keys: ["Del"], text: I18n.t("edit.edit_keys_sheet.text_remove_undo_brings_it_back_2", "Remove (undo brings it back)") },
            { keys: ["A"], text: I18n.t("edit.edit_keys_sheet.text_add_sheet_2", "Add sheet") }
        ] },
        { title: I18n.t("edit.edit_keys_sheet.title_session_2", "Session"), rows: [
            { keys: ["Ctrl", "Z"], text: I18n.t("edit.edit_keys_sheet.text_undo_with_redo_2", "Undo · with ⇧ redo") },
            { keys: ["Space"], text: I18n.t("edit.edit_keys_sheet.text_hold_to_peek_2", "Hold to peek") },
            { keys: ["Alt"], text: I18n.t("edit.edit_keys_sheet.text_hold_to_see_every_gap", "Hold to see every gap") },
            { keys: ["Esc"], text: I18n.t("edit.edit_keys_sheet.text_close_card_deselect_leave_2", "Close card → deselect → leave") },
            { keys: ["Ctrl", "S"], text: I18n.t("edit.edit_keys_sheet.text_done_2", "Done") }
        ] }
    ]

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Colors.scrim, 0.35 * sheet.openT)

        MouseArea {
            anchors.fill: parent
            onClicked: GlobalStates.editKeysOpen = false
        }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(760, sheet.width - 48)
        height: body.implicitHeight + 44
        radius: 28
        color: Colors.surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Colors.outline, 0.18)
        opacity: Math.min(1, sheet.openT * 1.4)
        scale: 0.94 + 0.06 * sheet.openT

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            id: body
            x: 22
            y: 22
            width: card.width - 44
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                MaterialIconSymbol {
                    content: "keyboard"
                    iconSize: 22
                    customColor: Colors.primary
                }
                CustomText {
                    Layout.fillWidth: true
                    content: I18n.t("edit.edit_keys_sheet.content_keys_in_edit_mode", "Keys in edit mode")
                    size: 18
                    weight: 600
                }
                CustomText {
                    content: I18n.t("edit.edit_keys_sheet.content_toggles_this", "? toggles this")
                    size: 12
                    customColor: Colors.outline
                }
                M3IconButton {
                    icon: "close"
                    tip: I18n.t("ui.edit.tips.close_q_esc", "Close · ? or Esc")
                    onClicked: GlobalStates.editKeysOpen = false
                }
            }

            Repeater {
                model: sheet.groups

                delegate: ColumnLayout {
                    id: grp
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8

                    CustomText {
                        content: grp.modelData.title
                        size: 13
                        weight: 600
                        customColor: Colors.primary
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 28
                        rowSpacing: 8

                        Repeater {
                            model: grp.modelData.rows

                            delegate: RowLayout {
                                id: krow
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                spacing: 6

                                Repeater {
                                    model: krow.modelData.keys
                                    delegate: Rectangle {
                                        required property string modelData
                                        implicitWidth: Math.max(26, keyText.implicitWidth + 14)
                                        implicitHeight: 24
                                        radius: 7
                                        color: Colors.surfaceContainerHighest

                                        CustomText {
                                            id: keyText
                                            anchors.centerIn: parent
                                            content: parent.modelData
                                            size: 11
                                            weight: 600
                                        }
                                    }
                                }

                                CustomText {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 4
                                    content: krow.modelData.text
                                    elide: Text.ElideRight
                                    size: 13
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
