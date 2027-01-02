import NopeCore
import SwiftUI

/// The sound on the camera in Video (docs/design/release-1.3.md, sections 4 and 4a): the level
/// meter while sound is recorded, or "No sound", at the picture's top leading corner. It shows
/// before and during a recording, and not in clean view.
struct SoundStatusView: View {
    /// Video's state.
    let video: VideoModel

    /// Whether the meter lies on the picture's lower edge, so a clipped meter's target grows upwards.
    let isAtLowerEdge: Bool

    /// Removes the clip mark.
    let clearClipping: () -> Void

    /// Creates the view.
    ///
    /// - Parameters:
    ///   - video: Video's state.
    ///   - isAtLowerEdge: Whether the meter lies on the picture's lower edge.
    ///   - clearClipping: Removes the clip mark.
    init(video: VideoModel, isAtLowerEdge: Bool = false, clearClipping: @escaping () -> Void) {
        self.video = video
        self.isAtLowerEdge = isAtLowerEdge
        self.clearClipping = clearClipping
    }

    /// What is shown.
    enum Content: Equatable {
        /// The camera isn't recording video, or its first levels haven't come yet.
        case nothing
        /// The meter.
        case meter
        /// "No sound".
        case noSound
    }

    /// Chooses what is shown from what the camera is configured to record, so it agrees with the
    /// file.
    ///
    /// - Parameters:
    ///   - plan: What the camera is configured to record, or `nil`.
    ///   - hasLevels: Whether the meter has a level.
    /// - Returns: What to show.
    static func content(plan: VideoPlan?, hasLevels: Bool) -> Content {
        guard let plan else { return .nothing }
        guard plan.recordsSound else { return .noSound }
        return hasLevels ? .meter : .nothing
    }

    /// The meter or "No sound", on a solid backing.
    var body: some View {
        switch Self.content(plan: video.plan, hasLevels: !video.sound.meter.channels.isEmpty) {
        case .nothing: EmptyView()
        case .meter: SoundMeterView(meter: video.sound.meter, isAtLowerEdge: isAtLowerEdge, clearClipping: clearClipping)
        case .noSound:
            Label { SoundText.noSound } icon: { Image(systemName: "microphone.slash") }
                .font(NopeFont.pill)
                .foregroundStyle(NopeColor.label)
                .padding(.horizontal, NopeSpace.s)
                .frame(minHeight: NopeSize.pill)
                .nopeBackground(.backing, in: Capsule())
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("noSound")
                .allowsHitTesting(false)
        }
    }
}

/// The level meter: a thin bar for each channel with its marks and its peak line, and "Clipped"
/// after the sound clipped. Clipping is a filled block with "!" and a word, never color alone.
struct SoundMeterView: View {
    /// The levels.
    let meter: SoundMeter

    /// Whether the meter lies on the picture's lower edge, so a clipped meter's target grows upwards.
    let isAtLowerEdge: Bool

    /// Removes the clip mark.
    let clearClipping: () -> Void

    /// Whether night mode is on: the marks are then white, shown as the full night red, because
    /// the secondary gray is 2.85:1 on black there, below the 3:1 a symbol needs.
    @Environment(\.isNightMode) private var isNightMode

    /// A bar's length, in points, without the clip block.
    static let barLength: CGFloat = 96

    /// A bar's thickness, in points.
    static let barThickness: CGFloat = 4

    /// The width of a mark and of the peak line, in points.
    static let lineWidth: CGFloat = 2

    /// The width of the clip block, in points.
    static let clipWidth: CGFloat = 14

    /// The levels marked on the bars, in dBFS. They have no numbers on the camera.
    static let marks = [SoundMeter.mark, 0]

    /// Creates the meter.
    ///
    /// - Parameters:
    ///   - meter: The levels.
    ///   - isAtLowerEdge: Whether the meter lies on the picture's lower edge.
    ///   - clearClipping: Removes the clip mark.
    init(meter: SoundMeter, isAtLowerEdge: Bool = false, clearClipping: @escaping () -> Void) {
        self.meter = meter
        self.isAtLowerEdge = isAtLowerEdge
        self.clearClipping = clearClipping
    }

