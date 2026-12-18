import CoreGraphics
import Foundation

/// An sRGB color whose channels are normalized to the range 0...1.
struct RGBColor: Equatable, Sendable {
    let red: Double
    let green: Double
    let blue: Double

    init(red: Double, green: Double, blue: Double) {
        self.red = Self.clamp(red)
        self.green = Self.clamp(green)
        self.blue = Self.clamp(blue)
    }

    private static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(1, max(0, value))
    }
}

/// Summary for a color search over a normalized screen region.
struct ColorMatchResult: Equatable, Sendable {
    let matched: Bool
    let matchingPixelCount: Int
    let sampledPixelCount: Int
    let matchRatio: Double
}

/// Color families used by the built-in marker detector.
enum MarkerColor: String, CaseIterable, Hashable, Sendable {
    case red
    case green
    case yellow
    case blue
    case pink
}

/// Per-color pixel counts and the combined selected-color screening result.
struct PresetColorMatchResult: Equatable, Sendable {
    let counts: [MarkerColor: Int]
    let selectedPixelCount: Int
    let requiredPixelCount: Int
    let sampledPixelCount: Int
    let matched: Bool
}

/// Samples and compares pixels in a captured CGImage.
///
/// Points and rectangles use normalized coordinates with (0, 0) at the
/// top-left of the image, matching the coordinate system used by the region
/// picker. Pixel data is converted to 8-bit sRGB RGBA before comparison.
enum ColorMatch {
    /// Reads the pixel under a normalized top-left point.
    static func sample(in image: CGImage, atTopLeftNormalizedPoint point: CGPoint) -> RGBColor? {
        guard point.x.isFinite, point.y.isFinite,
              point.x >= 0, point.x <= 1,
              point.y >= 0, point.y <= 1,
              let pixels = rgbaPixels(from: image) else {
            return nil
        }

        let x = min(image.width - 1, Int((point.x * CGFloat(image.width)).rounded(.down)))
        let y = min(image.height - 1, Int((point.y * CGFloat(image.height)).rounded(.down)))
        let offset = (y * image.width + x) * 4
        let alpha = Double(pixels[offset + 3]) / 255

        // The bitmap is composited over white during conversion, so channels
        // are already unpremultiplied for a captured translucent source.
        guard alpha > 0 else { return nil }
        return RGBColor(
            red: Double(pixels[offset]) / 255,
            green: Double(pixels[offset + 1]) / 255,
            blue: Double(pixels[offset + 2]) / 255
        )
    }

