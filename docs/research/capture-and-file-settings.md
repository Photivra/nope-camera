# Capture and file settings an app can control (issue #57)

The owner principle (issue #57, AGENTS.md "Code"): anything about the file or the exposure that the
device lets an app control should be controllable by the person, behind the manual or advanced
options, with full auto as the default; and every file Photivra Nope Camera can save must open. This
page lists every capture and file setting AVFoundation and ImageIO expose to an app on iOS 26 and 27,
what the app offers, and why anything isn't offered. Keep it current when an SDK adds a setting.

Sources are the iOS 27.2 SDK headers (Xcode 27.2): `AVFoundation/AVCapturePhotoOutput.h`
(`AVCapturePhotoOutput`, `AVCapturePhotoSettings`), `AVFoundation/AVCaptureDevice.h`,
`AVFoundation/AVCaptureSession.h` (`AVCaptureConnection`) and `ImageIO/CGImageDestination.h`.
"Offered" means a control in the app today; "fixed" means the app sets it to one value on purpose;
"not offered" gives the reason. Status as of 0.3.0 (the rows changed since 0.2.0 name the
release).

Each status is per lens and per format at run time (AGENTS.md, "Progressive enhancement"): a
control appears only where the lens's active format reports it (`ManualCapabilities`,
`DeviceControls`).

## File settings

