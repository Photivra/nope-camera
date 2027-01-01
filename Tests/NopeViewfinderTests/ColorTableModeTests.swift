import AVFoundation
import CoreImage
@_spi(NopeInternals) @testable import NopeCapture
import NopeCore
import SwiftUI
import Testing
import UIKit
import os

@testable import NopeViewfinder

/// A frame source that records each handler set on it, as the capture session's would.
final class FakeFrameSource: PreviewFrameSource, @unchecked Sendable {
    /// Whether a handler was set, for each request in order.
    private let requests = OSAllocatedUnfairLock(initialState: [Bool]())
    /// The handler set last.
    private let handler = OSAllocatedUnfairLock<PreviewFrameHandler?>(initialState: nil)

    func setPreviewFrameHandler(_ handler: PreviewFrameHandler?, for viewer: ObjectIdentifier) async {
        self.handler.withLock { $0 = handler }
        requests.withLock { $0.append(handler != nil) }
    }

    /// Whether a handler was set, for each request so far.
    var history: [Bool] { requests.withLock { $0 } }

    /// Sends a frame to the handler, if one is set.
    func send(_ frame: PreviewFrame) {
        handler.withLock { $0 }?(frame)
    }
}

/// A receiver that records the tables and frames it was given.
final class FakeReceiver: TableFrameReceiving, @unchecked Sendable {
    private let state = OSAllocatedUnfairLock(
        initialState: (tables: [ColorLookupTable?](), inputs: [ViewfinderTableInput](), frames: 0))

    func setTable(_ table: ColorLookupTable?, input: ViewfinderTableInput) {
        state.withLock {
            $0.tables.append(table)
            $0.inputs.append(input)
        }
    }

    var inputs: [ViewfinderTableInput] { state.withLock { $0.inputs } }

    func receive(_ frame: PreviewFrame) {
        state.withLock { $0.frames += 1 }
    }

    var tables: [ColorLookupTable?] { state.withLock { $0.tables } }
    var frames: Int { state.withLock { $0.frames } }
}

/// A table of a given size whose outputs are the inputs, with an optional domain.
func identityTable(size: Int = 2, minimum: Float = 0, maximum: Float = 1) throws -> ColorLookupTable {
    var entries: [ColorLookupTable.Color] = []
    let step = (maximum - minimum) / Float(size - 1)
    for blue in 0..<size {
        for green in 0..<size {
            for red in 0..<size {
                entries.append(.init(
                    red: minimum + Float(red) * step, green: minimum + Float(green) * step,
                    blue: minimum + Float(blue) * step))
            }
        }
    }
    return try ColorLookupTable(
        size: size, entries: entries, domainMinimum: .init(red: minimum, green: minimum, blue: minimum),
        domainMaximum: .init(red: maximum, green: maximum, blue: maximum))
}

/// A frame of a small pixel buffer.
func testFrame(width: Int = 4, height: Int = 2, angle: Double = 0, mirrored: Bool = false) throws -> PreviewFrame {
    var buffer: CVPixelBuffer?
    CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, nil, &buffer)
    return PreviewFrame(pixelBuffer: try #require(buffer), rotationAngle: angle, isMirrored: mirrored)
}

/// The viewfinder's color table mode (issue #350, plan 1.2.0, 5.11): the switch between the
/// preview layer and the drawn frames, the frame cap, the cube data and the geometry.
@MainActor
struct ColorTableModeTests {
    @Test func theModeIsOnOnlyWithATableOnScreen() async throws {
        let source = FakeFrameSource()
        let receiver = FakeReceiver()
        let mode = TableMode(source: source, receiver: receiver)
        let table = try identityTable()
        #expect(!mode.isActive)
        #expect(!mode.update(table: nil, isOnScreen: true))
        #expect(!mode.update(table: table, isOnScreen: false))
        #expect(mode.table == table)
        #expect(mode.update(table: table, isOnScreen: true))
        await mode.settled()
        #expect(source.history == [true])

        source.send(try testFrame())
        #expect(receiver.frames == 1)

        // The same state asks the source nothing more.
        #expect(mode.update(table: table, isOnScreen: true))
        #expect(!mode.update(table: table, isOnScreen: false))
        #expect(!mode.update(table: nil, isOnScreen: false))
        await mode.settled()
        #expect(source.history == [true, false])
        // The receiver got each new table once.
        #expect(receiver.tables == [table, nil])
    }