    /// Counts the built-in red, green, yellow, blue, and pink marker colors
    /// inside a normalized top-left region. The red/green/yellow thresholds
    /// mirror the proven legacy screener. Blue and pink use equivalent hue
    /// and channel-dominance checks for the male/female markers.
    ///
    /// Selected colors are combined as an OR search. The required count is
    /// `max(12, floor(region pixel area * 0.006))`, matching the legacy
    /// screener's area-based threshold.
    static func findPresetColors(
        in image: CGImage,
        region: CGRect,
        selectedColors: Set<MarkerColor> = Set(MarkerColor.allCases)
    ) -> PresetColorMatchResult {
        let emptyCounts = Dictionary(uniqueKeysWithValues: MarkerColor.allCases.map { ($0, 0) })
        guard let range = pixelRange(for: region, in: image),
              let pixels = rgbaPixels(from: image) else {
            return PresetColorMatchResult(
                counts: emptyCounts,
                selectedPixelCount: 0,
                requiredPixelCount: 12,
                sampledPixelCount: 0,
                matched: false
            )
        }

        let pixelArea = (range.maxX - range.minX) * (range.maxY - range.minY)
        let requiredCount = max(12, Int(floor(Double(pixelArea) * 0.006)))
        var counts = emptyCounts
        var sampledCount = 0

        for y in range.minY..<range.maxY {
            for x in range.minX..<range.maxX {
                let offset = (y * image.width + x) * 4
                let r = Int(pixels[offset])
                let g = Int(pixels[offset + 1])
                let b = Int(pixels[offset + 2])
                let alpha = pixels[offset + 3]
                guard alpha > 0 else { continue }
                sampledCount += 1

                let maximum = max(r, g, b)
                let minimum = min(r, g, b)
                let delta = maximum - minimum
                // Keep the original 8-bit cutoffs exactly as used by scanStar.
                guard maximum >= 125, delta >= 70,
                      Double(delta) / Double(maximum) >= 0.5 else {
                    continue
                }

                var hue: Double
                if maximum == r {
                    hue = 60 * (Double(g - b) / Double(delta)).truncatingRemainder(dividingBy: 6)
                } else if maximum == g {
                    hue = 60 * (Double(b - r) / Double(delta) + 2)
                } else {
                    hue = 60 * (Double(r - g) / Double(delta) + 4)
                }
                if hue < 0 { hue += 360 }

                if (hue < 25 || hue >= 345), Double(r) > Double(g) * 1.12 {
                    counts[.red, default: 0] += 1
                } else if hue >= 38, hue <= 70,
                          Double(r) > Double(g) * 1.05,
                          Double(g) > Double(b) * 1.15 {
                    counts[.yellow, default: 0] += 1
                } else if hue >= 78, hue < 175,
                          Double(g) > Double(r) * 1.10,
                          Double(g) > Double(b) * 1.05 {
                    counts[.green, default: 0] += 1
                } else if hue >= 190, hue <= 260,
                          Double(b) > Double(r) * 1.10,
                          Double(b) > Double(g) * 1.05 {
                    counts[.blue, default: 0] += 1
                } else if hue >= 285, hue < 345,
                          Double(r) > Double(g) * 1.10,
                          Double(b) > Double(g) * 1.05 {
                    counts[.pink, default: 0] += 1
                }
            }
        }

        let selectedCount = selectedColors.reduce(0) { $0 + counts[$1, default: 0] }
        return PresetColorMatchResult(
            counts: counts,
            selectedPixelCount: selectedCount,
            requiredPixelCount: requiredCount,
            sampledPixelCount: sampledCount,
            matched: !selectedColors.isEmpty && selectedCount >= requiredCount
        )
    }

    /// Finds a known hue in a region. Unlike raw RGB matching, hue matching
    /// ignores much of the brightness change caused by a dark background,
    /// glow, and anti-aliasing. `targetHueDegrees` and `toleranceDegrees` use
    /// the standard 0...360 hue circle, with circular distance at red.
    ///
    /// The ratio threshold is capped by `minimumPixelCount * 4`, so selecting
    /// a larger rectangle does not keep raising the required icon pixel count.
    static func findHueMatches(
        in image: CGImage,
        region: CGRect,
        targetHueDegrees: Double,
        toleranceDegrees: Double = 28,
        minimumSaturation: Double = 0.28,
        minimumBrightness: Double = 0.08,
        minimumPixelCount: Int = 10,
        minimumMatchRatio: Double = 0.00005
    ) -> ColorMatchResult {
        guard let range = pixelRange(for: region, in: image),
              let pixels = rgbaPixels(from: image) else {
            return emptyResult
        }

        let targetHue = normalizedHue(targetHueDegrees)
        let hueThreshold = min(180, max(0, toleranceDegrees.isFinite ? toleranceDegrees : 28))
        let saturationThreshold = min(1, max(0, minimumSaturation.isFinite ? minimumSaturation : 0.28))
        let brightnessThreshold = min(1, max(0, minimumBrightness.isFinite ? minimumBrightness : 0.08))
        let absoluteMinimum = max(1, minimumPixelCount)
        let ratioMinimum = max(0, minimumMatchRatio.isFinite ? minimumMatchRatio : 0.00005)

        var sampleCount = 0
        var matchCount = 0
        for y in range.minY..<range.maxY {
            for x in range.minX..<range.maxX {
                let offset = (y * image.width + x) * 4
                let alpha = Double(pixels[offset + 3]) / 255
                guard alpha > 0 else { continue }

                let rgb = RGBColor(
                    red: Double(pixels[offset]) / 255,
                    green: Double(pixels[offset + 1]) / 255,
                    blue: Double(pixels[offset + 2]) / 255
                )
                sampleCount += 1
                let hsv = hsvColor(from: rgb)
                guard hsv.saturation >= saturationThreshold,
                      hsv.value >= brightnessThreshold else {
                    continue
                }
                if circularHueDistance(hsv.hue, targetHue) <= hueThreshold {
                    matchCount += 1
                }
            }
        }

        return result(
            matchingPixels: matchCount,
            sampledPixels: sampleCount,
            minimumPixelCount: absoluteMinimum,
            minimumMatchRatio: ratioMinimum
        )
    }

