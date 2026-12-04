import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents
import Qt.labs.platform

Item {
    id: root
    anchors.fill: parent

    readonly property var weather: SettingsConfig.weather ?? ({})
    readonly property bool metric: root.weather.useMetric ?? true
    readonly property int refresh: Math.max(5, root.weather.refreshInterval ?? 15)

    function patch(p) {
        SettingsConfig.weather = Object.assign({}, SettingsConfig.weather, p)
    }

    readonly property var rec: SettingsConfig.recording ?? ({})
    readonly property var shot: SettingsConfig.screenshot ?? ({})
    readonly property bool audioOn: root.rec.audioEnabled ?? false
    readonly property string shutterName: (root.shot.soundPath ?? "") === "" ? "" : root.shot.soundPath.split("/").pop()

    function patchRec(p) {
        SettingsConfig.recording = Object.assign({}, SettingsConfig.recording, p)
    }

    function patchShot(p) {
        SettingsConfig.screenshot = Object.assign({}, SettingsConfig.screenshot, p)
    }

    function pick(dialog) {
        GlobalStates.fileDialogOpen = true
        dialog.open()
    }

    FileDialog {
        id: soundFilePicker
        title: I18n.t("setting.weather_settings.title_select_a_shutter_sound_file", "Select a shutter sound file")
        nameFilters: ["WAV files (*.wav)"]
        onAccepted: {
            root.patchShot({ soundPath: soundFilePicker.file.toString().replace(/^file:\/\//, "") })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    FolderDialog {
        id: recFolderPicker
        title: I18n.t("setting.weather_settings.title_select_recording_output_folder", "Select recording output folder")
        onAccepted: {
            root.patchRec({ outputPath: recFolderPicker.folder.toString().replace(/^file:\/\//, "") })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    FolderDialog {
        id: shotFolderPicker
        title: I18n.t("setting.weather_settings.title_select_screenshot_output_folder", "Select screenshot output folder")
        onAccepted: {
            root.patchShot({ outputPath: shotFolderPicker.folder.toString().replace(/^file:\/\//, "") })
            GlobalStates.fileDialogOpen = false
        }
        onRejected: GlobalStates.fileDialogOpen = false
    }

    readonly property var hourly: Features.weather ? (ServiceWeather.todayHourly ?? []).slice(1, 6) : []
    readonly property var captures: ServiceCaptures.items ?? []
    readonly property var shots: root.captures.filter(c => c.kind !== "video")
    readonly property var clips: root.captures.filter(c => c.kind === "video")
    readonly property var shotTiles: root.shots.length > 4 ? root.shots.slice(0, 3) : root.shots.slice(0, 4)

    readonly property var feeds: Features.events ? ServiceEvents.feeds : []
    readonly property int feedsOn: root.feeds.filter(f => f.on).length
    property string editUrl: ""
    readonly property var editFeed: root.feeds.find(f => f.url === root.editUrl) ?? null
    property string addError: ""
    property string armedRemove: ""

    Timer {
        id: disarmRemove
        interval: 3000
        onTriggered: root.armedRemove = ""
    }

    function feedStatus(f) {
        if (!f)
            return ""
        if (!f.on)
            return "Hidden"
        const i = ServiceEvents.info[f.url]
        if (!i)
            return ServiceEvents.loading ? "Loading…" : I18n.t("ui.settings.weather.not_loaded", "Not loaded yet")
        switch (i.status) {
        case "ok":
            return I18n.tn("ui.settings.weather.events", i.count)
        case "cached":
            return I18n.t("ui.settings.weather.cached", "Offline · showing the last copy")
        case "notCalendar":
            return I18n.t("ui.settings.weather.not_ical", "This link isn't an iCal calendar")
        default:
            return I18n.t("ui.settings.weather.reach_link", "Couldn't reach this link")
        }
    }

    StageView {
        id: stages

        StagePage {
            stageId: "front"

            CustomCard {
                autoRadius: false; topRadius: 28; bottomRadius: 28
                color: Colors.surfaceContainer

                Component.onCompleted: if (root.captures.length === 0) ServiceCaptures.refresh()

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 4
                    spacing: 8

                    CustomText {
                        Layout.fillWidth: true
                        content: I18n.t("setting.weather_settings.content_lately", "LATELY")
                        size: 11
                        weight: 500
                        customColor: Colors.outline
                    }

                    M3IconButton {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        icon: "refresh"
                        iconSize: 18
                        visible: Features.weather
                        tip: Features.weather && ServiceWeather.isLoading ? "Refreshing"
                                                                         : I18n.t("ui.settings.weather.refresh_weather", "Refresh the weather")
                        enabled: Features.weather && !ServiceWeather.isLoading
                        onClicked: ServiceWeather.refresh()
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        visible: Features.weather
                        Layout.fillWidth: true
                        Layout.preferredWidth: 3
                        implicitHeight: 132
                        radius: 20
                        color: Colors.tertiaryContainer

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                CustomText {
                                    visible: Features.weather && !ServiceWeather.hasError
                                    content: Features.weather ? ServiceWeather.temperature : ""
                                    family: SettingsConfig.general.displayFont ?? "Rubik"
                                    renderType: Text.QtRendering
                                    size: 30
                                    customColor: Colors.tertiaryContainerText
                                }

                                CustomText {
                                    Layout.fillWidth: true
                                    content: !Features.weather ? ""
                                        : ServiceWeather.hasError ? I18n.t("ui.settings.weather.load_failed", "Couldn't load the weather")
                                        : I18n.t("ui.settings.weather.weather_in", { desc: ServiceWeather.description, city: ServiceWeather.cityName })
                                    size: 12
                                    weight: 500
                                    elide: Text.ElideRight
                                    customColor: Colors.tertiaryContainerText
                                }
                            }

                            Item { Layout.fillHeight: true }

                            Row {
                                id: hourRow
                                Layout.fillWidth: true
                                visible: root.hourly.length > 0

                                Repeater {
                                    model: root.hourly

                                    ColumnLayout {
                                        required property var modelData
                                        width: hourRow.width / Math.max(1, root.hourly.length)
                                        spacing: 3

                                        CustomText {
                                            Layout.alignment: Qt.AlignHCenter
                                            content: String(modelData.time).replace(" ", "")
                                            size: 11
                                            weight: 500
                                            customColor: Colors.tertiaryContainerText
                                        }

                                        MaterialIconSymbol {
                                            Layout.alignment: Qt.AlignHCenter
                                            content: ServiceWeather.getWeatherIcon(modelData.weatherCode).icon
                                            iconSize: 18
                                            fill: 1
                                            customColor: Colors.tertiaryContainerText
                                        }

                                        CustomText {
                                            Layout.alignment: Qt.AlignHCenter
                                            content: root.metric ? modelData.tempC : modelData.tempF
                                            size: 11
                                            weight: 600
                                            customColor: Colors.tertiaryContainerText
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 2
                        implicitHeight: 132
                        radius: 20
                        color: Colors.primaryContainer

                        GridLayout {
                            visible: root.shots.length > 0
                            anchors.fill: parent
                            anchors.margins: 10
                            columns: 2
                            rowSpacing: 6
                            columnSpacing: 6

                            Repeater {
                                model: root.shotTiles

                                ClippingRectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 10
                                    color: Qt.alpha(Colors.surface, 0.3)

                                    Image {
                                        anchors.fill: parent
                                        source: "file://" + (modelData.thumb !== "" ? modelData.thumb : modelData.path)
                                        sourceSize: Qt.size(240, 140)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Quickshell.execDetached(["xdg-open", modelData.path])
                                    }
                                }
                            }

                            Rectangle {
                                visible: root.shots.length > 4
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 10
                                color: Qt.alpha(Colors.surface, 0.3)

                                CustomText {
                                    anchors.centerIn: parent
                                    content: "+" + (root.shots.length - 3)
                                    size: 13
                                    weight: 600
                                    customColor: Colors.primaryContainerText
                                }
                            }
                        }

                        ColumnLayout {
                            visible: root.shots.length === 0
                            anchors.centerIn: parent
                            spacing: 6

                            MaterialIconSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                content: "screenshot_region"
                                iconSize: 26
                                fill: 1
                                customColor: Colors.primaryContainerText
                            }

                            CustomText {
                                Layout.alignment: Qt.AlignHCenter
                                content: ServiceCaptures.scanning ? I18n.t("ui.phone_panel.looking", "Looking…")
                                                                  : I18n.t("ui.settings.weather.no_screenshots", "No screenshots yet")
                                size: 12
                                customColor: Colors.primaryContainerText
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 132
                        radius: 20
                        color: Colors.secondaryContainer

                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            spacing: 6

                            MaterialIconSymbol {
                                Layout.alignment: Qt.AlignHCenter
                                content: root.clips.length > 0 ? "play_circle" : "screen_record"
                                iconSize: 28
                                fill: 1
                                customColor: Colors.secondaryContainerText
                            }

                            CustomText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                content: root.clips.length === 0 ? I18n.t("ui.settings.weather.no_clips", "No clips yet")
                                    : I18n.tn("ui.settings.weather.clips", root.clips.length) + "\n" + ServiceCaptures.clock(root.clips[0].duration)
                                size: 11
                                weight: 600
                                wrapMode: Text.WordWrap
                                customColor: Colors.secondaryContainerText
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: root.clips.length > 0
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: Quickshell.execDetached(["xdg-open", root.clips[0].path])
                        }
                    }
                }
            }

            StageHeading { text: I18n.t("setting.weather_settings.text_where", "Where"); aside: "Places the apps read from and save to" }

            StageNavRow {
                visible: Features.weather
                tag: "Weather"; tagIcon: "sunny"; tagColor: Colors.tertiaryContainer; tagInk: Colors.tertiaryContainerText; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_location", "Location")
                subtitle: I18n.t("setting.weather_settings.subtitle_city_name_or_coordinates", "City name or coordinates")
                value: root.weather.location ?? ""
                target: "location"
            }

            StageNavRow {
                visible: Features.events
                tag: "Calendar"; tagIcon: "event"; tagColor: Colors.surfaceContainerHighest; tagInk: Colors.primary; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_online_calendars", "Online calendars")
                subtitle: I18n.t("setting.weather_settings.subtitle_google_outlook_icloud_or_any_ical_link", "Google, Outlook, iCloud or any iCal link")
                value: root.feeds.length === 0 ? "None"
                    : root.feeds.length === 1 ? "1 calendar" : root.feeds.length + " calendars"
                target: "calendars"
            }

            StageNavRow {
                tag: "Screenshots"; tagIcon: "screenshot_region"; tagColor: Colors.primaryContainer; tagInk: Colors.primaryContainerText; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_save_to", "Save to")
                subtitle: I18n.t("setting.weather_settings.subtitle_area_window_and_full_screen", "Area, window and full screen")
                value: root.shot.outputPath ?? ""
                onClicked: root.pick(shotFolderPicker)
            }

            StageNavRow {
                tag: "Recording"; tagIcon: "screen_record"; tagColor: Colors.secondaryContainer; tagInk: Colors.secondaryContainerText; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_save_to_2", "Save to")
                subtitle: I18n.t("setting.weather_settings.subtitle_screen_recordings", "Screen recordings")
                value: root.rec.outputPath ?? ""
                onClicked: root.pick(recFolderPicker)
            }

            StageHeading { text: I18n.t("setting.weather_settings.text_how", "How"); aside: "Formats and units" }

            StageDropdownRow {
                visible: Features.weather
                tag: "Weather"; tagIcon: "sunny"; tagColor: Colors.tertiaryContainer; tagInk: Colors.tertiaryContainerText; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_units", "Units")
                subtitle: I18n.t("setting.weather_settings.subtitle_temperature_wind_and_distance", "Temperature, wind and distance")
                options: ["Metric (°C)", "Imperial (°F)"]
                current: root.metric ? "Metric (°C)" : "Imperial (°F)"
                dropdownWidth: 160
                onPicked: name => root.patch({ useMetric: name === "Metric (°C)" })
            }

            StageNavRow {
                tag: "Recording"; tagIcon: "screen_record"; tagColor: Colors.secondaryContainer; tagInk: Colors.secondaryContainerText; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_video", "Video")
                subtitle: [root.rec.codec, (root.rec.muxer ?? "").toUpperCase(), (root.rec.framerate ?? "") + " fps", root.rec.pixelFormat].join(" · ")
                target: "video"
            }

            StageRow {
                tag: "Recording"; tagIcon: "screen_record"; tagColor: Colors.secondaryContainer; tagInk: Colors.secondaryContainerText; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_record_audio", "Record audio")
                subtitle: root.audioOn ? [root.rec.audioSource, root.rec.audioCodec, root.rec.audioBitrate].join(" · ")
                                       : I18n.t("ui.settings.weather.video_only", "Video only")
                target: "audio"

                CustomToogle {
                    isToggleOn: root.audioOn
                    onToggled: state => root.patchRec({ audioEnabled: state })
                }
            }

            StageHeading { text: I18n.t("setting.weather_settings.text_when", "When"); aside: "Timing and feedback" }

            StageDropdownRow {
                visible: Features.weather
                tag: "Weather"; tagIcon: "sunny"; tagColor: Colors.tertiaryContainer; tagInk: Colors.tertiaryContainerText; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_update_every", "Update every")
                subtitle: Features.weather && ServiceWeather.lastUpdated ? "Last updated " + Qt.formatTime(ServiceWeather.lastUpdated, "h:mm AP") : "At least 5 minutes"
                options: [5, 15, 30, 60].map(m => m + " min")
                current: root.refresh + " min"
                dropdownWidth: 160
                onPicked: name => root.patch({ refreshInterval: parseInt(name) })
            }

            StageSwitchRow {
                tag: "Screenshots"; tagIcon: "screenshot_region"; tagColor: Colors.primaryContainer; tagInk: Colors.primaryContainerText; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_freeze_the_screen_while_selecting", "Freeze the screen while selecting")
                subtitle: I18n.t("setting.weather_settings.subtitle_area_window_and_text_work_on_a_still_fra", "Area, window and text work on a still frame")
                checked: root.shot.freeze === true
                onToggled: on => root.patchShot({ freeze: on })
            }

            StageRow {
                tag: "Screenshots"; tagIcon: "screenshot_region"; tagColor: Colors.primaryContainer; tagInk: Colors.primaryContainerText; tagWidth: 118
                title: I18n.t("setting.weather_settings.title_shutter_sound", "Shutter sound")
                subtitle: root.shutterName !== "" ? root.shutterName : "No sound file set"
                target: "screenshots"

                CustomToogle {
                    isToggleOn: root.shot.soundEnabled ?? false
                    onToggled: state => root.patchShot({ soundEnabled: state })
                }
            }
        }

        StageLazy {
            stageId: "calendars"

            StagePage {
                stageId: "calendars"
                title: I18n.t("setting.weather_settings.title_online_calendars_2", "Online calendars")

                Component.onCompleted: if (Features.events) ServiceEvents.retain()
                Component.onDestruction: if (Features.events) ServiceEvents.release()

                StageFieldRow {
                    id: addField

                    function add() {
                        const err = ServiceEvents.addFeed(addField.typed)
                        root.addError = err
                        if (err === "")
                            addField.clear()
                    }

                    icon: "add_link"
                    title: I18n.t("setting.weather_settings.title_add_a_calendar", "Add a calendar")
                    subtitle: root.addError !== "" ? root.addError : "Paste its iCal or webcal:// link"
                    fieldIcon: "link"
                    fieldWidth: 240
                    placeholder: "https://…/basic.ics"
                    onTypedChanged: root.addError = ""
                    onAccepted: addField.add()

                    M3Button {
                        label: I18n.t("setting.weather_settings.label_add", "Add")
                        enabled: addField.typed.trim() !== ""
                        onClicked: addField.add()
                    }
                }

                StageHeading {
                    text: I18n.t("setting.weather_settings.text_your_calendars", "Your calendars")
                    aside: root.feeds.length === 0 ? "" : root.feedsOn + " of " + root.feeds.length + " shown"

                    M3IconButton {
                        visible: root.feeds.length > 0
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        icon: "refresh"
                        iconSize: 18
                        tip: ServiceEvents.loading ? "Refreshing" : I18n.t("ui.settings.weather.refresh_now", "Refresh now")
                        enabled: !ServiceEvents.loading
                        onClicked: ServiceEvents.refresh()
                    }
                }

                Repeater {
                    model: root.feeds

                    StageRow {
                        id: feedRow

                        required property var modelData

                        icon: feedRow.modelData.on ? "event" : "event_busy"
                        title: ServiceEvents.nameOf(feedRow.modelData)
                        subtitle: root.feedStatus(feedRow.modelData)
                        target: "calendar"
                        onClicked: root.editUrl = feedRow.modelData.url

                        CustomToogle {
                            isToggleOn: feedRow.modelData.on
                            onToggled: state => ServiceEvents.setFeed(feedRow.modelData.url, { on: state })
                        }
                    }
                }

                StageRow {
                    visible: root.feeds.length === 0
                    icon: "calendar_month"
                    title: I18n.t("setting.weather_settings.title_no_calendars_yet", "No calendars yet")
                    subtitle: I18n.t("setting.weather_settings.subtitle_add_one_above_and_its_events_show_in_the", "Add one above and its events show in the calendar panel and dashboard")
                }

                StageHeading { text: I18n.t("setting.weather_settings.text_getting_the_link", "Getting the link") }

                StageNote {
                    content: I18n.t("setting.weather_settings.content_google_settings_your_calendar_integrate", "Google: Settings → your calendar → Integrate calendar → Secret address in iCal format.\n")
                        + "Outlook: Settings → Calendar → Shared calendars → Publish a calendar → ICS.\n"
                        + "iCloud: share the calendar as a Public Calendar and copy its webcal:// link.\n\n"
                        + I18n.t("ui.settings.weather.calendar_note", "Keep the link private, anyone who has it can read the calendar. Events refresh every 15 minutes and show in the Day sheet, Weeks and Shapes calendar panels and on the dashboard.")
                }
            }
        }

        StageLazy {
            stageId: "calendar"

            StagePage {
                stageId: "calendar"
                title: root.editFeed ? ServiceEvents.nameOf(root.editFeed) : "Calendar"

                StageFieldRow {
                    icon: "edit"
                    title: I18n.t("setting.weather_settings.title_name", "Name")
                    subtitle: I18n.t("setting.weather_settings.subtitle_leave_empty_to_use_the_calendars_own_nam", "Leave empty to use the calendar's own name")
                    text: root.editFeed?.name ?? ""
                    placeholder: root.editFeed ? (ServiceEvents.info[root.editUrl]?.name || ServiceEvents.hostOf(root.editUrl)) : ""
                    allowEmpty: true
                    onSubmitted: t => ServiceEvents.setFeed(root.editUrl, { name: t })
                }

                StageSwitchRow {
                    icon: "visibility"
                    title: I18n.t("setting.weather_settings.title_show_events", "Show events")
                    subtitle: I18n.t("setting.weather_settings.subtitle_in_the_calendar_panel_and_on_the_dashboa", "In the calendar panel and on the dashboard")
                    checked: root.editFeed?.on ?? false
                    onToggled: on => ServiceEvents.setFeed(root.editUrl, { on: on })
                }

                StageGap {}

                StageInfoRow {
                    title: I18n.t("setting.weather_settings.title_status", "Status")
                    value: root.feedStatus(root.editFeed)
                }

                StageInfoRow {
                    title: I18n.t("setting.weather_settings.title_link", "Link")
                    value: root.editUrl
                }

                StageGap {}

                StageRow {
                    icon: "delete"
                    danger: true
                    clickable: true
                    title: root.armedRemove === root.editUrl
                        ? I18n.t("ui.settings.weather.remove_armed", "Click again to remove")
                        : I18n.t("ui.settings.weather.remove_calendar", "Remove this calendar")
                    subtitle: I18n.t("setting.weather_settings.subtitle_youll_need_the_link_to_add_it_back", "You'll need the link to add it back")
                    onClicked: {
                        const url = root.editUrl
                        if (root.armedRemove !== url) {
                            root.armedRemove = url
                            disarmRemove.restart()
                            return
                        }
                        root.armedRemove = ""
                        stages.back()
                        ServiceEvents.removeFeed(url)
                    }
                }
            }
        }

        StageLazy {
            stageId: "location"

            StagePage {
                stageId: "location"
                title: I18n.t("setting.weather_settings.title_location_2", "Location")

                StageFieldRow {
                    icon: "search"
                    title: I18n.t("setting.weather_settings.title_city", "City")
                    subtitle: I18n.t("setting.weather_settings.subtitle_name_or_coordinates_e_g_51_5_0_1", "Name or coordinates, e.g. 51.5,-0.1")
                    fieldIcon: "location_on"
                    text: root.weather.location ?? ""
                    placeholder: I18n.t("setting.weather_settings.placeholder_city", "City")
                    onSubmitted: t => root.patch({ location: t })
                }

                StageNote { content: I18n.t("setting.weather_settings.content_a_new_location_shows_on_the_next_refresh", "A new location shows on the next refresh.") }
            }
        }

        StageLazy {
            stageId: "screenshots"

            StagePage {
                stageId: "screenshots"
                title: I18n.t("setting.weather_settings.title_screenshots", "Screenshots")

                StageNavRow {
                    icon: "folder"
                    title: I18n.t("setting.weather_settings.title_save_to_3", "Save to")
                    value: root.shot.outputPath ?? ""
                    onClicked: root.pick(shotFolderPicker)
                }

                StageSwitchRow {
                    title: I18n.t("setting.weather_settings.title_freeze_the_screen_while_selecting_2", "Freeze the screen while selecting")
                    subtitle: I18n.t("setting.weather_settings.subtitle_area_window_and_text_selection_work_on_a", "Area, window and text selection work on a still frame")
                    checked: root.shot.freeze === true
                    onToggled: on => root.patchShot({ freeze: on })
                }

                StageHeading { text: I18n.t("setting.weather_settings.text_shutter_sound", "Shutter sound") }

                StageSwitchRow {
                    title: I18n.t("setting.weather_settings.title_play_a_sound", "Play a sound")
                    subtitle: I18n.t("setting.weather_settings.subtitle_when_a_screenshot_is_taken", "When a screenshot is taken")
                    checked: root.shot.soundEnabled ?? false
                    onToggled: on => root.patchShot({ soundEnabled: on })
                }

                StageNavRow {
                    enabled: root.shot.soundEnabled ?? false
                    icon: "audio_file"
                    title: I18n.t("setting.weather_settings.title_sound_file", "Sound file")
                    subtitle: I18n.t("setting.weather_settings.subtitle_wav_only_uncompressed_pcm", "WAV only (uncompressed PCM)")
                    value: root.shutterName !== "" ? root.shutterName : "Not set"
                    onClicked: root.pick(soundFilePicker)
                }
            }
        }

        StageLazy {
            stageId: "video"

            StagePage {
                stageId: "video"
                title: I18n.t("setting.weather_settings.title_video_2", "Video")

                StageDropdownRow {
                    title: I18n.t("setting.weather_settings.title_codec", "Codec")
                    subtitle: I18n.t("setting.weather_settings.subtitle_video_encoding_format", "Video encoding format")
                    options: ["libx264", "libx265", "libvpx-vp9", "h264_vaapi", "av1_vaapi"]
                    current: root.rec.codec ?? ""
                    onPicked: name => root.patchRec({ codec: name })
                }

                StageChoiceRow {
                    title: I18n.t("setting.weather_settings.title_container", "Container")
                    subtitle: I18n.t("setting.weather_settings.subtitle_output_file_format", "Output file format")
                    options: ["mp4", "mkv", "webm"].map(v => ({ value: v, label: v.toUpperCase() }))
                    current: root.rec.muxer ?? ""
                    onPicked: v => root.patchRec({ muxer: v })
                }

                StageSpinRow {
                    title: I18n.t("setting.weather_settings.title_frame_rate", "Frame rate")
                    subtitle: I18n.t("setting.weather_settings.subtitle_frames_per_second", "Frames per second")
                    from: 10
                    to: 120
                    step: 5
                    suffix: " fps"
                    current: parseInt(root.rec.framerate ?? "30") || 30
                    onStepped: v => root.patchRec({ framerate: String(v) })
                }

                StageChoiceRow {
                    title: I18n.t("setting.weather_settings.title_pixel_format", "Pixel format")
                    subtitle: I18n.t("setting.weather_settings.subtitle_yuv420p_plays_everywhere", "yuv420p plays everywhere")
                    options: ["yuv420p", "yuv444p", "nv12"].map(v => ({ value: v, label: v }))
                    current: root.rec.pixelFormat ?? ""
                    onPicked: v => root.patchRec({ pixelFormat: v })
                }
            }
        }

        StageLazy {
            stageId: "audio"

            StagePage {
                stageId: "audio"
                title: I18n.t("setting.weather_settings.title_audio", "Audio")

                StageSwitchRow {
                    title: I18n.t("setting.weather_settings.title_record_audio_2", "Record audio")
                    subtitle: I18n.t("setting.weather_settings.subtitle_capture_sound_alongside_the_video", "Capture sound alongside the video")
                    checked: root.audioOn
                    onToggled: on => root.patchRec({ audioEnabled: on })
                }

                StageChoiceRow {
                    enabled: root.audioOn
                    title: I18n.t("setting.weather_settings.title_source", "Source")
                    subtitle: I18n.t("setting.weather_settings.subtitle_what_audio_to_capture", "What audio to capture")
                    options: [{ value: "mic", label: I18n.t("setting.weather_settings.label_mic", "Mic"), icon: "mic" }, { value: "system", label: I18n.t("setting.weather_settings.label_system", "System"), icon: "speaker" }, { value: "both", label: I18n.t("setting.weather_settings.label_both", "Both"), icon: "merge" }]
                    current: root.rec.audioSource ?? "mic"
                    onPicked: v => root.patchRec({ audioSource: v })
                }

                StageGap {}

                StageDropdownRow {
                    enabled: root.audioOn
                    title: I18n.t("setting.weather_settings.title_codec_2", "Codec")
                    subtitle: I18n.t("setting.weather_settings.subtitle_audio_encoding_format", "Audio encoding format")
                    options: ["aac", "opus", "libmp3lame", "flac"]
                    current: root.rec.audioCodec ?? ""
                    onPicked: name => root.patchRec({ audioCodec: name })
                }

                StageDropdownRow {
                    enabled: root.audioOn
                    title: I18n.t("setting.weather_settings.title_bitrate", "Bitrate")
                    subtitle: I18n.t("setting.weather_settings.subtitle_quality_against_file_size", "Quality against file size")
                    options: ["64k", "96k", "128k", "192k", "256k"]
                    current: root.rec.audioBitrate ?? ""
                    onPicked: name => root.patchRec({ audioBitrate: name })
                }

                StageChoiceRow {
                    enabled: root.audioOn
                    title: I18n.t("setting.weather_settings.title_sample_rate", "Sample rate")
                    subtitle: I18n.t("setting.weather_settings.subtitle_audio_samples_per_second", "Audio samples per second")
                    options: ["44100", "48000", "96000"].map(v => ({ value: v, label: (Number(v) / 1000) + " kHz" }))
                    current: root.rec.audioSampleRate ?? ""
                    onPicked: v => root.patchRec({ audioSampleRate: v })
                }
            }
        }
    }

    Component.onCompleted: ServiceWeather.retain()
    Component.onDestruction: ServiceWeather.release()
}
