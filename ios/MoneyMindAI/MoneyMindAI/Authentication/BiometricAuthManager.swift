import Foundation
import LocalAuthentication

enum BiometricKind {
    case faceID
    case touchID
    case none

    var titleAr: String {
        switch self {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .none: return "غير متوفر"
        }
    }

    var iconName: String {
        switch self {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .none: return "lock.shield"
        }
    }
}

/// Manages Face ID and Touch ID biometric authentication via LocalAuthentication.
final class BiometricAuthManager {
    static let shared = BiometricAuthManager()

    private init() {}

    var availableBiometric: BiometricKind {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return .none
        }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        default: return .none
        }
    }

    var isBiometricAvailable: Bool {
        availableBiometric != .none
    }

    func authenticate(reason: String = "افتح تطبيق MoneyMind AI لحماية بياناتك المالية") async -> Result<Bool, Error> {
        let context = LAContext()
        context.localizedCancelTitle = "إلغاء"
        var error: NSError?

        let policy: LAPolicy = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
            ? .deviceOwnerAuthenticationWithBiometrics
            : .deviceOwnerAuthentication

        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(policy, localizedReason: reason) { success, authError in
                if let authError {
                    continuation.resume(returning: .failure(authError))
                } else {
                    continuation.resume(returning: .success(success))
                }
            }
        }
    }
}
