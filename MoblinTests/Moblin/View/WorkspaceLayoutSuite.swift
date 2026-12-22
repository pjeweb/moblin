import Foundation
@testable import Moblin
import SwiftUI
import Testing

struct WorkspaceLayoutSuite {
    @Test
    func canvasFillsEverythingWithoutPanels() {
        let layout = WorkspaceLayout(
            size: .init(width: 1600, height: 900),
            panels: [],
            leftWidth: 300,
            rightWidth: 400,
            bottomHeight: 150
        )
        #expect(layout.canvasInsets() == EdgeInsets())
        #expect(layout.frames.isEmpty)
        #expect(layout.dividers.isEmpty)
    }

    @Test
    func docksSurroundCanvas() {
        let layout = WorkspaceLayout(size: .init(width: 1600, height: 900), panels: [
            .init(type: .chat, placement: .left),
            .init(type: .mic, placement: .right),
            .init(type: .scenes, placement: .bottom),
        ], leftWidth: 300, rightWidth: 400, bottomHeight: 150)
        #expect(layout.canvas == CGRect(x: 300, y: 0, width: 900, height: 750))
        #expect(layout.frames[.chat] == CGRect(x: 0, y: 0, width: 300, height: 900))
        #expect(layout.frames[.mic] == CGRect(x: 1200, y: 0, width: 400, height: 900))
        #expect(layout.frames[.scenes] == CGRect(x: 300, y: 750, width: 900, height: 150))
        #expect(layout.canvasInsets() == EdgeInsets(top: 0, leading: 300, bottom: 150, trailing: 400))
    }

    @Test
    func panelsShareDockByWeight() {
        var mic = SettingsWorkspacePanel(type: .mic, placement: .right)
        mic.weight = 2
        let layout = WorkspaceLayout(
            size: .init(width: 1600, height: 900),
            panels: [mic, .init(type: .chat, placement: .right)],
            leftWidth: 300,
            rightWidth: 400,
            bottomHeight: 150
        )
        #expect(layout.frames[.mic] == CGRect(x: 1200, y: 0, width: 400, height: 600))
        #expect(layout.frames[.chat] == CGRect(x: 1200, y: 600, width: 400, height: 300))
        let weights = layout.splitWeights(first: .mic, second: .chat, location: .init(x: 0, y: 450))
        #expect(weights?.0 == 1.5)
        #expect(weights?.1 == 1.5)
    }

    @Test(arguments: [CGFloat(200), 400, 700, 1000])
    func canvasKeepsMinimumWidth(width: CGFloat) {
        let layout = WorkspaceLayout(size: .init(width: width, height: 900), panels: [
            .init(type: .chat, placement: .left),
            .init(type: .mic, placement: .right),
        ], leftWidth: 300, rightWidth: 400, bottomHeight: 150)
        #expect(layout.canvas.width >= min(width, workspaceMinimumCanvasWidth) - 0.001)
        #expect(layout.canvas.maxX <= width + 0.001)
    }

    @Test
    func floatingPanelStaysInside() {
        var panel = SettingsWorkspacePanel(type: .chat, placement: .floating)
        panel.x = 5000
        panel.y = -20
        panel.width = 360
        panel.height = 2000
        let layout = WorkspaceLayout(
            size: .init(width: 1600, height: 900),
            panels: [panel],
            leftWidth: 300,
            rightWidth: 400,
            bottomHeight: 150
        )
        #expect(layout.frames[.chat] == CGRect(x: 1240, y: 0, width: 360, height: 900))
        #expect(layout.canvasInsets() == EdgeInsets())
    }

    @Test
    func dropOnDockPlacesPanelInOrder() {
        let layout = WorkspaceLayout(size: .init(width: 1600, height: 900), panels: [
            .init(type: .mic, placement: .right),
            .init(type: .chat, placement: .right),
        ], leftWidth: 300, rightWidth: 400, bottomHeight: 150)
        #expect(layout.dropPlacement(type: .mic, location: .init(x: 1300, y: 100)) == .right)
        #expect(layout.dropBefore(placement: .right, location: .init(x: 1300, y: 100)) == .mic)
        #expect(layout.dropBefore(placement: .right, location: .init(x: 1300, y: 500)) == .chat)
        #expect(layout.dropBefore(placement: .right, location: .init(x: 1300, y: 890)) == nil)
        #expect(layout.dropPlacement(type: .mic, location: .init(x: 10, y: 100)) == .left)
        #expect(layout.dropPlacement(type: .mic, location: .init(x: 600, y: 890)) == .bottom)
        #expect(layout.dropPlacement(type: .mic, location: .init(x: 600, y: 400)) == nil)
        #expect(layout.dropPlacement(type: .mic, location: .init(x: 1700, y: 100)) == .right)
        #expect(layout.dropPlacement(type: .mic, location: .init(x: -50, y: 100)) == .left)
        #expect(layout.dropPlacement(type: .mic, location: .init(x: 600, y: 950)) == .bottom)
    }

    @Test(arguments: [
        (4, CGSize(width: 900, height: 140), 4),
        (4, CGSize(width: 300, height: 800), 1),
        (4, CGSize(width: 640, height: 400), 2),
        (1, CGSize(width: 640, height: 400), 1),
        (0, CGSize(width: 640, height: 400), 1),
        (12, CGSize(width: 0, height: 0), 1),
    ])
    func sceneGridPicksBiggestButtons(count: Int, size: CGSize, columns: Int) {
        let grid = WorkspaceSceneGrid(count: count, size: size)
        #expect(grid.columns == columns)
        #expect(grid.buttonHeight >= 40)
    }

