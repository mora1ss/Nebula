import QtQuick
import qs.modules.services
import qs.modules.settings

BarButtonItem {
    id: root

    icon: ServiceSoundscape.playing ? ServiceSoundscape.leadIcon : "graphic_eq"
    label: ServiceSoundscape.playing ? ServiceSoundscape.summary: I18n.t("bar.bar_item_soundscape.summary_soundscape", "Soundscape")
    tip: ServiceSoundscape.playing ? "Soundscape: " + ServiceSoundscape.summary: I18n.t("bar.bar_item_soundscape.summary_soundscape_2", "Soundscape")
    active: ServiceSoundscape.playing || (!!root.host && root.host.panelKind === "soundscape")
    onActivated: if (root.host) root.host.openPanel("soundscape", root)
}
