import SwiftUI
import AVFoundation
import UIKit

enum VoyaQRCode {
    static let schemePrefix = "voya://"

    static func isValid(_ code: String) -> Bool {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.lowercased().hasPrefix(schemePrefix) else { return false }
        let remainder = trimmed.dropFirst(schemePrefix.count)
        return !remainder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

final class QRMetadataDelegate: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
    private let onCode: @Sendable (String) -> Void

    init(onCode: @escaping @Sendable (String) -> Void) {
        self.onCode = onCode
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard
            let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
            let value = object.stringValue
        else { return }
        onCode(value)
    }
}

final class CaptureSessionBox: @unchecked Sendable {
    let session = AVCaptureSession()

    private let queue = DispatchQueue(label: "voya.qr.session", qos: .userInitiated)
    private var isConfigured = false

    func configure(delegate: QRMetadataDelegate) async -> Bool {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: self.configureOnQueue(delegate: delegate))
            }
        }
    }

    private func configureOnQueue(delegate: QRMetadataDelegate) -> Bool {
        if isConfigured { return true }
        guard
            let device = AVCaptureDevice.default(for: .video),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else { return false }
        session.beginConfiguration()
        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else {
            session.removeInput(input)
            session.commitConfiguration()
            return false
        }
        session.addOutput(output)
        session.commitConfiguration()
        output.setMetadataObjectsDelegate(delegate, queue: .main)
        output.metadataObjectTypes = [.qr]
        isConfigured = true
        return true
    }

    func startRunning() {
        queue.async {
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    func stopRunning() {
        queue.async {
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }
}

@MainActor
final class QRScannerModel: ObservableObject {
    enum Availability: Equatable {
        case checking
        case ready
        case denied
        case unavailable
    }

    @Published private(set) var availability: Availability = .checking
    @Published var scannedCode: String?

    private let box = CaptureSessionBox()
    private var metadataDelegate: QRMetadataDelegate?
    private var isStopped = true

    var session: AVCaptureSession {
        box.session
    }

    func start() async {
        isStopped = false
        guard AVCaptureDevice.default(for: .video) != nil else {
            availability = .unavailable
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            await run()
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            guard !Task.isCancelled, !isStopped else { return }
            if granted {
                await run()
            } else {
                availability = .denied
            }
        default:
            availability = .denied
        }
    }

    func stop() {
        isStopped = true
        box.stopRunning()
    }

    func resume() {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            availability = .denied
            return
        }
        scannedCode = nil
        isStopped = false
        Task { await run() }
    }

    private func run() async {
        guard !isStopped else { return }
        let delegate = metadataDelegate ?? QRMetadataDelegate { [weak self] value in
            Task { @MainActor in
                guard let self, self.scannedCode == nil else { return }
                guard VoyaQRCode.isValid(value) else { return }
                self.scannedCode = value
                self.stop()
            }
        }
        metadataDelegate = delegate
        guard await box.configure(delegate: delegate) else {
            availability = .unavailable
            return
        }
        guard !isStopped else { return }
        availability = .ready
        box.startRunning()
    }
}

final class CameraPreviewView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> CameraPreviewView {
        let view = CameraPreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: CameraPreviewView, context: Context) {}
}

struct ScannerOverlay: View {
    private let cornerRadius: CGFloat = Radius.sheet

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height) * 0.62
            let frame = CGRect(
                x: (proxy.size.width - side) / 2,
                y: (proxy.size.height - side) / 2 - 24,
                width: side,
                height: side
            )
            ZStack {
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: proxy.size))
                    path.addRoundedRect(in: frame, cornerSize: CGSize(width: cornerRadius, height: cornerRadius))
                }
                .fill(Color.black.opacity(0.6), style: FillStyle(eoFill: true))
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white, lineWidth: 3)
                    .frame(width: side, height: side)
                    .position(x: frame.midX, y: frame.midY)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(L10n.qrHint))
                    .accessibilityIdentifier(AccessibilityID.qrFrame)
            }
        }
        .allowsHitTesting(false)
    }
}

struct QRScannerView: View {
    let onClose: () -> Void

    @StateObject private var scanner = QRScannerModel()
    @ScaledMetric(relativeTo: .headline) private var scaledCloseSize: CGFloat = 44

    private var closeSize: CGFloat {
        min(scaledCloseSize, 64)
    }

    private var showsAlert: Binding<Bool> {
        Binding(
            get: { scanner.scannedCode != nil },
            set: { if !$0 { scanner.scannedCode = nil } }
        )
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if scanner.availability == .ready {
                CameraPreview(session: scanner.session)
                    .ignoresSafeArea()
            }
            ScannerOverlay()
                .ignoresSafeArea()
            VStack(spacing: 16) {
                HStack {
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.headline)
                            .foregroundStyle(Color.white)
                            .frame(width: closeSize, height: closeSize)
                            .background(Circle().fill(Color.black.opacity(0.55)))
                    }
                    .accessibilityLabel(Text(L10n.commonClose))
                    .accessibilityIdentifier(AccessibilityID.qrClose)
                }
                Spacer()
                statusMessage
                    .padding(.bottom, 32)
            }
            .padding(20)
        }
        .task {
            await scanner.start()
        }
        .onDisappear {
            scanner.stop()
        }
        .alert(
            Text(L10n.qrResultTitle),
            isPresented: showsAlert,
            actions: {
                Button(action: { scanner.resume() }) {
                    Text(L10n.qrScanAgain)
                }
                Button(role: .cancel, action: onClose) {
                    Text(L10n.commonClose)
                }
            },
            message: {
                Text(verbatim: scanner.scannedCode ?? "")
            }
        )
    }

    @ViewBuilder
    private var statusMessage: some View {
        switch scanner.availability {
        case .checking:
            HStack(spacing: 12) {
                ProgressView()
                    .tint(Color.white)
                Text(L10n.qrPreparing)
                    .font(Typography.body)
                    .foregroundStyle(Color.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityIdentifier(AccessibilityID.qrMessage)
        case .denied:
            VStack(spacing: 12) {
                Text(L10n.qrDenied)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(AccessibilityID.qrMessage)
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                } label: {
                    Text(L10n.qrOpenSettings)
                }
                .buttonStyle(.flat(.primary, size: .compact))
            }
            .font(Typography.body)
            .foregroundStyle(Color.white)
        case .unavailable:
            Text(L10n.qrUnavailable)
                .font(Typography.body)
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(AccessibilityID.qrMessage)
        case .ready:
            Text(L10n.qrHint)
                .font(Typography.headline)
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(AccessibilityID.qrHint)
        }
    }
}
