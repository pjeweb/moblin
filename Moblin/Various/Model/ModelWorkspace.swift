import Foundation

private let quickSceneSwitchDuration: Duration = .seconds(1)
private let frameTimeout: Duration = .seconds(1)

struct WorkspaceScenePreview: Identifiable, Equatable {
    let previewView: PreviewView
    let cameraId: UUID?
    var isLive = false
    var hasPicture = false

    var id: ObjectIdentifier {
        ObjectIdentifier(previewView)
    }
}

@MainActor
class WorkspaceProvider: ObservableObject {
    @Published var isReady = false
    @Published var scenePreviews: [UUID: WorkspaceScenePreview] = [:]
    @Published var visiblePanels: Set<SettingsWorkspacePanelType> = []
    private(set) var layout: WorkspaceLayout?
    var programSceneId: UUID?
    var programSceneTime: ContinuousClock.Instant = .now

    func setLayout(_ layout: WorkspaceLayout) {
        self.layout = layout
        let panels = Set(layout.frames.keys)
        if visiblePanels != panels {
            visiblePanels = panels
        }
    }
}

extension Model {
    func setupWorkspace() {
        workspace.isReady = true
        workspaceUpdated()
    }

    func workspaceUpdated() {
        if isShowingWorkspacePanel(type: SettingsWorkspacePanelType(panel: showingPanel)) {
            showingPanel = .none
        }
        updateWorkspaceQuickButtons()
        updateVideoPreviews()
    }

    func isShowingWorkspacePanel(quickButtonType: SettingsQuickButtonType) -> Bool {
        isShowingWorkspacePanel(type: SettingsWorkspacePanelType(quickButtonType: quickButtonType))
    }

    func toggleWorkspacePanel(panel: ShowingPanel) -> Bool {
        guard isMac(), database.workspace.enabled,
              let type = SettingsWorkspacePanelType(panel: panel),
              database.workspace.panel(type: type)?.pinned == true
        else {
            return false
        }
        database.workspace.updatePanel(type: type) { $0.visible.toggle() }
        workspaceUpdated()
        return true
    }

    func pinShowingPanel() {
        guard let type = SettingsWorkspacePanelType(panel: showingPanel) else {
            return
        }
        let placement = database.workspace.panel(type: type)?.placement ?? .right
        let canDock = workspace.layout?.canDock(type: type, placement: placement) ?? true
        setWorkspacePanel(type: type, placement: canDock ? placement : .floating)
    }

    func setWorkspacePanel(type: SettingsWorkspacePanelType, placement: SettingsWorkspacePlacement?) {
        database.workspace.setPlacement(type: type, placement: placement)
        workspaceUpdated()
    }

    func isShowingScenePreviews() -> Bool {
        database.workspace.scenePreviews && isShowingWorkspacePanel(type: .scenes)
    }

    func updateScenePreviews() {
        guard isShowingScenePreviews() else {
            if !workspace.scenePreviews.isEmpty {
                workspace.scenePreviews = [:]
            }
            return
        }
        var scenePreviews: [UUID: WorkspaceScenePreview] = [:]
        for scene in enabledScenes {
            let cameraId = getVideoSourceId(cameraId: scene.toCameraId())
            var preview = workspace.scenePreviews[scene.id]
            if preview?.cameraId != cameraId {
                preview = nil
            }
            scenePreviews[scene.id] = preview ?? makeScenePreview(cameraId: cameraId)
            scenePreviews[scene.id]?.previewView
                .videoGravity = scene.fillFrame ? .resizeAspectFill : .resizeAspect
        }
        if workspace.scenePreviews != scenePreviews {
            workspace.scenePreviews = scenePreviews
        }
    }

    func updateScenePreviewsAfterSceneSwitch() {
        let previousSceneId = workspace.programSceneId
        let previousSceneTime = workspace.programSceneTime
        guard previousSceneId != sceneSelector.selectedSceneId else {
            return
        }
        workspace.programSceneId = sceneSelector.selectedSceneId
        workspace.programSceneTime = .now
        guard !workspace.scenePreviews.isEmpty else {
            return
        }
        if let previousSceneId,
           let preview = workspace.scenePreviews[previousSceneId],
           previousSceneTime.duration(to: .now) < quickSceneSwitchDuration
        {
            workspace.scenePreviews[previousSceneId] = makeScenePreview(cameraId: preview.cameraId)
        }
        sendVideoPreviews()
        updateScenePreviewStates(now: .now)
    }

    func updateScenePreviewStates(now: ContinuousClock.Instant) {
        var scenePreviews = workspace.scenePreviews
        for (sceneId, var preview) in scenePreviews {
            let latestFrameTime = preview.previewView.latestFrameTime
            preview.hasPicture = latestFrameTime != nil
                && (preview.cameraId != nil || sceneId == sceneSelector.selectedSceneId)
            preview.isLive = latestFrameTime.map { $0.duration(to: now) < frameTimeout } ?? false
            scenePreviews[sceneId] = preview
        }
        if workspace.scenePreviews != scenePreviews {
            workspace.scenePreviews = scenePreviews
        }
    }

    func updatePinnedWidgetPanels() {
        if workspace.visiblePanels.contains(.widgets) || workspace.visiblePanels.contains(.widgetControls) {
            sceneSelector.objectWillChange.send()
        }
    }

    private func makeScenePreview(cameraId: UUID?) -> WorkspaceScenePreview {
        WorkspaceScenePreview(previewView: PreviewView(), cameraId: cameraId)
    }

    private func isShowingWorkspacePanel(type: SettingsWorkspacePanelType?) -> Bool {
        guard let type else {
            return false
        }
        return database.workspace.isShowing(type: type)
    }

    private func updateWorkspaceQuickButtons() {
        for type in SettingsWorkspacePanelType.allCases {
            guard let quickButtonType = type.quickButtonType() else {
                continue
            }
            setQuickButton(type: quickButtonType,
                           isOn: showingPanel == type.showingPanel() || isShowingWorkspacePanel(type: type))
        }
        updateLutsButtonState()
        updateAutoSceneSwitcherButtonState()
    }
}
