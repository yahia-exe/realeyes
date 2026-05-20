import AVFoundation
import Vision
import SwiftUI
import Combine

// MARK: - Camera distance manager

final class CameraDistanceManager: NSObject, ObservableObject {
    @Published var estimatedDistanceIn: Double = 0
    @Published var faceDetected = false
    @Published var permissionDenied = false

    private let session = AVCaptureSession()
    private var focalLengthPx: Double = 0
    private let faceRealWidthCm = 14.0  // average human face width

    var previewSession: AVCaptureSession { session }

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            DispatchQueue.main.async {
                if granted { self?.setup() }
                else { self?.permissionDenied = true }
            }
        }
    }

    func stop() {
        DispatchQueue.global(qos: .background).async { self.session.stopRunning() }
    }

    private func setup() {
        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
            let input = try? AVCaptureDeviceInput(device: device)
        else { return }

        session.beginConfiguration()
        session.sessionPreset = .medium
        if session.canAddInput(input) { session.addInput(input) }

        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String:
                                    kCVPixelFormatType_32BGRA]
        output.setSampleBufferDelegate(self, queue: DispatchQueue(label: "cam.dist.q"))
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()

        DispatchQueue.global(qos: .userInitiated).async { self.session.startRunning() }
    }
}

extension CameraDistanceManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let imageW = Double(CVPixelBufferGetWidth(pixelBuffer))

        if focalLengthPx == 0 {
            // Approximate front-camera horizontal FOV ≈ 65°
            focalLengthPx = (imageW / 2.0) / tan(65.0 * .pi / 360.0)
        }

        let request = VNDetectFaceRectanglesRequest { [weak self] req, _ in
            guard let self else { return }
            guard let face = (req.results as? [VNFaceObservation])?.first else {
                DispatchQueue.main.async { self.faceDetected = false }
                return
            }
            let faceWidthPx = face.boundingBox.width * imageW
            let distanceCm   = (self.faceRealWidthCm * self.focalLengthPx) / faceWidthPx
            let distanceIn   = distanceCm / 2.54
            DispatchQueue.main.async {
                self.faceDetected = true
                self.estimatedDistanceIn = distanceIn
            }
        }

        try? VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
               .perform([request])
    }
}

// MARK: - Live camera preview (UIKit bridge)

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView { PreviewUIView(session: session) }
    func updateUIView(_ uiView: PreviewUIView, context: Context) {}

    final class PreviewUIView: UIView {
        private let previewLayer: AVCaptureVideoPreviewLayer

        init(session: AVCaptureSession) {
            previewLayer = AVCaptureVideoPreviewLayer(session: session)
            previewLayer.videoGravity = .resizeAspect
            super.init(frame: .zero)
            backgroundColor = UIColor(red: 0.04, green: 0.08, blue: 0.18, alpha: 1)
            layer.addSublayer(previewLayer)
        }
        required init?(coder: NSCoder) { fatalError() }

        override func layoutSubviews() {
            super.layoutSubviews()
            previewLayer.frame = bounds
        }
    }
}
