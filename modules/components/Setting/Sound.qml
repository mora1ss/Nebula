import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import qs.modules.utils
import qs.modules.settings
import qs.modules.services
import qs.modules.customComponents

Item {
    id: root
    anchors.fill: parent

    PwNodePeakMonitor { id: inputPeak; node: ServicePipewire.source }

    function fmtRate(node) {
        const p = node?.properties ?? ({})
        let r = parseInt(p["audio.rate"] ?? "")
        if (isNaN(r)) {
            const nr = String(p["node.rate"] ?? "")
            const slash = nr.indexOf("/")
            if (slash >= 0)
                r = parseInt(nr.slice(slash + 1))
        }
        if (isNaN(r) || r <= 0)
            return ""
        const k = r / 1000
        return (r % 1000 === 0 ? k : k.toFixed(1)) + " kHz"
    }

    function fmtChannels(node) {
        const n = node?.audio?.channels?.length ?? 0
        if (n <= 0)
            return ""
        return ({ 1: "Mono", 2: "Stereo", 6: "5.1", 8: "7.1" })[n] ?? n + " channels"
    }

    function fmtLatency(node) {
        const parts = String(node?.properties?.["node.latency"] ?? "").split("/")
        if (parts.length !== 2)
            return ""
        const q = parseInt(parts[0])
        const r = parseInt(parts[1])
        if (isNaN(q) || isNaN(r) || r <= 0)
            return ""
        return Math.round(q / r * 1000) + " ms"
    }

    function fmtBus(node) {
        const p = node?.properties ?? ({})
        const bus = String(p["device.bus"] ?? "")
        const api = String(p["device.api"] ?? "")
        return (bus !== "" ? bus : api).toUpperCase()
    }

    function details(node) {
        return [root.fmtRate(node), root.fmtChannels(node), root.fmtLatency(node), root.fmtBus(node)].filter(x => x !== "").join(" · ")
    }

    function appName(stream) {
        return stream?.properties?.["application.name"] || stream?.name || "Unknown"
    }

    readonly property string playingSummary: {
        const list = ServicePipewire.playbacks
        if (list.length === 0)
            return I18n.t("ui.settings.sound.nothing_playing", "Nothing is playing")
        return list.map(s => root.appName(s)).join(", ")
    }

    StageView {
        StagePage {
            stageId: "front"

            StageSliderRow {
                icon: "volume_up"
                title: I18n.t("setting.sound.title_volume", "Volume")
                subtitle: ServicePipewire.sink?.description ?? I18n.t("ui.settings.sound.no_output", "No output")
                from: 0
                to: 1
                current: ServicePipewire.volume
                format: v => Math.round(v * 100) + "%"
                onMoved: v => ServicePipewire.setVolume(v)
            }

            StageSliderRow {
                icon: "mic"
                title: I18n.t("setting.sound.title_microphone", "Microphone")
                subtitle: ServicePipewire.source?.description ?? I18n.t("ui.settings.sound.no_input", "No input")
                from: 0
                to: 1
                current: ServicePipewire.micVolume
                peak: inputPeak.peak
                showPeak: true
                format: v => Math.round(v * 100) + "%"
                onMoved: v => ServicePipewire.setMicVolume(v)
            }

            StageGap {}

            StageNavRow {
                icon: "speaker"
                title: I18n.t("setting.sound.title_output", "Output")
                subtitle: ServicePipewire.sink?.description ?? I18n.t("ui.settings.sound.no_output", "No output")
                value: ServicePipewire.sinks.length + (ServicePipewire.sinks.length === 1 ? " device" : " devices")
                target: "output"
            }

            StageNavRow {
                icon: "mic"
                title: I18n.t("setting.sound.title_input", "Input")
                subtitle: ServicePipewire.source?.description ?? I18n.t("ui.settings.sound.no_input", "No input")
                value: ServicePipewire.sources.length + (ServicePipewire.sources.length === 1 ? " device" : " devices")
                target: "input"
            }

            StageGap {}

            StageNavRow {
                visible: Features.soundFx
                icon: "equalizer"
                tonal: Features.soundFx && ServiceSoundFx.enabled
                title: I18n.t("setting.sound.title_sound_effects", "Sound effects")
                subtitle: !(Features.soundFx && ServiceSoundFx.enabled) ? "Off" : ServiceSoundFx.styleLabel
                    + (ServiceSoundFx.bass !== 0 ? " · bass " + (ServiceSoundFx.bass > 0 ? "+" : "") + ServiceSoundFx.bass + " dB" : "")
                value: Features.soundFx && ServiceSoundFx.enabled ? "On" : ""
                target: "effects"
            }

            StageNavRow {
                icon: "music_note"
                tonal: ServicePipewire.playbacks.length > 0
                title: I18n.t("setting.sound.title_playing_now", "Playing now")
                subtitle: root.playingSummary
                value: ServicePipewire.playbacks.length > 0 ? String(ServicePipewire.playbacks.length) : ""
                target: "apps"
            }
        }

        DevicePage {
            stageId: "output"
            title: I18n.t("setting.sound.title_output_2", "Output")
            devices: ServicePipewire.sinks
            selected: ServicePipewire.sink
            icon: "speaker"
            onChosen: node => ServicePipewire.setAudioSink(node)
        }

        DevicePage {
            stageId: "input"
            title: I18n.t("setting.sound.title_input_2", "Input")
            devices: ServicePipewire.sources
            selected: ServicePipewire.source
            icon: "mic"
            onChosen: node => ServicePipewire.setAudioSource(node)
        }

        StageLazy {
            stageId: "effects"

            StagePage {
                stageId: "effects"
                title: I18n.t("setting.sound.title_sound_effects_2", "Sound effects")

                StageSwitchRow {
                    icon: "equalizer"
                    title: I18n.t("setting.sound.title_sound_effects_3", "Sound effects")
                    subtitle: ServiceSoundFx.error !== "" ? ServiceSoundFx.error : "Bass, warmth and clarity for everything you play"
                    checked: ServiceSoundFx.enabled
                    onToggled: on => ServiceSoundFx.set({ soundFxOn: on })
                }

                StageGap {}

                StageChoiceRow {
                    enabled: ServiceSoundFx.enabled
                    title: I18n.t("setting.sound.title_style", "Style")
                    subtitle: I18n.t("setting.sound.subtitle_bass_boost_adds_weight_warm_softens_clea", "Bass boost adds weight, Warm softens, Clear vocals lifts voices, Late night evens out loud and quiet parts")
                    options: ServiceSoundFx.styles
                    current: ServiceSoundFx.style
                    onPicked: v => ServiceSoundFx.set({ soundFxStyle: v })
                }

                StageSliderRow {
                    enabled: ServiceSoundFx.enabled
                    icon: "speaker"
                    title: I18n.t("setting.sound.title_bass", "Bass")
                    subtitle: I18n.t("setting.sound.subtitle_added_on_top_of_the_style", "Added on top of the style")
                    from: -6
                    to: 12
                    step: 1
                    current: ServiceSoundFx.bass
                    format: v => (v > 0 ? "+" : "") + Math.round(v) + " dB"
                    onCommitted: v => ServiceSoundFx.set({ soundFxBass: Math.round(v) })
                }

                StageSliderRow {
                    enabled: ServiceSoundFx.enabled
                    icon: "graphic_eq"
                    title: I18n.t("setting.sound.title_treble", "Treble")
                    subtitle: I18n.t("setting.sound.subtitle_added_on_top_of_the_style_2", "Added on top of the style")
                    from: -6
                    to: 9
                    step: 1
                    current: ServiceSoundFx.treble
                    format: v => (v > 0 ? "+" : "") + Math.round(v) + " dB"
                    onCommitted: v => ServiceSoundFx.set({ soundFxTreble: Math.round(v) })
                }

                StageGap {}

                StageChoiceRow {
                    enabled: ServiceSoundFx.enabled
                    title: I18n.t("setting.sound.title_listening_on", "Listening on")
                    subtitle: ServiceSoundFx.target === "auto" && ServiceSoundFx.detected !== ""
                        ? I18n.t("ui.settings.sound.detected", { name: ServiceSoundFx.detected })
                        : I18n.t("ui.settings.sound.harmonic", "Speakers get harmonic bass instead of a deep boost they can't play")
                    options: [
                        { value: "auto", label: I18n.t("setting.sound.label_auto", "Auto"), icon: "auto_mode" },
                        { value: "speakers", label: I18n.t("setting.sound.label_speakers", "Speakers"), icon: "laptop" },
                        { value: "headphones", label: I18n.t("setting.sound.label_headphones", "Headphones"), icon: "headphones" }
                    ]
                    current: ServiceSoundFx.target
                    onPicked: v => ServiceSoundFx.set({ soundFxTarget: v })
                }

                StageNote {
                    content: I18n.t("setting.sound.content_runs_through_easyeffects_in_the_backgrou", "Runs through EasyEffects in the background. A limiter at the end keeps boosts from distorting.")
                }
            }
        }

        StageLazy {
            stageId: "apps"

            StagePage {
                stageId: "apps"
                title: I18n.t("setting.sound.title_playing_now_2", "Playing now")

                StageNote {
                    visible: ServicePipewire.playbacks.length === 0
                    content: I18n.t("setting.sound.content_nothing_is_playing_apps_show_up_here_wit", "Nothing is playing. Apps show up here with their own volume while they play sound.")
                }

                Repeater {
                    model: ServicePipewire.playbacks

                    StageSliderRow {
                        required property var modelData
                        icon: "graphic_eq"
                        title: root.appName(modelData)
                        subtitle: modelData.properties?.["media.name"] ?? ""
                        from: 0
                        to: 1
                        current: modelData.audio?.volume ?? 0
                        format: v => Math.round(v * 100) + "%"
                        onMoved: v => ServicePipewire.setSinkVolume(modelData, v)
                    }
                }
            }
        }
    }

    component DevicePage: StagePage {
        id: devicePage

        property var devices: []
        property var selected: null
        property string icon: ""
        signal chosen(var node)

        Repeater {
            model: devicePage.devices

            StageRow {
                required property var modelData
                readonly property bool current: modelData === devicePage.selected
                icon: devicePage.icon
                tonal: current
                clickable: !current
                title: modelData.description ?? modelData.name ?? ""
                subtitle: root.details(modelData)
                value: current ? I18n.t("ui.settings.sound.in_use", "In use") : ""
                onClicked: devicePage.chosen(modelData)
            }
        }
    }
}
