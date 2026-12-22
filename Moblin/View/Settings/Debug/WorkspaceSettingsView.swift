import SwiftUI

private struct PanelPlacementView: View {
    let model: Model
    @ObservedObject var workspace: SettingsWorkspace
    let type: SettingsWorkspacePanelType

    private func placement() -> SettingsWorkspacePlacement? {
        guard let panel = workspace.panel(type: type), panel.pinned else {
            return nil
        }
        return panel.placement
    }

    var body: some View {
        Picker(selection: Binding(get: {
            placement()
        }, set: {
            model.setWorkspacePanel(type: type, placement: $0)
        })) {
            Text(String("Off"))
                .tag(nil as SettingsWorkspacePlacement?)
            ForEach(SettingsWorkspacePlacement.allCases, id: \.self) {
                Text($0.toString())
                    .tag($0 as SettingsWorkspacePlacement?)
            }
        } label: {
            IconAndTextView(image: type.image(), text: type.toString())
        }
    }
}

struct WorkspaceSettingsView: View {
    let model: Model
    @ObservedObject var workspace: SettingsWorkspace

    var body: some View {
        Form {
            Section {
                Toggle(String("Live preview in scene buttons"), isOn: $workspace.scenePreviews)
                    .onChange(of: workspace.scenePreviews) { _ in
                        model.workspaceUpdated()
                    }
            } footer: {
                Text(String("""
                Cameras and screen captures only run in the current scene. Put scenes in the same quick \
                switch group to keep them running, starting with the next scene switch.
                """))
            }
            Section {
                ForEach(SettingsWorkspacePanelType.allCases, id: \.self) {
                    PanelPlacementView(model: model, workspace: workspace, type: $0)
                }
            } header: {
                Text(String("Panels"))
            } footer: {
                Text(String("""
                Drag the title bar of a panel to move it. Drop it at the left, right or bottom \
                edge to dock it. The Mic panel shows the audio mixer when Audio mixer is enabled.
                """))
            }
            Section {
                TextButtonView("Reset") {
                    workspace.resetLayout()
                    model.workspaceUpdated()
                }
            }
        }
        .navigationTitle(String("Dockable panels"))
    }
}
