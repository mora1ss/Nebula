import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.modules.utils
import qs.modules.settings
import qs.modules.customComponents

WelcomeTile {
    id: section

    icon: "deployed_code"
    title: I18n.t("welcome.tile_packages.title_packages", "PACKAGES")
    note: section.scanning ? "checking"
        : section.missing.length === 0 ? I18n.t("ui.welcome.packages_all_present", "all present")
                                       : I18n.t("ui.welcome.packages_missing", { count: section.missing.length })

    readonly property var tools: [
        { cmd: "cliphist",      pkg: "cliphist",      label: I18n.t("welcome.tile_packages.label_clipboard", "Clipboard")   },
        { cmd: "wl-copy",       pkg: "wl-clipboard",  label: I18n.t("welcome.tile_packages.label_copy_paste", "Copy paste")  },
        { cmd: "brightnessctl", pkg: "brightnessctl", label: I18n.t("welcome.tile_packages.label_brightness", "Brightness")  },
        { cmd: "grimblast",     pkg: "grimblast-git", label: I18n.t("welcome.tile_packages.label_screenshots", "Screenshots") },
        { cmd: "swappy",        pkg: "swappy",        label: I18n.t("welcome.tile_packages.label_annotation", "Annotation")  },
        { cmd: "wf-recorder",   pkg: "wf-recorder",   label: I18n.t("welcome.tile_packages.label_recording", "Recording")   },
        { cmd: "cava",          pkg: "cava",          label: I18n.t("welcome.tile_packages.label_visualiser", "Visualiser")  },
        { cmd: "qalc",          pkg: "libqalculate",  label: I18n.t("welcome.tile_packages.label_calculator", "Calculator")  },
        { cmd: "qrencode",      pkg: "qrencode",      label: I18n.t("welcome.tile_packages.label_wi_fi_qr", "Wi-Fi QR")    },
        { cmd: "ddcutil",       pkg: "ddcutil",       label: I18n.t("welcome.tile_packages.label_monitor_ddc", "Monitor DDC") }
    ]

    property var found: ({})
    property bool scanning: true
    property bool venvOk: false

    readonly property var missing: {
        const out = []
        for (const t of section.tools)
            if (section.found[t.cmd] === false) out.push(t.pkg)
        if (!section.scanning && !section.venvOk) out.push("materialyoucolor")
        return out
    }

    function scan() {
        if (checker.running)
            return
        section.scanning = true
        let script = ""
        for (const t of section.tools)
            script += 'command -v ' + t.cmd + ' >/dev/null 2>&1 && echo "' + t.cmd + ':1" || echo "' + t.cmd + ':0"\n'
        script += 'V="${NEBULA_VENV:-$HOME/.local/state/quickshell/.venv}"\n'
        script += '"$V/bin/python" -c "import materialyoucolor" >/dev/null 2>&1 && echo "venv:1" || echo "venv:0"\n'
        checker.command = ["bash", "-c", script]
        checker.running = true
    }

    Process {
        id: checker

        stdout: StdioCollector {
            onStreamFinished: {
                const map = ({})
                for (const line of text.trim().split("\n")) {
                    const parts = line.split(":")
                    if (parts.length !== 2) continue
                    if (parts[0] === "venv") section.venvOk = parts[1] === "1"
                    else map[parts[0]] = parts[1] === "1"
                }
                section.found = map
                section.scanning = false
            }
        }
    }

    property bool copied: false
    Timer { id: copyReset; interval: 1600; onTriggered: section.copied = false }

    Component.onCompleted: section.scan()

    CustomText {
        Layout.fillWidth: true
        content: I18n.t("welcome.tile_packages.content_each_backs_one_feature_a_missing_package", "Each backs one feature. A missing package switches that feature off, nothing else.")
        size: 12
        customColor: Colors.outline
        wrapMode: Text.WordWrap
    }

    Flow {
        Layout.fillWidth: true
        spacing: 6

        StatusChip {
            label: I18n.t("welcome.tile_packages.label_colour_engine", "Colour engine")
            status: section.scanning ? 0 : section.venvOk ? 1 : 2
        }

        Repeater {
            model: section.tools

            StatusChip {
                required property var modelData
                label: modelData.label
                status: section.found[modelData.cmd] === true ? 1
                      : section.found[modelData.cmd] === false ? 2
                                                               : 0
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        M3Button {
            visible: !section.scanning && section.missing.length > 0
            size: "xsmall"
            variant: section.copied ? "filled" : "tonal"
            icon: section.copied ? "check" : "content_copy"
            label: I18n.t("welcome.tile_packages.label_copy_install_command", "Copy install command")
            onClicked: {
                Quickshell.clipboardText = "yay -S --needed " + section.missing.join(" ")
                section.copied = true
                copyReset.restart()
            }
        }

        M3Button {
            size: "xsmall"
            variant: "text"
            icon: "refresh"
            label: I18n.t("welcome.tile_packages.label_re_check", "Re-check")
            enabledButton: !section.scanning
            onClicked: section.scan()
        }

        Item { Layout.fillWidth: true }
    }
}
