//
//  RandomUserService.swift
//  ProjektIos
//

import CoreGraphics
import Foundation
import ImageIO

enum RandomUserError: Error {
    case invalidEndpoint
    case missingProfile
    case imageDecodingFailed
}

/// Serwis pobierający losowe zdjęcie profilowe z randomuser.me.
enum RandomUserService {
    private nonisolated struct Response: Decodable, Sendable {
        let results: [Profile]

        struct Profile: Decodable, Sendable {
            let picture: Picture
        }

        struct Picture: Decodable, Sendable {
            let large: URL
        }
    }

    nonisolated static func fetchRandomPortrait() async throws -> CGImage {
        guard let apiURL = URL(string: "https://randomuser.me/api/?inc=name,picture") else {
            throw RandomUserError.invalidEndpoint
        }

        var apiRequest = URLRequest(url: apiURL)
        apiRequest.timeoutInterval = 15

        let (apiData, _) = try await URLSession.shared.data(for: apiRequest)
        let decoded = try JSONDecoder().decode(Response.self, from: apiData)

        guard let imageURL = decoded.results.first?.picture.large else {
            throw RandomUserError.missingProfile
        }

        var imageRequest = URLRequest(url: imageURL)
        imageRequest.timeoutInterval = 20

        let (imageData, _) = try await URLSession.shared.data(for: imageRequest)
        guard
            let imageSource = CGImageSourceCreateWithData(imageData as CFData, nil),
            let cgImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil)
        else {
            throw RandomUserError.imageDecodingFailed
        }

        return cgImage
    }
}