    @Test
    func settingsSurviveEncoding() throws {
        let settings = SettingsWorkspace()
        settings.enabled = true
        settings.movePanel(type: .mic, placement: .right, before: nil)
        settings.movePanel(type: .chat, placement: .right, before: .mic)
        settings.updatePanel(type: .mic) { $0.weight = 3 }
        let decoded = try JSONDecoder().decode(SettingsWorkspace.self, from: JSONEncoder().encode(settings))
        #expect(decoded.enabled)
        #expect(decoded.panels == settings.panels)
        #expect(decoded.panels.map(\.type) == [.scenes, .chat, .mic])
    }

    @Test
    func floatingPanelsDoNotCoverEachOther() {
        let settings = SettingsWorkspace()
        settings.setPlacement(type: .mic, placement: .floating)
        settings.setPlacement(type: .chat, placement: .floating)
        settings.setPlacement(type: .obs, placement: .floating)
        let panels = settings.panels.filter { $0.placement == .floating }
        #expect(panels.map(\.type) == [.mic, .chat, .obs])
        #expect(panels.map(\.x) == [panels[0].x, panels[0].x + 30, panels[0].x + 60])
        #expect(panels.map(\.y) == [panels[0].y, panels[0].y + 30, panels[0].y + 60])
    }

    @Test
    func unknownAndDuplicatePanelsAreDropped() throws {
        let settings = """
        {"panels": [{"type": "Mic", "width": 500}, {"type": "Future"}, {"type": "Mic"}, {"type": "Chat"}]}
        """
        let decoded = try JSONDecoder().decode(SettingsWorkspace.self, from: Data(settings.utf8))
        #expect(decoded.panels.map(\.type) == [.mic, .chat])
        #expect(decoded.panels.first?.width == 500)
    }

    @Test
    func narrowWindowHidesDocksInsteadOfSquashingThem() throws {
        let panels: [SettingsWorkspacePanel] = [
            .init(type: .chat, placement: .left),
            .init(type: .mic, placement: .right),
        ]
        let wide = WorkspaceLayout(
            size: .init(width: 850, height: 900),
            panels: panels,
            leftWidth: 300,
            rightWidth: 400,
            bottomHeight: 150
        )
        #expect(try #require(wide.docks[.left]?.width) > 220)
        #expect(try #require(wide.docks[.right]?.width) > 220)
        #expect(abs(wide.canvas.width - workspaceMinimumCanvasWidth) < 0.001)
        let medium = WorkspaceLayout(
            size: .init(width: 700, height: 900),
            panels: panels,
            leftWidth: 300,
            rightWidth: 400,
            bottomHeight: 150
        )
        #expect(medium.docks[.left]?.width == 300)
        #expect(medium.docks[.right] == nil)
        #expect(medium.frames[.mic] == nil)
        let narrow = WorkspaceLayout(
            size: .init(width: 500, height: 900),
            panels: panels,
            leftWidth: 300,
            rightWidth: 400,
            bottomHeight: 150
        )
        #expect(narrow.docks.isEmpty)
    }

    @Test(arguments: [
        (1600, true, true),
        (800, true, true),
        (700, false, true),
        (500, false, false),
    ])
    func dockNeedsRoom(width: CGFloat, canDockChat: Bool, canDockMic: Bool) {
        let layout = WorkspaceLayout(
            size: .init(width: width, height: 900),
            panels: [.init(type: .mic, placement: .right)],
            leftWidth: 300,
            rightWidth: 400,
            bottomHeight: 150
        )
        #expect(layout.canDock(type: .chat, placement: .left) == canDockChat)
        #expect(layout.canDock(type: .mic, placement: .left) == canDockMic)
        #expect(layout.dropPlacement(type: .chat, location: .zero) == (canDockChat ? .left : nil))
        #expect(layout.canDock(type: .chat, placement: .bottom))
    }

    @Test
    func bottomDockIsTallerWithOtherPanels() {
        #expect(WorkspaceLayout(
            size: .init(width: 1600, height: 900),
            panels: [.init(type: .scenes, placement: .bottom)],
            leftWidth: 300,
            rightWidth: 400,
            bottomHeight: 150
        ).docks[.bottom]?.height == 150)
        #expect(WorkspaceLayout(
            size: .init(width: 1600, height: 900),
            panels: [.init(type: .chat, placement: .bottom)],
            leftWidth: 300,
            rightWidth: 400,
            bottomHeight: 150
        ).docks[.bottom]?.height == 220)
    }

    @Test
    func missingSettingsUseDefaults() throws {
        let decoded = try JSONDecoder().decode(SettingsWorkspace.self, from: Data("{}".utf8))
        #expect(!decoded.enabled)
        #expect(!decoded.scenePreviews)
        #expect(decoded.panels == SettingsWorkspace.defaultPanels)
    }

    @Test
    func everyPanelMapsToOnePlace() {
        let panels = SettingsWorkspacePanelType.allCases.filter { $0 != .scenes }
        #expect(panels.allSatisfy { SettingsWorkspacePanelType(panel: $0.showingPanel()) == $0 })
        #expect(panels.allSatisfy { type in
            type.quickButtonType().flatMap { SettingsWorkspacePanelType(quickButtonType: $0) } == type
        })
        #expect(SettingsWorkspacePanelType(panel: .none) == nil)
        #expect(SettingsWorkspacePanelType(panel: .settings) == nil)
    }
}
