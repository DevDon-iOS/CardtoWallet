import AVFoundation
import PhotosUI
import SwiftUI
import Vision
import VisionKit

enum BarcodeReader {
    enum Failure: LocalizedError, Equatable {
        case missing, multiple, invalid

        var errorDescription: String? {
            switch self {
            case .missing: "바코드를 찾을 수 없습니다."
            case .multiple: "바코드가 여러 개입니다. 하나만 보이도록 다시 시도해 주세요."
            case .invalid: "지원하지 않는 회원 번호 형식입니다. 직접 입력해 주세요."
            }
        }
    }

    static func read(_ image: CIImage) async throws -> String {
        let observations: [BarcodeObservation]
        do {
            observations = try await DetectBarcodesRequest().perform(on: image)
        } catch VisionError.operationFailed {
            try Task.checkCancellation()
            return try resolve(Array(NumericReader.read(image)))
        }
        try Task.checkCancellation()
        if observations.isEmpty {
            return try resolve(Array(NumericReader.read(image)))
        }
        return try resolve(observations.compactMap(\.payloadString))
    }

    static func read(_ data: Data) async throws -> String {
        guard let frame = CIImage(data: data, options: [.applyOrientationProperty: true]) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return try await read(frame)
    }

    static func resolve(_ payloads: [String]) throws -> String {
        let codes = Set(payloads.filter { !$0.isEmpty })
        guard let code = codes.first else { throw Failure.missing }
        guard codes.count == 1 else { throw Failure.multiple }
        guard !code.contains(where: \.isWhitespace), MembershipForm.acceptsNumber(code) else { throw Failure.invalid }
        return code
    }
}

struct BarcodeScannerView: View {
    let company: String
    var selectingBrand = false
    let selectBrand: () -> Void
    let finish: (String?) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @State private var camera: DataScannerViewController?
    @State private var permissionDenied = false
    @State private var unavailable = false
    @State private var retryCount = 0
    @State private var didFinish = false
    @State private var showPhotos = false
    @State private var photo: PhotosPickerItem?
    @State private var capturing = false
    @State private var failure: String?

    private var busy: Bool { capturing || photo != nil }
    private var previewActive: Bool { !didFinish && scenePhase == .active && !selectingBrand && !showPhotos && photo == nil }

