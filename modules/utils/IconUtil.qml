// IconUtils.qml
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.settings

Item {
    id: root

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
            root._appState.exists = ({})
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
        path: iconStart.reading ? Paths.home + "/.config/qt6ct/qt6ct.conf" : ""
        onLoaded: {
            const m = text().match(/^icon_theme=(.*)$/m)
            iconStart.theme = m ? m[1].trim() : ""
            iconStart.known = true
            iconStart.reading = false
        }
    }

    FileView {
        path: iconStart.theme.startsWith("nebula-grey-")
            ? Paths.cache("grey-icons/assets/source-index.json") : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                colourIndex = JSON.parse(text())
            } catch (e) {
                colourIndex = ({})
            }
            root._appState.exists = ({})
        }
    }

    // ── app lookup index (DesktopEntries) ─────────────────────────────────────
    // Stored in a plain JS object so resolving an icon from a property binding
    // never writes back to an observable property and triggers a binding loop.
    property var _appState: ({ index: null, exists: ({}) })
    property int _entriesVersion: 0

    Connections {
        target: DesktopEntries.applications ?? null
        function onValuesChanged() {
            root._appState.index = null
            root._appState.exists = ({})
            root._entriesVersion++
        }
    }

    readonly property var _aliases: ({
        "firefox": ["firefox", "firefox-esr"],
        "google-chrome": ["google-chrome", "google-chrome-stable"],
        "chrome": ["google-chrome", "google-chrome-stable", "chromium"],
        "chromium": ["chromium"],
        "code": ["visual-studio-code", "vscode"],
        "vscodium": ["vscodium"],
        "discord": ["discord"],
        "spotify": ["spotify"],
        "kitty": ["kitty"],
        "alacritty": ["Alacritty", "alacritty"],
        "thunar": ["Thunar", "thunar"],
        "vlc": ["vlc"],
        "steam": ["steam"],
        "obsidian": ["obsidian"],
        "telegram": ["telegram", "org.telegram.desktop"],
        "brave-browser": ["brave", "brave-browser", "brave-desktop"],
        "brave-desktop": ["brave-desktop", "brave", "brave-browser"],
        "brave": ["brave", "brave-browser", "brave-desktop"],
        "zen": ["zen-browser", "zen"],
        "zen-browser": ["zen-browser", "zen"],
        "emblem-mail": ["telegram"],
        "quickshell": ["Quickshell", "quickshell", "org.quickshell"],
        "qshell": ["Quickshell", "quickshell", "org.quickshell"],
        "uuctl": ["uuctl"],
        "qt6ct": ["preferences-desktop-theme"],
        "org.quickshell": ["Quickshell", "quickshell"]
    })

    function _normKey(value) {
        let s = String(value ?? "").trim().toLowerCase()
        if (s.endsWith(".desktop"))
            s = s.slice(0, -8)
        return s
    }

    function _baseName(path) {
        const s = String(path ?? "")
        const i = s.lastIndexOf("/")
        return i >= 0 ? s.slice(i + 1) : s
    }

    function _stripExt(name) {
        return String(name ?? "").replace(/\.(png|svg|xpm|ico)$/i, "")
    }

    function _buildAppIndex() {
        const map = {}
        const apps = DesktopEntries.applications && DesktopEntries.applications.values
            ? DesktopEntries.applications.values : []
        const put = (bucket, key, entry) => {
            const k = root._normKey(key)
            if (k !== "" && bucket[k] === undefined)
                bucket[k] = entry
        }
        const strong = {}
        const weak = {}
        for (let i = 0; i < apps.length; i++) {
            const e = apps[i]
            if (!e) continue
            put(strong, e.id ?? "", e)
            put(strong, e.startupClass ?? "", e)
        }
        for (let i = 0; i < apps.length; i++) {
            const e = apps[i]
            if (!e) continue
            put(strong, e.name ?? "", e)
            put(strong, e.genericName ?? "", e)
        }
        for (let i = 0; i < apps.length; i++) {
            const e = apps[i]
            if (!e) continue
            const id = root._normKey(e.id ?? "")
            const tail = id.slice(id.lastIndexOf(".") + 1)
            if (tail !== id && tail.length > 2)
                put(weak, tail, e)
            const cmd = e.command && e.command.length > 0 ? String(e.command[0]) : ""
            if (cmd !== "")
                put(weak, root._baseName(cmd), e)
        }
        for (const k in strong) {
            if (strong[k] !== undefined)
                map["=" + k] = strong[k]
        }
        for (const k in weak) {
            if (map["=" + k] === undefined && map[k] === undefined)
                map[k] = weak[k]
        }
        root._appState.index = map
    }

    function findAppEntry(key) {
        const raw = String(key ?? "").trim()
        if (raw === "") return null
        // Read the version so icon bindings refresh once DesktopEntries finishes loading.
        void root._entriesVersion
        if (root._appState.index === null)
            root._buildAppIndex()
        const index = root._appState.index
        const norm = root._normKey(raw)
        let entry = index["=" + norm] ?? index[norm] ?? null
        if (!entry && typeof DesktopEntries.heuristicLookup === "function") {
            try {
                entry = DesktopEntries.heuristicLookup(raw)
            } catch (e) {
                entry = null
            }
        }
        return entry ?? null
    }

    function _directSource(icon) {
        const s = String(icon ?? "").trim()
        if (s === "") return ""
        if (s.startsWith("file://") || s.startsWith("image://")
                || s.startsWith("http://") || s.startsWith("https://"))
            return s
        if (s.startsWith("/"))
            return s
        return ""
    }

    function _indexPath(index, name) {
        if (!index) return ""
        const s = String(name ?? "").trim()
        if (s === "") return ""
        const lower = s.toLowerCase()
        const keys = [s, lower, root._stripExt(s), root._stripExt(lower)]
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i]
            if (k !== "" && index[k] !== undefined && index[k] !== "")
                return index[k]
        }
        return ""
    }

    // Returns the theme-resolvable spelling of an icon name, or "" if missing.
    function _themeName(name) {
        const s = root._stripExt(String(name ?? "").trim())
        if (s === "") return ""
        const cache = root._appState.exists
        const keys = [s, s.toLowerCase()]
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i]
            if (k === "") continue
            if (cache[k] !== undefined) {
                if (cache[k] !== "")
                    return cache[k]
                continue
            }
            let ok = false
            try {
                ok = typeof Quickshell.hasThemeIcon === "function"
                    ? Quickshell.hasThemeIcon(k)
                    : Quickshell.iconPath(k, true) !== ""
            } catch (e) {
                ok = false
            }
            const matched = ok ? k : ""
            cache[k] = matched
            if (matched !== "")
                return matched
        }
        return ""
    }

    function iconExists(name) {
        const s = String(name ?? "").trim()
        if (s === "") return false
        if (root._directSource(s) !== "") return true
        const index = KindleMode.recolorIcons ? root.greyIndex : root.colourIndex
        if (root._indexPath(index, s) !== "") return true
        return root._themeName(s) !== ""
    }

    function _addCandidate(out, value) {
        const s = String(value ?? "").trim()
        if (s !== "" && out.indexOf(s) < 0) out.push(s)
    }

    function iconCandidates(key) {
        const out = []
        const raw = String(key ?? "").trim()
        if (raw === "") return out
        root._addCandidate(out, raw)
        const stripped = root._stripExt(raw)
        root._addCandidate(out, stripped)
        if (stripped.toLowerCase().endsWith(".desktop")) {
            const noDesktop = stripped.slice(0, -8)
            root._addCandidate(out, noDesktop)
            root._addCandidate(out, noDesktop.toLowerCase())
        }
        root._addCandidate(out, stripped.toLowerCase())
        const entry = root.findAppEntry(raw)
        if (entry) {
            root._addCandidate(out, entry.icon)
            root._addCandidate(out, root._stripExt(entry.icon))
            root._addCandidate(out, root._normKey(entry.id ?? ""))
        }
        const norm = root._normKey(raw)
        const alias = root._aliases[norm] ?? root._aliases[stripped.toLowerCase()]
        if (alias) {
            for (let i = 0; i < alias.length; i++)
                root._addCandidate(out, alias[i])
        }
        return out
    }

    function themeIcon(name, fallback) {
        const checkOnly = fallback === true
        const fb = typeof fallback === "string" ? fallback : ""
        const raw = String(name ?? "").trim()
        const index = KindleMode.recolorIcons ? root.greyIndex : root.colourIndex
        if (raw !== "") {
            if (raw === "nebula-settings")
                return SettingsAppIcon.path
            const direct = root._directSource(raw)
            if (direct !== "")
                return direct
            const candidates = root.iconCandidates(raw)
            for (let i = 0; i < candidates.length; i++) {
                const c = candidates[i]
                const directC = root._directSource(c)
                if (directC !== "") return directC
                const indexed = root._indexPath(index, c)
                if (indexed !== "") return indexed
                const matched = root._themeName(c)
                if (matched !== "")
                    return Quickshell.iconPath(matched)
            }
        }
        if (checkOnly) return ""
        if (fb !== "") {
            if (fb === "nebula-settings") return SettingsAppIcon.path
            const directFb = root._directSource(fb)
            if (directFb !== "") return directFb
            const indexedFb = root._indexPath(index, fb)
            if (indexedFb !== "") return indexedFb
            const matchedFb = root._themeName(fb)
            if (matchedFb !== "")
                return Quickshell.iconPath(matchedFb)
        }
        return ""
    }

    function getIconName(windowClass) {
        const raw = String(windowClass ?? "").trim()
        if (raw === "") return ""
        if (raw === "nebula-settings") return "nebula-settings"
        const entry = root.findAppEntry(raw)
        if (entry && entry.icon) return root._stripExt(entry.icon)
        const candidates = root.iconCandidates(raw)
        for (let i = 0; i < candidates.length; i++) {
            const c = candidates[i]
            if (root._directSource(c) !== "") return c
            const matched = root._themeName(c)
            if (matched !== "") return matched
        }
        const lower = raw.toLowerCase()
        const alias = root._aliases[root._normKey(raw)]
        return alias && alias.length > 0 ? alias[0] : lower
    }

    function imageSource(src) {
        const s = src ?? ""
        return s.startsWith("image://icon//") ? s.slice(13) : s
    }

    function notifSymbol(appIcon, appName) {
        const ic = (appIcon || "").toLowerCase()
        const ap = (appName || "").toLowerCase()
        if (ic.includes("camera-photo") || ap.includes("screenshot")) return "photo_camera"
        if (ic.includes("camera-video") || ap.includes("record"))     return "screen_record"
        if (ic.includes("dialog-error") || ic.includes("error"))      return "error_outline"
        if (ic.includes("bluetooth"))                                  return "bluetooth"
        if (ic.includes("network") || ic.includes("wifi"))            return "wifi"
        if (ic.startsWith("battery_"))                                 return ic
        if (ic.includes("battery"))                                    return "battery_std"
        if (ic.includes("volume") || ic.includes("audio"))            return "volume_up"
        return ""
    }

    function getIconPath(windowClass, fallback = "application-x-executable") {
        const name = String(windowClass ?? "").trim()
        if (name === "") return root.themeIcon("", fallback)
        if (name === "nebula-settings") return SettingsAppIcon.path
        const entry = root.findAppEntry(name)
        if (entry && entry.icon) {
            const resolved = root.themeIcon(entry.icon, true)
            if (resolved !== "") return resolved
        }
        const resolvedName = root.themeIcon(root.getIconName(name), true)
        if (resolvedName !== "") return resolvedName
        return root.themeIcon("", fallback)
    }

    function getDesktopIconPath(iconName, fallback = "application-x-executable") {
        const icon = String(iconName ?? "").trim()
        if (icon === "") return root.themeIcon("", fallback)
        const direct = root._directSource(icon)
        if (direct !== "") return direct
        const entry = root.findAppEntry(icon)
        if (entry && entry.icon) {
            const resolved = root.themeIcon(entry.icon, true)
            if (resolved !== "") return resolved
        }
        const resolved = root.themeIcon(icon, true)
        if (resolved !== "") return resolved
        return root.themeIcon("", fallback)
    }

    function appIconForStream(node) {
        const p = node && node.properties ? node.properties : ({})
        const keys = [
            p["application.icon-name"],
            p["application.id"],
            p["application.process.binary"],
            p["application.name"],
            p["window.class"],
            node ? node.name : ""
        ]
        for (let i = 0; i < keys.length; i++) {
            const k = String(keys[i] ?? "").trim()
            if (k === "") continue
            const entry = root.findAppEntry(k)
            if (entry && entry.icon) {
                const resolved = root.themeIcon(entry.icon, true)
                if (resolved !== "") return resolved
            }
        }
        for (let i = 0; i < keys.length; i++) {
            const k = String(keys[i] ?? "").trim()
            if (k === "") continue
            const resolved = root.themeIcon(k, true)
            if (resolved !== "") return resolved
        }
        return ""
    }

    function getSystemIcon(iconName) {
        if (KindleMode.recolorIcons && KindleMode.iconAssets !== "")
            return KindleMode.iconAssets + "/" + iconName + ".svg"
        return Quickshell.shellPath("assets/" + iconName + ".svg")
    }

    function getSystemIconPng(iconName){
        return Quickshell.shellPath("assets/" + iconName + ".png")
    }

    function getImage(name){
        return Quickshell.shellPath("assets/" + name)
    }
}
