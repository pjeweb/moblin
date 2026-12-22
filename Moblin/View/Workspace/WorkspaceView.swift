import SwiftUI

private let workspaceCoordinateSpace = "workspace"
private let panelHeaderHeight: CGFloat = 30
private let dividerGrabThickness: CGFloat = 10
private let floatingCornerRadius: CGFloat = 10
private let undockDistance: CGFloat = 12

private struct PanelDrag: Equatable {
    let type: SettingsWorkspacePanelType
    let grabOffset: CGSize
    var location: CGPoint
    var isMoving: Bool

    func origin() -> CGPoint {
        CGPoint(x: location.x - grabOffset.width, y: location.y - grabOffset.height)
    }
}

private struct PanelContentView: View {
    let model: Model
    let database: Database
    let type: SettingsWorkspacePanelType

    var body: some View {
        switch type {
        case .scenes:
            WorkspaceScenesView(model: model,
                                database: database,
                                provider: model.workspace,
                                sceneSelector: model.sceneSelector)
        default:
            PanelView(panel: type.showingPanel(), pinned: true)
        }
    }
}

private struct PanelHeaderView: View {
    let model: Model
    @ObservedObject var debug: SettingsDebug
    let type: SettingsWorkspacePanelType
    let placement: SettingsWorkspacePlacement
    let layout: WorkspaceLayout

    private func placementButton(_ placement: SettingsWorkspacePlacement) -> some View {
        Button {
            model.setWorkspacePanel(type: type, placement: placement)
        } label: {
            Label(placement.toString(),
                  systemImage: placement == self.placement ? "checkmark" : placement.image())
        }
        .disabled(!layout.canDock(type: type, placement: placement))
    }

    private func title() -> String {
        if type == .mic, debug.audioMixer {
            String("Audio mixer")
        } else {
            type.toString()
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: type.image())
                .foregroundStyle(.secondary)
            Text(title())
                .fontWeight(.semibold)
                .lineLimit(1)
            Spacer(minLength: 0)
            Menu {
                ForEach(SettingsWorkspacePlacement.allCases, id: \.self) {
                    placementButton($0)
                }
            } label: {
                Image(systemName: "rectangle.3.group")
                    .frame(width: 24, height: panelHeaderHeight)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(String("Move \(title())"))
            Button {
                model.setWorkspacePanel(type: type, placement: nil)
            } label: {
                Image(systemName: "xmark")
                    .frame(width: 24, height: panelHeaderHeight)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(String("Close \(title())"))
        }
        .buttonStyle(.plain)
        .font(.footnote)
        .padding(.horizontal, 10)
        .frame(height: panelHeaderHeight)
        .background(Color(uiColor: .secondarySystemBackground))
        .contentShape(Rectangle())
    }
}

private struct ResizeCornerView: View {
    var body: some View {
        Image(systemName: "line.3.horizontal")
            .font(.system(size: 9, weight: .bold))
            .rotationEffect(.degrees(-45))
            .foregroundStyle(.gray)
            .frame(width: 22, height: 22)
            .contentShape(Rectangle())
    }
}

private struct DividerView: View {
    let divider: WorkspaceDivider
    @State private var isHovering = false

    var body: some View {
        ZStack {
            Color.clear
            Rectangle()
                .fill(isHovering ? Color.accentColor : Color(uiColor: .separator))
                .frame(width: divider.isVertical ? (isHovering ? 3 : 1) : nil,
                       height: divider.isVertical ? nil : (isHovering ? 3 : 1))
        }
        .contentShape(Rectangle())
        .onHover {
            isHovering = $0
        }
    }
}

struct WorkspaceView<Content: View>: View {
    let model: Model
    @ObservedObject var workspace: SettingsWorkspace
    @ObservedObject var provider: WorkspaceProvider
    let minimumCanvasWidth: CGFloat
    @ViewBuilder let content: Content
    @State private var drag: PanelDrag?
    @GestureState private var isDraggingHeader = false
    @State private var floatingOrder: [SettingsWorkspacePanelType] = []