    @Test func requestsReachTheSourceInOrder() async throws {
        let source = FakeFrameSource()
        let mode = TableMode(source: source, receiver: FakeReceiver())
        let table = try identityTable()
        for _ in 0..<5 {
            mode.update(table: table, isOnScreen: true)
            mode.update(table: table, isOnScreen: false)
        }
        mode.update(table: table, isOnScreen: true)
        await mode.settled()
        #expect(source.history == [true, false, true, false, true, false, true, false, true, false, true])
    }

    @Test func aNewTableReplacesTheOldOneWithoutAskingForFramesAgain() async throws {
        let source = FakeFrameSource()
        let receiver = FakeReceiver()
        let mode = TableMode(source: source, receiver: receiver)
        let first = try identityTable()
        let second = try identityTable(size: 3)
        mode.update(table: first, isOnScreen: true)
        mode.update(table: second, isOnScreen: true)
        await mode.settled()
        #expect(receiver.tables == [first, second])
        #expect(source.history == [true])
    }

    /// The same table read another way is given to the renderer again (issue #393).
    @Test func aNewInputReachesTheReceiver() async throws {
        let receiver = FakeReceiver()
        let mode = TableMode(source: FakeFrameSource(), receiver: receiver)
        let table = try identityTable()
        mode.update(table: table, isOnScreen: true)
        mode.update(table: table, input: .recordedSignal, isOnScreen: true)
        mode.update(table: table, input: .recordedSignal, isOnScreen: true)
        await mode.settled()
        #expect(receiver.inputs == [.displayedColor, .recordedSignal])
        #expect(receiver.tables == [table, table] && mode.input == .recordedSignal)
    }

    /// The bytes of the one color a frame of a single color is drawn in, blue, green, red, alpha.
    func drawnColor(_ color: [UInt8], input: ViewfinderTableInput, space: CFString, table: ColorLookupTable) throws -> [UInt8] {
        let frame = try testFrame()
        CVPixelBufferLockBaseAddress(frame.pixelBuffer, [])
        let base = try #require(CVPixelBufferGetBaseAddress(frame.pixelBuffer))
        for row in 0..<2 {
            for column in 0..<4 {
                for (index, value) in color.enumerated() {
                    base.storeBytes(
                        of: value, toByteOffset: row * CVPixelBufferGetBytesPerRow(frame.pixelBuffer) + column * 4 + index,
                        as: UInt8.self)
                }
            }
        }
        CVPixelBufferUnlockBaseAddress(frame.pixelBuffer, [])
        // Tagged with a color space of its own, as a camera's frame is.
        CVBufferSetAttachment(
            frame.pixelBuffer, kCVImageBufferCGColorSpaceKey, try #require(CGColorSpace(name: CGColorSpace.displayP3)),
            .shouldPropagate)
        let image = TableFrameGeometry.image(
            for: frame, cube: TableCubeData.make(from: table), input: input, area: CGSize(width: 4, height: 2))
        var pixel = [UInt8](repeating: 0, count: 4)
        CIContext().render(
            image, toBitmap: &pixel, rowBytes: 4, bounds: CGRect(x: 1, y: 1, width: 1, height: 1), format: .BGRA8,
            colorSpace: CGColorSpace(name: space))
        return pixel
    }

    /// A table for the recorded signal gets the frame's own values, whatever color space the frame
    /// is tagged with, and its output is Rec. 709: with the identity table and a Rec. 709 output
    /// the values come back. The displayed color is converted from the frame's space first.
    @Test func aRecordedSignalReachesTheTableUnconverted() throws {
        let color: [UInt8] = [40, 90, 200, 255]
        let table = try identityTable(size: 33)
        let recorded = try drawnColor(color, input: .recordedSignal, space: CGColorSpace.itur_709, table: table)
        #expect(zip(recorded, color).allSatisfy { abs(Int($0) - Int($1)) <= 1 }, "\(recorded)")
        let displayed = try drawnColor(color, input: .displayedColor, space: CGColorSpace.sRGB, table: table)
        #expect(zip(displayed, color).contains { abs(Int($0) - Int($1)) > 1 }, "\(displayed)")
    }