    /// The bars on their backing. Only a clipped meter takes taps, in a target of 44 points;
    /// otherwise a tap there focuses, as on the rest of the picture.
    var body: some View {
        HStack(spacing: NopeSpace.xs) {
            VStack(spacing: NopeSpace.xxs) {
                ForEach(meter.channels.indices, id: \.self) { index in
                    bar(meter.channels[index])
                }
            }
            if meter.isClipped {
                SoundText.clipped
                    .font(NopeFont.pill)
                    .foregroundStyle(NopeColor.label)
            }
        }
        .padding(.horizontal, NopeSpace.s)
        .frame(minHeight: NopeSize.pill)
        .nopeBackground(.backing, in: RoundedRectangle(cornerRadius: NopeRadius.small))
        .frame(minHeight: meter.isClipped ? NopeSize.minTarget : nil, alignment: isAtLowerEdge ? .bottom : .top)
        .contentShape(.rect)
        .onTapGesture(perform: clearClipping)
        .allowsHitTesting(meter.isClipped)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(SoundText.meterName)
        .accessibilityValue(Text(verbatim: SoundText.value(meter.loudness)))
        .accessibilityAddTraits(Self.traits(isClipped: meter.isClipped))
        // The tap's equal for Voice Control, Switch Control and a keyboard, which reach buttons:
        // "Tap Clipped" answers to the word on the meter (AGENTS.md, "Voice Control, Switch
        // Control and Full Keyboard Access").
        .accessibilityInputLabels(meter.isClipped ? [SoundText.meterName, SoundText.clipped] : [SoundText.meterName])
        .accessibilityAction { if meter.isClipped { clearClipping() } }
        .accessibilityActions {
            if meter.isClipped { Button(action: clearClipping) { SoundText.clearClipped } }
        }
        .accessibilityIdentifier("soundMeter")
        // VoiceOver hears a clip once, when the mark appears: the mark stays for those who see it,
        // and the meter's value says it only when asked (AGENTS.md, "VoiceOver": the viewfinder
        // announces warnings). Low priority, so it never cuts off "Recording started."
        .onChange(of: meter.isClipped) { _, isClipped in
            guard let words = Self.announcement(isClipped: isClipped) else { return }
            var announcement = AttributedString(words)
            announcement.accessibilitySpeechAnnouncementPriority = .low
            AccessibilityNotification.Announcement(announcement).post()
        }
    }

    /// The meter's traits: its value changes often, and while it says "Clipped" it is a button,
    /// whose press removes the mark, so Voice Control, Switch Control and Full Keyboard Access
    /// reach what a tap does.
    ///
    /// - Parameter isClipped: Whether the meter shows the clip mark.
    /// - Returns: The traits.
    static func traits(isClipped: Bool) -> AccessibilityTraits {
        isClipped ? [.updatesFrequently, .isButton] : .updatesFrequently
    }

    /// What VoiceOver says when the clip mark changes: the sound clipped, or nothing when the mark
    /// is removed.
    ///
    /// - Parameter isClipped: Whether the meter shows the clip mark now.
    /// - Returns: The announcement, or `nil` for none.
    static func announcement(isClipped: Bool) -> String? {
        isClipped ? SoundText.clippedAnnouncement : nil
    }

    /// One channel's bar.
    ///
    /// - Parameter channel: Its levels.
    private func bar(_ channel: SoundMeter.Channel) -> some View {
        HStack(spacing: 0) {
            ZStack(alignment: .leading) {
                Capsule().fill(NopeColor.controlFill)
                Capsule()
                    .fill(NopeColor.label)
                    .frame(width: Self.barLength * SoundMeter.fraction(of: channel.level))
                ForEach(Self.marks, id: \.self) { line(at: $0, color: isNightMode ? NopeColor.label : NopeColor.labelSecondary) }
                line(at: channel.held, color: NopeColor.label)
                    .opacity(channel.held > SoundMeter.floor ? 1 : 0)
            }
            .frame(width: Self.barLength, height: Self.barThickness)
            clipBlock
        }
    }

    /// The end of the bar: filled, with "!", once the sound clipped. Its room is always there, so
    /// the bars don't move.
    private var clipBlock: some View {
        Image(systemName: "exclamationmark")
            .resizable()
            .scaledToFit()
            .foregroundStyle(NopeColor.markInk)
            .padding(1)
            .frame(width: Self.clipWidth, height: Self.barThickness * 2)
            .background(NopeColor.warningFill)
            .opacity(meter.isClipped ? 1 : 0)
    }

    /// A line across a bar.
    ///
    /// - Parameters:
    ///   - level: Where, in dBFS.
    ///   - color: Its color.
    private func line(at level: Double, color: Color) -> some View {
        Rectangle()
            .fill(color)
            .frame(width: Self.lineWidth, height: Self.barThickness * 2)
            // Padding, not an offset, so it follows the reading direction as the bar does.
            .padding(.leading, (Self.barLength - Self.lineWidth) * SoundMeter.fraction(of: level))
    }
}
