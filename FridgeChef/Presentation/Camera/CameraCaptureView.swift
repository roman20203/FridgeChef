//
//  CameraCaptureView.swift
//  FridgeChef
//
//  Created by Codex on 2026-03-10.
//
@preconcurrency import AVFoundation
import Combine
import SwiftUI
import UIKit

@MainActor
final class CameraModel: NSObject, ObservableObject {
    enum State: Equatable {
        case idle
        case requestingAccess
        case ready
        case capturing
        case denied
        case unavailable
        case failed(String)
    }

    @Published private(set) var state: State = .idle

    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "FridgeChef.CameraSession")
    private let photoOutput = AVCapturePhotoOutput()
    private var isConfigured = false
    private var captureCompletion: ((Result<UIImage, Error>) -> Void)?

    func start() {
        Task {
            await setUpIfNeeded()
        }
    }

    func stop() {
        let session = self.session
        sessionQueue.async { [session] in
            guard session.isRunning else { return }
            session.stopRunning()
        }
    }

    func capturePhoto(onComplete: @escaping (Result<UIImage, Error>) -> Void) {
        guard state == .ready else { return }
        state = .capturing
        captureCompletion = onComplete

        let photoOutput = self.photoOutput
        sessionQueue.async { [photoOutput] in
            let settings = AVCapturePhotoSettings()
            settings.flashMode = .off
            photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    private func setUpIfNeeded() async {
        if isConfigured {
            startSession()
            return
        }

        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            state = .unavailable
            return
        }

        state = .requestingAccess

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        let authorized: Bool
        switch status {
        case .authorized:
            authorized = true
        case .notDetermined:
            authorized = await AVCaptureDevice.requestAccess(for: .video)
        case .denied, .restricted:
            authorized = false
        @unknown default:
            authorized = false
        }

        guard authorized else {
            state = .denied
            return
        }

        do {
            try await configureSession()
            startSession()
        } catch {
            state = .failed("Camera setup failed. Please try again.")
        }
    }

    private func configureSession() async throws {
        let session = self.session
        let photoOutput = self.photoOutput

        try await withCheckedThrowingContinuation { continuation in
            sessionQueue.async {
                do {
                    session.beginConfiguration()
                    session.sessionPreset = .photo

                    guard
                        let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                    else {
                        throw CameraError.cameraUnavailable
                    }

                    let input = try AVCaptureDeviceInput(device: camera)
                    guard session.canAddInput(input) else {
                        throw CameraError.configurationFailed
                    }
                    session.addInput(input)

                    guard session.canAddOutput(photoOutput) else {
                        throw CameraError.configurationFailed
                    }
                    session.addOutput(photoOutput)

                    session.commitConfiguration()
                    Task { @MainActor in
                        self.isConfigured = true
                    }
                    continuation.resume()
                } catch {
                    session.commitConfiguration()
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func startSession() {
        let session = self.session
        sessionQueue.async { [session] in
            guard !session.isRunning else { return }
            session.startRunning()
            Task { @MainActor in
                self.state = .ready
            }
        }
    }

    private enum CameraError: Error {
        case cameraUnavailable
        case configurationFailed
    }
}

extension CameraModel: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            Task { @MainActor in
                self.state = .ready
                self.captureCompletion?(.failure(error))
                self.captureCompletion = nil
            }
            return
        }

        guard
            let data = photo.fileDataRepresentation(),
            let image = UIImage(data: data)
        else {
            Task { @MainActor in
                self.state = .ready
                self.captureCompletion?(.failure(CameraModel.CameraError.configurationFailed))
                self.captureCompletion = nil
            }
            return
        }

        Task { @MainActor in
            self.state = .ready
            self.captureCompletion?(.success(image))
            self.captureCompletion = nil
        }
    }
}

final class CameraPreviewView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var previewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }

    func attach(session: AVCaptureSession) {
        previewLayer.session = session
        previewLayer.videoGravity = .resizeAspectFill
    }
}

struct CameraCaptureView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> CameraPreviewView {
        let view = CameraPreviewView()
        view.attach(session: session)
        return view
    }

    func updateUIView(_ uiView: CameraPreviewView, context: Context) {
        uiView.attach(session: session)
    }
}
