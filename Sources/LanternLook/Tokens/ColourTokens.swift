/// The colours of the design, each by its name there and with its place: `docs/design/SPEC.md`, section 9. A test holds
/// them equal to `docs/design/tokens.json`. No other file names a colour by its number.
public enum ColourToken: String, CaseIterable, Sendable {
    /// Window ground, top of the gradient.
    case groundSkyTop = "ground.sky.top"
    /// Window ground, bottom of the gradient.
    case groundSkyBottom = "ground.sky.bottom"
    /// Sidebar.
    case groundSidebar = "ground.sidebar"
    /// Popover and settings sheet, top of the gradient.
    case groundPopoverTop = "ground.popover.top"
    /// Popover and settings sheet, bottom.
    case groundPopoverBottom = "ground.popover.bottom"
    /// Panel in the window: health values, disk bar, opened detail.
    case panel = "panel"
    /// Hairline round a panel in the window.
    case panelEdge = "panel.edge"
    /// A row of the popover.
    case panelPopover = "panel.popover"
    /// Hairline round a row of the popover.
    case panelPopoverEdge = "panel.popover.edge"
    /// A row of the popover under the pointer.
    case panelHover = "panel.hover"
    /// A row of the popover while pressed.
    case panelPressed = "panel.pressed"
    /// Round a panel whose value is at watch.
    case panelEdgeWatch = "panel.edge.watch"
    /// Round a panel whose value is at warn.
    case panelEdgeWarn = "panel.edge.warn"
    /// Outer disc behind the lit lantern, in the popover.
    case glowOuter = "glow.outer"
    /// Inner disc behind the lit lantern.
    case glowInner = "glow.inner"
    /// Disc behind the now mark of a chart.
    case chartNow = "chart.now"
    /// Segment track, disk parts, progress track.
    case surfaceTrack = "surface.track"
    /// Row or sidebar item under the pointer.
    case fillHover = "fill.hover"
    /// Row or sidebar item while pressed.
    case fillPressed = "fill.pressed"
    /// Selected view, selected moment, opened row.
    case fillSelected = "fill.selected"
    /// Between rows and regions.
    case lineHair = "line.hair"
    /// Chart baseline, the line of the overload, bar outline.
    case lineScale = "line.scale"
    /// Names and figures; the now mark.
    case textPrimary = "text.primary"
    /// Labels, units, paths, ok.
    case textSecondary = "text.secondary"
    /// Selection, links, focus ring, progress line.
    case accent = "accent"
    /// A switch that is on, the prominent button.
    case controlFill = "control.fill"
    /// Bars and lines.
    case chartInk = "chart.ink"
    /// Bars outside the selection; everything else.
    case chartSoft = "chart.soft"
    /// watch, overloaded, failing.
    case stateWatch = "state.watch"
    /// warn, crash-looping.
    case stateWarn = "state.warn"
    /// Glass of the lantern sign, lit.
    case lanternGlass = "lantern.glass"
    /// Glass of the lantern sign, dim.
    case lanternGlassDim = "lantern.glass.dim"
    /// Flame, when lit.
    case lanternFlame = "lantern.flame"
    /// Frame of the lantern sign.
    case lanternIron = "lantern.iron"
    /// The small line drawing.
    case drawingLine = "drawing.line"

    // No view uses those below: the system draws the controls that they colour (the selected segment and the push
    // button, the button's border, the knob and the label of the prominent button). They are held for the design,
    // whose `tokens.json` names them.
    /// Selected segment, push button.
    case surfaceRaised = "surface.raised"
    /// Push button border.
    case lineControl = "line.control"
    /// Knob of a switch, label of the prominent button.
    case controlOn = "control.on"

    /// Red, green and blue, two hexadecimal digits each.
    var dark: UInt32 { values.dark }
    var light: UInt32 { values.light }

    /// The colour for how macOS is set. With *Increase contrast* on, the hairlines are those of a scale.
    func value(isDark: Bool, isHighContrast: Bool) -> UInt32 {
        let token = isHighContrast && isHairline ? .lineScale : self
        return isDark ? token.dark : token.light
    }

    private var isHairline: Bool {
        self == .lineHair || self == .panelEdge || self == .panelPopoverEdge
    }

    private var values: (dark: UInt32, light: UInt32) {
        switch self {
        case .groundSkyTop: (0x121B2E, 0xF6F8FC)
        case .groundSkyBottom: (0x1B2740, 0xE9EEF5)
        case .groundSidebar: (0x0E1626, 0xDFE5EF)
        case .groundPopoverTop: (0x1D2945, 0xF4F7FB)
        case .groundPopoverBottom: (0x172138, 0xE8EDF5)
        case .panel: (0x222E4B, 0xFFFFFF)
        case .panelEdge: (0x33415C, 0xCBD4E3)
        case .panelPopover: (0x2A3859, 0xFFFFFF)
        case .panelPopoverEdge: (0x3A4869, 0xC2CBDB)
        case .panelHover: (0x2F3D5F, 0xEAF0F9)
        case .panelPressed: (0x253250, 0xDCE4F1)
        case .panelEdgeWatch: (0x8C7656, 0xBEA580)
        case .panelEdgeWarn: (0x8C5C64, 0xCD9690)
        case .glowOuter: (0x27334E, 0xFAFBFD)
        case .glowInner: (0x35415A, 0xFFFFFF)
        case .chartNow: (0x35415A, 0xDAE4F4)
        case .surfaceRaised: (0x2E3C5E, 0xFFFFFF)
        case .surfaceTrack: (0x101929, 0xD3DAE6)
        case .fillHover: (0x202B46, 0xE2E8F1)
        case .fillPressed: (0x283554, 0xD6DDE9)
        case .fillSelected: (0x283A62, 0xD2DDF3)
        case .lineHair: (0x2B3754, 0xD0D8E5)
        case .lineScale: (0x6F7D99, 0x6F7C98)
        case .lineControl: (0x3D4B6B, 0xBCC6D7)
        case .textPrimary: (0xE8EDF5, 0x1B2740)
        case .textSecondary: (0xA6B2C7, 0x4A5773)
        case .accent: (0xA9C4F7, 0x25448F)
        case .controlFill: (0x4370D4, 0x25448F)
        case .controlOn: (0xFFFFFF, 0xFFFFFF)
        case .chartInk: (0x8D9BB0, 0x6B7893)
        case .chartSoft: (0x4B5875, 0xA9B3C6)
        case .stateWatch: (0xF6BE62, 0x7D4B00)
        case .stateWarn: (0xF58B7C, 0x9B2C22)
        case .lanternGlass: (0xF6BE62, 0xF6BE62)
        case .lanternGlassDim: (0x786851, 0xB19569)
        case .lanternFlame: (0xFFF3D6, 0xFFF3D6)
        case .lanternIron: (0xA6B2C7, 0x1B2740)
        case .drawingLine: (0x828FA5, 0x78849D)
        }
    }
}

/// The two gradients, both from top to bottom. There is no other in the app.
public enum GradientToken: String, CaseIterable, Sendable {
    /// Over the content area of the window.
    case groundSky = "ground.sky"
    /// Over the popover and the settings sheet.
    case groundPopover = "ground.popover"

    public var top: ColourToken {
        switch self {
        case .groundSky: .groundSkyTop
        case .groundPopover: .groundPopoverTop
        }
    }

    public var bottom: ColourToken {
        switch self {
        case .groundSky: .groundSkyBottom
        case .groundPopover: .groundPopoverBottom
        }
    }
}
