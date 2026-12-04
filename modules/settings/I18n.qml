pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string i18nDir: Quickshell.shellDir + "/assets/i18n"

    readonly property var languageCodes: ["en", "pt"]
    readonly property var languageNames: ["English", "Português"]
    readonly property var languageMap: ({
        "en": "English",
        "pt": "Português"
    })

    property string currentLang: "en"
    property var translations: ({})
    property bool isReady: false
    property int revision: 0

    property var _fallbackData: null
    property var _langData: null

    signal languageChanged()

    function normalizeLang(code) {
        const raw = (code ?? "").toString().trim()
        if (raw === "")
            return ""
        const lower = raw.toLowerCase().replace("-", "_")
        if (lower === "pt" || lower.startsWith("pt_"))
            return "pt"
        if (lower === "en" || lower.startsWith("en_"))
            return "en"
        const short = lower.split("_")[0]
        return root.languageCodes.indexOf(short) !== -1 ? short : "en"
    }

    function systemLanguage() {
        const name = Qt.locale().name
        const detected = root.normalizeLang(name)
        return detected !== "" ? detected : "en"
    }

    function resolvedLanguage(settingValue) {
        const normalized = root.normalizeLang(settingValue)
        if (normalized !== "")
            return normalized
        return root.systemLanguage()
    }

    function syncFromSettings() {
        const gen = SettingsConfig.general ?? ({})
        const lang = root.resolvedLanguage(gen.language)
        if (lang !== root.currentLang)
            root.currentLang = lang
    }

    function languageName(code) {
        const c = root.normalizeLang(code) || root.currentLang
        return root.languageMap[c] || c
    }

    function resolveNode(lang, key) {
        if (!root.translations || !root.translations[lang])
            return undefined

        const parts = key.split(".")
        let current = root.translations[lang]

        for (let i = 0; i < parts.length; i++) {
            if (current === null || current === undefined || current[parts[i]] === undefined)
                return undefined
            current = current[parts[i]]
        }

        return current
    }

    function resolveKey(lang, key) {
        const node = root.resolveNode(lang, key)
        return typeof node === "string" ? node : null
    }

    function interpolate(text, args) {
        if (args && typeof args === "object") {
            for (const k in args)
                text = text.replace(new RegExp("\\{" + k + "\\}", "g"), String(args[k]))
        }
        return text
    }

    function has(key) {
        return root.resolveNode(root.currentLang, key) !== undefined
                || root.resolveNode("en", key) !== undefined
    }

    function t(key, args) {
        // Reactive dependencies: any binding calling t() will re-evaluate when
        // language or translations change.
        const _rev = root.revision
        const _lang = root.currentLang
        const _ready = root.isReady

        const fallback = typeof args === "string" ? args : key
        if (!_ready)
            return fallback

        let text = root.resolveKey(_lang, key)
        if (text === null && _lang !== "en")
            text = root.resolveKey("en", key)
        if (text === null)
            return fallback

        return root.interpolate(text, args)
    }

    function pluralCategory(count, lang) {
        // English and Portuguese both use "one" for exactly one and "other"
        // for everything else (including zero).
        return Number(count) === 1 ? "one" : "other"
    }

    // Translate a counted phrase. The catalog node is an object with
    // "one"/"other" variants (and optionally "many" for future languages).
    // Falls back to the "other" form when a variant is missing.
    function tn(key, count, args) {
        // Same reactive dependencies as t().
        const _rev = root.revision
        const _lang = root.currentLang
        const _ready = root.isReady

        if (!_ready)
            return key

        let node = root.resolveNode(_lang, key)
        if (node === undefined && _lang !== "en")
            node = root.resolveNode("en", key)
        if (node === undefined)
            return key

        let text = null
        if (typeof node === "string") {
            text = node
        } else if (node && typeof node === "object") {
            const category = root.pluralCategory(count, _lang)
            text = node[category] ?? node.other ?? node.one ?? null
        }
        if (text === null)
            return key

        const values = Object.assign({ count: count }, args ?? ({}))
        return root.interpolate(text, values)
    }

    function updateTranslations() {
        if (!root._fallbackData && (root.currentLang === "en" || !root._langData))
            return

        const next = Object.assign({}, root.translations)
        if (root._fallbackData)
            next["en"] = root._fallbackData
        if (root.currentLang !== "en" && root._langData)
            next[root.currentLang] = root._langData

        root.translations = next
        root.isReady = true
        root.revision += 1
        root.languageChanged()
    }

    onCurrentLangChanged: {
        root._langData = null
        if (root.currentLang !== "en") {
            langFileView.path = root.i18nDir + "/" + root.currentLang + ".json"
            langFileView.reload()
        } else {
            langFileView.path = ""
            root.updateTranslations()
        }
    }

    Connections {
        target: SettingsConfig
        function onGeneralChanged() {
            root.syncFromSettings()
        }
        function onSettingsReadyChanged() {
            if (SettingsConfig.settingsReady)
                root.syncFromSettings()
        }
    }

    FileView {
        id: fallbackFileView
        path: root.i18nDir + "/en.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const txt = typeof text === "function" ? text() : text
            if (txt && txt.trim().length > 0) {
                try {
                    root._fallbackData = JSON.parse(txt)
                    root.updateTranslations()
                } catch (e) {
                    console.warn("I18n: failed to parse en.json:", e)
                }
            }
        }
    }

    FileView {
        id: langFileView
        path: root.currentLang !== "en" ? (root.i18nDir + "/" + root.currentLang + ".json") : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const txt = typeof text === "function" ? text() : text
            if (txt && txt.trim().length > 0) {
                try {
                    root._langData = JSON.parse(txt)
                    root.updateTranslations()
                } catch (e) {
                    console.warn("I18n: failed to parse", root.currentLang, "json:", e)
                }
            }
        }
    }

    Component.onCompleted: {
        root.syncFromSettings()
        fallbackFileView.reload()
        if (root.currentLang !== "en")
            langFileView.reload()

        const fb = typeof fallbackFileView.text === "function" ? fallbackFileView.text() : fallbackFileView.text
        if (fb && fb.trim().length > 0) {
            try { root._fallbackData = JSON.parse(fb) } catch (e) {}
        }
        if (root.currentLang !== "en") {
            const lt = typeof langFileView.text === "function" ? langFileView.text() : langFileView.text
            if (lt && lt.trim().length > 0) {
                try { root._langData = JSON.parse(lt) } catch (e) {}
            }
        }
        root.updateTranslations()
    }
}
