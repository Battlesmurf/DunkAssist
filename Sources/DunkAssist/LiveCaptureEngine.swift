import AppKit
import CoreGraphics
import CoreImage
import CoreMedia
import CoreVideo
import ScreenCaptureKit

struct LiveCaptureDisplay: Identifiable, Sendable {
    let displayID: CGDirectDisplayID
    let name: String
    let pixelWidth: Int
    let pixelHeight: Int

    var id: CGDirectDisplayID { displayID }
}

struct LiveCaptureApplication: Identifiable, Sendable {
    let bundleIdentifier: String
    let name: String

    var id: String { bundleIdentifier }
}

struct LiveCaptureChoices: Sendable {
    let displays: [LiveCaptureDisplay]
    let applications: [LiveCaptureApplication]
}

enum LiveCaptureSelection: Sendable {
    /// Captures the selected display while excluding DunkAssist itself.
    case display
    /// Captures every selected app that is visible on the selected display.
    case applications(bundleIdentifiers: Set<String>)
}

enum LiveCaptureEngineError: LocalizedError {
    case displayUnavailable
    case noApplicationsSelected
    case selectedApplicationUnavailable

    var errorDescription: String? {
        switch self {
        case .displayUnavailable:
            return "Den valda skärmen är inte längre tillgänglig. Uppdatera listan och försök igen."
        case .noApplicationsSelected:
            return "Välj minst en app att fånga."
        case .selectedApplicationUnavailable:
            return "En vald app är inte längre tillgänglig. Uppdatera applistan och försök igen."
        }
    }
}

@MainActor
final class LiveCaptureEngine {
    var onFrame: ((CGImage) -> Void)?
    var onError: ((Error) -> Void)?
    private(set) var isRunning = false

    private var stream: SCStream?
    private var output: LiveCaptureStreamOutput?
    private var activeToken: UUID?

    static func availableChoices() async throws -> LiveCaptureChoices {
        let content = try await SCShareableContent.excludingDesktopWindows(
            false,
            onScreenWindowsOnly: false
        )

        let ownBundleID = Bundle.main.bundleIdentifier
        let displays = content.displays.map { display in
            LiveCaptureDisplay(
                displayID: display.displayID,
                name: "Skärm \(display.displayID)",
                pixelWidth: display.width,
                pixelHeight: display.height
            )
        }

        let applications = content.applications
            .filter { $0.bundleIdentifier != ownBundleID }
            .map {
                LiveCaptureApplication(
                    bundleIdentifier: $0.bundleIdentifier,
                    name: $0.applicationName
                )
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        return LiveCaptureChoices(displays: displays, applications: applications)
    }

    func start(
        displayID: CGDirectDisplayID,
        selection: LiveCaptureSelection = .display,
        framesPerSecond: Int = 3
    ) async throws {
        await stop()

        let content = try await SCShareableContent.excludingDesktopWindows(
            false,
            onScreenWindowsOnly: false
        )
        guard let display = content.displays.first(where: { $0.displayID == displayID }) else {
            throw LiveCaptureEngineError.displayUnavailable
        }

        let ownBundleID = Bundle.main.bundleIdentifier
        let filter: SCContentFilter
        switch selection {
        case .display:
            let ownApplications = content.applications.filter {
                $0.bundleIdentifier == ownBundleID
            }
            filter = SCContentFilter(
                display: display,
                excludingApplications: ownApplications,
                exceptingWindows: []
            )

        case let .applications(bundleIdentifiers):
            guard !bundleIdentifiers.isEmpty else {
                throw LiveCaptureEngineError.noApplicationsSelected
            }

            let applications = content.applications.filter {
                bundleIdentifiers.contains($0.bundleIdentifier)
                    && $0.bundleIdentifier != ownBundleID
            }
            guard applications.count == bundleIdentifiers.count else {
                throw LiveCaptureEngineError.selectedApplicationUnavailable
            }

            filter = SCContentFilter(
                display: display,
                including: applications,
                exceptingWindows: []
            )
        }

        let configuration = SCStreamConfiguration()
        let pixelScale = CGFloat(filter.pointPixelScale)
        configuration.width = max(1, Int(display.frame.width * pixelScale))
        configuration.height = max(1, Int(display.frame.height * pixelScale))
        configuration.minimumFrameInterval = CMTime(
            value: 1,
            timescale: CMTimeScale(max(1, min(framesPerSecond, 5)))
        )
        configuration.queueDepth = 3
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.showsCursor = false
        configuration.capturesAudio = false

        let token = UUID()
        activeToken = token
        let nextOutput = LiveCaptureStreamOutput(
            token: token,
            onFrame: { [weak self] token, image in
                Task { @MainActor [weak self] in
                    guard let self, self.activeToken == token, self.isRunning else { return }
                    self.onFrame?(image)
                }
            },
            onStop: { [weak self] token, error in
                Task { @MainActor [weak self] in
                    guard let self, self.activeToken == token else { return }
                    self.isRunning = false
                    self.onError?(error)
                }
            }
        )
        let nextStream = SCStream(filter: filter, configuration: configuration, delegate: nextOutput)
        do {
            try nextStream.addStreamOutput(nextOutput, type: .screen, sampleHandlerQueue: nextOutput.queue)
            output = nextOutput
            stream = nextStream
            isRunning = true
            try await nextStream.startCapture()
        } catch {
            if activeToken == token {
                activeToken = nil
                isRunning = false
                stream = nil
                output = nil
            }
            throw error
        }

        // `stop()` can run while `startCapture()` is suspended. In that case,
        // make sure the now-stale stream is not left capturing in the background.
        guard activeToken == token else {
            try? await nextStream.stopCapture()
            return
        }
    }

    func stop() async {
        let previousStream = stream
        activeToken = nil
        stream = nil
        output = nil
        isRunning = false

        if let previousStream {
            try? await previousStream.stopCapture()
        }
    }
}

private final class LiveCaptureStreamOutput: NSObject, SCStreamOutput, SCStreamDelegate {
    let queue = DispatchQueue(label: "com.dunkassist.live-capture.frames")
    private let token: UUID
    private let context = CIContext(options: [.useSoftwareRenderer: false])
    private let onFrame: (UUID, CGImage) -> Void
    private let onStop: (UUID, Error) -> Void

    init(
        token: UUID,
        onFrame: @escaping (UUID, CGImage) -> Void,
        onStop: @escaping (UUID, Error) -> Void
    ) {
        self.token = token
        self.onFrame = onFrame
        self.onStop = onStop
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)
        else {
            return
        }

        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let image = context.createCGImage(ciImage, from: ciImage.extent) else { return }
        onFrame(token, image)
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        onStop(token, error)
    }
}
