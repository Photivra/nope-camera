import AVFoundation
import NopeCore

extension DriveAccess {
    /// Converts AVFoundation's authorization status. A restriction and a status added in a later
    /// iOS count as denied: the app must not assume access it can't confirm.
    ///
    /// - Parameter status: `AVExternalStorageDevice.authorizationStatus`.
    init(_ status: AVAuthorizationStatus) {
        switch status {
        case .authorized: self = .allowed
        case .notDetermined: self = .notDetermined
        case .denied, .restricted: self = .denied
        @unknown default: self = .denied
        }
    }
}