    /// A table made for an sRGB screen gets the same values, and its output is drawn as sRGB.
    @Test func aTableForAnSRGBScreenIsDrawnAsSRGB() throws {
        let color: [UInt8] = [40, 90, 200, 255]
        let table = try identityTable(size: 33)
        let drawn = try drawnColor(color, input: .recordedSignalToSRGB, space: CGColorSpace.sRGB, table: table)
        #expect(zip(drawn, color).allSatisfy { abs(Int($0) - Int($1)) <= 1 }, "\(drawn)")
        #expect(ViewfinderTableInput.recordedSignal.outputColorSpace == CGColorSpace.itur_709)
        #expect(ViewfinderTableInput.recordedSignalToSRGB.outputColorSpace == CGColorSpace.sRGB)
    }

    /// The kernel gives what the package's own tetrahedral lookup does, in every one of a cell's six
    /// tetrahedra and at the table's ends, and a wrong axis or a trilinear lookup would show.
    @Test(arguments: [
        SIMD3<Float>(0.9, 0.6, 0.3), SIMD3(0.9, 0.3, 0.6), SIMD3(0.6, 0.9, 0.3), SIMD3(0.3, 0.9, 0.6),
        SIMD3(0.6, 0.3, 0.9), SIMD3(0.3, 0.6, 0.9), SIMD3(0.4, 0.4, 0.4), SIMD3(0, 0, 0), SIMD3(1, 1, 1),
        SIMD3(1.5, -0.5, 0.25), SIMD3(0.51, 0.02, 0.77),
    ])
    func theKernelIsTheTetrahedralLookup(color: SIMD3<Float>) throws {
        let kernel = try #require(TetrahedralTableKernel.kernel)
        // Outputs with no pattern, so neighboring points differ much.
        let size = 5
        let entries = (0..<size * size * size).map { index in
            ColorLookupTable.Color(
                red: Float((index * 37) % 101) / 100, green: Float((index * 59) % 103) / 102,
                blue: Float((index * 83) % 107) / 106)
        }
        let table = try ColorLookupTable(size: size, entries: entries)
        let input = [color.x, color.y, color.z, 1]
        let picture = CIImage(
            bitmapData: input.withUnsafeBytes { Data($0) }, bytesPerRow: 16, size: CGSize(width: 1, height: 1),
            format: .RGBAf, colorSpace: nil)
        let looked = try #require(
            TetrahedralTableKernel.looked(picture, cube: TableCubeData.make(from: table), kernel: kernel))
        #expect(looked.extent == picture.extent)
        var drawn = [Float](repeating: 0, count: 4)
        CIContext(options: [.workingColorSpace: NSNull(), .workingFormat: CIFormat.RGBAf]).render(
            looked, toBitmap: &drawn, rowBytes: 16, bounds: looked.extent, format: .RGBAf, colorSpace: nil)
        let clamped = color.clamped(lowerBound: SIMD3(repeating: 0), upperBound: SIMD3(repeating: 1))
        let expected = table.color(for: .init(red: clamped.x, green: clamped.y, blue: clamped.z))
        #expect(abs(drawn[0] - expected.red) < 1e-4, "\(drawn) \(expected)")
        #expect(abs(drawn[1] - expected.green) < 1e-4, "\(drawn) \(expected)")
        #expect(abs(drawn[2] - expected.blue) < 1e-4, "\(drawn) \(expected)")
        #expect(drawn[3] == 1)
    }

    /// Compiling the kernel is asked for ahead of drawing, so no frame waits for it.
    @Test func theKernelIsReadyOnceItIsPrepared() async {
        await withCheckedContinuation { continuation in
            TetrahedralTableKernel.prepare { continuation.resume() }
        }
        #expect(TetrahedralTableKernel.ready != nil)
    }

    /// Without the kernel the picture still goes through the table, with `CIColorCube`.
    @Test func withoutTheKernelCoreImagesOwnLookupIsUsed() throws {
        #expect(TetrahedralTableKernel.make(from: "not Metal") == nil)
        let picture = CIImage(color: CIColor(red: 0.2, green: 0.4, blue: 0.6)).cropped(to: CGRect(x: 0, y: 0, width: 2, height: 2))
        let cube = TableCubeData.make(from: try identityTable())
        let looked = try #require(TableFrameGeometry.looked(picture, cube: cube, input: .recordedSignal, kernel: nil))
        #expect(looked.extent == picture.extent)
    }

    @Test func theFrameRateIsCapped() {
        #expect(TableFrameRate.interval(isLowPowerMode: false, heat: .nominal) == 1.0 / 60)
        #expect(TableFrameRate.interval(isLowPowerMode: false, heat: .fair) == 1.0 / 60)
        #expect(TableFrameRate.interval(isLowPowerMode: true, heat: .nominal) == 1.0 / 30)
        #expect(TableFrameRate.interval(isLowPowerMode: false, heat: .serious) == 1.0 / 30)
        #expect(TableFrameRate.interval(isLowPowerMode: false, heat: .critical) == 1.0 / 30)
    }

    /// The times of the frames drawn in ten seconds of a camera whose frames come early and late in
    /// turn.
    private func drawn(cameraRate: Double, interval: Double, unevenness: Double) -> [Double] {
        var pacer = FramePacer()
        let shifts = [0, -1, 1, -0.5, 0.5, 1, -1]
        return (0..<Int(cameraRate * 10)).compactMap { index in
            let time = 100 + Double(index) / cameraRate + shifts[index % shifts.count] * unevenness
            return pacer.shouldDraw(at: time, interval: interval) ? time : nil
        }
    }

    /// A camera no faster than the cap has every frame drawn, as the preview layer shows it, also when
    /// its frames are uneven.
    @Test(arguments: [24.0, 25, 30, 50, 60], [0, 0.0001, 0.001, 0.002])
    func aCameraUpToTheCapLosesNoFrame(rate: Double, unevenness: Double) {
        let times = drawn(cameraRate: rate, interval: TableFrameRate.normalInterval, unevenness: unevenness)
        #expect(times.count == Int(rate * 10))
    }

    /// At the reduced rate, a camera at 30 frames a second still loses none.
    @Test(arguments: [24.0, 25, 30])
    func theReducedRateKeepsThirtyFrames(rate: Double) {
        let times = drawn(cameraRate: rate, interval: TableFrameRate.reducedInterval, unevenness: 0.001)
        #expect(times.count == Int(rate * 10))
    }

    /// A camera at twice or four times the cap is held to it, evenly.
    @Test(arguments: [
        (120.0, TableFrameRate.normalInterval), (240.0, TableFrameRate.normalInterval),
        (60.0, TableFrameRate.reducedInterval),
    ])
    func aFasterCameraIsHeldToTheCap(rate: Double, interval: Double) {
        let times = drawn(cameraRate: rate, interval: interval, unevenness: 0.0001)
        #expect(times.count == Int((10 / interval).rounded()))
        for (time, next) in zip(times, times.dropFirst()) { #expect(abs(next - time - interval) <= 0.00021) }
    }

    /// One late frame doesn't cost the next; after a pause nothing is made up for, and a clock that
    /// went back doesn't stop the picture.
    @Test func aLateFrameAPauseOrAnotherClockKeepsThePace() {
        var pacer = FramePacer()
        let draws = [0, 1.5, 2, 2.5, 10, 10.5, 11, 3, 3.5, 4].map { pacer.shouldDraw(at: $0, interval: 1) }
        #expect(draws == [true, true, true, false, true, false, true, true, false, true])
    }

    @Test func theCubeDataIsTheEntriesAsFloatTexels() throws {
        let entries = (0..<8).map { ColorLookupTable.Color(red: Float($0), green: 0.5, blue: -2) }
        let table = try ColorLookupTable(size: 2, entries: entries)
        let cube = TableCubeData.make(from: table)
        #expect(cube.size == 2)
        #expect(cube.data.count == 8 * 16)
        let floats = stride(from: 0, to: cube.data.count, by: 4).map { offset in
            Float(bitPattern: cube.data[offset..<offset + 4].reversed().reduce(0) { $0 << 8 | UInt32($1) })
        }
        #expect(Array(floats[0..<8]) == [0, 0.5, -2, 1, 1, 0.5, -2, 1])
        #expect(floats[28] == 7)
    }

    @Test func aTableWithAnotherDomainIsSampledOverZeroToOne() throws {
        // The domain is -1 to 1 and the outputs equal the inputs, so over 0 to 1 the samples
        // are 0, 0.5 and 1.
        let table = try identityTable(size: 3, minimum: -1, maximum: 1)
        let colors = table.unitDomainEntries
        #expect(colors.count == 27)
        #expect(colors[0] == .init(red: 0, green: 0, blue: 0))
        #expect(colors[1] == .init(red: 0.5, green: 0, blue: 0))
        #expect(colors[26] == .init(red: 1, green: 1, blue: 1))
        #expect(TableCubeData.make(from: table).data.count == 27 * 16)
    }

    @Test func framesTurnAsTheViewfinderDoes() {
        #expect(TableFrameGeometry.exifOrientation(rotationAngle: 0) == 1)
        #expect(TableFrameGeometry.exifOrientation(rotationAngle: 90) == 6)
        #expect(TableFrameGeometry.exifOrientation(rotationAngle: 180) == 3)
        #expect(TableFrameGeometry.exifOrientation(rotationAngle: 270) == 8)
        #expect(TableFrameGeometry.exifOrientation(rotationAngle: 360) == 1)
        #expect(TableFrameGeometry.exifOrientation(rotationAngle: -90) == 8)
        #expect(TableFrameGeometry.exifOrientation(rotationAngle: 89) == 6)
        #expect(TableFrameGeometry.mirroredOrientation == 2)
    }

    @Test func thePictureFitsWholeAndCentered() {
        let wide = TableFrameGeometry.aspectFit(CGRect(x: 0, y: 0, width: 400, height: 300), in: CGSize(width: 200, height: 300))
        #expect(wide == CGAffineTransform(a: 0.5, b: 0, c: 0, d: 0.5, tx: 0, ty: 75))
        let tall = TableFrameGeometry.aspectFit(CGRect(x: 10, y: 20, width: 300, height: 400), in: CGSize(width: 600, height: 400))
        #expect(tall == CGAffineTransform(a: 1, b: 0, c: 0, d: 1, tx: 140, ty: -20))
        #expect(TableFrameGeometry.aspectFit(.zero, in: CGSize(width: 10, height: 10)) == .identity)
        #expect(TableFrameGeometry.aspectFit(CGRect(x: 0, y: 0, width: 5, height: 0), in: CGSize(width: 10, height: 10)) == .identity)
    }

    @Test func theDrawnPictureFillsTheArea() throws {
        let cube = TableCubeData.make(from: try identityTable())
        let area = CGSize(width: 30, height: 20)
        for mirrored in [false, true] {
            let image = TableFrameGeometry.image(
                for: try testFrame(width: 4, height: 2, angle: 90, mirrored: mirrored), cube: cube, area: area)
            #expect(image.extent == CGRect(origin: .zero, size: area))
        }
    }

    /// Where Core Image can't look the frame up, here in a table with no data, the frame is drawn
    /// without it, and still fills the area.
    @Test func aFrameIsDrawnWithoutATableCoreImageRefuses() throws {
        let area = CGSize(width: 30, height: 20)
        let image = TableFrameGeometry.image(for: try testFrame(), cube: (size: 0, data: Data()), area: area)
        #expect(image.extent == CGRect(origin: .zero, size: area))
    }

    @Test func theEnvironmentCarriesTheTable() throws {
        let table = try identityTable()
        var values = EnvironmentValues()
        #expect(values.viewfinderColorTable == nil)
        values.viewfinderColorTable = table
        #expect(values.viewfinderColorTable == table)
        #expect(values.viewfinderColorTableInput == .displayedColor)
        values.viewfinderColorTableInput = .recordedSignal
        #expect(values.viewfinderColorTableInput == .recordedSignal)
        _ = Color.clear.viewfinderColorTable(table)
        _ = Color.clear.viewfinderColorTable(table, input: .recordedSignal)
    }

    @Test func aHostSwitchesBetweenTheLayerAndTheDrawnFrames() async throws {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        let host = ScreenHost(source: source)
        host.show(true)
        let layerView = try #require(host.subviews.compactMap { $0 as? PreviewLayerView }.first)
        #expect(host.tableMode == nil)

        host.colorTable = try identityTable()
        // The Simulator and every supported device have Metal.
        let mode = try #require(host.tableMode)
        let tableView = try #require(host.tableView)
        #expect(host.isTableModeActive)
        #expect(layerView.isHidden)
        #expect(!tableView.isHidden)
        #expect(tableView.superview === host)
        await mode.settled()
        #expect(source.frameFeed.wantsFrames)

        // Leaving the screen stops the frames and shows the layer again.
        host.show(false)
        host.updateTableMode()
        #expect(!host.isTableModeActive)
        await mode.settled()
        #expect(!source.frameFeed.wantsFrames)

        host.show(true)
        host.updateTableMode()
        #expect(host.isTableModeActive)
        host.colorTable = nil
        #expect(!host.isTableModeActive)
        #expect(!layerView.isHidden)
        #expect(tableView.isHidden)
        // Setting the same table again changes nothing.
        host.colorTable = nil
        #expect(!host.isTableModeActive)
        await mode.settled()
        #expect(!source.frameFeed.wantsFrames)
    }

    /// The Light Meter's picture opens over the camera's and closes, with a picture style on in
    /// both: the camera's picture must keep getting frames.
    @Test func theCameraKeepsItsFramesWhenThePictureOverItCloses() async throws {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        let table = try identityTable()
        let camera = ScreenHost(source: source)
        camera.show(true)
        camera.colorTable = table
        let cameraMode = try #require(camera.tableMode)
        await cameraMode.settled()

        let meter = ScreenHost(source: source)
        meter.show(true)
        meter.colorTable = table
        let meterMode = try #require(meter.tableMode)
        await meterMode.settled()
        #expect(source.frameFeed.wantsFrames)

        meter.show(false)
        meter.updateTableMode()
        await meterMode.settled()
        #expect(!meter.isTableModeActive)
        #expect(camera.isTableModeActive)
        #expect(source.frameFeed.wantsFrames)
        #expect(source.frameFeed.deliver(try testFrame()))

        camera.colorTable = nil
        await cameraMode.settled()
        #expect(!source.frameFeed.wantsFrames)
    }

    /// A page that opens with a style on makes its drawing view inside the page's animation; the
    /// picture must not grow from nothing at the top left corner.
    @Test func theDrawnPictureTakesItsSizeWithoutAnimating() async throws {
        let host = ScreenHost(source: CaptureSessionPreviewSource(session: AVCaptureSession()))
        host.frame = CGRect(x: 0, y: 0, width: 90, height: 120)
        host.show(true)
        let table = try identityTable()
        UIView.animate(withDuration: 1) { host.colorTable = table }
        let tableView = try #require(host.tableView)
        #expect(tableView.frame == host.bounds)
        #expect((tableView.layer.animationKeys() ?? []).isEmpty)
        host.colorTable = nil
        await host.tableMode?.settled()
    }

    @Test func aHostWithANewSourceStartsAFreshMode() async throws {
        let first = CaptureSessionPreviewSource(session: AVCaptureSession())
        let second = CaptureSessionPreviewSource(session: AVCaptureSession())
        let host = ScreenHost(source: first)
        host.show(true)
        host.colorTable = try identityTable()
        let firstMode = try #require(host.tableMode)
        host.source = second
        let secondMode = try #require(host.tableMode)
        #expect(firstMode !== secondMode)
        await firstMode.settled()
        await secondMode.settled()
        #expect(!first.frameFeed.wantsFrames)
        #expect(second.frameFeed.wantsFrames)
        // The layer the host adopts while the mode is on stays hidden.
        #expect(host.subviews.compactMap { $0 as? PreviewLayerView }.allSatisfy { $0.isHidden })
        host.colorTable = nil
        await secondMode.settled()
    }

    @Test func theRendererDrawsNothingWithoutATableOrAnArea() throws {
        let view = TableFrameView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        let renderer = try #require(TableFrameRenderer(layer: view.metalLayer))
        #expect(renderer.layer === view.metalLayer)
        #expect(!view.metalLayer.framebufferOnly)
        let frame = try testFrame()
        renderer.receive(frame)
        renderer.setTable(try identityTable(), input: .displayedColor)
        renderer.receive(frame)
        var sizes: [CGSize] = []
        view.onResize = { sizes.append($0) }
        view.layoutSubviews()
        #expect(sizes.count == 1)
        renderer.setDrawableSize(CGSize(width: 20, height: 10))
        #expect(view.metalLayer.drawableSize == CGSize(width: 20, height: 10))
        // With a table and an area, a frame is drawn; a second one at once is over the cap.
        renderer.receive(frame)
        renderer.receive(frame)
        renderer.setTable(nil, input: .displayedColor)
        renderer.receive(frame)
    }

    /// A frame the GPU gave up on has the next ones drawn with a new command queue; one that was drawn,
    /// and a late failure of the old queue, change nothing.
    @Test func aFailedFrameRenewsWhatTheNextAreDrawnWith() throws {
        let view = TableFrameView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        let renderer = try #require(TableFrameRenderer(layer: view.metalLayer))
        let later = ProcessInfo.processInfo.systemUptime + 10
        renderer.frameEnded(0, hasFailed: false, at: later)
        #expect(renderer.drawerNumber == 0)
        renderer.frameEnded(0, hasFailed: true, at: later)
        #expect(renderer.drawerNumber == 1)
        renderer.frameEnded(0, hasFailed: true, at: later + 10)
        #expect(renderer.drawerNumber == 1)
        // The new one takes frames.
        renderer.setTable(try identityTable(), input: .displayedColor)
        renderer.setDrawableSize(CGSize(width: 20, height: 10))
        renderer.receive(try testFrame())
        #expect(renderer.drawerNumber == 1)
    }

    /// Metal's own word on a command buffer is what counts: one that completed is no failure.
    @Test func aCompletedCommandBufferIsNoFailure() throws {
        let renderer = try #require(TableFrameRenderer(layer: TableFrameView().metalLayer))
        let buffer = try #require(renderer.layer.device?.makeCommandQueue()?.makeCommandBuffer())
        buffer.commit()
        buffer.waitUntilCompleted()
        renderer.completion(of: 0)(buffer)
        #expect(buffer.status == .completed && renderer.drawerNumber == 0)
    }

    /// The table's data is built when it is first needed, not when it is set, and is then kept
    /// (issue #405).
    @Test func theRendererBuildsATablesDataOnce() throws {
        let renderer = try #require(TableFrameRenderer(layer: TableFrameView().metalLayer))
        #expect(renderer.currentCube()?.cube.size == nil)
        let table = try identityTable()
        renderer.setTable(table, input: .recordedSignal)
        let first = try #require(renderer.currentCube())
        let second = try #require(renderer.currentCube())
        #expect(first.cube.size == table.size && first.cube.data == table.cubeData && first.input == .recordedSignal)
        #expect(second.cube.data == first.cube.data)
        renderer.setTable(nil, input: .displayedColor)
        #expect(renderer.currentCube()?.cube.size == nil)
    }

    @Test func theRepresentableCarriesTheTable() throws {
        let source = CaptureSessionPreviewSource(session: AVCaptureSession())
        let table = try identityTable()
        let host = PreviewHost(source: source, colorTable: table)
        #expect(host.colorTable == table && host.tableInput == .displayedColor)
        #expect(PreviewHost(source: source, colorTable: table, tableInput: .recordedSignal).tableInput == .recordedSignal)
        _ = CameraPreviewView(source: source).body
    }

    @Test func aHostGivesTheModeTheTableAndItsInput() async throws {
        let host = ScreenHost(source: CaptureSessionPreviewSource(session: AVCaptureSession()))
        host.show(true)
        let table = try identityTable()
        host.setTable(table, input: .recordedSignal)
        let mode = try #require(host.tableMode)
        #expect(mode.table == table && mode.input == .recordedSignal)
        host.setTable(table, input: .displayedColor)
        #expect(mode.table == table && mode.input == .displayedColor)
        host.setTable(nil, input: .displayedColor)
        #expect(!host.isTableModeActive)
        await mode.settled()
    }
}
