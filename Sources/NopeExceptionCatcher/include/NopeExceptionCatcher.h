#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Runs a block and returns the Objective-C exception it raised, which Swift can't catch.
///
/// Use it only around one call that the system documents, or was observed, to raise an exception
/// for a state the app can't ask about beforehand: iOS raises one from
/// `-[AVCaptureMovieFileOutput startRecordingToOutputFileURL:recordingDelegate:]` when a device
/// records ProRes to its own storage only in Pro Video Storage (observed on an iPhone 18 Pro,
/// 2026-12-29). The block should hold that call and nothing else, because a frame the exception
/// passes through isn't cleaned up.
///
/// @param block The call to make.
/// @return The exception, or `nil` when none was raised.
FOUNDATION_EXPORT NSException * _Nullable NopeCatchException(void (NS_NOESCAPE ^block)(void));

NS_ASSUME_NONNULL_END
