import AVFoundation
import Foundation
import NopeCore

/// Works out how a recording ended from what the movie output reports, apart from the output so
/// every case is tested.
enum MovieOutputEnd {
    /// What the end means.
    enum Outcome: Equatable {
        /// The file is complete: save it. The reason is the system's own, or `nil` when the app
        /// asked for the end.
        case finished(RecordingEnd?)
        /// The file can't be used: delete it.
        case failed(RecordingError)
    }

    /// Reads the output's error.
    ///
    /// `AVCaptureFileOutput.h`: a recording can end with an error and still be complete, when the
    /// error's user info says so (`AVErrorRecordingSuccessfullyFinishedKey`), for example when the
    /// disk is full.
    ///
    /// - Parameter error: The error, or `nil` for an end the app asked for.
    /// - Returns: The outcome.
    static func outcome(of error: NSError?) -> Outcome {
        guard let error else { return .finished(nil) }
        let isStorageFull = error.domain == AVFoundationErrorDomain && error.code == AVError.Code.diskFull.rawValue
        guard error.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool == true else {
            return .failed(isStorageFull ? .storageFull : .recordingFailed)
        }
        return .finished(isStorageFull ? .storageFull : .cameraStopped)
    }
}

extension MicrophoneAccess {
    /// Converts AVFoundation's authorization status. A restricted microphone and a status added
    /// in a later iOS count as denied: the app must not assume access it can't confirm.
    ///
    /// - Parameter status: `AVCaptureDevice.authorizationStatus(for: .audio)`.
    init(_ status: AVAuthorizationStatus) {
        switch status {
        case .authorized: self = .allowed
        case .notDetermined: self = .notDetermined
        case .denied, .restricted: self = .denied
        @unknown default: self = .denied
        }
    }
}