    /// Finds pixels whose color is close to `target` in a region. For chromatic
    /// colors, the perceptual distance weights hue more heavily than brightness
    /// so shadows and glows do not cause the same color to disappear. Neutral
    /// colors use saturation and brightness distance because hue is undefined.
    /// `tolerance` is a weighted HSV distance on an approximately 0...1.5 scale.
    static func findMatches(
        in image: CGImage,
        region: CGRect,
        target: RGBColor,
        tolerance: Double,
        minimumMatchRatio: Double,
        minimumPixelCount: Int = 8
    ) -> ColorMatchResult {
        guard let range = pixelRange(for: region, in: image),
              let pixels = rgbaPixels(from: image) else {
            return emptyResult
        }

        let threshold = max(0, tolerance.isFinite ? tolerance : 0)
        let targetHSV = hsvColor(from: target)
        var sampleCount = 0
        var matchCount = 0

        for y in range.minY..<range.maxY {
            for x in range.minX..<range.maxX {
                let offset = (y * image.width + x) * 4
                let alpha = Double(pixels[offset + 3]) / 255
                guard alpha > 0 else { continue }

                let pixel = RGBColor(
                    red: Double(pixels[offset]) / 255,
                    green: Double(pixels[offset + 1]) / 255,
                    blue: Double(pixels[offset + 2]) / 255
                )
                let pixelHSV = hsvColor(from: pixel)
                let distance = perceptualDistance(pixelHSV, targetHSV)

                sampleCount += 1
                if distance <= threshold {
                    matchCount += 1
                }
            }
        }

        return result(
            matchingPixels: matchCount,
            sampledPixels: sampleCount,
            minimumPixelCount: max(1, minimumPixelCount),
            minimumMatchRatio: max(0, minimumMatchRatio.isFinite ? minimumMatchRatio : 1)
        )
    }

    private struct PixelRange {
        let minX: Int
        let maxX: Int
        let minY: Int
        let maxY: Int
    }

    private struct HSVColor {
        let hue: Double
        let saturation: Double
        let value: Double
    }

    private static var emptyResult: ColorMatchResult {
        ColorMatchResult(matched: false, matchingPixelCount: 0, sampledPixelCount: 0, matchRatio: 0)
    }

    private static func pixelRange(for region: CGRect, in image: CGImage) -> PixelRange? {
        guard image.width > 0, image.height > 0 else { return nil }
        let normalizedRegion = region.standardized.intersection(
            CGRect(x: 0, y: 0, width: 1, height: 1)
        )
        guard normalizedRegion.width > 0, normalizedRegion.height > 0 else { return nil }

        let minX = max(0, min(image.width, Int((normalizedRegion.minX * CGFloat(image.width)).rounded(.down))))
        let maxX = max(minX, min(image.width, Int((normalizedRegion.maxX * CGFloat(image.width)).rounded(.up))))
        // The bitmap context stores rows from the lower edge upward. Convert
        // the picker/Vision top-left rectangle to that pixel-buffer origin.
        let minY = max(0, min(image.height, Int(((1 - normalizedRegion.maxY) * CGFloat(image.height)).rounded(.down))))
        let maxY = max(minY, min(image.height, Int(((1 - normalizedRegion.minY) * CGFloat(image.height)).rounded(.up))))
        guard maxX > minX, maxY > minY else { return nil }
        return PixelRange(minX: minX, maxX: maxX, minY: minY, maxY: maxY)
    }

