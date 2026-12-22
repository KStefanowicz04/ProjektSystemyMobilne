//
//  FaceDetectionViewModel.swift
//  ProjektIos
//

import CoreGraphics
import Foundation
import Observation

/// Główny model stanu aplikacji odpowiadający logice MainActivity z wersji na Androida.
@Observable
final class FaceDetectionViewModel {
    private(set) var displayedImage: CGImage?

    /// Oryginalny obrazek pobrany z randomuser.me.
    private var originalImage: CGImage?
    /// Czy twarz została wykryta i aktualnie wyświetlana jest wersja z ramkami.
    private var faceDetected = false
    /// Czy trwa aktualnie przetwarzanie obrazu przez OpenCV.
    private var processing = false
    /// Czas ostatniego obsłużonego potrząśnięcia (cooldown 1200 ms).
    private var lastShakeAt: Date = .distantPast
    private let shakeCooldown: TimeInterval = 1.2

    private let faceDetector = FaceDetector()
    private let shakeMonitor = ShakeMonitor()
    private var loadTask: Task<Void, Never>?

    /// Wczytanie losowego obrazka z randomuser.me.
    func loadRandomImage() {
        loadTask?.cancel()
        originalImage = nil
        faceDetected = false

        loadTask = Task {
            do {
                let downloadedImage = try await RandomUserService.fetchRandomPortrait()
                guard !Task.isCancelled else { return }

                originalImage = downloadedImage
                displayedImage = downloadedImage
            } catch is CancellationError {
                return
            } catch {
                print("RandomUser: Image load failed: \(error)")
            }
        }
    }

    /// Obsługa potrząśnięcia urządzeniem — przełącza między wykryciem twarzy a oryginalnym obrazkiem.
    func handleShake() {
        let now = Date()
        guard now.timeIntervalSince(lastShakeAt) > shakeCooldown, !processing else {
            return
        }
        lastShakeAt = now

        if faceDetected {
            faceDetected = false
            if let originalImage {
                displayedImage = originalImage
            }
        } else {
            scanImage()
        }
    }

    /// Przeszukanie oryginalnego obrazka w celu znalezienia twarzy przez OpenCV.
    private func scanImage() {
        guard let bitmap = originalImage, !processing else { return }
        processing = true

        Task {
            defer { processing = false }

            guard let result = await faceDetector.detectFaces(in: bitmap) else {
                return
            }

            // Nie nadpisuj widoku, jeśli w międzyczasie załadowano inny obrazek.
            guard originalImage === bitmap else { return }

            faceDetected = result.faceCount > 0
            displayedImage = faceDetected ? result.image : bitmap
        }
    }

    func startMonitoring() {
        shakeMonitor.start { [weak self] in
            self?.handleShake()
        }
    }

    func stopMonitoring() {
        shakeMonitor.stop()
    }
}
