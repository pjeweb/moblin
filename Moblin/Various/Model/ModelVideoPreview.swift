import AVFoundation
import Foundation

@MainActor
class VideoPreviewFeed: Identifiable, ObservableObject {
    let cameraId: UUID
    let name: String
    let previewView: PreviewView

    init(cameraId: UUID, name: String) {
        self.cameraId = cameraId
        self.name = name
        previewView = PreviewView()
        previewView.videoGravity = .resizeAspect
    }
}

@MainActor
class VideoPreviewProvider: ObservableObject {
    @Published var feeds: [VideoPreviewFeed] = []
}

extension Model {
    func updateVideoPreviews() {
        updateOverlayVideoPreviews()
        updateScenePreviews()
        sendVideoPreviews()
    }

    func sendVideoPreviews() {
        var sources: [UUID: [PreviewView]] = [:]
        for feed in videoPreview.feeds {
            sources[feed.cameraId, default: []].append(feed.previewView)
        }
        var program: [PreviewView] = []
        for (sceneId, preview) in workspace.scenePreviews {
            if sceneId == sceneSelector.selectedSceneId {
                program.append(preview.previewView)
            } else if let cameraId = preview.cameraId {
                sources[cameraId, default: []].append(preview.previewView)
            }
        }
        media.setVideoPreviews(sources: sources, program: program)
    }

    private func updateOverlayVideoPreviews() {
        guard streamOverlay.showingVideoPreview, let scene = getSelectedScene() else {
            if !videoPreview.feeds.isEmpty {
                videoPreview.feeds = []
            }
            return
        }
        let devices = getBuiltinCameraDevices(scene: scene,
                                              sceneDevice: cameraDevice,
                                              resolver: makeSceneResolver())
        var feeds: [VideoPreviewFeed] = []
        for camera in videoSources.all() {
            if let device = devices.devices.first(where: { $0.device.uniqueID == camera.id }) {
                feeds.append(makeVideoPreviewFeed(cameraId: device.id, name: device.device.name()))
            } else if let cameraId = UUID(uuidString: camera.id), activeBufferedVideoIds.contains(cameraId) {
                feeds.append(makeVideoPreviewFeed(cameraId: cameraId, name: camera.name))
            }
        }
        videoPreview.feeds = feeds
    }

    private func makeVideoPreviewFeed(cameraId: UUID, name: String) -> VideoPreviewFeed {
        videoPreview.feeds.first { $0.cameraId == cameraId } ?? VideoPreviewFeed(
            cameraId: cameraId,
            name: name
        )
    }
}
