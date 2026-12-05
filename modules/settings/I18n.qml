pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string i18nDir: Quickshell.shellDir + "/assets/i18n"

    // Language list comes from assets/i18n/languages.json. The fallbacks keep
    // the shell working before the manifest has been read.
    property var languages: [
        { code: "en", name: "English", englishName: "English", aliases: [] }
    ]
    property string defaultLanguage: "en"

    readonly property var languageCodes: root.languages.map(l => l.code)
    readonly property var languageNames: root.languages.map(l => l.name)
    readonly property var languageMap: {
        const map = {}
        for (const l of root.languages)
            map[l.code] = l.name
        return map
    }
    readonly property var englishMap: {
        const map = {}
        for (const l of root.languages)
            map[l.code] = l.englishName ?? l.name ?? l.code
        return map
    }
    readonly property var aliasMap: {
        const map = {}
        for (const l of root.languages)
            for (const alias of (l.aliases ?? [])) {
                const key = root.normalizeCode(alias)
                // A normalized alias equal to a code is already matched exactly.
                if (key !== "" && root.languageCodes.indexOf(key) === -1)
                    map[key] = l.code
            }
        return map
    }

    property string currentLang: root.defaultLanguage
    property var translations: ({})
    property bool isReady: false
    property int revision: 0

    property var _fallbackData: null
    property var _langData: null

    signal languageChanged()

    function normalizeCode(code) {
        return (code ?? "").toString().trim().toLowerCase().replace(/_/g, "-")
    }

    function normalizeLang(code) {
        const raw = root.normalizeCode(code)
        if (raw === "")
            return ""

        // Composite codes win first, so pt-br and pt-pt stay distinct.
        if (root.languageCodes.indexOf(raw) !== -1)
            return raw

        // Declared aliases (for example pt_BR or the bare pt) map to a code.
        if (root.aliasMap[raw] !== undefined)
            return root.aliasMap[raw]

        // Fall back to the short prefix, so es-MX resolves to es.
        const short = raw.split("-")[0]
        if (root.languageCodes.indexOf(short) !== -1)
            return short

        return root.defaultLanguage
    }

    function systemLanguage() {
        const name = Qt.locale().name
        const detected = root.normalizeLang(name)
        return detected !== "" ? detected : root.defaultLanguage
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

    function languageEnglishName(code) {
        const c = root.normalizeLang(code) || root.currentLang
        return root.englishMap[c] || root.languageName(c)
    }

    function applyLanguages(data) {
        if (!data || !Array.isArray(data.languages) || data.languages.length === 0)
            return

        const list = []
        for (const item of data.languages) {
            const code = root.normalizeCode(item.code)
            if (code === "")
                continue
            list.push({
                code: code,
                name: item.name ?? item.code ?? code,
                englishName: item.englishName ?? item.name ?? code,
                aliases: Array.isArray(item.aliases) ? item.aliases : []
            })
        }
        if (list.length === 0)
            return

        const wanted = root.normalizeCode(data.default ?? list[0].code)
        root.languages = list
        root.defaultLanguage = list.some(l => l.code === wanted) ? wanted : list[0].code

        if (root.languageCodes.indexOf(root.currentLang) === -1)
            root.currentLang = root.defaultLanguage
        else
            root.syncFromSettings()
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
                || root.resolveNode(root.defaultLanguage, key) !== undefined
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
        if (text === null && _lang !== root.defaultLanguage)
            text = root.resolveKey(root.defaultLanguage, key)
        if (text === null)
            return fallback

        return root.interpolate(text, args)
    }

    function pluralCategory(count) {
        // Language-independent default: exactly one uses "one", everything
        // else (including zero) uses "other".
        return Number(count) === 1 ? "one" : "other"
    }

    // Translate a counted phrase. Catalogs use "one"/"other"; "_one"/"_other"
    // are accepted as compatibility aliases. Missing variants fall back to the
    // other form, so no per-language plural rules are needed.
    function tn(key, count, args) {
        // Same reactive dependencies as t().
        const _rev = root.revision
        const _lang = root.currentLang
        const _ready = root.isReady

        if (!_ready)
            return key

        let node = root.resolveNode(_lang, key)
        if (node === undefined && _lang !== root.defaultLanguage)
            node = root.resolveNode(root.defaultLanguage, key)
        if (node === undefined)
            return key

        let text = null
        if (typeof node === "string") {
            text = node
        } else if (node && typeof node === "object") {
            const category = root.pluralCategory(count)
            const one = node.one ?? node._one ?? null
            const other = node.other ?? node._other ?? null
            text = category === "one" ? (one ?? other) : (other ?? one)
        }
        if (text === null)
            return key

        const values = Object.assign({ count: count }, args ?? ({}))
        return root.interpolate(text, values)
    }

    function updateTranslations() {
        if (!root._fallbackData && (root.currentLang === root.defaultLanguage || !root._langData))
            return

        const next = Object.assign({}, root.translations)
        if (root._fallbackData)
            next[root.defaultLanguage] = root._fallbackData
        if (root.currentLang !== root.defaultLanguage && root._langData)
            next[root.currentLang] = root._langData

        root.translations = next
        root.isReady = true
        root.revision += 1
        root.languageChanged()
    }

    onCurrentLangChanged: {
        root._langData = null
        // For a non-default language the path binding below starts the load.
        // The default language uses the always-loaded fallback instead.
        if (root.currentLang === root.defaultLanguage)
            root.updateTranslations()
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
        id: languagesFileView
        path: root.i18nDir + "/languages.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const txt = typeof text === "function" ? text() : text
            if (txt && txt.trim().length > 0) {
                try {
                    root.applyLanguages(JSON.parse(txt))
                } catch (e) {
                    console.warn("I18n: failed to parse languages.json:", e)
                }
            }
        }
    }

    FileView {
        id: fallbackFileView
        path: root.i18nDir + "/" + root.defaultLanguage + ".json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const txt = typeof text === "function" ? text() : text
            if (txt && txt.trim().length > 0) {
                try {
                    root._fallbackData = JSON.parse(txt)
                    root.updateTranslations()
                } catch (e) {
                    console.warn("I18n: failed to parse " + root.defaultLanguage + ".json:", e)
                }
            }
        }
    }

    FileView {
        id: langFileView
        path: root.currentLang !== root.defaultLanguage
            ? (root.i18nDir + "/" + root.currentLang + ".json") : ""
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
        languagesFileView.reload()
        root.syncFromSettings()
        fallbackFileView.reload()
        if (root.currentLang !== root.defaultLanguage)
            langFileView.reload()

        const lf = typeof languagesFileView.text === "function" ? languagesFileView.text() : languagesFileView.text
        if (lf && lf.trim().length > 0) {
            try { root.applyLanguages(JSON.parse(lf)) } catch (e) {}
        }
        const fb = typeof fallbackFileView.text === "function" ? fallbackFileView.text() : fallbackFileView.text
        if (fb && fb.trim().length > 0) {
            try { root._fallbackData = JSON.parse(fb) } catch (e) {}
        }
        if (root.currentLang !== root.defaultLanguage) {
            const lt = typeof langFileView.text === "function" ? langFileView.text() : langFileView.text
            if (lt && lt.trim().length > 0) {
                try { root._langData = JSON.parse(lt) } catch (e) {}
            }
        }
        root.updateTranslations()
    }
}
