import SwiftUI

enum SettingsWorkspacePanelType: String, Codable, CaseIterable {
    case scenes = "Scenes"
    case mic = "Mic"
    case chat = "Chat"
    case widgets = "Widgets"
    case widgetControls = "Widget controls"
    case live = "Live"
    case bitrate = "Bitrate"
    case macros = "Macros"
    case soundBoard = "Sound board"
    case reactions = "Reactions"
    case obs = "OBS"
    case luts = "LUTs"
    case autoSceneSwitcher = "Auto scene switcher"
    case connectionPriorities = "Connection priorities"
    case djiDevices = "DJI devices"

    init?(panel: ShowingPanel) {
        guard panel != .none, let type = Self.allCases.first(where: { $0.showingPanel() == panel }) else {
            return nil
        }
        self = type
    }

    init?(quickButtonType: SettingsQuickButtonType) {
        guard let type = Self.allCases.first(where: { $0.quickButtonType() == quickButtonType }) else {
            return nil
        }
        self = type
    }

    func showingPanel() -> ShowingPanel {
        switch self {
        case .scenes:
            .none
        case .mic:
            .mic
        case .chat:
            .chat
        case .widgets:
            .sceneWidgets
        case .widgetControls:
            .widgetControls
        case .live:
            .live
        case .bitrate:
            .bitrate
        case .macros:
            .macros
        case .soundBoard:
            .soundBoard
        case .reactions:
            .reactions
        case .obs:
            .obs
        case .luts:
            .luts
        case .autoSceneSwitcher:
            .autoSceneSwitcher
        case .connectionPriorities:
            .connectionPriorities
        case .djiDevices:
            .djiDevices
        }
    }

    func quickButtonType() -> SettingsQuickButtonType? {
        switch self {
        case .scenes:
            nil
        case .mic:
            .mic
        case .chat:
            .chat
        case .widgets:
            .widgets
        case .widgetControls:
            .widgetControls
        case .live:
            .live
        case .bitrate:
            .bitrate
        case .macros:
            .macros
        case .soundBoard:
            .soundBoard
        case .reactions:
            .reactions
        case .obs:
            .obs
        case .luts:
            .luts
        case .autoSceneSwitcher:
            .autoSceneSwitcher
        case .connectionPriorities:
            .connectionPriorities
        case .djiDevices:
            .djiDevices
        }
    }

    func image() -> String {
        switch self {
        case .scenes:
            "rectangle.grid.2x2"
        case .mic:
            "music.mic"
        case .chat:
            "message"
        case .widgets:
            "photo.on.rectangle"
        case .widgetControls:
            "slider.horizontal.3"
        case .live:
            "dot.radiowaves.left.and.right"
        case .bitrate:
            "speedometer"
        case .macros:
            "increase.indent"
        case .soundBoard:
            "speaker.wave.2.bubble"
        case .reactions:
            "face.smiling"
        case .obs:
            "xserve"
        case .luts:
            "camera.filters"
        case .autoSceneSwitcher:
            "autostartstop"
        case .connectionPriorities:
            "phone.connection"
        case .djiDevices:
            "appletvremote.gen1"
        }
    }

    func toString() -> String {
        quickButtonType()?.toString() ?? String("Scenes")
    }
}

enum SettingsWorkspacePlacement: String, Codable, CaseIterable {
    case left = "Left"
    case right = "Right"
    case bottom = "Bottom"
    case floating = "Floating"

    func toString() -> String {
        switch self {
        case .left:
            String("Dock left")
        case .right:
            String("Dock right")
        case .bottom:
            String("Dock at the bottom")
        case .floating:
            String("Float")
        }
    }

    func image() -> String {
        switch self {
        case .left:
            "rectangle.leadinghalf.inset.filled"
        case .right:
            "rectangle.trailinghalf.inset.filled"
        case .bottom:
            "rectangle.bottomhalf.inset.filled"
        case .floating:
            "macwindow.on.rectangle"
        }
    }
}

struct SettingsWorkspacePanel: Codable, Identifiable, Equatable {
    let type: SettingsWorkspacePanelType
    var pinned: Bool = true
    var visible: Bool = true
    var placement: SettingsWorkspacePlacement = .right
    var weight: Double = 1
    var x: Double = 60
    var y: Double = 60
    var width: Double = 360
    var height: Double = 420

    var id: SettingsWorkspacePanelType {
        type
    }

    init(type: SettingsWorkspacePanelType, placement: SettingsWorkspacePlacement = .right) {
        self.type = type
        self.placement = placement
    }

