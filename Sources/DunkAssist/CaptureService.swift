import AppKit
import CoreGraphics
import ScreenCaptureKit
import Vision

struct CaptureTarget: Identifiable {
    let windowID: CGWindowID
    let applicationName: String
    let windowTitle: String

    var id: CGWindowID { windowID }

    var label: String {
        if windowTitle.isEmpty {
            return applicationName
        }
        return "\(applicationName) — \(windowTitle)"
    }
}

struct RecognizedLine: Identifiable {
    let id = UUID()
    let text: String
    let confidence: Float
    /// Vision-normalized bounds, with the origin at the lower-left of the image.
    let boundingBox: CGRect
}

enum CaptureServiceError: LocalizedError {
    case noWindows
    case selectedWindowUnavailable
    case emptySelection

    var errorDescription: String? {
        switch self {
        case .noWindows:
            return "Inga synliga appfönster hittades. Öppna Chrome eller Roblox och uppdatera listan."
        case .selectedWindowUnavailable:
            return "Det valda fönstret finns inte längre. Uppdatera fönsterlistan och välj igen."
        case .emptySelection:
            return "Dra ut en ruta över bilden innan du skannar."
        }
    }
}

struct CaptureService {
    func availableWindows() async throws -> [CaptureTarget] {
        let content = try await SCShareableContent.excludingDesktopWindows(
            true,
            onScreenWindowsOnly: true
        )

        let ownBundleID = Bundle.main.bundleIdentifier
        return content.windows.compactMap { window in
            guard window.owningApplication?.bundleIdentifier != ownBundleID else {
                return nil
            }

            let appName = window.owningApplication?.applicationName ?? "App"
            let title = (window.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return CaptureTarget(windowID: window.windowID, applicationName: appName, windowTitle: title)
        }
        .sorted { $0.label.localizedCaseInsensitiveCompare($1.label) == .orderedAscending }
    }

    func captureWindow(windowID: CGWindowID) async throws -> CGImage {
        let content = try await SCShareableContent.excludingDesktopWindows(
            true,
            onScreenWindowsOnly: true
        )

        guard let window = content.windows.first(where: { $0.windowID == windowID }) else {
            throw CaptureServiceError.selectedWindowUnavailable
        }

        let filter = SCContentFilter(desktopIndependentWindow: window)
        let configuration = SCStreamConfiguration()
        let pixelScale = CGFloat(filter.pointPixelScale)
        configuration.width = max(1, Int(window.frame.width * pixelScale))
        configuration.height = max(1, Int(window.frame.height * pixelScale))
        configuration.showsCursor = false

        return try await SCScreenshotManager.captureImage(
            contentFilter: filter,
            configuration: configuration
        )
    }

    func recognizeText(
        in image: CGImage,
        normalizedTopLeftRegion: CGRect,
        numericContent: Bool = false
    ) throws -> [RecognizedLine] {
        let topLeftRegion = normalizedTopLeftRegion.standardized.intersection(
            CGRect(x: 0, y: 0, width: 1, height: 1)
        )
        guard topLeftRegion.width > 0, topLeftRegion.height > 0 else {
            throw CaptureServiceError.emptySelection
        }

        // Vision's normalized region starts at the lower left; the picker stores
        // normalized coordinates from the upper left of the preview image.
        let visionRegion = CGRect(
            x: topLeftRegion.minX,
            y: 1 - topLeftRegion.maxY,
            width: topLeftRegion.width,
            height: topLeftRegion.height
        )

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Language correction can turn a row of stat digits into words or
        // otherwise alter the recognized tokens. Keep it off for number/IV scans.
        request.usesLanguageCorrection = !numericContent
        request.recognitionLanguages = ["en-US"]
        if numericContent {
            request.minimumTextHeight = 0.002
        }
        request.regionOfInterest = visionRegion

        let handler = VNImageRequestHandler(cgImage: image)
        try handler.perform([request])

        let positionedLines = (request.results ?? [])
            .enumerated()
            .compactMap { index, observation -> PositionedRecognizedLine? in
                guard let candidate = observation.topCandidates(1).first else {
                    return nil
                }
                let line = RecognizedLine(
                    text: candidate.string,
                    confidence: candidate.confidence,
                    boundingBox: observation.boundingBox
                )
                return PositionedRecognizedLine(index: index, line: line)
            }

        return orderByReadingPosition(positionedLines)
    }

    /// Vision's result array isn't guaranteed to preserve reading order. Group
    /// observations into rows by vertical center, then sort each row by X. This
    /// keeps six separate stat values in left-to-right order while still placing
    /// multiple rows from top to bottom.
    private func orderByReadingPosition(_ lines: [PositionedRecognizedLine]) -> [RecognizedLine] {
        guard !lines.isEmpty else { return [] }

        let typicalHeight = median(lines.map { $0.line.boundingBox.height }.filter { $0 > 0 })
        let rowTolerance = max(0.002, typicalHeight * 0.65)

        let verticalOrder = lines.sorted { lhs, rhs in
            let lhsY = lhs.line.boundingBox.midY
            let rhsY = rhs.line.boundingBox.midY
            if lhsY != rhsY {
                return lhsY > rhsY
            }
            let lhsX = lhs.line.boundingBox.minX
            let rhsX = rhs.line.boundingBox.minX
            if lhsX != rhsX {
                return lhsX < rhsX
            }
            return lhs.index < rhs.index
        }

        var rows: [[PositionedRecognizedLine]] = []
        for line in verticalOrder {
            if let currentRow = rows.last {
                let rowCenter = median(currentRow.map { $0.line.boundingBox.midY })
                if abs(line.line.boundingBox.midY - rowCenter) <= rowTolerance {
                    rows[rows.count - 1].append(line)
                    continue
                }
            }
            rows.append([line])
        }

        return rows
            .flatMap { row in
                row.sorted { lhs, rhs in
                    let lhsX = lhs.line.boundingBox.minX
                    let rhsX = rhs.line.boundingBox.minX
                    if lhsX != rhsX {
                        return lhsX < rhsX
                    }
                    return lhs.index < rhs.index
                }
            }
            .map(\.line)
    }

    private func median(_ values: [CGFloat]) -> CGFloat {
        guard !values.isEmpty else { return 0 }
        let ordered = values.sorted()
        let middle = ordered.count / 2
        if ordered.count.isMultiple(of: 2) {
            return (ordered[middle - 1] + ordered[middle]) / 2
        }
        return ordered[middle]
    }
}

private struct PositionedRecognizedLine {
    let index: Int
    let line: RecognizedLine
}
