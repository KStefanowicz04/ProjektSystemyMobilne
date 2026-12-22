//
//  FaceDetector.swift
//  ProjektIos
//

import CoreGraphics
import Foundation
import opencv2

struct DetectionResult: Sendable {
    let image: CGImage
    let faceCount: Int
}

/// Wykrywanie twarzy przy użyciu OpenCV CascadeClassifier i pliku haarcascade_frontalface_default.xml.
actor FaceDetector {
    private let classifier: CascadeClassifier?

    init() {
        self.classifier = Self.loadClassifier()
    }

    /// Wczytanie pliku z klasyfikatorem Haar Cascade do wykrywania twarzy.
    private static func loadClassifier() -> CascadeClassifier? {
        guard let cascadeURL = Bundle.main.url(
            forResource: "haarcascade_frontalface_default",
            withExtension: "xml"
        ) else {
            print("OpenCV: Nie znaleziono pliku haarcascade_frontalface_default.xml.")
            return nil
        }

        let detector = CascadeClassifier(filename: cascadeURL.path)
        if detector.empty() {
            print("OpenCV: Nie wczytano pliku do wykrywania twarzy.")
            return nil
        }
        return detector
    }

    /// Wykrywa twarze na przekazanym obrazku i rysuje wokół nich zielone prostokąty.
    func detectFaces(in cgImage: CGImage) -> DetectionResult? {
        guard let classifier else { return nil }

        let rgba = Mat(cgImage: cgImage)
        let gray = Mat()

        switch rgba.channels() {
        case 4:
            Imgproc.cvtColor(src: rgba, dst: gray, code: .COLOR_RGBA2GRAY)
        case 3:
            Imgproc.cvtColor(src: rgba, dst: gray, code: .COLOR_RGB2GRAY)
        default:
            rgba.copy(to: gray)
            Imgproc.cvtColor(src: gray, dst: rgba, code: .COLOR_GRAY2RGBA)
        }

        let faces = NSMutableArray()
        classifier.detectMultiScale(image: gray, objects: faces)

        let foundFaces = faces.compactMap { $0 as? Rect2i }
        for face in foundFaces {
            Imgproc.rectangle(
                img: rgba,
                pt1: Point2i(x: face.x, y: face.y),
                pt2: Point2i(x: face.x + face.width, y: face.y + face.height),
                color: Scalar(0, 255, 0, 255),
                thickness: 4
            )
        }

        let output = rgba.toCGImage()
        return DetectionResult(image: output, faceCount: foundFaces.count)
    }
}