    enum CodingKeys: CodingKey {
        case type
        case pinned
        case visible
        case placement
        case weight
        case x
        case y
        case width
        case height
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(SettingsWorkspacePanelType.self, forKey: .type)
        pinned = container.decode(.pinned, Bool.self, true)
        visible = container.decode(.visible, Bool.self, true)
        placement = container.decode(.placement, SettingsWorkspacePlacement.self, .right)
        weight = container.decode(.weight, Double.self, 1)
        x = container.decode(.x, Double.self, 60)
        y = container.decode(.y, Double.self, 60)
        width = container.decode(.width, Double.self, 360)
        height = container.decode(.height, Double.self, 420)
    }

    func isShown() -> Bool {
        pinned && visible
    }

    func isFloating(x: Double, y: Double) -> Bool {
        isShown() && placement == .floating && abs(self.x - x) < 10 && abs(self.y - y) < 10
    }
}

private struct DecodedWorkspacePanel: Decodable {
    let panel: SettingsWorkspacePanel?

    init(from decoder: any Decoder) throws {
        panel = try? SettingsWorkspacePanel(from: decoder)
    }
}

class SettingsWorkspace: Codable, ObservableObject {
    static let defaultPanels = [SettingsWorkspacePanel(type: .scenes, placement: .bottom)]
    static let defaultSideWidth = 320.0
    static let defaultBottomHeight = 150.0
    @Published var enabled: Bool = false
    @Published var scenePreviews: Bool = false
    @Published var panels: [SettingsWorkspacePanel] = defaultPanels
    @Published var leftWidth: Double = defaultSideWidth
    @Published var rightWidth: Double = defaultSideWidth
    @Published var bottomHeight: Double = defaultBottomHeight

    enum CodingKeys: CodingKey {
        case enabled
        case scenePreviews
        case panels
        case leftWidth
        case rightWidth
        case bottomHeight
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(.enabled, enabled)
        try container.encode(.scenePreviews, scenePreviews)
        try container.encode(.panels, panels)
        try container.encode(.leftWidth, leftWidth)
        try container.encode(.rightWidth, rightWidth)
        try container.encode(.bottomHeight, bottomHeight)
    }

    init() {}

    required init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        enabled = container.decode(.enabled, Bool.self, false)
        scenePreviews = container.decode(.scenePreviews, Bool.self, false)
        panels = Self.decodePanels(container: container)
        leftWidth = container.decode(.leftWidth, Double.self, Self.defaultSideWidth)
        rightWidth = container.decode(.rightWidth, Double.self, Self.defaultSideWidth)
        bottomHeight = container.decode(.bottomHeight, Double.self, Self.defaultBottomHeight)
    }

    private static func decodePanels(
        container: KeyedDecodingContainer<CodingKeys>
    ) -> [SettingsWorkspacePanel] {
        guard let decoded = try? container.decode([DecodedWorkspacePanel].self, forKey: .panels) else {
            return defaultPanels
        }
        var types: Set<SettingsWorkspacePanelType> = []
        return decoded.compactMap(\.panel).filter { types.insert($0.type).inserted }
    }

    func panel(type: SettingsWorkspacePanelType) -> SettingsWorkspacePanel? {
        panels.first { $0.type == type }
    }

    func isShowing(type: SettingsWorkspacePanelType) -> Bool {
        enabled && isMac() && panel(type: type)?.isShown() == true
    }

    func updatePanel(type: SettingsWorkspacePanelType, update: (inout SettingsWorkspacePanel) -> Void) {
        var panel = panel(type: type) ?? SettingsWorkspacePanel(type: type)
        update(&panel)
        if let index = panels.firstIndex(where: { $0.type == type }) {
            if panels[index] != panel {
                panels[index] = panel
            }
        } else {
            panels.append(panel)
        }
    }

    func setPlacement(type: SettingsWorkspacePanelType, placement: SettingsWorkspacePlacement?) {
        updatePanel(type: type) { panel in
            panel.pinned = placement != nil
            panel.visible = true
            panel.placement = placement ?? panel.placement
            if placement == .floating {
                while panels.contains(where: { $0.type != type && $0.isFloating(x: panel.x, y: panel.y) }) {
                    panel.x += 30
                    panel.y += 30
                }
            }
        }
    }

    func movePanel(
        type: SettingsWorkspacePanelType,
        placement: SettingsWorkspacePlacement,
        before: SettingsWorkspacePanelType?
    ) {
        var panels = panels
        var panel = panel(type: type) ?? SettingsWorkspacePanel(type: type)
        panels.removeAll { $0.type == type }
        panel.pinned = true
        panel.visible = true
        panel.placement = placement
        panel.weight = 1
        if let index = panels.firstIndex(where: { $0.type == before }) {
            panels.insert(panel, at: index)
        } else {
            panels.append(panel)
        }
        self.panels = panels
    }

    func resetLayout() {
        panels = Self.defaultPanels
        leftWidth = Self.defaultSideWidth
        rightWidth = Self.defaultSideWidth
        bottomHeight = Self.defaultBottomHeight
    }
}
