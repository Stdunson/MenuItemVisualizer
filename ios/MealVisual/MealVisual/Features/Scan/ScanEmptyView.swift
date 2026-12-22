import AVFoundation
import PhotosUI
import SwiftUI
import UIKit

/// Pre-scan screen supporting both a live `AVFoundation` viewfinder and a button-only
/// fallback, plus `PhotosPicker` import and on-device `OCRService` extraction.
struct ScanEmptyView: View {
    var activeWarningSummary: String
    var targetLanguageCode: String
    var onEditProfile: (() -> Void)?
    var onScanCompleted: ((OCRScanResult) -> Void)?

    @State private var cameraManager = CameraManager()
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var useButtonFallback = false
    @State private var isProcessingOCR = false
    @State private var errorMessage: String?
    @State private var latestOCRResult: OCRScanResult?
    @State private var showPermissionAlert = false

    init(
        activeWarningSummary: String = "Shellfish, Milk / Dairy",
        targetLanguageCode: String = "EN",
        onEditProfile: (() -> Void)? = nil,
        onScanCompleted: ((OCRScanResult) -> Void)? = nil
    ) {
        self.activeWarningSummary = activeWarningSummary
        self.targetLanguageCode = targetLanguageCode
        self.onEditProfile = onEditProfile
        self.onScanCompleted = onScanCompleted
    }

