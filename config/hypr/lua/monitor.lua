hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
    -- Some panels advertise HDR/BT2020 in their EDID without real 10-bit HDR.
    -- Hyprland's auto HDR would switch fullscreen video to wide colour and wash
    -- out the image, so keep HDR and wide colour off unless explicitly enabled.
    supports_hdr = -1,
    supports_wide_color = -1,
})
