import AVFoundation
import Photos
import UIKit

enum LensKind: String, CaseIterable, Identifiable {
    case ultraWide
    case wide
    case telephoto

    var id: String { rawValue }

    var label: String {
        switch self {
        case .ultraWide: return "0.5×"
        case .wide: return "1×"
        case .telephoto: return "长焦"
        }
    }

    var deviceType: AVCaptureDevice.DeviceType {
        switch self {
        case .ultraWide: return .builtInUltraWideCamera
        case .wide: return .builtInWideAngleCamera
        case .telephoto: return .builtInTelephotoCamera
        }
    }
}

final class CameraModel: NSObject, ObservableObject {
    let session = AVCaptureSession()

    @Published var permissionDenied = false
    @Published var availableLenses: [LensKind] = [.wide]
    @Published var currentLens: LensKind = .wide
    @Published var lastPhoto: UIImage?
    @Published var statusMessage: String?
    @Published var isCapturing = false

    private let photoOutput = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "com.qingqing.qingkam.camera")
    private var device: AVCaptureDevice?
    private var configured = false

    private var pendingMode: FrameMode = .xpan
    private var pendingFilter: FilmFilter = .original
    private var pendingFrameStyle: FrameStyle = .black
    private var pendingDateStamp = true
    private var pendingGrain: Double = 0.3
    private var pendingContrast: Double = 0

    func configureAndStart() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            start()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.start()
                    } else {
                        self?.permissionDenied = true
                    }
                }
            }
        default:
            permissionDenied = true
        }
    }

    private func start() {
        queue.async { [weak self] in
            guard let self else { return }
            if !self.configured {
                self.configureSession()
                self.configured = true
            }
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    private func discoverLenses() -> [LensKind] {
        let discovery = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.builtInUltraWideCamera, .builtInWideAngleCamera, .builtInTelephotoCamera],
            mediaType: .video,
            position: .back
        )
        let types = Set(discovery.devices.map { $0.deviceType })
        let lenses = LensKind.allCases.filter { types.contains($0.deviceType) }
        return lenses.isEmpty ? [.wide] : lenses
    }

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .photo

        let lenses = discoverLenses()
        DispatchQueue.main.async { [weak self] in
            self?.availableLenses = lenses
        }

        if let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(for: .video),
           let input = try? AVCaptureDeviceInput(device: camera),
           session.canAddInput(input) {
            session.addInput(input)
            device = camera
        }

        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
            photoOutput.maxPhotoQualityPrioritization = .quality
        }

        session.commitConfiguration()
    }

    func switchLens(to lens: LensKind) {
        guard lens != currentLens else { return }
        queue.async { [weak self] in
            guard let self,
                  let camera = AVCaptureDevice.default(lens.deviceType, for: .video, position: .back),
                  let newInput = try? AVCaptureDeviceInput(device: camera) else { return }

            self.session.beginConfiguration()
            for input in self.session.inputs {
                self.session.removeInput(input)
            }
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.device = camera
                DispatchQueue.main.async { self.currentLens = lens }
            }
            self.session.commitConfiguration()
        }
    }

    func setExposureBias(_ value: Float) {
        queue.async { [weak self] in
            guard let device = self?.device else { return }
            do {
                try device.lockForConfiguration()
                let clamped = min(max(value, device.minExposureTargetBias), device.maxExposureTargetBias)
                device.setExposureTargetBias(clamped, completionHandler: nil)
                device.unlockForConfiguration()
            } catch {
                // Exposure bias is a nicety; ignore failures.
            }
        }
    }

    func capture(mode: FrameMode, filter: FilmFilter, frameStyle: FrameStyle, dateStamp: Bool, grain: Double, contrast: Double) {
        guard !isCapturing else { return }
        isCapturing = true
        pendingMode = mode
        pendingFilter = filter
        pendingFrameStyle = frameStyle
        pendingDateStamp = dateStamp
        pendingGrain = grain
        pendingContrast = contrast

        queue.async { [weak self] in
            guard let self else { return }
            let settings = AVCapturePhotoSettings()
            if let device = self.device, device.hasFlash {
                settings.flashMode = .off
            }
            settings.photoQualityPrioritization = .quality
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    private func saveToLibrary(_ image: UIImage) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async {
                    self?.statusMessage = "没给相册权限，照片没保存"
                }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: image)
            } completionHandler: { success, _ in
                DispatchQueue.main.async {
                    self?.statusMessage = success ? "已保存到相册" : "保存失败，再试一次"
                }
            }
        }
    }
}

extension CameraModel: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput,
                     didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        defer {
            DispatchQueue.main.async { [weak self] in self?.isCapturing = false }
        }
        guard error == nil,
              let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            DispatchQueue.main.async { [weak self] in
                self?.statusMessage = "拍摄失败，再试一次"
            }
            return
        }

        let processed = PhotoProcessor.process(image,
                                               mode: pendingMode,
                                               filter: pendingFilter,
                                               frameStyle: pendingFrameStyle,
                                               dateStamp: pendingDateStamp,
                                               grain: pendingGrain,
                                               contrast: pendingContrast)
        DispatchQueue.main.async { [weak self] in
            self?.lastPhoto = processed
        }
        saveToLibrary(processed)
    }
}
