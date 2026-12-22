import AVFoundation
import Testing
import UIKit
@testable import MealVisual

@MainActor
struct CameraManagerTests {
    @Test func initialFlashAndSessionState() {
        let manager = CameraManager()
        #expect(manager.isFlashOn == false)
        #expect(manager.isSessionRunning == false)
    }

    @Test func toggleFlashUpdatesFlag() {
        let manager = CameraManager()
        #expect(manager.isFlashOn == false)

        manager.toggleFlash()
        #expect(manager.isFlashOn == true)

        manager.toggleFlash()
        #expect(manager.isFlashOn == false)
    }

    @Test func capturePhotoThrowsWhenCameraUnavailable() async {
        let manager = CameraManager()
        guard !manager.isCameraAvailable else {
            // Physical devices with a rear camera won't hit .cameraUnavailable.
            return
        }

        #expect(manager.shouldUseLiveViewfinder == false)

        await #expect(throws: CameraManagerError.self) {
            _ = try await manager.capturePhoto()
        }
    }

    @Test func errorDescriptionsArePresent() {
        #expect(CameraManagerError.cameraUnavailable.errorDescription?.isEmpty == false)
        #expect(CameraManagerError.permissionDenied.errorDescription?.isEmpty == false)
        #expect(CameraManagerError.captureFailed("timeout").errorDescription?.contains("timeout") == true)
    }
}
