import CoreImage
import UIKit

/// Shooting frame. Ratios are width / height for a landscape image;
/// 4:3 and 16:9 follow the photo orientation, XPAN is always a wide strip.
enum FrameMode: String, CaseIterable, Identifiable {
    case xpan
    case medium
    case wide

    var id: String { rawValue }

    var title: String {
        switch self {
        case .xpan: return "XPAN 65:24"
        case .medium: return "中画幅 4:3"
        case .wide: return "16:9"
        }
    }

    var shortTitle: String {
        switch self {
        case .xpan: return "65:24"
        case .medium: return "4:3"
        case .wide: return "16:9"
        }
    }

    /// Width / height of the frame as shown in the portrait preview.
    var previewRatio: CGFloat {
        switch self {
        case .xpan: return 65.0 / 24.0
        case .medium: return 3.0 / 4.0
        case .wide: return 9.0 / 16.0
        }
    }

    func cropRatio(for imageSize: CGSize) -> CGFloat {
        let landscape = imageSize.width >= imageSize.height
        switch self {
        case .xpan:
            return 65.0 / 24.0
        case .medium:
            return landscape ? 4.0 / 3.0 : 3.0 / 4.0
        case .wide:
            return landscape ? 16.0 / 9.0 : 9.0 / 16.0
        }
    }
}

/// Built-in film looks, applied to the captured photo with Core Image.
/// The live preview only approximates them with SwiftUI modifiers.
enum FilmFilter: String, CaseIterable, Identifiable {
    case original
    case hsNatural
    case portra
    case mono
    case golden
    case tealOrange
    case fxN
    case classicNegative
    case ccd
    case japanese
    case cream
    case seaSalt
    case amber
    case night
    case vintage

    var id: String { rawValue }

    var title: String {
        switch self {
        case .original: return "原色"
        case .hsNatural: return "哈苏自然"
        case .portra: return "胶片"
        case .mono: return "黑白"
        case .golden: return "黄金时刻"
        case .tealOrange: return "青橙电影"
        case .fxN: return "FX-N 暖阳"
        case .classicNegative: return "经典负片"
        case .ccd: return "CCD"
        case .japanese: return "日杂"
        case .cream: return "奶油"
        case .seaSalt: return "海盐"
        case .amber: return "琥珀"
        case .night: return "夜色800T"
        case .vintage: return "复古"
        }
    }

    // Preview approximation values.
    var previewSaturation: Double {
        switch self {
        case .original: return 1.0
        case .hsNatural: return 1.08
        case .portra: return 0.92
        case .mono: return 0.0
        case .golden: return 1.18
        case .tealOrange: return 1.22
        case .fxN: return 1.12
        case .classicNegative: return 0.88
        case .ccd: return 1.15
        case .japanese: return 0.85
        case .cream: return 0.9
        case .seaSalt: return 1.05
        case .amber: return 1.1
        case .night: return 1.08
        case .vintage: return 0.82
        }
    }

    var previewContrast: Double {
        switch self {
        case .original: return 1.0
        case .hsNatural: return 1.04
        case .portra: return 0.96
        case .mono: return 1.08
        case .golden: return 1.06
        case .tealOrange: return 1.12
        case .fxN: return 1.05
        case .classicNegative: return 1.1
        case .ccd: return 1.08
        case .japanese: return 0.92
        case .cream: return 0.94
        case .seaSalt: return 1.0
        case .amber: return 1.04
        case .night: return 1.1
        case .vintage: return 0.98
        }
    }

    var previewBrightness: Double {
        switch self {
        case .portra: return 0.02
        case .golden: return 0.03
        case .japanese: return 0.05
        case .cream: return 0.04
        case .night: return -0.02
        default: return 0.0
        }
    }
}

enum FrameStyle: String, CaseIterable, Identifiable {
    case none, black, sprocket
    var id: String { rawValue }
    var title: String {
        switch self {
        case .none: return "无框"
        case .black: return "黑边"
        case .sprocket: return "齿孔"
        }
    }
    var next: FrameStyle {
        switch self {
        case .none: return .black
        case .black: return .sprocket
        case .sprocket: return .none
        }
    }
}

enum PhotoProcessor {
    private static let ciContext = CIContext()

    static func process(_ image: UIImage,
                          mode: FrameMode,
                          filter: FilmFilter,
                          frameStyle: FrameStyle,
                          dateStamp: Bool,
                          grain: Double,
                          contrast: Double) -> UIImage {
        var result = normalized(image)
        result = centerCrop(result, ratio: mode.cropRatio(for: result.size))
        result = apply(filter, to: result)
        result = adjust(result, grain: grain, contrast: contrast)
        if dateStamp {
            result = addDateStamp(to: result)
        }
        switch frameStyle {
        case .none:
            break
        case .black:
            result = addBorder(to: result, caption: "\(mode.title) · 青Kam · \(filter.title)")
        case .sprocket:
            result = addSprocketBorder(to: result, caption: "\(mode.title) · 青Kam · \(filter.title)")
        }
        return result
    }