    private func shownPanels() -> [SettingsWorkspacePanel] {
        guard workspace.enabled, provider.isReady else {
            return []
        }
        return workspace.panels.filter { $0.isShown() && isAllowed(type: $0.type) }.map { panel in
            guard let drag, drag.type == panel.type, drag.isMoving else {
                return panel
            }
            var panel = panel
            panel.placement = .floating
            panel.x = drag.origin().x
            panel.y = drag.origin().y
            return panel
        }
    }

    private func shownFrame(panel: SettingsWorkspacePanel, frame: CGRect) -> CGRect {
        guard let drag, drag.type == panel.type, drag.isMoving else {
            return frame
        }
        return CGRect(origin: drag.origin(), size: frame.size)
    }

    private func isAllowed(type: SettingsWorkspacePanelType) -> Bool {
        type.quickButtonType().map { model.isQuickButtonAllowed(type: $0) } ?? true
    }

    private func makeLayout(size: CGSize) -> WorkspaceLayout {
        WorkspaceLayout(size: size,
                        panels: shownPanels(),
                        leftWidth: workspace.leftWidth,
                        rightWidth: workspace.rightWidth,
                        bottomHeight: workspace.bottomHeight,
                        minimumCanvasWidth: minimumCanvasWidth)
    }

    private func headerDragChanged(
        panel: SettingsWorkspacePanel,
        frame: CGRect,
        value: DragGesture.Value
    ) {
        if var drag, drag.type == panel.type {
            drag.location = value.location
            drag.isMoving = drag.isMoving || distance(value) > undockDistance
            self.drag = drag
        } else {
            endTextEditing()
            bringToFront(type: panel.type)
            let grabX = min(value.startLocation.x - frame.minX, panel.width - 60)
            drag = PanelDrag(
                type: panel.type,
                grabOffset: CGSize(width: grabX, height: value.startLocation.y - frame.minY),
                location: value.location,
                isMoving: panel.placement == .floating
            )
        }
    }

    private func headerDragEnded(panel: SettingsWorkspacePanel, layout: WorkspaceLayout) {
        guard let drag, drag.type == panel.type else {
            return
        }
        self.drag = nil
        guard drag.isMoving else {
            return
        }
        if let placement = layout.dropPlacement(type: panel.type, location: drag.location) {
            workspace.movePanel(type: panel.type,
                                placement: placement,
                                before: layout.dropBefore(placement: placement, location: drag.location))
        } else {
            workspace.updatePanel(type: panel.type) {
                $0.placement = .floating
                $0.x = drag.origin().x
                $0.y = drag.origin().y
                let frame = layout.floatingFrame(panel: $0)
                $0.x = frame.minX
                $0.y = frame.minY
            }
        }
    }

    private func bringToFront(type: SettingsWorkspacePanelType) {
        guard floatingOrder.last != type else {
            return
        }
        floatingOrder.removeAll { $0 == type }
        floatingOrder.append(type)
    }

    private func distance(_ value: DragGesture.Value) -> CGFloat {
        hypot(value.translation.width, value.translation.height)
    }

    private func dividerDragged(divider: WorkspaceDivider, layout: WorkspaceLayout, location: CGPoint) {
        switch divider.kind {
        case let .dock(placement):
            let dockSize = layout.dockSize(placement, location: location)
            switch placement {
            case .left:
                workspace.leftWidth = dockSize
            case .right:
                workspace.rightWidth = dockSize
            case .bottom:
                workspace.bottomHeight = dockSize
            case .floating:
                break
            }
        case let .panels(first, second):
            guard let weights = layout.splitWeights(first: first, second: second, location: location) else {
                return
            }
            workspace.updatePanel(type: first) { $0.weight = weights.0 }
            workspace.updatePanel(type: second) { $0.weight = weights.1 }
        }
    }

