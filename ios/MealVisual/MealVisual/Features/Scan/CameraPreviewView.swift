@preconcurrency import AVFoundation
import Observation
import SwiftUI
import UIKit

enum CameraManagerError: LocalizedError {
    case cameraUnavailable
    case permissionDenied
    case captureFailed(String)

    var errorDescription: String? {
        switch self {
        case .cameraUnavailable:
            return "No rear camera is available on this device."
        case .permissionDenied:
            return "Camera access is denied. Enable it in Settings or upload from Camera Roll."
        case .captureFailed(let reason):
            return "Could not capture photo: \(reason)"
        }
    }
}

/// Manages `AVCaptureSession`, torch/flash state, and still photo capture for `ScanEmptyView`.
@Observable
final class CameraManager {
    private(set) var authorizationStatus: AVAuthorizationStatus
    private(set) var isSessionRunning = false
    private(set) var isCameraAvailable: Bool
    private(set) var hasTorch = false
    var isFlashOn = false
    var errorMessage: String?

    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "com.menulens.camera.session")
    private let photoOutput = AVCapturePhotoOutput()
    private var videoDevice: AVCaptureDevice?
    private var isConfigured = false
    private var activePhotoDelegate: PhotoCaptureDelegate?

    init() {
        self.authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
        self.isCameraAvailable = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        ) != nil
    }

    var shouldUseLiveViewfinder: Bool {
        isCameraAvailable && (authorizationStatus == .authorized || authorizationStatus == .notDetermined)
    }

    func prepareCamera() async {
        authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
        isCameraAvailable = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        ) != nil

        guard isCameraAvailable else { return }

        if authorizationStatus == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            authorizationStatus = granted ? .authorized : .denied
        }

        guard authorizationStatus == .authorized else { return }
        configureAndStartSession()
    }

    func stopSession() {
        let captureSession = session
        sessionQueue.async { [weak self] in
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
            Task { @MainActor [weak self] in
                self?.isSessionRunning = false
                self?.setTorch(enabled: false)
            }
        }
    }

    func toggleFlash() {
        isFlashOn.toggle()
        setTorch(enabled: isFlashOn)
    }

    func capturePhoto() async throws -> UIImage {
        guard isCameraAvailable else {
            throw CameraManagerError.cameraUnavailable
        }
        guard authorizationStatus == .authorized else {
            throw CameraManagerError.permissionDenied
        }

        return try await withCheckedThrowingContinuation { continuation in
            let settings = AVCapturePhotoSettings()
            if photoOutput.supportedFlashModes.contains(.on),
               photoOutput.supportedFlashModes.contains(.off) {
                settings.flashMode = isFlashOn ? .on : .off
            }

            let delegate = PhotoCaptureDelegate { [weak self] result in
                Task { @MainActor [weak self] in
                    self?.activePhotoDelegate = nil
                }
                continuation.resume(with: result)
            }
            activePhotoDelegate = delegate

            let output = photoOutput
            sessionQueue.async {
                output.capturePhoto(with: settings, delegate: delegate)
            }
        }
    }

    // MARK: - Private Session Setup

    private func configureAndStartSession() {
        let captureSession = session
        let output = photoOutput
        let alreadyConfigured = isConfigured

        sessionQueue.async { [weak self] in
            guard let self else { return }

            if !alreadyConfigured {
                captureSession.beginConfiguration()
                captureSession.sessionPreset = .photo

                guard let device = AVCaptureDevice.default(
                    .builtInWideAngleCamera,
                    for: .video,
                    position: .back
                ) else {
                    captureSession.commitConfiguration()
                    Task { @MainActor [weak self] in
                        self?.isCameraAvailable = false
                    }
                    return
                }

                do {
                    let input = try AVCaptureDeviceInput(device: device)
                    if captureSession.canAddInput(input) {
                        captureSession.addInput(input)
                    }
                    if captureSession.canAddOutput(output) {
                        captureSession.addOutput(output)
                    }
                    captureSession.commitConfiguration()

                    let torchAvailable = device.hasTorch
                    Task { @MainActor [weak self] in
                        self?.videoDevice = device
                        self?.hasTorch = torchAvailable
                        self?.isConfigured = true
                    }
                } catch {
                    captureSession.commitConfiguration()
                    Task { @MainActor [weak self] in
                        self?.errorMessage = error.localizedDescription
                    }
                    return
                }
            }

            if !captureSession.isRunning {
                captureSession.startRunning()
            }

            let running = captureSession.isRunning
            Task { @MainActor [weak self] in
                self?.isSessionRunning = running
            }
        }
    }

    private func setTorch(enabled: Bool) {
        guard let device = videoDevice, device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            device.torchMode = enabled ? .on : .off
            device.unlockForConfiguration()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - AVCapturePhotoCaptureDelegate

private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: @Sendable (Result<UIImage, Error>) -> Void

    init(completion: @escaping @Sendable (Result<UIImage, Error>) -> Void) {
        self.completion = completion
    }

    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            completion(.failure(CameraManagerError.captureFailed(error.localizedDescription)))
            return
        }

        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            completion(.failure(CameraManagerError.captureFailed("Invalid image data")))
            return
        }

        completion(.success(image))
    }
}

// MARK: - SwiftUI Camera Preview

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.videoGravity = .resizeAspectFill
        view.previewLayer.session = session
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
    }
}

final class PreviewUIView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        // swiftlint:disable:next force_cast
        layer as! AVCaptureVideoPreviewLayer
    }
}
