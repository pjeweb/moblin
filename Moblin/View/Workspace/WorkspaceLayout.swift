import SwiftUI

let workspaceMinimumCanvasWidth: CGFloat = 320
private let minimumCanvasHeight: CGFloat = 180
private let minimumSideWidth: CGFloat = 220
private let minimumBottomSceneHeight: CGFloat = 90
private let minimumBottomPanelHeight: CGFloat = 220
private let minimumPanelLength: CGFloat = 90
private let minimumFloatingSize = CGSize(width: 220, height: 120)
private let dropZoneThickness: CGFloat = 40

struct WorkspaceDivider: Identifiable, Equatable {
    enum Kind: Hashable {
        case dock(SettingsWorkspacePlacement)
        case panels(SettingsWorkspacePanelType, SettingsWorkspacePanelType)
    }

    let kind: Kind
    let rect: CGRect
    let isVertical: Bool

    var id: Kind {
        kind
    }
}

struct WorkspaceLayout: Equatable {
    let size: CGSize
    private let minimumCanvasWidth: CGFloat
    private(set) var docks: [SettingsWorkspacePlacement: CGRect] = [:]
    private(set) var frames: [SettingsWorkspacePanelType: CGRect] = [:]
    private(set) var dividers: [WorkspaceDivider] = []
    private(set) var canvas: CGRect
    private let panels: [SettingsWorkspacePanel]

    init(
        size: CGSize,
        panels: [SettingsWorkspacePanel],
        leftWidth: CGFloat,
        rightWidth: CGFloat,
        bottomHeight: CGFloat,
        minimumCanvasWidth: CGFloat = workspaceMinimumCanvasWidth
    ) {
        self.size = size
        self.minimumCanvasWidth = minimumCanvasWidth
        self.panels = panels
        let hasDock = { placement in panels.contains { $0.placement == placement } }
        let (left, right) = Self.sideWidths(
            left: hasDock(.left) ? max(leftWidth, minimumSideWidth) : 0,
            right: hasDock(.right) ? max(rightWidth, minimumSideWidth) : 0,
            available: max(size.width - minimumCanvasWidth, 0)
        )
        let bottom = hasDock(.bottom)
            ? min(max(bottomHeight, Self.minimumBottomHeight(panels: panels)),
                  max(size.height - minimumCanvasHeight, 0))
            : 0
        let center = max(size.width - left - right, 0)
        canvas = CGRect(x: left, y: 0, width: center, height: max(size.height - bottom, 0))
        if left > 0 {
            addDock(.left, CGRect(x: 0, y: 0, width: left, height: size.height))
        }
        if right > 0 {
            addDock(.right, CGRect(x: size.width - right, y: 0, width: right, height: size.height))
        }
        if bottom > 0 {
            addDock(.bottom, CGRect(x: left, y: size.height - bottom, width: center, height: bottom))
        }
        for panel in panels where panel.placement == .floating {
            frames[panel.type] = floatingFrame(panel: panel)
        }
    }

    private static func sideWidths(
        left: CGFloat,
        right: CGFloat,
        available: CGFloat
    ) -> (CGFloat, CGFloat) {
        guard left + right > available else {
            return (left, right)
        }
        if left > 0, right > 0 {
            guard available >= 2 * minimumSideWidth else {
                return sideWidths(left: left, right: 0, available: available)
            }
            let extra = (available - 2 * minimumSideWidth) / (left + right - 2 * minimumSideWidth)
            return (minimumSideWidth + (left - minimumSideWidth) * extra,
                    minimumSideWidth + (right - minimumSideWidth) * extra)
        }
        guard available >= minimumSideWidth else {
            return (0, 0)
        }
        return (min(left, available), min(right, available))
    }

    private static func minimumBottomHeight(panels: [SettingsWorkspacePanel]) -> CGFloat {
        panels.allSatisfy { $0.placement != .bottom || $0.type == .scenes }
            ? minimumBottomSceneHeight
            : minimumBottomPanelHeight
    }

    func canvasInsets() -> EdgeInsets {
        EdgeInsets(
            top: 0,
            leading: canvas.minX,
            bottom: size.height - canvas.maxY,
            trailing: size.width - canvas.maxX
        )
    }

    func dockPanels(_ placement: SettingsWorkspacePlacement) -> [SettingsWorkspacePanel] {
        panels.filter { $0.placement == placement }
    }

    func canDock(type: SettingsWorkspacePanelType, placement: SettingsWorkspacePlacement) -> Bool {
        let otherSide: SettingsWorkspacePlacement
        switch placement {
        case .left:
            otherSide = .right
        case .right:
            otherSide = .left
        case .bottom, .floating:
            return true
        }
        guard docks[placement] == nil else {
            return true
        }
        let isOtherSideUsed = docks[otherSide] != nil && dockPanels(otherSide).contains { $0.type != type }
        return size.width - minimumCanvasWidth >= (isOtherSideUsed ? 2 : 1) * minimumSideWidth
    }

    func dropPlacement(
        type: SettingsWorkspacePanelType,
        location: CGPoint
    ) -> SettingsWorkspacePlacement? {
        let location = CGPoint(x: location.x.clamped(to: 0 ... max(size.width - 1, 0)),
                               y: location.y.clamped(to: 0 ... max(size.height - 1, 0)))
        for placement in [.left, .right, .bottom] as [SettingsWorkspacePlacement]
            where dropZone(placement).contains(location) && canDock(type: type, placement: placement)
        {
            return placement
        }
        return nil
    }

