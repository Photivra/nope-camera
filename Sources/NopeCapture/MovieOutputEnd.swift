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

    /// Why iOS ended a recording before it started, for the log.
    enum StartRefusal: CaseIterable {
        /// The session wasn't running.
        case notRunning
        /// The session was configured again meanwhile.
        case reconfigured
        /// Something else took the camera from the session.
        case interrupted
        /// The camera was gone, or another app had it.
        case noCamera
        /// The media services were restarted.
        case servicesReset
        /// There was no encoder for it, or not now.
        case noEncoder
        /// The outputs cost more than the camera has.
        case tooMuch
        /// The frames or the sound had a gap.
        case gap
        /// No frame came.
        case noData
        /// There was too little memory.
        case memory
        /// The device had no space left.
        case storageFull
        /// AVFoundation gives no reason.
        case unknown
        /// An error this list doesn't have, or of another framework.
        case other
    }

    /// Reads why a recording ended before it started. Only the number is read, never the text.
    ///
    /// - Parameter error: The output's error, or `nil` when it gave none.
    /// - Returns: The reason.
    static func startRefusal(of error: NSError?) -> StartRefusal {
        guard let error, error.domain == AVFoundationErrorDomain, let code = AVError.Code(rawValue: error.code) else { return .other }
        return switch code {
        case .sessionNotRunning: .notRunning
        case .sessionConfigurationChanged: .reconfigured
        case .sessionWasInterrupted: .interrupted
        case .deviceNotConnected, .deviceWasDisconnected, .deviceInUseByAnotherApplication: .noCamera
        case .mediaServicesWereReset: .servicesReset
        case .encoderNotFound, .encoderTemporarilyUnavailable: .noEncoder
        case .sessionHardwareCostOverage: .tooMuch
        case .mediaDiscontinuity: .gap
        case .noDataCaptured: .noData
        case .outOfMemory: .memory
        case .diskFull: .storageFull
        case .unknown: .unknown
        default: .other
        }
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