    private var showingButtonFallback: Bool {
        useButtonFallback || !cameraManager.shouldUseLiveViewfinder
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    headerBar
                    dietSummaryBanner

                    if showingButtonFallback {
                        buttonOnlyFallbackCard
                    } else {
                        liveViewfinderCard
                        beforeYouScanCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.canvas.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .overlay {
                if isProcessingOCR {
                    ocrProcessingOverlay
                }
            }
            .task {
                await cameraManager.prepareCamera()
                if !cameraManager.shouldUseLiveViewfinder {
                    useButtonFallback = true
                }
            }
            .onDisappear {
                cameraManager.stopSession()
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await processPickedPhoto(newItem)
                }
            }
            .alert("Scan Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
            .alert("Camera Access Needed", isPresented: $showPermissionAlert) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Use Camera Roll", role: .cancel) {}
            } message: {
                Text("Allow camera access in Settings to scan menus live, or upload a photo from your Camera Roll.")
            }
            .sheet(item: Binding(
                get: { latestOCRResult.map(OCRPreviewPayload.init(result:)) },
                set: { if $0 == nil { latestOCRResult = nil } }
            )) { payload in
                OCRPreviewSheet(result: payload.result)
            }
        }
    }

    // MARK: - Header & Diet Banner

    private var headerBar: some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "fork.knife")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.primaryAccent)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("MenuLens")
                        .font(Typography.titleSmall)
                        .foregroundStyle(Theme.nonProfilePossibleText)

                    Text("See Your Menu Before You Order")
                        .font(Typography.caption)
                        .foregroundStyle(Theme.neutralInfoText)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                if cameraManager.isCameraAvailable && cameraManager.authorizationStatus == .authorized {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            useButtonFallback.toggle()
                        }
                    } label: {
                        Image(systemName: showingButtonFallback ? "camera.viewfinder" : "rectangle.stack")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.nonProfilePossibleText)
                            .frame(minWidth: 44, minHeight: 44)
                            .background(Theme.surfaceContainerHigh, in: Circle())
                            .overlay(
                                Circle()
                                    .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                            )
                    }
                    .accessibilityLabel(showingButtonFallback ? "Switch to live camera" : "Switch to button-only mode")
                }

                Label("Auto → \(targetLanguageCode.uppercased())", systemImage: "character.book.closed")
                    .font(Typography.monoCode)
                    .foregroundStyle(Theme.nonProfilePossibleText)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background(Theme.surfaceContainerHigh, in: Capsule())
                    .overlay(
                        Capsule()
                            .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                    )
            }
        }
    }

    private var dietSummaryBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(red: 0.482, green: 0.816, blue: 1.0)) // #7BD0FF
                .accessibilityHidden(true)

            Text("Flagging: \(activeWarningSummary)")
                .font(Typography.subheadline.weight(.medium))
                .foregroundStyle(Theme.nonProfilePossibleText)
                .lineLimit(2)

            Spacer(minLength: 8)

            Button {
                onEditProfile?()
            } label: {
                Text("Edit")
                    .font(Typography.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.primaryAccent)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Edit allergen and dietary profile")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
        )
    }

    // MARK: - Live Viewfinder Card

    private var liveViewfinderCard: some View {
        VStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(red: 0.0, green: 0.055, blue: 0.137)) // #000E23

                if cameraManager.isSessionRunning {
                    CameraPreviewView(session: cameraManager.session)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                // Subtle dark scrim so reticle & controls remain legible over bright menus
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.black.opacity(cameraManager.isSessionRunning ? 0.22 : 0.0))
                    .accessibilityHidden(true)

                VStack {
                    HStack(alignment: .top) {
                        HStack(spacing: 6) {
                            Image(systemName: "viewfinder")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.primaryAccent)
                            Text(cameraManager.isSessionRunning ? "Camera Ready" : "Camera Starting")
                                .font(Typography.caption)
                                .foregroundStyle(Theme.nonProfilePossibleText)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Theme.surfaceContainerHigh.opacity(0.9), in: Capsule())

                        Spacer()

                        VStack(spacing: 10) {
                            Button {
                                cameraManager.toggleFlash()
                            } label: {
                                Image(systemName: cameraManager.isFlashOn ? "bolt.fill" : "bolt")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(
                                        cameraManager.isFlashOn
                                            ? Color(red: 0.0, green: 0.22, blue: 0.153)
                                            : Theme.nonProfilePossibleText
                                    )
                                    .frame(width: 44, height: 44)
                                    .background(
                                        cameraManager.isFlashOn
                                            ? Theme.primaryAccent
                                            : Theme.surfaceContainerHigh.opacity(0.9),
                                        in: Circle()
                                    )
                                    .overlay(
                                        Circle()
                                            .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                                    )
                            }
                            .accessibilityLabel(cameraManager.isFlashOn ? "Turn flash off" : "Turn flash on")

                            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                                Image(systemName: "photo.on.rectangle")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Theme.nonProfilePossibleText)
                                    .frame(width: 44, height: 44)
                                    .background(Theme.surfaceContainerHigh.opacity(0.9), in: Circle())
                                    .overlay(
                                        Circle()
                                            .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                                    )
                            }
                            .accessibilityLabel("Choose menu photo from library")
                        }
                    }
                    .padding(12)

                    Spacer()

                    // Alignment reticle
                    VStack(spacing: 8) {
                        Image(systemName: "doc.text.viewfinder")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(Theme.primaryAccent)

                        Text("Align menu text here")
                            .font(Typography.caption)
                            .foregroundStyle(Theme.nonProfilePossibleText)
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 24)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(
                                Color(red: 0.431, green: 0.906, blue: 0.718), // #6EE7B7
                                style: StrokeStyle(lineWidth: 2, dash: [8, 6])
                            )
                    )
                    .accessibilityHidden(true)

                    Spacer()

                    Text("Point your camera at a printed menu or import a photo from your library.")
                        .font(Typography.footnote)
                        .foregroundStyle(Theme.neutralInfoText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 14)
                }
            }
            .frame(minHeight: 330)

            // Dual-action bottom bar
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    cameraRollSecondaryButton
                    scanMenuPrimaryButton
                }
                VStack(spacing: 10) {
                    scanMenuPrimaryButton
                    cameraRollSecondaryButton
                }
            }
        }
        .padding(14)
        .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
        )
    }

    private var cameraRollSecondaryButton: some View {
        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
            Label("Camera Roll", systemImage: "photo.on.rectangle")
                .font(Typography.subheadline.weight(.semibold))
                .foregroundStyle(Theme.nonProfilePossibleText)
                .padding(.horizontal, 16)
                .frame(minHeight: 46)
                .frame(maxWidth: .infinity)
                .background(Theme.surfaceContainerHigh, in: Capsule())
                .overlay(
                    Capsule()
                        .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                )
        }
        .accessibilityLabel("Upload menu photo from Camera Roll")
    }

    private var scanMenuPrimaryButton: some View {
        Button {
            Task {
                await captureAndRecognize()
            }
        } label: {
            Label("Scan Menu", systemImage: "camera")
                .font(Typography.subheadline.weight(.semibold))
                .foregroundStyle(Color(red: 0.0, green: 0.22, blue: 0.153)) // #003827
                .padding(.horizontal, 20)
                .frame(minHeight: 46)
                .frame(maxWidth: .infinity)
                .background(Theme.primaryAccent, in: Capsule())
        }
        .disabled(isProcessingOCR || !cameraManager.isSessionRunning)
        .opacity(cameraManager.isSessionRunning ? 1.0 : 0.6)
        .accessibilityLabel("Scan menu with camera")
    }

    // MARK: - Before You Scan Tips Card

    private var beforeYouScanCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Before You Scan")
                .font(Typography.titleSmall)
                .foregroundStyle(Theme.nonProfilePossibleText)

            tipRow(
                icon: "sun.max",
                text: "Hold steady over dish names; tap flash in dim lighting."
            )
            tipRow(
                icon: "camera",
                text: "See dish photos and translations for unfamiliar items."
            )
            tipRow(
                icon: "exclamationmark.triangle",
                text: "Allergen badges warn of possible ingredients. Always confirm with staff."
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
        )
    }

    private func tipRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.primaryAccent)
                .frame(width: 20)
                .accessibilityHidden(true)

            Text(text)
                .font(Typography.subheadline)
                .foregroundStyle(Theme.neutralInfoText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Button-Only Fallback Card

    private var buttonOnlyFallbackCard: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(Theme.surfaceContainerHigh)
                    .frame(width: 64, height: 64)
                    .overlay(
                        Circle()
                            .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                    )

                Image(systemName: "camera")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.primaryAccent)
            }
            .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text("Scan a restaurant menu")
                    .font(Typography.title)
                    .foregroundStyle(Theme.nonProfilePossibleText)
                    .multilineTextAlignment(.center)

                Text("Take a photo of a menu with your camera or upload an existing photo from your camera roll to see dish visuals and allergen warnings.")
                    .font(Typography.subheadline)
                    .foregroundStyle(Theme.neutralInfoText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(spacing: 12) {
                Button {
                    handleFallbackCameraTap()
                } label: {
                    Label("Scan Menu with Camera", systemImage: "camera")
                        .font(Typography.headline)
                        .foregroundStyle(Color(red: 0.0, green: 0.22, blue: 0.153)) // #003827
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Theme.primaryAccent, in: Capsule())
                }

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    Label("Upload from Camera Roll", systemImage: "photo.on.rectangle")
                        .font(Typography.headline)
                        .foregroundStyle(Theme.nonProfilePossibleText)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Theme.surfaceContainerHigh, in: Capsule())
                        .overlay(
                            Capsule()
                                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
                        )
                }
            }

            Text("Allergen badges only warn of possible ingredients. Always confirm with restaurant staff.")
                .font(Typography.footnote)
                .foregroundStyle(Theme.neutralInfoText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.neutralInfoBorder, lineWidth: 1)
        )
    }

    // MARK: - Processing Overlay

    private var ocrProcessingOverlay: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                ProgressView()
                    .tint(Theme.primaryAccent)
                    .scaleEffect(1.2)

                Text("Reading menu text…")
                    .font(Typography.headline)
                    .foregroundStyle(Theme.nonProfilePossibleText)
            }
            .padding(24)
            .background(Theme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Theme.neutralInfoBorder, lineWidth: 1)
            )
        }
    }

    // MARK: - Actions & OCR Execution

    private func handleFallbackCameraTap() {
        if !cameraManager.isCameraAvailable {
            errorMessage = "Camera hardware is unavailable on this device. Use \"Upload from Camera Roll\" instead."
            return
        }

        switch cameraManager.authorizationStatus {
        case .authorized:
            withAnimation(.easeInOut(duration: 0.2)) {
                useButtonFallback = false
            }
        case .notDetermined:
            Task {
                await cameraManager.prepareCamera()
                if cameraManager.shouldUseLiveViewfinder {
                    useButtonFallback = false
                } else {
                    showPermissionAlert = true
                }
            }
        case .denied, .restricted:
            showPermissionAlert = true
        @unknown default:
            showPermissionAlert = true
        }
    }

    private func captureAndRecognize() async {
        isProcessingOCR = true
        defer { isProcessingOCR = false }

        do {
            let image = try await cameraManager.capturePhoto()
            let result = try await OCRService.shared.recognizeText(from: image)
            deliverOCRResult(result)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func processPickedPhoto(_ item: PhotosPickerItem) async {
        isProcessingOCR = true
        defer {
            isProcessingOCR = false
            selectedPhotoItem = nil
        }

        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw OCRServiceError.invalidImage
            }
            let result = try await OCRService.shared.recognizeText(from: data)
            deliverOCRResult(result)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deliverOCRResult(_ result: OCRScanResult) {
        if let onScanCompleted {
            onScanCompleted(result)
        } else {
            latestOCRResult = result
        }
    }
}

// MARK: - Standalone OCR Inspection Sheet

private struct OCRPreviewPayload: Identifiable {
    let id = UUID()
    let result: OCRScanResult
}

private struct OCRPreviewSheet: View {
    let result: OCRScanResult
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Summary") {
                    LabeledContent("Extracted Lines", value: "\(result.lines.count)")
                    LabeledContent("Low-Confidence Crops", value: "\(result.crops.count)")
                }

                Section("Lines") {
                    ForEach(result.lines) { line in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(line.text)
                                .font(Typography.bodyMedium)
                                .foregroundStyle(Theme.nonProfilePossibleText)

                            HStack {
                                Text("Confidence: \(Int(line.confidence * 100))%")
                                Spacer()
                                Text(formattedBox(line.box))
                            }
                            .font(Typography.monoCode)
                            .foregroundStyle(Theme.neutralInfoText)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.canvas)
            .navigationTitle("OCR Output")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func formattedBox(_ box: [Float]) -> String {
        guard box.count == 4 else { return "[]" }
        return String(format: "[%.2f, %.2f, %.2f, %.2f]", box[0], box[1], box[2], box[3])
    }
}

#Preview("Live / Auto") {
    ScanEmptyView()
        .preferredColorScheme(.dark)
}
