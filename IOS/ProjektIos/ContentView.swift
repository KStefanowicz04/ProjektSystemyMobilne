//
//  ContentView.swift
//  ProjektIos
//
//  Created by Jan Zemło on 20/12/2026.
//

import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel = FaceDetectionViewModel()

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                if let cgImage = viewModel.displayedImage {
                    Image(decorative: cgImage, scale: 1.0)
                        .resizable()
                        .scaledToFit()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Button("Wczytaj losowy obrazek") {
                viewModel.loadRandomImage()
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(16)
        .onAppear {
            viewModel.startMonitoring()
        }
        .onDisappear {
            viewModel.stopMonitoring()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                viewModel.startMonitoring()
            case .inactive, .background:
                viewModel.stopMonitoring()
            @unknown default:
                break
            }
        }
    }
}

#Preview {
    ContentView()
}
