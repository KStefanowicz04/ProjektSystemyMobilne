//
//  ShakeMonitor.swift
//  ProjektIos
//

import Foundation

#if os(iOS)
import CoreMotion
import UIKit

extension Notification.Name {
    static let deviceDidShake = Notification.Name("ProjektIos.deviceDidShake")
}

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            NotificationCenter.default.post(name: .deviceDidShake, object: nil)
        }
        super.motionEnded(motion, with: event)
    }
}
#endif

/// Monitor akcelerometru wykrywający potrząśnięcie urządzeniem (analogicznie do SensorEventListener na Androidzie).
final class ShakeMonitor {
    #if os(iOS)
    private let motionManager = CMMotionManager()
    /// Próg przyspieszenia w m/s^2 (zgodny z Androidem: acceleration > 12f).
    private let accelerationThreshold: Double = 12.0
    private let standardGravity: Double = 9.80665
    private var shakeNotificationTask: Task<Void, Never>?
    #endif

    func start(onShake: @escaping @MainActor () -> Void) {
        #if os(iOS)
        if motionManager.isAccelerometerAvailable, !motionManager.isAccelerometerActive {
            // Odpowiednik SensorManager.SENSOR_DELAY_UI (~60 ms)
            motionManager.accelerometerUpdateInterval = 0.06
            motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
                guard let self, let data else { return }

                let x = data.acceleration.x * self.standardGravity
                let y = data.acceleration.y * self.standardGravity
                let z = data.acceleration.z * self.standardGravity
                let acceleration = sqrt(x * x + y * y + z * z)

                if acceleration > self.accelerationThreshold {
                    Task { @MainActor in
                        onShake()
                    }
                }
            }
        }

        // Nasłuch systemowego gestu potrząśnięcia (działa również w symulatorze iOS: Device -> Shake)
        if shakeNotificationTask == nil {
            shakeNotificationTask = Task { @MainActor in
                for await _ in NotificationCenter.default.notifications(named: .deviceDidShake) {
                    onShake()
                }
            }
        }
        #endif
    }

    func stop() {
        #if os(iOS)
        if motionManager.isAccelerometerActive {
            motionManager.stopAccelerometerUpdates()
        }
        shakeNotificationTask?.cancel()
        shakeNotificationTask = nil
        #endif
    }
}
