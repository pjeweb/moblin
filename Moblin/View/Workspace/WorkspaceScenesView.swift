import SwiftUI

private let buttonCornerRadius: CGFloat = 8
private let minimumPreviewButtonHeight: CGFloat = 70

private struct SceneColorPreset: Identifiable {
    let name: String
    let color: RgbColor

    var id: String {
        name
    }
}

private let sceneColorPresets = [
    SceneColorPreset(name: "Red", color: .init(red: 214, green: 48, blue: 49)),
    SceneColorPreset(name: "Orange", color: .init(red: 230, green: 126, blue: 34)),
    SceneColorPreset(name: "Yellow", color: .init(red: 241, green: 196, blue: 15)),
    SceneColorPreset(name: "Green", color: .init(red: 39, green: 174, blue: 96)),
    SceneColorPreset(name: "Teal", color: .init(red: 22, green: 160, blue: 173)),
    SceneColorPreset(name: "Blue", color: .init(red: 41, green: 98, blue: 255)),
    SceneColorPreset(name: "Purple", color: .init(red: 142, green: 68, blue: 207)),
    SceneColorPreset(name: "Pink", color: .init(red: 232, green: 67, blue: 147)),
]

extension RgbColor {
    func isBrightOnBlack() -> Bool {
        let brightness = Double(red * 299 + green * 587 + blue * 114) / 1000
        return brightness * (opacity ?? 1) > 150
    }
}

private struct SceneButtonView: View {
    let model: Model
    @ObservedObject var scene: SettingsScene
    let isSelected: Bool
    let preview: WorkspaceScenePreview?
    let height: CGFloat

    private func setColor(_ color: RgbColor) {
        scene.backgroundColor = color
        scene.backgroundColorColor = color.color()
        model.sceneBackgroundColorChanged()
    }

    private func swatch(_ color: RgbColor) -> Image {
        let color = UIColor(color.color())
        return Image(uiImage: UIImage(systemName: "circle.fill")?
            .withTintColor(color, renderingMode: .alwaysOriginal) ?? UIImage())
    }

    @ViewBuilder
    private func menu() -> some View {
        Menu {
            ForEach(sceneColorPresets) { preset in
                Button {
                    setColor(preset.color)
                } label: {
                    Label {
                        Text(preset.name)
                    } icon: {
                        swatch(preset.color)
                    }
                }
            }
            Button {
                setColor(defaultSegmentedPickerSelectedColor)
            } label: {
                Label(String("Default"), systemImage: "arrow.uturn.backward")
            }
        } label: {
            Label(String("Color"), systemImage: "paintpalette")
        }
        Button {
            model.showSceneSettings(scene: scene)
        } label: {
            Label(String("Scene settings"), systemImage: "gearshape")
        }
    }

    private func nameView(font: Font) -> some View {
        Text(scene.name)
            .font(font)
            .fontWeight(.semibold)
            .lineLimit(2)
            .minimumScaleFactor(0.6)
            .multilineTextAlignment(.center)
            .foregroundStyle(isSelected && scene.backgroundColor.isBrightOnBlack() ? .black : .white)
    }

    private func previewView(preview: WorkspaceScenePreview) -> some View {
        ZStack {
            Color.black
            VideoPreviewItemView(previewView: preview.previewView)
                .id(preview.id)
                .opacity(preview.isLive ? 1 : 0.4)
            if !preview.isLive {
                Image(systemName: "pause.circle")
                    .font(.title2)
                    .foregroundStyle(.white)
            }
        }
        .allowsHitTesting(false)
    }

    private func background() -> some View {
        ZStack {
            Color.black
            scene.backgroundColorColor
                .opacity(isSelected ? 1 : 0.5)
        }
    }

    private func border() -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: buttonCornerRadius)
                .strokeBorder(scene.backgroundColorColor, lineWidth: 2)
            if isSelected {
                RoundedRectangle(cornerRadius: buttonCornerRadius)
                    .strokeBorder(.white, lineWidth: 3)
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func label() -> some View {
        if let preview, preview.hasPicture, height > minimumPreviewButtonHeight {
            VStack(spacing: 0) {
                previewView(preview: preview)
                nameView(font: .callout)
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity)
                    .frame(height: 26)
            }
        } else {
            nameView(font: height > minimumPreviewButtonHeight ? .title3 : .body)
                .padding(6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    var body: some View {
        Button {
            endTextEditing()
            model.selectScene(id: scene.id)
        } label: {
            label()
                .frame(height: height)
                .background(background())
                .overlay(alignment: .topTrailing) {
                    if let quickSwitchGroup = scene.quickSwitchGroup {
                        Text(String(quickSwitchGroup))
                            .font(.caption2)
                            .foregroundStyle(.white)
                            .padding(5)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: buttonCornerRadius))
                .overlay(border())
                .contentShape(RoundedRectangle(cornerRadius: buttonCornerRadius))
        }
        .buttonStyle(.plain)
        .contextMenu {
            menu()
        }
    }
}

struct WorkspaceScenesView: View {
    let model: Model
    @ObservedObject var database: Database
    @ObservedObject var provider: WorkspaceProvider
    @ObservedObject var sceneSelector: SceneSelector

    var body: some View {
        GeometryReader { metrics in
            let scenes = model.enabledScenes
            let padding = WorkspaceSceneGrid.spacing
            let grid = WorkspaceSceneGrid(count: scenes.count,
                                          size: CGSize(width: metrics.size.width - 2 * padding,
                                                       height: metrics.size.height - 2 * padding))
            ScrollView {
                LazyVGrid(
                    columns: Array(
                        repeating: GridItem(.flexible(), spacing: WorkspaceSceneGrid.spacing),
                        count: grid.columns
                    ),
                    spacing: WorkspaceSceneGrid.spacing
                ) {
                    ForEach(scenes) { scene in
                        SceneButtonView(model: model,
                                        scene: scene,
                                        isSelected: scene.id == sceneSelector.selectedSceneId,
                                        preview: provider.scenePreviews[scene.id],
                                        height: grid.buttonHeight)
                    }
                }
                .padding(padding)
            }
        }
        .onChange(of: model.enabledScenes.map(\.id)) { _ in
            model.updateVideoPreviews()
        }
    }
}