    private func panelView(
        panel: SettingsWorkspacePanel,
        frame: CGRect,
        layout: WorkspaceLayout
    ) -> some View {
        let isFloating = panel.placement == .floating
        return VStack(spacing: 0) {
            PanelHeaderView(model: model,
                            debug: model.database.debug,
                            type: panel.type,
                            placement: panel.placement,
                            layout: layout)
                .gesture(
                    DragGesture(minimumDistance: 2, coordinateSpace: .named(workspaceCoordinateSpace))
                        .updating($isDraggingHeader) { _, isDragging, _ in
                            isDragging = true
                        }
                        .onChanged {
                            headerDragChanged(panel: panel, frame: frame, value: $0)
                        }
                        .onEnded { _ in
                            headerDragEnded(panel: panel, layout: layout)
                        }
                )
                .simultaneousGesture(TapGesture().onEnded {
                    endTextEditing()
                    bringToFront(type: panel.type)
                })
            PanelContentView(model: model, database: model.database, type: panel.type)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(.black)
        .clipShape(RoundedRectangle(cornerRadius: isFloating ? floatingCornerRadius : 0))
        .overlay {
            RoundedRectangle(cornerRadius: isFloating ? floatingCornerRadius : 0)
                .stroke(isFloating ? Color(uiColor: .separator) : .clear)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .bottomTrailing) {
            if isFloating {
                ResizeCornerView()
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .named(workspaceCoordinateSpace))
                            .onChanged { value in
                                workspace.updatePanel(type: panel.type) {
                                    $0.x = frame.minX
                                    $0.y = frame.minY
                                    $0.width = value.location.x - frame.minX
                                    $0.height = value.location.y - frame.minY
                                    let resized = layout.floatingFrame(panel: $0)
                                    $0.width = min(resized.width, layout.size.width - frame.minX)
                                    $0.height = min(resized.height, layout.size.height - frame.minY)
                                }
                            }
                    )
            }
        }
        .shadow(color: isFloating ? .black.opacity(0.6) : .clear, radius: 12)
        .frame(width: frame.width, height: frame.height)
        .position(x: frame.midX, y: frame.midY)
        .zIndex(isFloating ? 3 + Double(floatingOrder.firstIndex(of: panel.type) ?? 0) : 1)
        .onAppear {
            bringToFront(type: panel.type)
        }
        .onChange(of: isFloating) { _ in
            bringToFront(type: panel.type)
        }
    }

    private func dividerView(divider: WorkspaceDivider, layout: WorkspaceLayout) -> some View {
        DividerView(divider: divider)
            .frame(width: divider.isVertical ? dividerGrabThickness : divider.rect.width,
                   height: divider.isVertical ? divider.rect.height : dividerGrabThickness)
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .named(workspaceCoordinateSpace))
                    .onChanged {
                        dividerDragged(divider: divider, layout: layout, location: $0.location)
                    }
            )
            .position(x: divider.rect.midX, y: divider.rect.midY)
            .zIndex(2)
    }

    @ViewBuilder
    private func dropZoneView(layout: WorkspaceLayout) -> some View {
        if let drag, drag.isMoving,
           let placement = layout.dropPlacement(type: drag.type, location: drag.location)
        {
            let zone = layout.dropZone(placement)
            Rectangle()
                .fill(.blue.opacity(0.35))
                .frame(width: zone.width, height: zone.height)
                .position(x: zone.midX, y: zone.midY)
                .allowsHitTesting(false)
                .zIndex(100)
        }
    }

    var body: some View {
        GeometryReader { metrics in
            let layout = makeLayout(size: metrics.size)
            ZStack(alignment: .topLeading) {
                content
                    .padding(layout.canvasInsets())
                ForEach(shownPanels()) { panel in
                    if let frame = layout.frames[panel.type] {
                        panelView(panel: panel, frame: shownFrame(panel: panel, frame: frame), layout: layout)
                    }
                }
                ForEach(layout.dividers) {
                    dividerView(divider: $0, layout: layout)
                }
                dropZoneView(layout: layout)
            }
            .coordinateSpace(name: workspaceCoordinateSpace)
            .onAppear {
                provider.setLayout(layout)
            }
            .onChange(of: layout) {
                provider.setLayout($0)
            }
            .onChange(of: isDraggingHeader) { isDragging in
                if !isDragging {
                    drag = nil
                }
            }
        }
    }
}