    private static func result(
        matchingPixels: Int,
        sampledPixels: Int,
        minimumPixelCount: Int,
        minimumMatchRatio: Double
    ) -> ColorMatchResult {
        let ratio = sampledPixels == 0 ? 0 : Double(matchingPixels) / Double(sampledPixels)
        // Keep a small ratio floor to suppress isolated noise, but cap its
        // contribution so larger selected regions don't demand thousands of
        // matching pixels for one small star or gender glyph.
        let ratioCount = Int(ceil(Double(sampledPixels) * min(1, minimumMatchRatio)))
        let ratioCap = minimumPixelCount > Int.max / 4
            ? Int.max
            : max(minimumPixelCount, minimumPixelCount * 4)
        let requiredCount = max(minimumPixelCount, min(ratioCount, ratioCap))
        return ColorMatchResult(
            matched: matchingPixels >= requiredCount,
            matchingPixelCount: matchingPixels,
            sampledPixelCount: sampledPixels,
            matchRatio: ratio
        )
    }

    private static func hsvColor(from color: RGBColor) -> HSVColor {
        let maximum = max(color.red, color.green, color.blue)
        let minimum = min(color.red, color.green, color.blue)
        let delta = maximum - minimum
        let saturation = maximum == 0 ? 0 : delta / maximum
        var hue = 0.0

        if delta > 0 {
            if maximum == color.red {
                hue = 60 * ((color.green - color.blue) / delta).truncatingRemainder(dividingBy: 6)
            } else if maximum == color.green {
                hue = 60 * (((color.blue - color.red) / delta) + 2)
            } else {
                hue = 60 * (((color.red - color.green) / delta) + 4)
            }
        }
        if hue < 0 { hue += 360 }
        return HSVColor(hue: hue, saturation: saturation, value: maximum)
    }

    private static func normalizedHue(_ hue: Double) -> Double {
        let remainder = hue.truncatingRemainder(dividingBy: 360)
        return remainder < 0 ? remainder + 360 : remainder
    }

    private static func circularHueDistance(_ lhs: Double, _ rhs: Double) -> Double {
        let difference = abs(normalizedHue(lhs) - normalizedHue(rhs))
        return min(difference, 360 - difference)
    }

    private static func perceptualDistance(_ pixel: HSVColor, _ target: HSVColor) -> Double {
        if target.saturation >= 0.14 {
            let hueDifference = circularHueDistance(pixel.hue, target.hue)
            let hueDistance = min(1, hueDifference / 180) * 1.30
            let saturationDistance = abs(pixel.saturation - target.saturation) * 0.50
            let brightnessDistance = abs(pixel.value - target.value) * 0.30
            return sqrt(
                hueDistance * hueDistance +
                saturationDistance * saturationDistance +
                brightnessDistance * brightnessDistance
            )
        }

        // Hue is unstable for gray, black, and white. Compare chroma and value
        // directly for these neutral targets instead.
        let saturationDistance = abs(pixel.saturation - target.saturation) * 0.60
        let brightnessDistance = abs(pixel.value - target.value) * 0.90
        return sqrt(
            saturationDistance * saturationDistance +
            brightnessDistance * brightnessDistance
        )
    }

    private static func rgbaPixels(from image: CGImage) -> [UInt8]? {
        guard image.width > 0, image.height > 0,
              image.width <= Int.max / 4,
              image.height <= Int.max / (image.width * 4),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }

        let bytesPerRow = image.width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * image.height)
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue |
            CGImageAlphaInfo.premultipliedLast.rawValue

        let didDraw = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let baseAddress = buffer.baseAddress,
                  let context = CGContext(
                    data: baseAddress,
                    width: image.width,
                    height: image.height,
                    bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow,
                    space: colorSpace,
                    bitmapInfo: bitmapInfo
                  ) else {
                return false
            }

            let fullRect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
            context.interpolationQuality = .none
            context.setBlendMode(.copy)
            context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
            context.fill(fullRect)
            context.setBlendMode(.normal)

            // Make the bitmap context top-left based so row `y` corresponds
            // to the same normalized coordinate used by the preview picker.
            context.translateBy(x: 0, y: CGFloat(image.height))
            context.scaleBy(x: 1, y: -1)
            context.draw(image, in: fullRect)
            return true
        }

        return didDraw ? pixels : nil
    }
}
