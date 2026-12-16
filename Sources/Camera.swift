import AppKit
import AVFoundation
import CoreImage

struct CameraFrame {
    let image: CGImage
    let sample: RGB
    let timestamp: TimeInterval
}

final class CameraEngine: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let queue = DispatchQueue(label: "app.chromalens.camera", qos: .userInitiated)
    private let session = AVCaptureSession()
    private let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
    private lazy var context = CIContext(options: [.workingColorSpace: colorSpace, .outputColorSpace: colorSpace])
    private var target = CGPoint(x: 0.5, y: 0.5)
    private var lastFrame: TimeInterval = 0
    private var sampleFraction: Double = 0.10
    var onFrame: ((CameraFrame) -> Void)?
    var onStatus: ((String?) -> Void)?

    static func devices() -> [AVCaptureDevice] { AVCaptureDevice.devices(for: .video) }

    func start(deviceID: String, highResolution: Bool = false) {
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                if granted { self?.start(deviceID: deviceID, highResolution: highResolution) }
                else { self?.report("Camera access is disabled. Enable ChromaLens in System Settings › Privacy & Security › Camera.") }
            }
            return
        }
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            report("Camera access is disabled. Enable ChromaLens in System Settings › Privacy & Security › Camera.")
            return
        }
        queue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning { self.session.stopRunning() }
            self.session.beginConfiguration()
            for input in self.session.inputs { self.session.removeInput(input) }
            for output in self.session.outputs { self.session.removeOutput(output) }

            let cameras = Self.devices()
            guard let device = cameras.first(where: { $0.uniqueID == deviceID }) ?? AVCaptureDevice.default(for: .video) else {
                self.session.commitConfiguration()
                self.report("No camera found. Connect a webcam, then restart the camera.")
                return
            }
            do {
                let input = try AVCaptureDeviceInput(device: device)
                guard self.session.canAddInput(input) else { throw CameraError.configuration }
                self.session.addInput(input)
                if highResolution && self.session.canSetSessionPreset(.hd1280x720) { self.session.sessionPreset = .hd1280x720 }
                else if self.session.canSetSessionPreset(.vga640x480) { self.session.sessionPreset = .vga640x480 }
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                output.setSampleBufferDelegate(self, queue: self.queue)
                guard self.session.canAddOutput(output) else { throw CameraError.configuration }
                self.session.addOutput(output)
                self.session.commitConfiguration()
                self.lastFrame = 0
                self.session.startRunning()
                self.report(self.session.isRunning ? nil : "The camera could not start. Try another camera or restart.")
            } catch {
                self.session.commitConfiguration()
                self.report("Unable to open camera: \(error.localizedDescription)")
            }
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func setTarget(_ point: CGPoint, fraction: Double) {
        queue.async { [weak self] in
            self?.target = CGPoint(x: min(1, max(0, point.x)), y: min(1, max(0, point.y)))
            self?.sampleFraction = min(0.3, max(0.025, fraction))
        }
    }

    private func report(_ text: String?) {
        DispatchQueue.main.async { [weak self] in self?.onStatus?(text) }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastFrame >= 0.085, let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastFrame = now
        let frame = CIImage(cvPixelBuffer: pixelBuffer)
        let bounds = frame.extent
        let side = max(5, min(bounds.width, bounds.height) * sampleFraction)
        let center = CGPoint(x: bounds.minX + bounds.width * target.x, y: bounds.minY + bounds.height * (1 - target.y))
        let rect = CGRect(x: center.x - side / 2, y: center.y - side / 2, width: side, height: side).intersection(bounds)
        guard !rect.isEmpty, let filter = CIFilter(name: "CIAreaAverage") else { return }
        filter.setValue(frame, forKey: kCIInputImageKey)
        filter.setValue(CIVector(cgRect: rect), forKey: kCIInputExtentKey)
        guard let averaged = filter.outputImage else { return }
        var bytes = [UInt8](repeating: 0, count: 4)
        bytes.withUnsafeMutableBytes { buffer in
            guard let p = buffer.baseAddress else { return }
            context.render(averaged, toBitmap: p, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: colorSpace)
        }
        guard let image = context.createCGImage(frame, from: bounds, format: .RGBA8, colorSpace: colorSpace) else { return }
        let sample = RGB(Double(bytes[0]) / 255, Double(bytes[1]) / 255, Double(bytes[2]) / 255)
        let result = CameraFrame(image: image, sample: sample, timestamp: now)
        DispatchQueue.main.async { [weak self] in self?.onFrame?(result) }
    }
    private enum CameraError: Error { case configuration }
}
