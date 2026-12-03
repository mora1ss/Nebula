// IconUtils.qml
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.settings

Item {
    property var greyIndex: ({})

    FileView {
        path: KindleMode.recolorIcons && KindleMode.iconAssets !== "" ? KindleMode.iconAssets + "/icon-index.json" : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                greyIndex = JSON.parse(text())
            } catch (e) {
                greyIndex = ({})
            }
        }
    }

    property var colourIndex: ({})

    PersistentProperties {
        id: iconStart
        reloadableId: "iconUtilStartTheme"
        property string theme: ""
        property bool known: false
        property bool reading: false
        onLoaded: if (!iconStart.known) iconStart.reading = true
    }

    FileView {
        path: iconStart.reading ? Quickshell.env("HOME") + "/.config/qt6ct/qt6ct.conf" : ""
        onLoaded: {
            const m = text().match(/^icon_theme=(.*)$/m)
            iconStart.theme = m ? m[1].trim() : ""
            iconStart.known = true
            iconStart.reading = false
        }
    }

    FileView {
        path: iconStart.theme.startsWith("gowall-") && iconStart.theme.endsWith("-kindle")
            ? Quickshell.env("HOME") + "/.cache/quickshell/gowall/assets-kindle/source-index.json" : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                colourIndex = JSON.parse(text())
            } catch (e) {
                colourIndex = ({})
            }
        }
    }

    function themeIcon(name, fallback) {
        const file = KindleMode.recolorIcons ? greyIndex[name ?? ""] : colourIndex[name ?? ""]
        if (file)
            return "file://" + file
        return fallback === undefined ? Quickshell.iconPath(name) : Quickshell.iconPath(name, fallback)
    }

    function getIconName(windowClass) {
        const iconMap = {
            "firefox": "firefox",
            "google-chrome": "google-chrome",
            "chromium": "chromium",
            "code": "visual-studio-code",
            "discord": "discord",
            "spotify": "spotify",
            "kitty": "kitty",
            "alacritty": "Alacritty",
            "thunar": "thunar",
            "vlc": "vlc",
            "steam": "steam",
            "obsidian": "obsidian",
            "telegram": "telegram",
            "brave-browser": "brave-browser",
            "zen": "zen-browser",
            "emblem-mail": "telegram",
            "quickshell": "Quickshell"

        }

        if (!windowClass) return ""
        var lowerClass = windowClass.toLowerCase()
        return iconMap[lowerClass] || lowerClass || ""
    }

    function imageSource(src) {
        const s = (src ?? "").toString()
        if (s.startsWith("image://icon//"))
            return "file://" + s.slice(13)
        return s
    }

    function normalizeIconInput(icon) {
        const s = (icon ?? "").toString().trim()
        if (s === "")
            return ""
        if (s.startsWith("image://icon//"))
            return "file://" + s.slice(13)
        return s
    }

    function resolveIconSource(icon, appName, fallback) {
        const fb = (fallback === undefined || fallback === "") ? "application-x-executable" : fallback
        const candidates = []
        const push = v => {
            const s = normalizeIconInput(v)
            if (s !== "" && candidates.indexOf(s) === -1)
                candidates.push(s)
        }
        push(icon)
        push(appName)

        let bestName = ""
        let bestSource = ""
        const consider = (name, source) => {
            if (source === "")
                return false
            // themeIcon() returns a file:// path for our local recolour indexes, or an
            // image://icon URL from Quickshell.iconPath(). Accept both as resolved hits;
            // only remember a non-file source as a last resort in case a later candidate
            // resolves to a concrete file.
            if (source.startsWith("file://"))
                return true
            if (bestSource === "") {
                bestName = name
                bestSource = source
            }
            return false
        }

        for (let i = 0; i < candidates.length; i++) {
            const c = candidates[i]
            if (c.startsWith("file://") || c.startsWith("/") || c.startsWith("image://"))
                return c
            const lower = c.toLowerCase()
            if (lower === "nebula" || lower === "nebula-settings" || lower.includes("nebula-settings"))
                return Qt.resolvedUrl("../../assets/applications/nebula-settings.svg")

            // Prefer the original icon name as-is (desktop Icon= is case-sensitive in
            // practice), then fall back to the mapped/normalised window-class name.
            const direct = themeIcon(c, "")
            if (consider(c, direct))
                return direct

            const mapped = getIconName(c)
            if (mapped !== "" && mapped !== c) {
                const p = themeIcon(mapped, "")
                if (consider(mapped, p))
                    return p
            }
        }

        if (bestSource !== "")
            return bestSource
        if (bestName !== "")
            return themeIcon(bestName, fb)

        const fbLower = fb.toLowerCase()
        if (fbLower === "nebula" || fbLower === "nebula-settings" || fbLower.includes("nebula-settings"))
            return Qt.resolvedUrl("../../assets/applications/nebula-settings.svg")
        return themeIcon(fb, "image-missing")
    }

    function getIconPath(windowClass, fallback = "application-x-executable") {
        return resolveIconSource(windowClass, "", fallback)
    }

    function getDesktopIconPath(iconName, fallback = "application-x-executable") {
        return resolveIconSource(iconName, "", fallback)
    }

    function getSystemIcon(iconName) {
        if (KindleMode.recolorIcons && KindleMode.iconAssets !== "")
            return "file://" + KindleMode.iconAssets + "/" + iconName + ".svg"
        return Qt.resolvedUrl("../../assets/" + iconName + ".svg")
    }

    function getSystemIconPng(iconName){
        return Qt.resolvedUrl("../../assets/" + iconName + ".png")
    }

    function getImage(name){
        return Qt.resolvedUrl("../../assets/" + name)
    }
}