    func dropZone(_ placement: SettingsWorkspacePlacement) -> CGRect {
        if let dock = docks[placement] {
            return dock
        }
        switch placement {
        case .left:
            return CGRect(x: 0, y: 0, width: dropZoneThickness, height: size.height)
        case .right:
            return CGRect(
                x: size.width - dropZoneThickness,
                y: 0,
                width: dropZoneThickness,
                height: size.height
            )
        case .bottom:
            return CGRect(
                x: canvas.minX,
                y: size.height - dropZoneThickness,
                width: canvas.width,
                height: dropZoneThickness
            )
        case .floating:
            return .null
        }
    }

    func dropBefore(placement: SettingsWorkspacePlacement, location: CGPoint) -> SettingsWorkspacePanelType? {
        dockPanels(placement).first { panel in
            guard let frame = frames[panel.type] else {
                return false
            }
            return placement == .bottom ? location.x < frame.midX : location.y < frame.midY
        }?.type
    }

    func dockSize(_ placement: SettingsWorkspacePlacement, location: CGPoint) -> CGFloat {
        switch placement {
        case .left:
            location.x.clamped(to: minimumSideWidth ... max(size.width, minimumSideWidth))
        case .right:
            (size.width - location.x).clamped(to: minimumSideWidth ... max(size.width, minimumSideWidth))
        case .bottom:
            (size.height - location.y).clamped(to: minimumBottomSceneHeight ... max(
                size.height,
                minimumBottomSceneHeight
            ))
        case .floating:
            0
        }
    }

    func splitWeights(
        first: SettingsWorkspacePanelType,
        second: SettingsWorkspacePanelType,
        location: CGPoint
    ) -> (CGFloat, CGFloat)? {
        guard let firstPanel = panels.first(where: { $0.type == first }),
              let secondPanel = panels.first(where: { $0.type == second }),
              let firstFrame = frames[first], let secondFrame = frames[second]
        else {
            return nil
        }
        let isBottom = firstPanel.placement == .bottom
        let start = isBottom ? firstFrame.minX : firstFrame.minY
        let total = isBottom ? secondFrame.maxX - start : secondFrame.maxY - start
        guard total > 2 * minimumPanelLength else {
            return nil
        }
        let length = ((isBottom ? location.x : location.y) - start)
            .clamped(to: minimumPanelLength ... total - minimumPanelLength)
        let weight = firstPanel.weight + secondPanel.weight
        return (weight * length / total, weight * (total - length) / total)
    }

    func floatingFrame(panel: SettingsWorkspacePanel) -> CGRect {
        let width = min(max(panel.width, minimumFloatingSize.width), size.width)
        let height = min(max(panel.height, minimumFloatingSize.height), size.height)
        return CGRect(
            x: panel.x.clamped(to: 0 ... max(size.width - width, 0)),
            y: panel.y.clamped(to: 0 ... max(size.height - height, 0)),
            width: width,
            height: height
        )
    }

    private mutating func addDock(_ placement: SettingsWorkspacePlacement, _ rect: CGRect) {
        docks[placement] = rect
        let isBottom = placement == .bottom
        let panels = dockPanels(placement)
        let totalWeight = max(panels.reduce(0) { $0 + max($1.weight, 0.01) }, 0.01)
        let length = isBottom ? rect.width : rect.height
        var offset: CGFloat = 0
        for (index, panel) in panels.enumerated() {
            let panelLength = length * max(panel.weight, 0.01) / totalWeight
            frames[panel.type] = isBottom
                ? CGRect(x: rect.minX + offset, y: rect.minY, width: panelLength, height: rect.height)
                : CGRect(x: rect.minX, y: rect.minY + offset, width: rect.width, height: panelLength)
            offset += panelLength
            if index + 1 < panels.count {
                dividers.append(WorkspaceDivider(
                    kind: .panels(panel.type, panels[index + 1].type),
                    rect: isBottom
                        ? CGRect(x: rect.minX + offset, y: rect.minY, width: 0, height: rect.height)
                        : CGRect(x: rect.minX, y: rect.minY + offset, width: rect.width, height: 0),
                    isVertical: isBottom
                ))
            }
        }
        dividers.append(WorkspaceDivider(
            kind: .dock(placement),
            rect: isBottom
                ? CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: 0)
                : CGRect(
                    x: placement == .left ? rect.maxX : rect.minX,
                    y: rect.minY,
                    width: 0,
                    height: rect.height
                ),
            isVertical: !isBottom
        ))
    }
}

struct WorkspaceSceneGrid: Equatable {
    static let spacing: CGFloat = 6
    private static let minimumButtonSize = CGSize(width: 90, height: 40)
    let columns: Int
    let buttonHeight: CGFloat

    init(count: Int, size: CGSize) {
        guard count > 0, size.width > 0, size.height > 0 else {
            columns = 1
            buttonHeight = Self.minimumButtonSize.height
            return
        }
        let maximumColumns = Int((size.width + Self.spacing) / (Self.minimumButtonSize.width + Self.spacing))
        var bestColumns = 1
        var bestHeight: CGFloat = 0
        var bestScore: CGFloat = -1
        for columns in 1 ... min(count, max(maximumColumns, 1)) {
            let rows = (count + columns - 1) / columns
            let width = (size.width - Self.spacing * CGFloat(columns - 1)) / CGFloat(columns)
            let height = (size.height - Self.spacing * CGFloat(rows - 1)) / CGFloat(rows)
            let score = min(width / 16, height / 9)
            if score > bestScore {
                bestColumns = columns
                bestHeight = height
                bestScore = score
            }
        }
        columns = bestColumns
        buttonHeight = max(bestHeight, Self.minimumButtonSize.height)
    }
}