| Setting (API) | The app | Why |
|---|---|---|
| RAW format: Bayer RAW DNG (`rawPhotoPixelFormatType`, `rawFileType: .dng`) | Fixed | Single-frame Bayer RAW is the product (AGENTS.md, "Honesty"). |
| Apple ProRAW (`isAppleProRAWEnabled`, `AVVideoAppleProRAWBitDepthKey`) | Not offered | Multi-frame and processed; ruled out by AGENTS.md. Its bit depth and quality keys apply only to ProRAW. |
| Bayer RAW compression or bit depth | Not offered | No API: `rawFileFormat` takes codec and quality keys for ProRAW only. The device's DNG is 12-bit lossless JPEG (docs/PRIVACY.md, "Results"). |
| Formats RAW, HEIF, JPEG (any combination) | Offered | Settings › Formats (issue #1). |
| Which copy, if any, is one photo with the RAW in Photos | Offered | Settings › Formats › Paired with RAW, None by default, when RAW and a copy are saved (issues #50 and #362). |
| HEIF and JPEG tone curve (`CIRAWFilter.boostAmount`) | Fixed: none, 0 (1.2.0) | The maintainer removed the Look setting (Standard or Flat) in issue #353: the tone curve "goes against nope" (decisions 206 and 207). The package keeps the amount as an app setting from 0 to 1 (`DevelopmentOptions.toneCurveAmount`, decision 211, question 2 (a)); the app passes 0 (`DevelopmentConfig`). A picture style can add the full curve with Tone Curve with LUTs. |
| Lens correction of the HEIF and JPEG copies (`CIRAWFilter.isLensCorrectionEnabled`, with the camera's lens correction instructions) | Offered, off by default (1.3.0) | Settings › HEIF and JPEG Copies › Lens Correction (the maintainer's decision of 2026-12-27; `DevelopedFileOptions.lensCorrection`, `CopiesLensCorrection`). On, each copy is developed from the RAW with the camera's lens correction instructions added in memory; it is processing and labeled so, and the RAW is unchanged. Without instructions the decoder reports lens correction as not supported and the copies are identical (measured on a Mac). How much a copy changes with them is untested. |
| A picture style in the DNG (`XMLPacket`, tag 700) | Follows the style in use (1.2.0) | With a style in use, the DNG holds it as Camera Raw settings a RAW editor can apply or turn off; the RAW data is unchanged, and there is no switch of its own (issue #362; docs/research/dng-look-settings.md). |
| HEIF and JPEG compression of the developed copies (`kCGImageDestinationLossyCompressionQuality`) | Fixed: maximum, 1.0 (2026-12-19) | The maintainer chose maximum quality only on 2026-12-19 ("Remove the compression choices. Always max quality"; "Yes max everywhere in app"), so the device's other values are deliberately not offered. Until then Settings offered System Default, Maximum, High (0.9) and Medium (0.7), with HEIF at the encoder's own quality and JPEG at maximum by default. The package keeps the choice (`DevelopedFileOptions`, `CompressionQuality`); the app sets both to `FilesConfig.copyQuality` and ignores a lower value saved before. |
| Compression of the processed photo of a lens without Bayer RAW (`AVVideoQualityKey` in `AVVideoCompressionPropertiesKey` of the photo's format) | Fixed: maximum, 1.0 (2026-12-19) | `AVCapturePhotoOutput.h` (`photoSettingsWithFormat:`): "the AVVideoCompressionPropertiesKey is also supported, with a payload dictionary containing a single AVVideoQualityKey"; `AVVideoSettings.h`: 0.0 to 1.0 for JPEG and HEIC, and with HEIC "1.0 indicates lossless compression". Until 2026-12-19 no quality was passed. The maintainer's decision above; `ProcessedCaptureOptions.compressionQuality` in the package, `CaptureConfig` in the app. The file size and that the files open on a device are device checks. |
| The JPEG quality of the DNG's preview for file browsers | Fixed: 1.0 where it fits 300,000 bytes, then 0.8, 0.6, 0.4 (2026-12-19) | The maintainer's decision above, under the preview's byte budget, which only the maintainer changes (`FilesConfig.dngPreview`). |
| HEIF bit depth (10-bit from a 16-bit image, or 8-bit) | Fixed: 10-bit (2026-12-22) | The maintainer chose 10-bit only on 2026-12-22 ("10bit only. No option"), so 8-bit is deliberately not offered; until then Settings offered both, 10-bit by default. The package keeps the choice (`HEIFBitDepth`); the app sets `FilesConfig.heifBitDepth` and ignores an 8-bit choice saved before. ImageIO writes a 16-bit image as 10-bit HEIF on the iOS 27 Simulator and macOS 27 (`PhotoEncoder`). JPEG has only 8 bits. |
| Color space of the developed copies (Display P3 or sRGB) | Offered | File Options. sRGB is converted by Core Graphics when drawing, not relabeled. |
| HDR gain map / ISO HDR (`kCGImageDestinationEncodeRequest`, `…EncodeToISOHDR`, `…EncodeToISOGainmap`) | Not offered (no-go, 0.3.0) | See "HDR gain maps" below: the files fail the fail-closed read-back, so they can't be written through the allowlist. |
| Embedded thumbnail (`kCGImageDestinationEmbedThumbnail`, `embeddedThumbnailPhotoFormat`, `rawEmbeddedThumbnailPhotoFormat`) | Fixed: off for HEIF and JPEG; each DNG holds one preview made from its own RAW data (1.1.0) | Privacy: a thumbnail is a second copy that keeps pixels after an edit. The system's thumbnail options stay off, and the allowlist has no thumbnail blocks for HEIF or JPEG. The DNG's preview is made by the app from the file's RAW data, not by the camera (`DNGPreviewWriter`, issue #131); its directory and JPEG are checked by `DNGPreviewRules`. Whether file browsers show it is device check 19 (docs/TESTING.md). |
| Preview image (`previewPhotoFormat`) | Not offered | Only in memory; the app doesn't use it. |
| Downscaled size of the HEIF and JPEG copies (`kCGImageDestinationImageMaxPixelSize`) | Offered (0.3.0) | File Options › Copy Size: Full Size (default), Half Size or Quarter Size of the RAW's width and height (`OutputSize`). The encoder draws the copy at its size with Core Graphics (high-quality interpolation) rather than passing `kCGImageDestinationImageMaxPixelSize`, so the exact size is known and EXIF `PixelXDimension`/`PixelYDimension` are set to it. The RAW keeps every pixel. Every size is in the file compatibility matrix. |
| Photo dimensions (`maxPhotoDimensions` from `activeFormat.supportedMaxPhotoDimensions`) | Offered per lens without Bayer RAW (0.3.0); fixed with Bayer RAW | Settings › Photos › Photo Size, only for a lens without Bayer RAW that reports more than one size (`Lens.photoSizeChoices`); the smallest size, the camera's own default (`AVCapturePhotoSettings.maxPhotoDimensions`), stays the default. The 24 MP size (5712 × 4284) is left out: `AVCapturePhotoOutput.h` says it "is only serviced as 24MP via deferred photo delivery", which the app turns off. A lens with Bayer RAW has no choice: 48 MP sensors give 12 MP binned Bayer RAW and no public API offers full-resolution quad-Bayer data (capability survey, item 1), and the RAW was 12 MP on every lens of the device measured (docs/PRIVACY.md, "Results"); its HEIF and JPEG are developed from that RAW, so their size is Copy Size. The larger fallback size is in the file compatibility matrix; that `maxPhotoDimensions` leaves the Bayer RAW at 12 MP, and the sizes each fallback lens reports, are device checks (docs/TESTING.md). |
| Optimize color for sharing (`kCGImageDestinationOptimizeColorForSharing`) | Not offered | The sRGB option covers the case explicitly. |
| Metadata (`AVCapturePhotoSettings.metadata`, `kCGImageDestinationMetadata`) | Fixed | Built from the allowlist (docs/PRIVACY.md); location from `LocationTagging` (issue #43). |
| Front camera (`builtInWideAngleCamera` and `builtInUltraWideCamera` at `.front`; on the iPhone Duo `builtInOuterUltraWideCamera` and `builtInInnerUltraWideCamera`; `displayVideoZoomFactorMultiplier`) | Offered (1.1.0) | Where the device reports two or more front cameras that each have a system zoom name, the lens buttons offer them while a front camera is in use (`Lens.frontChoices(in:)`), such as 0.5× Front Ultra Wide and 1× Front on the iPad Air (5th generation); 1× stays the default (`Lens.defaultFront(in:)`). Siri and Shortcuts have a Front Ultra Wide lens. On the iPad Air (5th generation) neither has Bayer RAW (front lens probe, docs/plans/notes-1.1/FL.md). The iPhone Duo's front cameras are discovered from Apple's documentation only; which one opens on each display is not yet checked on a device (docs/TESTING.md, "iPhone Duo (foldable) on a device"). |
| Orientation, mirroring (`AVCaptureConnection.videoMirrored`, Orientation tag) | Offered | Settings › Mirror Front Camera (issue #45): through the Orientation value only; the photo output's own mirroring is turned off. |
| Live Photo, depth, portrait matte, semantic mattes, camera calibration data (`livePhotoMovieFileURL`, `isDepthDataDeliveryEnabled`, `isPortraitEffectsMatteDeliveryEnabled`, `enabledSemanticSegmentationMatteTypes`, `isCameraCalibrationDataDeliveryEnabled`) | Not offered | Processed or extra data, not single-frame RAW; auxiliary images fail the read-back. |
| Shutter sound (`isShutterSoundSuppressionEnabled`) | Offered (1.1.0) | Settings › Photos › All Photo Settings › Shutter Sound, on by default since 1.2.0 (issues #128, #233); a photo taken in Video always asks for silence (1.3.0). While it is off, each photo, bracket frame and comparison photo asks for silence (`PhotoSettingsFactory`), only where the photo output reports `isShutterSoundSuppressionSupported`; `AVCapturePhotoOutput.h` says setting it elsewhere throws, and that the output reports `NO` "in jurisdictions where shutter sound production cannot be disabled". There the row is a value, Always On. On asks for nothing, so the system plays its own sound. The app ships no sound and never changes the volume (AGENTS.md, "Hearing"). Whether the system is silent with it off, and plays its sound for each photo with it on, is a device check (docs/plans/1.1.0.md, section 7, checks 1 and 2). |
| Quality prioritization (`photoQualityPrioritization`, `maxPhotoQualityPrioritization`) | Fixed `.speed` | `CapturePolicy`: the least processing for the fallback; the header documents `.balanced` and `.quality` as allowing more processing time. Its effect on Bayer RAW data isn't measured. |
| Content-aware distortion correction, geometric distortion correction, constant color, auto red-eye reduction, virtual device fusion, still image stabilization | Fixed off | Each changes pixels; RAW files aren't corrected for distortion, and the lens correction instructions they can hold correct vignetting (darker corners) (docs/PRIVACY.md). Geometric distortion correction can be turned off only where the camera reports the switch (`isGeometricDistortionCorrectionSupported`); each lens's processing note says which (issue #80, docs/PRIVACY.md, "Processing"). |
| Zero shutter lag, responsive capture (`isZeroShutterLagEnabled`, `isResponsiveCaptureEnabled`) | Fixed (`CapturePolicy`, 1.1.0, issue #179) | On for a session on a lens with Bayer RAW, where the photo output reports each supported (`ProcessingSwitches.bayerRAWSession(_:)`); off for the processed fallback and for the comparison photo. No setting. `AVCapturePhotoOutput.h`: "Zero shutter lag isn't available when using manual exposure or bracketed capture", so brackets, focus brackets and manual exposures (Astro and long exposures included) don't use it; that a flash photo doesn't is from Apple's WWDC23 session "Create a more responsive camera experience", not the header. "Responsive capture is only supported when zero shutter lag is enabled." Every RAW photo is checked to be one unprocessed Bayer frame before it is accepted (`CapturePolicy.isSingleUnprocessedFrame`); a photo that fails is not saved and turns both off for that camera until the app is closed. Not yet checked on a device (docs/TESTING.md, device check 39). |
| Fast capture prioritization, deferred delivery (`isFastCapturePrioritizationEnabled`, `isAutoDeferredPhotoDeliveryEnabled`) | Fixed off (`CapturePolicy`) | Fast capture prioritization may "automatically reduce capture quality" during rapid captures (`AVCapturePhotoOutput.h`); deferred delivery is off so the file is never processed later. |

## Exposure settings

| Setting (API) | The app | Why |
|---|---|---|
| ISO and shutter speed (`setExposureModeCustom(duration:iso:)`, `activeFormat.minISO…maxISO`, `minExposureDuration…maxExposureDuration`) | Offered | Manual controls, clamped to the active format's ranges per lens (`ControlScale`, `ManualControlSupport`). From 1.3.0 a control taken over from Auto keeps the camera's exact value, and Photo and Video each keep their own ISO, shutter and aperture (`VideoOptions.keepsExposurePerMode`). |
| Exposure modes P, A, S, I, M (iOS 27 priority modes) | Offered | Where the format reports them. |
| Exposure compensation (`exposureTargetBias`, `minExposureTargetBias…max`) | Offered | ±3 EV in thirds within the lens's range. |
| Metering (`exposureRectOfInterest`, center, spot, whole frame) | Offered | Spot and whole frame need iOS 26. |
| Focus and exposure point (`focusPointOfInterest`, `exposurePointOfInterest`) | Offered | Tap to focus and expose, with a lock (issues #35, #41, #51, #56). |
| AE lock, AF lock | Offered | |
| Exposure and white balance locked during a video (`exposureMode` and `whiteBalanceMode` `.locked`, `currentISO`, `currentExposureDuration`, `currentWhiteBalanceGains`) | Offered from 1.3.0 (issue #22), not yet checked on a device | Settings › Video › Lock Exposure and White Balance, off by default: from the start of a recording to its end, whatever the camera set by itself keeps its value. Values set or locked by hand, and focus, are left alone. Apple documents that `exposureTargetBias` still changes a locked exposure, so compensation stays available in full auto. |
| Focus position (`setFocusModeLocked(lensPosition:)`) | Offered | Where the lens supports manual focus, in 100 steps from 1.3.0 (20 before). |
| Focus range restriction (`autoFocusRangeRestriction`) | Offered (near; far since 0.3.0) | Close-Up (issues #35, #41, #51, #56) is the near limit, in full auto too. Far Focus (`.far`, "subject matter that is far from the camera", `AVCaptureDevice.h`) is in the quick-controls tray with manual controls on, with a pill; the two replace each other, since the device has one restriction; All Auto clears both. Both need autofocus and `isAutoFocusRangeRestrictionSupported`. |
| Face-driven AE/AF (`automaticallyAdjustsFaceDrivenAutoFocusEnabled`, `isFaceDrivenAutoFocusEnabled`, and the exposure equivalents) | Offered (0.3.0) | Settings › Camera › Face Detection, off by default (issue #80): on leaves the system's automatic choice (`automaticallyAdjusts…` = YES, the default); off sets `automaticallyAdjusts…` to NO and the face-driven value to NO. Each is set only where the camera supports continuous autofocus or auto exposure, because AVFoundation raises an exception otherwise, and before the focus and exposure modes, which apply it (`AVCaptureDevice.h`). Applies only while focus or exposure is automatic. |
| Optical stabilization for photos (`AVCapturePhotoBracketSettings.isLensStabilizationEnabled`) | Offered from 1.3.0, not yet checked on a device | Settings › Camera › Optical Stabilization, off by default (the maintainer's decision of 2026-12-27), where a lens has `isLensStabilizationDuringBracketedCaptureSupported`. AVFoundation takes the request only with a bracket, so a photo that asks is taken as a manual exposure bracket of one frame at the camera's current shutter and ISO; `AVCapturePhoto.lensStabilizationStatus` is off for any other photo. The lens moves and no pixel is changed. Not used with the flash, which a bracket can't fire, or for photos in Video. Exposure and focus brackets follow the switch. Device checks: docs/TESTING.md, "Optical Stabilization on a device". |
| Smooth autofocus (`isSmoothAutoFocusEnabled`) | Offered from 1.3.0, not yet checked on a device | For video only, where a lens has `isSmoothAutoFocusSupported`: Settings › Video › Smooth Autofocus, on by default. Photos always focus at the usual speed: the switch for them was removed before release (the maintainer's decision of 2026-12-28), and the package keeps it for other apps (`NopeSettings.smoothsPhotoFocus`). Apple: with it on, "the camera makes lens movements more slowly", "a behavior that you may want for video capture"; `AVCaptureDevice.h` calls it "appropriate for movie recording". It changes how the lens moves, not the file or the exposure, and applies only while focus is automatic. It is set before the focus mode, and turned off whenever the session is configured. |
| White balance temperature and tint, presets, gains (`setWhiteBalanceModeLocked(with:)`, `deviceWhiteBalanceGains`) | Offered | Temperature and tint (2500–10,000 K) are converted to gains within `maxWhiteBalanceGain`; direct gains aren't shown, because temperature and tint describe the same values. |
| White balance from a gray card (`grayWorldDeviceWhiteBalanceGains`) | Offered from 1.3.0 (issue #418), not yet checked on a device | Measure in the White Balance dial, then Set, reads the camera's gray card value for the middle of the picture once and sets it as temperature and tint, in Photo and Video. The value may lie outside the dial's 2500–10,000 K; only `maxWhiteBalanceGain` limits it. The camera gives no sign that the surface is neutral, so the app claims none. |
| Aperture (`lensAperture`, iOS 27 variable aperture) | Offered | Where the lens has more than one stop. |
| Max exposure duration in auto (`activeMaxExposureDuration`) | Offered | Fast Shutter in Settings (issues #35, #41, #51, #56): a shutter limit for auto exposure. |
| Exposure bracket (`AVCaptureManualExposureBracketedStillImageSettings`) | Offered | Bracket on the drive strip, in full auto and with Manual Controls on (docs/design/BRACKETING.md); 3, 5 or 7 frames up to `maxBracketedCapturePhotoCount`, 1/3 to 2 EV apart, darkest, metered or brightest first (the frames are requested in the order of the array); each frame a separate single-frame photo. |
| Focus bracket (`setFocusModeLocked(lensPosition:completionHandler:)`) | Offered | Bracket › Type › Focus, where `isLockingFocusWithCustomLensPositionSupported` is true (issue #90, docs/design/BRACKETING.md, section 5): 3 to 50 separate single-frame photos at evenly spaced lens positions from the nearest to the farthest set, nearest or farthest first; each photo is taken after the handler reports the position applied. Positions are the lens's own 0 to 1 scale, not distances (Apple: "a given lens position value does not correspond to an exact physical distance"); `minimumFocusDistance` is not shown until device check D5 confirms it for a lens. |
| Longest exposure (`activeFormat.maxExposureDuration`) | Offered | Through the manual shutter; the Astro helper (issue #60) starts from it. The value per lens is still to be recorded on the test devices (`docs/TESTING.md`, "Astro helper on a device"). |
| Low-light boost (`automaticallyEnablesLowLightBoostWhenAvailable`) | Not offered | Never turned on by the app; it is documented for low-light frame rates, and its effect on photos isn't measured. |
| Video stabilization (`AVCaptureConnection.preferredVideoStabilizationMode`) | Offered from 1.3.0 (issue #22), not yet checked on a device | Settings › Video › Stabilization, off by default: `.standard` or `.off`, where the format has `isVideoStabilizationModeSupported(.standard)`. It crops and warps each frame, so it is processing (decision V4). On a lens with optical stabilization, optical stabilization is used too: Apple's iOS Device Compatibility Reference (Cameras, "Optical Image Stabilization") says the property "automatically enables both optical and digital stabilization on devices supporting video OIS". Due to device limitations, video does not allow independent control of optical stabilization from digital stabilization: iOS gives an app one setting for both, and no mode is optical only: `AVCaptureVideoStabilizationMode` has off, standard, cinematic, cinematicExtended, previewOptimized, cinematicExtendedEnhanced, lowLatency and auto, and a reply under Apple's "What's new in AV Foundation Capture for iPhone 6s" (developer forums, thread 21694; the page names no author) says "There is no API to only enable the optical side." Unknown: whether optical stabilization still works with the mode off; Apple documents `.off` only as "doesn't stabilize video capture", and a recording reports nothing like a photo's `lensStabilizationStatus`. For photos, optical stabilization can be asked for alone, through a bracket. |
| Global tone mapping, video HDR, Center Stage | Not offered | Video and preview processing, not the RAW. |
| Flash and torch (`flashMode`, `setTorchModeOn(level:)`) | Offered | Issue #38: the Flash menu (the modes the photo output reports for the lens) and the Light switch in the quick-controls tray. |
| Zoom (`videoZoomFactor`) | Fixed 1.0 | Bayer RAW requires a zoom factor of 1.0 ("Bayer RAW rules", `AVCapturePhotoOutput.h`); each lens is its own button. |

## HDR gain maps: no-go (issue #57, 0.3.0)

An HDR gain map (ISO 21496-1) or an ISO HDR file (`kCGImageDestinationEncodeRequest` with
`kCGImageDestinationEncodeToISOGainmap` or `…EncodeToISOHDR`, iOS 18 and later,
`ImageIO/CGImageDestination.h`) isn't offered, because such a file can't be written through the
metadata allowlist and pass the fail-closed read-back. Measured on 2026-11-16 on the iOS 27.2
Simulator with the app's own encoder (`PhotoEncoder.encode`), a 64 × 48 half-float image with
values above 1.0, and the first-launch metadata plan, for HEIF and JPEG, in extended linear
Display P3, BT.2100 PQ and BT.2100 HLG:

- **Gain map request:** `CGImageDestinationFinalize` failed for every color space and both
  formats when `kCGImageDestinationEncodeToISOGainmap` was passed with `CGImageDestinationAddImage`:
  no file was written. ImageIO doesn't make a gain map from one HDR image this way.
- **ISO HDR request (and an HDR image without a request):** a PQ or HLG HEIF carries
  `Headroom`, `AverageLightLevelNits` and the ICC `CLL` (content light level) key, and a PQ or HLG
  JPEG carries `Headroom`. Since 1.0.0 `Headroom` is allowed in a HEIF, by name and whatever its
  value (`MetadataPlan.heifDerivedImageIOKeys`), because the iOS 26.5 Simulator's reader reports
  it on every HEIF, SDR ones included. So in a PQ or HLG HEIF the read-back reports
  `AverageLightLevelNits` and the ICC `CLL` key as unexpected ImageIO keys
  (`MetadataViolation.unexpectedImageIOKey`), and in a PQ or HLG JPEG it reports `Headroom`;
  either way the photo wouldn't be saved. Not measured: which keys an HDR HEIF reports on
  iOS 26.5, where `Headroom` alone no longer stops it. An extended linear Display P3 image is
  written as an ordinary SDR file with no gain map.
- **The RAW developer is SDR:** `CoreImageRAWRenderer` renders the DNG to 16-bit Display P3 with
  the RAW filter's default (SDR) range, so there is no HDR rendition to map. Making one needs the
  RAW filter's extended dynamic range output, which is more processing than the app's neutral
  development.
- **What it would take:** a gain map is a second (auxiliary) image in the file, `tmap` and `auxl`
  items in a HEIF and an MPF secondary image with `hdrgm` XMP in a JPEG. Each would need its own
  allowlist entries, read-back rules and a check that the Content Credentials hash covers it, all
  reviewed changes to the allowlist (AGENTS.md, "Metadata is allowlisted"), and a device check that
  Photos and other apps show it. Not tried: Core Image's `CIContext` gain map writer
  (`CIImageRepresentationOption.hdrGainMapImage`).

Owner principle: a setting that makes a file that doesn't open, or can't be checked, isn't
shipped. Revisit if the allowlist is extended for gain maps by a reviewed change.

## Files must open

Every option in File Options is encoded and opened again by `NopeDevelopTests`
(`FileOptionsEncodingTests`): each HEIF and JPEG combination of compression (each package value,
though the app now uses maximum only), bit depth (the app uses 10-bit only) and color
space opens as one image of its format, passes the metadata read-back, and has the chosen depth
and color space; each copy size opens at its size with matching EXIF pixel dimensions. The file
compatibility matrix (`FileCompatibilityTests`, issue #58) saves every option through the full
pipeline, signed and unsigned, including each copy size and a processed fallback at a larger photo
size; `theMatrixCoversEveryOption` fails when an option has no fixture. Face Detection and Far
Focus change only how the camera focuses and exposes, not what is written, so they add no file
fixture. On a device, the same combinations must open in Photos and a RAW editor before
release (docs/TESTING.md, "File options, pairing, mirroring and location").