    var body: some View {
        VStack(spacing: 10) {
            brandPicker
            Spacer(minLength: 8)
            guide
            Spacer(minLength: 12)
            controls
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { preview }
        .ignoresSafeArea(.keyboard)
        .preferredColorScheme(.dark)
        .photosPicker(isPresented: $showPhotos, selection: $photo, matching: .images)
        .task(id: previewActive ? retryCount : nil) { await updateCamera() }
        .task(id: capturing) {
            guard capturing else { return }
            defer { capturing = false }
            guard let camera else { return }
            do {
                let image = try await camera.capturePhoto()
                try Task.checkCancellation()
                guard let frame = CIImage(image: image, options: [.applyOrientationProperty: true]) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                let code = try await BarcodeReader.read(frame)
                try Task.checkCancellation()
                complete(code)
            } catch {
                report(error, fallback: "바코드를 촬영할 수 없습니다. 다시 시도해 주세요.")
            }
        }
        .task(id: photo) {
            guard let photo else { return }
            defer { self.photo = nil }
            do {
                guard let data = try await photo.loadTransferable(type: Data.self) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                try Task.checkCancellation()
                let code = try await BarcodeReader.read(data)
                try Task.checkCancellation()
                complete(code)
            } catch {
                report(error, fallback: "사진을 읽을 수 없습니다. 다른 사진을 선택해 주세요.")
            }
        }
        .alert("인식 실패", isPresented: Binding(
            get: { failure != nil },
            set: { if !$0 { failure = nil } }
        )) {
            Button("직접 입력") { complete(nil) }
            Button("다시 시도", role: .cancel) {}
        } message: {
            Text(failure ?? "")
        }
        .accessibilityAction(.escape) { complete(nil) }
    }

    private var brandPicker: some View {
        Button(action: selectBrand) {
            HStack(spacing: 10) {
                Image(systemName: "barcode")
                    .font(.title3.weight(.medium))
                    .frame(width: 31, height: 31)
                    .accessibilityHidden(true)
                Text(company.isEmpty ? "브랜드 선택" : company)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.leading, 13).padding(.trailing, 17).frame(minHeight: 55)
        }
        .buttonStyle(.plain)
        .walletGlass()
        .padding(.horizontal, 24).padding(.top, 14)
        .disabled(busy)
        .accessibilityIdentifier("scanner.brand")
    }

    private var guide: some View {
        VStack(spacing: 23) {
            Color.clear.aspectRatio(1.94, contentMode: .fit)
                .overlay {
                    ScanGuide().stroke(.white, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .shadow(color: .black.opacity(0.15), radius: 5)
                    if busy {
                        ProgressView().tint(.white).accessibilityLabel("바코드 인식 중")
                    } else if permissionDenied, let settings = URL(string: UIApplication.openSettingsURLString) {
                        Button("설정 열기") { openURL(settings) }
                            .buttonStyle(.bordered)
                    } else if unavailable && DataScannerViewController.isSupported {
                        Button("다시 시도") { retryCount += 1 }
                            .buttonStyle(.bordered)
                    }
                }
                .padding(.horizontal, 30)
                .frame(maxWidth: 550)
            Text(instruction)
                .font(.callout.weight(.medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.6), radius: 4)
                .padding(.horizontal)
        }
    }

    private var instruction: String {
        if busy { return "바코드 인식 중" }
        if permissionDenied { return "바코드를 촬영하려면 카메라 접근을 허용해 주세요." }
        if unavailable { return "카메라를 사용할 수 없습니다. 사진을 선택하거나 직접 입력해 주세요." }
        return "바코드를 프레임에 맞춰 주세요"
    }

    private var controls: some View {
        HStack(alignment: .top, spacing: 0) {
            Button { showPhotos = true } label: {
                action("사진", "photo.on.rectangle")
            }
            .disabled(busy)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("scanner.photos")
            Button { capturing = true } label: {
                ZStack {
                    Circle().strokeBorder(.white, lineWidth: 3.5)
                    Circle().fill(.white).padding(7)
                        .scaleEffect(capturing && !reduceMotion ? 0.9 : 1)
                        .animation(reduceMotion ? nil : .smooth(duration: 0.17), value: capturing)
                }
                .frame(width: 82, height: 82)
            }
            .accessibilityLabel("바코드 촬영")
            .disabled(camera == nil || busy)
            .opacity(camera == nil ? 0.4 : 1)
            Button { complete(nil) } label: {
                action("직접 입력", "keyboard")
            }
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("scanner.manual")
        }
        .buttonStyle(.plain)
        .frame(maxWidth: 480).padding(.horizontal, 12).padding(.bottom, 42)
    }

    private func action(_ title: String, _ symbol: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 24, weight: .medium))
                .frame(width: 59, height: 59).walletGlass(in: Circle())
            Text(title).font(.footnote.weight(.medium))
        }
        .padding(.top, 11)
    }

    private var preview: some View {
        ZStack {
            Color(white: 0.15)
            if let camera {
                ScannerPreview(controller: camera) { cameraFailed(camera) }
                    .id(ObjectIdentifier(camera))
                    .task {
                        guard !Task.isCancelled, self.camera === camera else { return }
                        do { try camera.startScanning() }
                        catch { cameraFailed(camera) }
                    }
            }
            LinearGradient(stops: [
                .init(color: .black.opacity(0.63), location: 0),
                .init(color: .black.opacity(0.26), location: 0.35),
                .init(color: .black.opacity(0.20), location: 0.53),
                .init(color: .black.opacity(0.56), location: 0.78),
                .init(color: .black.opacity(0.85), location: 1)
            ], startPoint: .top, endPoint: .bottom)
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }

    private func updateCamera() async {
        guard previewActive else {
            camera = nil
            return
        }
        permissionDenied = false
        unavailable = false
        guard DataScannerViewController.isSupported else {
            unavailable = true
            return
        }
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            _ = await AVCaptureDevice.requestAccess(for: .video)
        }
        guard !Task.isCancelled else { return }
        let access = AVCaptureDevice.authorizationStatus(for: .video)
        guard access == .authorized, DataScannerViewController.isAvailable else {
            permissionDenied = access == .denied
            unavailable = !permissionDenied
            return
        }
        camera = DataScannerViewController(
            recognizedDataTypes: [.barcode()],
            isHighFrameRateTrackingEnabled: false,
            isGuidanceEnabled: false,
            isHighlightingEnabled: false
        )
    }

    private func cameraFailed(_ controller: DataScannerViewController) {
        guard camera === controller else { return }
        camera = nil
        unavailable = true
    }

    private func report(_ error: Error, fallback: String) {
        guard !Task.isCancelled, !didFinish else { return }
        failure = (error as? BarcodeReader.Failure)?.errorDescription ?? fallback
    }

    private func complete(_ code: String?) {
        guard !didFinish else { return }
        didFinish = true
        finish(code)
    }
}

private struct ScannerPreview: UIViewControllerRepresentable {
    let controller: DataScannerViewController
    let unavailable: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(unavailable: unavailable)
    }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.delegate = nil
        controller.stopScanning()
    }

    final class Coordinator: DataScannerViewControllerDelegate {
        private let unavailable: () -> Void

        init(unavailable: @escaping () -> Void) {
            self.unavailable = unavailable
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable
        ) {
            unavailable()
        }
    }
}

private struct ScanGuide: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for x in [rect.minX, rect.maxX] {
            for y in [rect.minY, rect.maxY] {
                let dx: CGFloat = x == rect.minX ? 1 : -1
                let dy: CGFloat = y == rect.minY ? 1 : -1
                path.move(to: CGPoint(x: x + dx * 27, y: y))
                path.addArc(
                    tangent1End: CGPoint(x: x, y: y),
                    tangent2End: CGPoint(x: x, y: y + dy * 27),
                    radius: 18
                )
                path.addLine(to: CGPoint(x: x, y: y + dy * 27))
            }
        }
        return path
    }
}

#Preview {
    BarcodeScannerView(company: "", selectBrand: {}, finish: { _ in })
}