    /// User grain / contrast fine-tune on top of the film look.
    private static func adjust(_ image: UIImage, grain: Double, contrast: Double) -> UIImage {
        if grain <= 0.01 && abs(contrast) < 0.01 { return image }
        guard let cgImage = image.cgImage else { return image }
        var ciImage = CIImage(cgImage: cgImage)
        if abs(contrast) >= 0.01 {
            ciImage = ciImage.applyingFilter("CIColorControls", parameters: [
                "inputSaturation": 1.0, "inputContrast": 1.0 + contrast, "inputBrightness": 0.0
            ])
        }
        if grain > 0.01 {
            addGrain(to: &ciImage, amount: grain * 0.12)
        }
        guard let output = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return image }
        return UIImage(cgImage: output, scale: 1, orientation: .up)
    }

    /// Orange date stamp in the bottom-right corner, like a film compact.
    private static func addDateStamp(to image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(at: .zero)
            let formatter = DateFormatter()
            formatter.dateFormat = "'\''yy MM dd"
            let text = formatter.string(from: Date()) as NSString
            let fontSize = max(28, image.size.width * 0.032)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .bold),
                .foregroundColor: UIColor(red: 1.0, green: 0.55, blue: 0.15, alpha: 0.95)
            ]
            let textSize = text.size(withAttributes: attributes)
            let margin = image.size.width * 0.03
            text.draw(at: CGPoint(x: image.size.width - textSize.width - margin,
                                  y: image.size.height - textSize.height - margin),
                      withAttributes: attributes)
        }
    }

    /// 35mm film border with sprocket holes top and bottom.
    private static func addSprocketBorder(to image: UIImage, caption: String) -> UIImage {
        let strip = image.size.width * 0.075
        let canvasSize = CGSize(width: image.size.width,
                                height: image.size.height + strip * 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: format)
        return renderer.image { context in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: canvasSize))
            image.draw(at: CGPoint(x: 0, y: strip))

            let holeW = image.size.width * 0.045
            let holeH = strip * 0.52
            let gap = image.size.width * 0.028
            UIColor(white: 0.92, alpha: 1).setFill()
            var x = gap
            while x + holeW < canvasSize.width - gap / 2 {
                for y in [(strip - holeH) / 2, strip + image.size.height + (strip - holeH) / 2] {
                    let rect = CGRect(x: x, y: y, width: holeW, height: holeH)
                    UIBezierPath(roundedRect: rect, cornerRadius: holeH * 0.28).fill()
                }
                x += holeW + gap
            }

            let text = caption as NSString
            let fontSize = max(22, image.size.width * 0.024)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fontSize, weight: .medium),
                .foregroundColor: UIColor(red: 1.0, green: 0.62, blue: 0.2, alpha: 0.9)
            ]
            let textSize = text.size(withAttributes: attributes)
            if textSize.height < strip * 0.9 {
                text.draw(at: CGPoint(x: (canvasSize.width - textSize.width) / 2,
                                      y: strip + image.size.height + (strip - textSize.height) / 2),
                          withAttributes: attributes)
            }
        }
    }

    /// Redraw so orientation is baked into the pixels (.up).
    private static func normalized(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    private static func centerCrop(_ image: UIImage, ratio: CGFloat) -> UIImage {
        guard let cgImage = image.cgImage else { return image }
        let width = CGFloat(cgImage.width)
        let height = CGFloat(cgImage.height)
        let current = width / height
        var cropRect: CGRect
        if current > ratio {
            let newWidth = height * ratio
            cropRect = CGRect(x: (width - newWidth) / 2, y: 0, width: newWidth, height: height)
        } else {
            let newHeight = width / ratio
            cropRect = CGRect(x: 0, y: (height - newHeight) / 2, width: width, height: newHeight)
        }
        guard let cropped = cgImage.cropping(to: cropRect.integral) else { return image }
        return UIImage(cgImage: cropped, scale: 1, orientation: .up)
    }

    private static func apply(_ filter: FilmFilter, to image: UIImage) -> UIImage {
        if filter == .original { return image }
        guard let cgImage = image.cgImage else { return image }
        var ciImage = CIImage(cgImage: cgImage)

        func run(_ name: String, _ params: [String: Any]) {
            guard let f = CIFilter(name: name) else { return }
            f.setValue(ciImage, forKey: kCIInputImageKey)
            for (key, value) in params { f.setValue(value, forKey: key) }
            if let output = f.outputImage { ciImage = output }
        }

        switch filter {
        case .original:
            break
        case .hsNatural:
            run("CIVibrance", ["inputAmount": 0.18])
            run("CIColorControls", ["inputSaturation": 1.06, "inputContrast": 1.04, "inputBrightness": 0.0])
        case .portra:
            run("CISepiaTone", ["inputIntensity": 0.16])
            run("CIColorControls", ["inputSaturation": 0.92, "inputContrast": 0.95, "inputBrightness": 0.02])
            run("CIVibrance", ["inputAmount": -0.08])
        case .mono:
            run("CIPhotoEffectMono", [:])
            run("CIColorControls", ["inputSaturation": 0.0, "inputContrast": 1.08, "inputBrightness": 0.0])
        case .golden:
            run("CISepiaTone", ["inputIntensity": 0.32])
            run("CIColorControls", ["inputSaturation": 1.16, "inputContrast": 1.05, "inputBrightness": 0.03])
        case .tealOrange:
            run("CIHueAdjust", ["inputAngle": -0.06])
            run("CIColorControls", ["inputSaturation": 1.22, "inputContrast": 1.12, "inputBrightness": 0.0])
            run("CIVibrance", ["inputAmount": 0.12])
        case .fxN:
            run("CITemperatureAndTint", ["inputNeutral": CIVector(x: 5800, y: 0), "inputTargetNeutral": CIVector(x: 6500, y: 0)])
            run("CIColorControls", ["inputSaturation": 1.12, "inputContrast": 1.05, "inputBrightness": 0.01])
            run("CIVibrance", ["inputAmount": 0.1])
        case .classicNegative:
            run("CISepiaTone", ["inputIntensity": 0.12])
            run("CIColorControls", ["inputSaturation": 0.88, "inputContrast": 1.1, "inputBrightness": -0.01])
            addGrain(to: &ciImage, amount: 0.05)
        case .ccd:
            run("CIColorControls", ["inputSaturation": 1.15, "inputContrast": 1.08, "inputBrightness": 0.03])
            run("CISharpenLuminance", ["inputSharpness": 0.6])
            addGrain(to: &ciImage, amount: 0.03)
        case .japanese:
            run("CIColorControls", ["inputSaturation": 0.85, "inputContrast": 0.92, "inputBrightness": 0.05])
            run("CIVibrance", ["inputAmount": -0.05])
        case .cream:
            run("CISepiaTone", ["inputIntensity": 0.1])
            run("CIColorControls", ["inputSaturation": 0.9, "inputContrast": 0.94, "inputBrightness": 0.04])
        case .seaSalt:
            run("CITemperatureAndTint", ["inputNeutral": CIVector(x: 6500, y: 0), "inputTargetNeutral": CIVector(x: 5800, y: 0)])
            run("CIColorControls", ["inputSaturation": 1.05, "inputContrast": 1.0, "inputBrightness": 0.02])
        case .amber:
            run("CISepiaTone", ["inputIntensity": 0.28])
            run("CIColorControls", ["inputSaturation": 1.1, "inputContrast": 1.04, "inputBrightness": 0.0])
            addGrain(to: &ciImage, amount: 0.04)
        case .night:
            run("CITemperatureAndTint", ["inputNeutral": CIVector(x: 6500, y: 0), "inputTargetNeutral": CIVector(x: 5200, y: 0)])
            run("CIColorControls", ["inputSaturation": 1.08, "inputContrast": 1.1, "inputBrightness": -0.02])
            addGrain(to: &ciImage, amount: 0.06)
        case .vintage:
            run("CIPhotoEffectTransfer", [:])
            run("CIColorControls", ["inputSaturation": 0.82, "inputContrast": 0.98, "inputBrightness": 0.02])
            addGrain(to: &ciImage, amount: 0.05)
        }

        guard let output = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return image }
        return UIImage(cgImage: output, scale: 1, orientation: .up)
    }

    /// Blend monochrome noise over the image for a film grain feel.
    private static func addGrain(to ciImage: inout CIImage, amount: Double) {
        guard let noise = CIFilter(name: "CIRandomGenerator")?.outputImage?
            .cropped(to: ciImage.extent) else { return }
        let mono = noise.applyingFilter("CIColorControls", parameters: [
            "inputSaturation": 0.0, "inputContrast": 1.0, "inputBrightness": 0.0
        ])
        let faded = mono.applyingFilter("CIColorMatrix", parameters: [
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: amount)
        ])
        ciImage = faded.composited(over: ciImage)
    }

    /// Black film-style border with a caption strip at the bottom.
    private static func addBorder(to image: UIImage, caption: String) -> UIImage {
        let side = image.size.width * 0.035
        let top = side
        let bottom = image.size.width * 0.11
        let canvasSize = CGSize(width: image.size.width + side * 2,
                                height: image.size.height + top + bottom)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: format)
        return renderer.image { context in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: canvasSize))
            image.draw(at: CGPoint(x: side, y: top))

            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy.MM.dd"
            let text = "\(caption)  \(formatter.string(from: Date()))" as NSString
            let fontSize = max(24, image.size.width * 0.028)
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: fontSize, weight: .medium),
                .foregroundColor: UIColor(white: 0.92, alpha: 1)
            ]
            let textSize = text.size(withAttributes: attributes)
            let textRect = CGRect(x: (canvasSize.width - textSize.width) / 2,
                                  y: top + image.size.height + (bottom - textSize.height) / 2,
                                  width: textSize.width,
                                  height: textSize.height)
            text.draw(in: textRect, withAttributes: attributes)
        }
    }
}
