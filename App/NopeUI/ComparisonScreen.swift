import NopeCore
import SwiftUI

/// The compare view of the comparison shot (issue #55): the app's photo and the phone's fully
/// processed version of almost the same moment, with a divider to slide between them, and their
/// metadata side by side.
///
/// It covers the whole screen while `CameraModel.comparison` is presented. It opens on the
/// pictures (the divider, a choice of the app's photo only, split or phone only, and zoom); its Details
/// button pushes a native list of what each side is and the metadata, grouped by how it differs.
/// Each side says exactly what it is: its name on the pictures, and in words at the top of Details.
///
/// Privacy: the phone's version is shown only here and is never saved, shared or copied: the view
/// has no save, share or copy control, its text can't be selected, and its contents are hidden
/// while the app isn't the active app, so the app switcher's snapshot doesn't show them. Done
/// sends `ComparisonIntent.close`, which discards both pictures and the list.
struct ComparisonScreen: View {
    /// The camera model, whose comparison is shown.
    let model: CameraModel

    /// Whether night mode is on, so the privacy cover's mark is red.
    @Environment(\.isNightMode) private var isNightMode

    /// The space a side between Details and the edges of its glass, outside Night Mode, in
    /// points: the default button style's inset, which the plain style (kept for the 44-point
    /// target in Night Mode) leaves out (`testCompareBarButtonsAreReadable` measures the glass).
    static let detailsGlassInset: CGFloat = 4

    /// Creates the compare view.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The content for the comparison's state, hidden in the background.
    var body: some View {
        content
            // Privacy: neither picture in the app switcher's snapshot while the scene isn't
            // active (issue #136).
            .privacyCover(.comparison, isNightMode: isNightMode)
            .accessibilityIdentifier("Comparison")
    }

    /// The content for the comparison's state.
    @ViewBuilder private var content: some View {
        switch model.comparison.state {
        case .ready(let result):
            ComparisonNavigation(close: close) {
                ComparisonPicturesView(result: result)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            NavigationLink {
                                ComparisonDetailsPage(result: result, close: close)
                            } label: {
                                // The word, as the design draws it (docs/design/screens/
                                // sheet-compare.png) and the manual names it ("Tap Details"), in
                                // the screen's text color, not the tint: the tint, with Standard,
                                // drew the icon that was here at 1.39:1 on the dark glass
                                // (`testCompareBarButtonsAreReadable`; the "?" in HB.md). In Night
                                // Mode, in the night red, as the night back button and "?": on a
                                // real iPad the system drew the "?" outside Night Mode's red
                                // multiply (issue 30 of the 1.1 device findings; the Simulator
                                // draws it inside, so `testNightBarsInCompare` guards this only
                                // on a device). Bar text doesn't
                                // grow with Dynamic Type; the Large Content Viewer shows it.
                                ComparisonText.details
                                    .foregroundStyle(isNightMode ? AnyShapeStyle(NopeColor.night) : NopeColor.primaryStyle)
                                    .tint(isNightMode ? NopeColor.night : nil)
                                    .fixedSize()
                                    // On the glass, an inset a side, as the default button style
                                    // gives: the plain style has none, and the word sat 4.7 to 6
                                    // points from the capsule's ends. In Night Mode, without the
                                    // glass, none, so the word starts on the bar's margin.
                                    .padding(.horizontal, isNightMode ? 0 : Self.detailsGlassInset)
                                    // As wide as the word, which is wider than 44 points, and
                                    // 44 points high: in Night Mode, without the glass, the
                                    // word's own frame is the target.
                                    .frame(minHeight: NopeSize.minTarget)
                                    .contentShape(.rect)
                                    .accessibilityShowsLargeContentViewer()
                            }
                            // Plain: the bar item is then the label's own frame, 44 points high
                            // (measured); with the default style it was 36 points, which
                            // without the glass in Night Mode left a target under 44 points.
                            .buttonStyle(.plain)
                        }
                        // In Night Mode without the system's glass, as the "?" (HelpToolbarItem):
                        // the system draws it gray, outside the views Night Mode's red reaches.
                        .sharedBackgroundVisibility(isNightMode ? .hidden : .automatic)
                    }
            }
        case .failed:
            ComparisonNavigation(close: close) {
                // The blocking state (issue #221, form 4): nothing can be compared. Its symbol
                // names the comparison, not a severity, so it isn't one of the notice marks.
                StatusMessageView(
                    title: Text("Nothing to Compare", bundle: .module, comment: "Title of the compare view when the phone-processed photo couldn't be taken."),
                    systemImage: "rectangle.split.2x1.slash",
                    message: Text(
                        "Your photo was saved. The second photo, with the phone's processing, couldn't be taken, so there is nothing to compare. You can try again.",
                        tableName: "Honesty", bundle: .module,
                        comment: "Compare view, when the second photo of the comparison shot failed. Must not claim more than the English. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0."))
            }
        case .preparing, .idle:
            ComparisonNavigation(close: close) {
                ProgressView {
                    Text("Preparing the comparison…", bundle: .module, comment: "Shown briefly in the compare view while both photos are decoded for display.")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    /// Closes the view, discarding the comparison.
    private func close() {
        let model = model
        Task { await model.send(.comparison(.close)) }
    }
}

/// A navigation stack with the compare view's title and a Done button.
struct ComparisonNavigation<Content: View>: View {
    /// Closes the compare view.
    let close: () -> Void

    /// The content.
    let content: Content

    /// Creates the stack.
    ///
    /// - Parameters:
    ///   - close: Closes the compare view.
    ///   - content: The content.
    init(close: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.close = close
        self.content = content()
    }

    /// The stack.
    var body: some View {
        NavigationStack {
            content
                // In the bar, not the sheets' large title (`sheetTitle(_:)`): Compare covers the
                // whole screen, its design draws the title in the bar over a full-width picture
                // (docs/design/screens/sheet-compare.png), and the large title's 52 points
                // narrowed the picture to 368 of 402 points on the iPhone 18 Pro Simulator and
                // 330 of 375 on the iPhone 13 mini (iOS 27.2; issue #290).
                .navigationTitle(ComparisonText.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        DoneButton(action: close)
                    }
                }
                .sheetHelpButton(HelpScreen.comparison.rawValue)
        }
    }
}

/// Which picture the compare view shows.
enum ComparisonView: String, CaseIterable, Identifiable {
    /// The app's photo only.
    case nope
    /// Both, split by the divider.
    case split
    /// The phone's version only.
    case phone

    /// The case's raw value.
    var id: String { rawValue }
}

/// The pictures: both photos lined up, with the divider, the view choice, zoom, and which side is
/// saved.
struct ComparisonPicturesView: View {
    /// The comparison.
    let result: PhotoComparison

    /// The divider's place: the share of the width that shows the app's photo, from 0 to 1.
    @State private var split = 0.5

    /// The zoom, from 1 (the whole photo) to ``maximumZoom``.
    @State private var zoom = 1.0

    /// The zoom at the start of a pinch.
    @State private var pinchStartZoom: Double?

    /// The pan while zoomed, in points.
    @State private var pan = CGSize.zero

    /// The pan at the start of a drag.
    @State private var dragStartPan: CGSize?

    /// The app's photo as an image, made once when the pictures appear.
    @State private var nopePicture: Image?

    /// The phone's version as an image, made once when the pictures appear.
    @State private var phonePicture: Image?

    /// Whether the images have been made.
    @State private var hasPictures = false

    /// The space under the bar, which decides where the controls are and, with them below the
    /// pictures, keeps them in view.
    @State private var viewport = CGSize.zero

    /// The height of the controls below the pictures.
    @State private var controlsHeight: CGFloat = 0

    /// The height of the row under the controls that says which side is saved.
    @State private var statusHeight: CGFloat = 0

    /// The divider slider's own size, before its row is made ``NopeSize/minTarget`` high.
    @State private var dividerSliderSize = CGSize.zero

    /// The divider's place when a drag in a band around the slider's thumb began.
    @State private var bandDragStartSplit: Double?

    /// The layout direction: the slider is mirrored in right-to-left.
    @Environment(\.layoutDirection) private var layoutDirection

    /// The text size: at the accessibility sizes the controls stay below the pictures.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The largest zoom: 4×, enough to see noise and sharpening at the photos' full size.
    static let maximumZoom = 4.0

    /// One step of the zoom buttons.
    static let zoomStep = 1.0

    /// One step of the divider for VoiceOver and the keyboard: a tenth of the width.
    static let splitStep = 0.1

    /// The narrowest the divider slider may be beside its word and the zoom buttons, in points;
    /// narrower, the slider and the zoom buttons take a row each (docs/design/release-1.1-final.md,
    /// 30).
    static let dividerSliderMinimumWidth: CGFloat = 120

    /// Creates the pictures.
    ///
    /// - Parameter result: The comparison.
    init(result: PhotoComparison) {
        self.result = result
    }

    /// The view choice that matches the divider.
    private var view: ComparisonView {
        switch split {
        case 1: .nope
        case 0: .phone
        default: .split
        }
    }

    /// The pictures with the controls below them, or beside them in a low window.
    var body: some View {
        arrangement
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            // The space under the bar, which already leaves out the Home indicator: subtracting
            // the safe area insets as well left 574 of 724 points on the iPhone 18 Pro Simulator
            // (iOS 27.2) and narrowed the pictures.
            .onGeometryChange(for: CGSize.self) { $0.size } action: { viewport = $0 }
            .task {
                // Made once: each image holds the photo's full-size pixels.
                nopePicture = result.nopeImage.flatMap(Image.photo)
                phonePicture = result.phoneImage.flatMap(Image.photo)
                hasPictures = true
            }
    }

    /// The pictures and the controls in the arrangement the space asks for
    /// (``besidePictureSize(viewport:aspectRatio:isAccessibilitySize:)``).
    @ViewBuilder private var arrangement: some View {
        if let size = Self.besidePictureSize(
            viewport: viewport, aspectRatio: aspectRatio, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
        {
            HStack(alignment: .top, spacing: NopeSpace.m) {
                orderedPictures
                    .frame(width: size.width, height: size.height)
                ScrollView {
                    VStack(spacing: NopeSpace.m) {
                        controls
                        ComparisonSavedStatus()
                    }
                    .padding(.trailing, NopeSpace.m)
                    .padding(.bottom, NopeSpace.m)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicatorsFlash(onAppear: true)
            }
        } else {
            stacked
        }
    }

    /// The pictures, laid out left to right in every language: the app's photo on the left, as its
    /// label says. Text elsewhere follows the language.
    private var orderedPictures: some View {
        pictures.environment(\.layoutDirection, .leftToRight)
    }

    /// The pictures above the controls, scrolling at large text sizes.
    private var stacked: some View {
        ScrollView {
            VStack(spacing: NopeSpace.m) {
                if dynamicTypeSize.isAccessibilitySize {
                    ComparisonSideNames(view: view)
                        .frame(maxWidth: max(maximumPictureWidth, Self.sideNamesMinimumWidth))
                        .padding(.horizontal, NopeSpace.m)
                }
                orderedPictures
                    .aspectRatio(aspectRatio, contentMode: .fit)
                    .frame(maxWidth: maximumPictureWidth)
                    .frame(maxWidth: .infinity)
                controls
                    .padding(.horizontal, NopeSpace.m)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { controlsHeight = $0 }
                ComparisonSavedStatus()
                    .padding(.horizontal, NopeSpace.m)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { statusHeight = $0 }
            }
            // The pictures start right under the bar, as in docs/design/screens/sheet-compare; at
            // the accessibility text sizes their names are between the two.
            .padding(.bottom, NopeSpace.m)
        }
        // Everything fits at the default text size (``maximumPictureWidth``), so nothing is cut by
        // the lower edge and the view doesn't move; what each side is, is on Details (issue #290).
        // At the largest text sizes it scrolls, and the flash shows that it does.
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicatorsFlash(onAppear: true)
    }

    /// The tallest space, in points, in which the pictures may stand beside the controls: more than
    /// an iPhone held sideways has, less than an iPad's whole window.
    static let besideMaximumHeight: CGFloat = 480

    /// The width the names above the pictures may take, in points, where the pictures are narrower:
    /// more than an upright iPhone has, so there they get the whole width.
    static let sideNamesMinimumWidth: CGFloat = 440

    /// The least width of the controls beside the pictures, in points: the divider's slider at its
    /// least width (``dividerSliderMinimumWidth``) with its word and the zoom buttons.
    static let besideControlsMinimumWidth: CGFloat = 280

    /// The pictures' size beside the controls, or `nil` where the controls belong below them.
    ///
    /// Beside, in a space wider than tall and at most ``besideMaximumHeight`` high, such as an
    /// iPhone on its side: below the pictures the controls left them half of that height (the
    /// closed iPhone Duo held sideways, issue #415). Not at the accessibility text sizes, whose
    /// words need the whole width, and not where the pictures would be smaller for it.
    ///
    /// - Parameters:
    ///   - viewport: The space under the bar, in points.
    ///   - aspectRatio: The photos' width over their height.
    ///   - isAccessibilitySize: Whether the text size is an accessibility size.
    /// - Returns: The size, in points, or `nil`.
    static func besidePictureSize(viewport: CGSize, aspectRatio: CGFloat, isAccessibilitySize: Bool) -> CGSize? {
        guard !isAccessibilitySize, viewport.height <= besideMaximumHeight, viewport.width > viewport.height else { return nil }
        let widest = viewport.width - besideControlsMinimumWidth - 2 * NopeSpace.m
        let width = min((viewport.height - NopeSpace.m) * aspectRatio, widest)
        guard width > viewport.height / 2 * aspectRatio else { return nil }
        return CGSize(width: width, height: width / aspectRatio)
    }

    /// The widest the pictures may be, on iPhone and iPad: narrow enough for their full height to
    /// leave the controls and the row that says which side is saved in view below them; a
    /// full-width portrait photo pushed them off screen. At least half the scroll view's height,
    /// so at large text sizes the pictures stay large and the screen scrolls instead. Where they
    /// fit, as on a 402 by 874 point iPhone, the pictures keep the full width.
    private var maximumPictureWidth: CGFloat {
        guard viewport.height > 0 else { return .infinity }
        // The space between the pictures and the controls, between the controls and the status
        // row, and the bottom padding.
        let spacing = NopeSpace.m * 3
        let height = max(viewport.height - controlsHeight - statusHeight - spacing, viewport.height / 2)
        return height * aspectRatio
    }

    /// The photos' width over their height, from the app's picture, else the phone's, else 3:4.
    private var aspectRatio: CGFloat {
        let image = result.nopeImage ?? result.phoneImage
        guard let image else { return 3.0 / 4.0 }
        return CGFloat(image.width) / CGFloat(image.height)
    }

    /// Both photos, the app's over the phone's and cut off at the divider, with their labels.
    private var pictures: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .topLeading) {
                picture(phonePicture, mirrored: result.mirrorsPhoneImage)
                picture(nopePicture, mirrored: false)
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: width * split)
                    }
                divider(width: width)
                // At the accessibility sizes the names are above the pictures, where they fit.
                if !dynamicTypeSize.isAccessibilitySize { labels }
            }
            .clipped()
            .contentShape(.rect)
            .coordinateSpace(.named(Self.space))
            // Only while zoomed: at 1× a drag on the pictures scrolls the page, as beside them.
            .gesture(panGesture, isEnabled: zoom > 1)
            .simultaneousGesture(pinchGesture)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Comparison", bundle: .module, comment: "VoiceOver name of the compare view's picture: the app's photo and the phone-processed version, split by a divider. Swipe up or down to move the divider."))
            .accessibilityValue(splitValue)
            .accessibilityIdentifier("ComparisonPicture")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: setSplit(split + Self.splitStep)
                case .decrement: setSplit(split - Self.splitStep)
                @unknown default: break
                }
            }
            .accessibilityZoomAction { action in
                setZoom(zoom + (action.direction == .zoomIn ? Self.zoomStep : -Self.zoomStep))
            }
            // Zoomed pictures move without a drag too (WCAG 2.2, 2.5.7): one named action for
            // each direction they can still move in.
            .accessibilityActions {
                if zoom > 1 {
                    ForEach(PictureMove.allCases, id: \.self) { step in
                        let moved = step.moved(pan, page: proxy.size, scale: zoom)
                        if moved != pan {
                            Button { pan = moved } label: { PhotoViewerText.moveName(step) }
                        }
                    }
                }
            }
        }
    }

    /// One photo, filling the frame, zoomed and panned with the other.
    ///
    /// - Parameters:
    ///   - picture: The photo, or `nil` when it couldn't be shown.
    ///   - mirrored: Whether to mirror it to line it up with the other.
    @ViewBuilder private func picture(_ picture: Image?, mirrored: Bool) -> some View {
        if let picture {
            picture
                .resizable()
                .scaledToFit()
                .scaleEffect(x: mirrored ? -1 : 1, y: 1)
                .scaleEffect(zoom)
                .offset(pan)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if !hasPictures {
            NopeColor.pictureEmpty
        } else {
            ZStack {
                NopeColor.pictureEmpty
                Text("Picture unavailable", bundle: .module, comment: "Shown in the compare view where a photo couldn't be decoded for display.")
                    .foregroundStyle(NopeColor.pictureGuide)
            }
        }
    }

    /// The divider line with its handle, at the divider's place.
    ///
    /// - Parameter width: The pictures' width.
    private func divider(width: CGFloat) -> some View {
        ZStack {
            Rectangle()
                .fill(NopeColor.pictureGuide)
                .frame(width: Self.dividerWidth)
            Image(systemName: "arrow.left.and.right.circle.fill")
                .font(.title)
                .symbolRenderingMode(.palette)
                .foregroundStyle(NopeColor.pictureGuideEdge, NopeColor.pictureGuide)
                .frame(width: NopeSize.minTarget, height: NopeSize.minTarget)
                .contentShape(.rect)
                .highPriorityGesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space)).onChanged { value in
                        setSplit(value.location.x / max(width, 1))
                    })
        }
        .frame(width: NopeSize.minTarget)
        .frame(maxHeight: .infinity)
        .offset(x: width * split - NopeSize.minTarget / 2)
        .opacity(view == .split ? 1 : 0)
    }

    /// The width of the divider line, in points: thin enough not to hide the pictures, as drawn
    /// in `docs/design/screens/sheet-compare`.
    private static let dividerWidth: CGFloat = 2

    /// The coordinate space of the pictures, for the divider's drag.
    private static let space = "ComparisonPictures"

    /// The two labels, on the photos' top corners. They share the width before the space between
    /// them, so the longer name gets what the short one leaves.
    private var labels: some View {
        HStack(alignment: .top, spacing: 0) {
            ComparisonSideLabel(text: ComparisonText.nopeSide)
                .opacity(view == .phone ? 0 : 1)
                .layoutPriority(1)
            Spacer(minLength: NopeSpace.xs)
            ComparisonSideLabel(text: ComparisonText.phoneSide)
                .opacity(view == .nope ? 0 : 1)
                .layoutPriority(1)
        }
        .padding(NopeSpace.xs)
    }

    /// The view choice, the divider's slider and the zoom buttons: the slider beside its word and
    /// the zoom buttons in one row, as in docs/design/screens/sheet-compare, or the slider and the
    /// zoom buttons in a row each where the slider would be narrower than
    /// ``dividerSliderMinimumWidth``.
    private var controls: some View {
        VStack(alignment: .leading, spacing: NopeSpace.s) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: NopeSize.targetGap) { viewButtons }
                VStack(alignment: .leading, spacing: NopeSize.targetGap) { viewButtons }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: NopeSize.targetGap) {
                    Text("Divider", bundle: .module, comment: "Name of the slider in the compare view that moves the divider between the app's photo and the phone-processed version.")
                        .font(.footnote)
                        .fixedSize()
                        // The slider carries the same name.
                        .accessibilityHidden(true)
                    dividerSlider
                        .frame(
                            minWidth: Self.dividerSliderMinimumWidth, idealWidth: Self.dividerSliderMinimumWidth,
                            maxWidth: .infinity)
                    zoomButtons
                }
                VStack(alignment: .leading, spacing: NopeSpace.s) {
                    dividerSlider
                    zoomButtons
                }
            }
        }
    }

    /// Zoom Out, the zoom as text, and Zoom In.
    private var zoomButtons: some View {
        HStack(spacing: NopeSize.targetGap) {
            Button {
                setZoom(zoom - Self.zoomStep)
            } label: {
                Label {
                    Text("Zoom Out", bundle: .module, comment: "Button in the compare view: shows more of both photos.")
                } icon: {
                    Image(systemName: "minus.magnifyingglass").iconButtonSymbolSize()
                }
                .labelStyle(.iconOnly)
            }
            .accessibilityValue(zoomText)
            Text(verbatim: zoomText)
                .monospacedDigit()
                .fixedSize()
                .accessibilityHidden(true)
            Button {
                setZoom(zoom + Self.zoomStep)
            } label: {
                Label {
                    Text("Zoom In", bundle: .module, comment: "Button in the compare view: enlarges both photos together, to see detail, noise and sharpening.")
                } icon: {
                    Image(systemName: "plus.magnifyingglass").iconButtonSymbolSize()
                }
                .labelStyle(.iconOnly)
            }
            .accessibilityValue(zoomText)
        }
        .buttonStyle(NopeIconButtonStyle())
        .font(.title3)
    }

    /// The divider's slider: the system slider, drawn as the system draws it, in a row
    /// ``NopeSize/minTarget`` high, with a touch band above and below its thumb so the thumb's
    /// target is 44 by 44 points (issue #234; docs/design/release-1.1-final.md, 27).
    private var dividerSlider: some View {
        Slider(value: Binding(get: { split }, set: { setSplit($0) }), in: 0...1) {
            Text("Divider", bundle: .module, comment: "Name of the slider in the compare view that moves the divider between the app's photo and the phone-processed version.")
        }
        .accessibilityValue(splitValue)
        // White, the theme's text color, or night mode's dark red, as the dials' sliders are
        // drawn (docs/design/release-1.1-final.md, 31); the system's blue stood out on the dark screen.
        .dialSliderTint()
        .onGeometryChange(for: CGSize.self) { $0.size } action: { dividerSliderSize = $0 }
        .frame(minHeight: NopeSize.minTarget)
        // The element's frame is the 44-point row, the target the bands complete; the frame
        // modifier alone left it 31 points high (measured, iPhone 18 Pro Simulator, iOS 27.2).
        .contentShape(.accessibility, .rect)
        .overlay { dividerThumbBands }
    }

    /// Two clear bands, one above and one below the slider's own height, each
    /// ``NopeSize/minTarget`` wide and centered on the thumb. A drag that starts in one moves
    /// the divider by the drag's distance, with no jump; a touch that doesn't move changes
    /// nothing. Hidden from accessibility: the element stays the slider.
    private var dividerThumbBands: some View {
        GeometryReader { proxy in
            let bandHeight = max((proxy.size.height - dividerSliderSize.height) / 2, 0)
            let thumbCenter = DividerThumbGeometry.thumbCenter(split: split, sliderWidth: dividerSliderSize.width)
            ForEach([proxy.size.height - bandHeight / 2, bandHeight / 2], id: \.self) { center in
                Color.clear
                    .contentShape(.rect)
                    .frame(width: NopeSize.minTarget, height: bandHeight)
                    .position(x: thumbCenter, y: center)
                    .gesture(dividerBandDrag)
            }
        }
        .accessibilityHidden(true)
    }

    /// The drag of a band: the divider follows the finger from where it was at touch down.
    private var dividerBandDrag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { value in
                let start = bandDragStartSplit ?? split
                bandDragStartSplit = start
                setSplit(
                    DividerThumbGeometry.split(
                        from: start, movement: value.translation.width, sliderWidth: dividerSliderSize.width,
                        isMirrored: layoutDirection == .rightToLeft))
            }
            .onEnded { _ in bandDragStartSplit = nil }
    }

    /// One button per view choice, filled white when chosen.
    @ViewBuilder private var viewButtons: some View {
        ForEach(ComparisonView.allCases) { choice in
            Button {
                switch choice {
                case .nope: setSplit(1)
                case .split: setSplit(0.5)
                case .phone: setSplit(0)
                }
            } label: {
                ComparisonText.name(of: choice)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(NopeCapsuleStyle(isSelected: view == choice))
            .accessibilityAddTraits(view == choice ? .isSelected : [])
        }
    }

    /// The zoom as text, such as "2×".
    private var zoomText: String {
        zoom.formatted(.number.precision(.fractionLength(0...1))) + "×"
    }

    /// The divider's place for VoiceOver, such as "Split: 60% this app, 40% phone processing".
    private var splitValue: Text {
        switch view {
        case .nope, .phone: ComparisonText.name(of: view)
        case .split:
            Text(
                "Split: \(split.formatted(.percent.precision(.fractionLength(0)))) this app, \((1 - split).formatted(.percent.precision(.fractionLength(0)))) phone processing",
                bundle: .module,
                comment: "VoiceOver value of the compare view's divider: how much of the width shows this app's photo and how much the phone-processed version, such as 60% and 40%. \"this app\" is Photivra Nope Camera. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-31.")
        }
    }

    /// Pans both photos. Used only while they are zoomed.
    private var panGesture: some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                let start = dragStartPan ?? pan
                dragStartPan = start
                pan = CGSize(width: start.width + value.translation.width, height: start.height + value.translation.height)
            }
            .onEnded { _ in dragStartPan = nil }
    }

    /// Zooms both photos together.
    private var pinchGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let start = pinchStartZoom ?? zoom
                pinchStartZoom = start
                setZoom(start * value.magnification)
            }
            .onEnded { _ in pinchStartZoom = nil }
    }

    /// Moves the divider, kept between 0 and 1.
    ///
    /// - Parameter value: The new place.
    private func setSplit(_ value: Double) {
        split = min(max(value, 0), 1)
    }

    /// Changes the zoom, kept between 1 and ``maximumZoom``; at 1 the pan returns to the center.
    ///
    /// - Parameter value: The new zoom.
    private func setZoom(_ value: Double) {
        zoom = min(max(value, 1), Self.maximumZoom)
        if zoom == 1 {
            pan = .zero
            // A pan cut off by the return to 1× has no end of its own.
            dragStartPan = nil
        }
    }
}

/// A side's label on the pictures: white text on a dark backing. At the accessibility text sizes
/// ``ComparisonSideNames`` takes its place.
struct ComparisonSideLabel: View {
    /// The label.
    let text: Text

    /// Creates the label.
    ///
    /// - Parameter text: The label.
    init(text: Text) {
        self.text = text
    }

    /// The label.
    var body: some View {
        text
            .font(.footnote.weight(.semibold))
            .foregroundStyle(NopeColor.label)
            .padding(.horizontal, NopeSpace.xs)
            .padding(.vertical, NopeSpace.xxs)
            .nopeBackground(.photoBacking, in: RoundedRectangle(cornerRadius: NopeRadius.small, style: .continuous))
    }
}

/// The two sides' names above the pictures, at the accessibility text sizes: each over its own
/// side, in one line where both fit, else the app's on the left and the phone's below it on the
/// right. On the pictures, names this large broke inside a word and hid the photos (issue #416).
/// Left to right in every language, as the pictures are.
struct ComparisonSideNames: View {
    /// Which picture is shown: the name of a side that isn't is hidden, and keeps its place.
    let view: ComparisonView

    /// Creates the names.
    ///
    /// - Parameter view: Which picture is shown.
    init(view: ComparisonView) {
        self.view = view
    }

    /// The names, side by side or one above the other.
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 0) {
                nopeName
                Spacer(minLength: NopeSpace.m)
                phoneName
            }
            VStack(spacing: NopeSpace.xxs) {
                nopeName.frame(maxWidth: .infinity, alignment: .leading)
                phoneName.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(NopeColor.primaryStyle)
        .environment(\.layoutDirection, .leftToRight)
    }

    /// The app's side.
    private var nopeName: some View {
        ComparisonText.nopeSide
            .accessibilityLabel(ComparisonSavedStatus.nopeName)
            .accessibilityIdentifier("comparison.name.nope")
            .opacity(view == .phone ? 0 : 1)
    }

    /// The phone's side.
    private var phoneName: some View {
        ComparisonText.phoneSide
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("comparison.name.phone")
            .opacity(view == .nope ? 0 : 1)
    }
}

/// Which side of the comparison is saved, in a row under the controls: on the left, under the app's
/// side, that its photo was saved; on the right, that the phone's version isn't. Left to right in
/// every language, as the pictures are; at accessibility text sizes each sentence is under its
/// side's name (docs/design/release-1.1-final.md, 30).
struct ComparisonSavedStatus: View {
    /// The text size: the row stacks at accessibility sizes.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Creates the row. It holds no state.
    init() {}

    /// The name of the app's side for VoiceOver, without the period: the audit flags "nope." as a
    /// label that isn't human-readable, and the name is read the same way (as on the first run's
    /// heading).
    static var nopeName: Text { Text(verbatim: "nope") }

    /// The sentence on the app's side.
    private var savedText: Text {
        Text("Saved to Photos.", bundle: .module, comment: "Compare view: the app's photo, on one side, was saved to the photo library. Photos is the system photo library app.")
    }

    /// The sentence on the phone's side.
    private var notSavedText: Text {
        Text("Not saved: it is discarded when you close this view.", tableName: "Honesty", bundle: .module, comment: "Compare view: the phone-processed photo is never saved and is discarded on Done. Must not claim more than the English.")
    }

    /// Both sentences, side by side or stacked.
    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: NopeSpace.s) {
                    VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                        ComparisonText.nopeSide.font(.footnote.weight(.semibold))
                        savedText
                    }
                    .modifier(Element(name: Self.nopeName, sentence: savedText, identifier: "comparison.saved"))
                    VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                        ComparisonText.phoneSide.font(.footnote.weight(.semibold))
                        notSavedText
                    }
                    .modifier(Element(name: ComparisonText.phoneSide, sentence: notSavedText, identifier: "comparison.notSaved"))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .top, spacing: NopeSpace.s) {
                    savedText
                        .fixedSize()
                        .modifier(Element(name: Self.nopeName, sentence: savedText, identifier: "comparison.saved"))
                    notSavedText
                        .multilineTextAlignment(.trailing)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .modifier(Element(name: ComparisonText.phoneSide, sentence: notSavedText, identifier: "comparison.notSaved"))
                }
                // The pictures' order: the app's side on the left in every language.
                .environment(\.layoutDirection, .leftToRight)
            }
        }
        .font(.footnote)
        .foregroundStyle(CameraStyle.secondaryText)
    }

    /// One side's sentence as one element: the side's name, with the sentence as its value.
    private struct Element: ViewModifier {
        /// The side's name.
        let name: Text

        /// The sentence.
        let sentence: Text

        /// The identifier, for the UI tests.
        let identifier: String

        /// The element.
        func body(content: Content) -> some View {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(name)
                .accessibilityValue(sentence)
                // Text, not a control: without the trait the audit judged the 16-point line as a
                // target too small to use (iPhone 18 Pro Simulator, iOS 27.2).
                .accessibilityAddTraits(.isStaticText)
                .accessibilityIdentifier(identifier)
        }
    }
}

/// What each side of the comparison is, in plain words: the first sections of the Details page. Under
/// the pictures it was cut by the lower edge of a 402-point and a 375-point iPhone (issue #290).
/// Which side is saved is said once, in ``ComparisonSavedStatus`` under the pictures.
struct ComparisonSidesDescription: View {
    /// The comparison.
    let result: PhotoComparison

    /// Creates the description.
    ///
    /// - Parameter result: The comparison.
    init(result: PhotoComparison) {
        self.result = result
    }

    /// One section per side. The iPad and iPhone accessibility audits reported "Dynamic Type font
    /// sizes are partially unsupported" on this text with both sides in one list row (iPad) or in
    /// two rows of one section (iPhone), and not with a section each (issue #290; docs/TESTING.md,
    /// "UI tests and accessibility audits").
    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                ComparisonText.nopeSide.font(.headline)
                if let file = result.nopeFile {
                    Text(verbatim: FormatsSettingsView.name(of: file.format))
                    PhotoDetailsSections.processing(file.processing)
                        .foregroundStyle(CameraStyle.secondaryText)
                    if file.format == .raw {
                        Text("Shown in Compare as iOS displays RAW files.", tableName: "Honesty", bundle: .module, comment: "Compare view's Details page, when only the RAW was saved: Compare displays the RAW with the system's own RAW decoding, not developed by the app. Compare is the name of the screen; RAW is a file format name; iOS is a product name. Approved by the maintainer, 2026-12-21.")
                            .foregroundStyle(CameraStyle.secondaryText)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
        Section {
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                ComparisonText.phoneSide.font(.headline)
                Text(verbatim: FormatsSettingsView.name(of: result.phoneFormat))
                Text(
                    "A second photo, started \(PhotoDetailsSections.milliseconds(result.secondPhotoDelay)) after the photo from Photivra Nope Camera, with the processing iOS applies when an app asks for the highest quality. It may combine several frames, and it may differ from what other camera apps save.",
                    tableName: "Honesty", bundle: .module,
                    comment: "Compare view: what the phone-processed side is. The value is a time such as 850 ms. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English.")
                    .foregroundStyle(CameraStyle.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }
}

/// The details: what each side is, then the metadata of the app's file and the phone's version,
/// grouped by how they differ, with identifying values hidden until the person asks.
struct ComparisonDetailsList: View {
    /// The comparison.
    let result: PhotoComparison

    /// The entries whose hidden values the person chose to see. On screen only; forgotten when
    /// the view closes.
    @State private var revealed: Set<String> = []

    /// Creates the list.
    ///
    /// - Parameter result: The comparison.
    init(result: PhotoComparison) {
        self.result = result
    }

    /// What each side is, then one section per kind of difference that has entries.
    var body: some View {
        NopeList {
            ComparisonSidesDescription(result: result)
            Section {
                Text("What each file holds, read on this device. Values are shown on this screen only: nothing is stored or copied.", tableName: "Honesty", bundle: .module, comment: "Introduction of the compare view's Details tab. Must not claim more than the English.")
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(MetadataComparison.Difference.allCases, id: \.self) { difference in
                let entries = result.metadata.entries(difference)
                if !entries.isEmpty {
                    Section {
                        ForEach(entries) { entry in
                            ComparisonEntryRow(
                                entry: entry, isRevealed: revealed.contains(entry.id),
                                reveal: { revealed.insert(entry.id) })
                        }
                    } header: {
                        ComparisonText.heading(of: difference)
                    }
                }
            }
        }
    }
}

/// One metadata item: its name, each file's value, and why it matters.
struct ComparisonEntryRow: View {
    /// The item.
    let entry: MetadataComparison.Entry

    /// Whether its identifying value is shown.
    let isRevealed: Bool

    /// Shows its identifying value.
    let reveal: () -> Void

    /// Creates the row.
    ///
    /// - Parameters:
    ///   - entry: The item.
    ///   - isRevealed: Whether its identifying value is shown.
    ///   - reveal: Shows its identifying value.
    init(entry: MetadataComparison.Entry, isRevealed: Bool, reveal: @escaping () -> Void) {
        self.entry = entry
        self.isRevealed = isRevealed
        self.reveal = reveal
    }

    /// Whether the values are hidden.
    private var isMasked: Bool {
        entry.isIdentifying && !isRevealed && [entry.phoneValue, entry.nopeValue].contains { ComparisonText.hasReadableValue($0) }
    }

    /// The row.
    var body: some View {
        VStack(alignment: .leading, spacing: NopeSpace.xxs) {
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                // Specification names (tags, blocks, properties) aren't translated.
                Text(verbatim: entry.isSignature ? ComparisonText.signatureName : entry.name)
                    .font(.body.monospaced())
                if let value = entry.phoneValue {
                    Text("Phone: \(ComparisonText.describe(value, masked: isMasked))", bundle: .module, comment: "Compare view: the value the phone-processed version holds for a metadata item. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-31.")
                        .foregroundStyle(CameraStyle.secondaryText)
                }
                if let value = entry.nopeValue {
                    Text("This app: \(ComparisonText.describe(value, masked: isMasked))", bundle: .module, comment: "Compare view: the value this app's saved file holds for a metadata item, beside the phone's. \"This app\" is Photivra Nope Camera.")
                        .foregroundStyle(CameraStyle.secondaryText)
                }
                explanation
                    .font(.footnote)
                    .foregroundStyle(CameraStyle.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityHint(ComparisonText.heading(of: entry.difference))
            if isMasked {
                Button(action: reveal) {
                    // Inside the button: outside it, only the words take a tap.
                    Text("Show Value", bundle: .module, comment: "Button in the compare view: shows a hidden identifying value, such as a unique photo ID, on screen.")
                        .nopeHitTarget()
                }
                .buttonStyle(.borderless)
            }
        }
    }

    /// Why the item matters: its privacy switch and explanation, that it is the app's signature,
    /// or that the app never writes it.
    @ViewBuilder private var explanation: some View {
        if entry.isSignature {
            Text("Photivra Nope Camera's Content Credentials signature.", tableName: "Honesty", bundle: .module, comment: "Compare view: this item of the app's file is its Content Credentials signature. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name.")
        } else if let item = entry.item {
            // The privacy setting that controls the item, with its explanation from Settings.
            VStack(alignment: .leading, spacing: NopeSpace.xxs) {
                Text(PrivacySettingsView.title(of: item)).fontWeight(.semibold)
                Text(PrivacySettingsView.explanation(of: item))
            }
        } else if entry.difference == .onlyInPhoneVersion {
            Text("Photivra Nope Camera never writes this.", tableName: "Honesty", bundle: .module, comment: "Compare view, for a metadata item only the phone-processed version holds and that no the app setting can turn on: the app's allowlist never writes it. Keep \"Photivra Nope Camera\" unchanged: it is the app's full name. Must not claim more than the English.")
        }
    }
}

/// The compare view's words.
enum ComparisonText {
    /// The view's title.
    static var title: Text {
        Text("Compare", bundle: .module, comment: "Title of the compare view, and the camera switch and its Voice Control name that turns the comparison shot on: the app's photo next to the phone-processed version, which isn't saved.")
    }

    /// The name of the details list, and of the button that opens it.
    static var details: Text {
        Text("Details", bundle: .module, comment: "Button and screen title in the compare view: the metadata of the app's photo and of the phone-processed version, side by side.")
    }

    /// The label of the app's side.
    static var nopeSide: Text {
        Text(verbatim: "nope.")
    }

    /// The label of the phone's side.
    static var phoneSide: Text {
        Text("Phone Processing", bundle: .module, comment: "Compare view: the label of the side that shows the photo with the phone's full processing, which isn't saved. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-31.")
    }

    /// The name of the signature item.
    static var signatureName: String { "C2PA" }

    /// A view choice's name.
    ///
    /// - Parameter view: The choice.
    static func name(of view: ComparisonView) -> Text {
        switch view {
        case .nope: Text("This App Only", bundle: .module, comment: "Button in the compare view: shows only this app's photo, not the phone-processed one. \"This App\" is Photivra Nope Camera.")
        case .split: Text("Split", bundle: .module, comment: "Button in the compare view: shows the app's photo and the phone-processed version side by side, split by a divider.")
        case .phone: Text("Phone Only", bundle: .module, comment: "Button in the compare view: shows only the phone-processed version. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-31.")
        }
    }

    /// A group's heading.
    ///
    /// - Parameter difference: The difference.
    static func heading(of difference: MetadataComparison.Difference) -> Text {
        switch difference {
        case .onlyInPhoneVersion: Text("Only in Phone Version", tableName: "Honesty", bundle: .module, comment: "Heading in the compare view's details, also spoken for each item: metadata only the phone-processed version holds. On iPad the English names the iPad, and on other devices it says \"device\"; translate each variant. Approved by the maintainer, 2026-12-23: unchanged since 1.1.0.")
        case .different: Text("Different", tableName: "Honesty", bundle: .module, comment: "Heading in the compare view's details, also spoken for each item: metadata both files hold, with different values.")
        case .onlyInNopeFile: Text("Only in the App's File", tableName: "Honesty", bundle: .module, comment: "Heading in the compare view's details, also spoken for each item: metadata only the app's saved file holds, such as its signature.")
        case .same: Text("Same in Both", tableName: "Honesty", bundle: .module, comment: "Heading in the compare view's details, also spoken for each item: metadata both files hold with the same value.")
        }
    }

    /// Whether a value has something to hide: text or numbers.
    ///
    /// - Parameter value: The value, or `nil`.
    static func hasReadableValue(_ value: MetadataComparison.Value?) -> Bool {
        switch value {
        case .text, .numbers: true
        case .count, .present, .none: false
        }
    }

    /// A value as text, or "Hidden" when masked.
    ///
    /// - Parameters:
    ///   - value: The value.
    ///   - masked: Whether to hide it.
    static func describe(_ value: MetadataComparison.Value, masked: Bool) -> String {
        if masked && hasReadableValue(value) {
            return String(localized: "Hidden", bundle: .module, comment: "Compare view: an identifying value, such as a unique photo ID, hidden until the person taps Show Value.")
        }
        switch value {
        case .text(let text):
            return text
        case .numbers(let numbers):
            return numbers.map { $0.formatted(.number.grouping(.never).precision(.significantDigits(1...6))) }
                .formatted(.list(type: .and, width: .narrow))
        case .count(let count):
            return String(localized: "Count: \(count)", bundle: .module, comment: "Compare view: how many times a container block appears in a file.")
        case .present:
            return String(localized: "Present, no readable value", bundle: .module, comment: "Compare view: the file holds this metadata item, but its bytes have no value the app can show, such as maker notes. Keep \"nope.\" unchanged if it appears.")
        }
    }
}

/// The comparison shot's camera controls: the tray switch, the state pill and the hint.
extension QuickControls {
    /// Compare: the comparison shot (issue #55). Shown where the device can take it, and only in Photo:
    /// nothing is compared in Video, and the choice is still there on returning to Photo.
    ///
    /// - Parameter context: The model and settings.
    static func compare(_ context: CameraControlContext) -> QuickControlItem? {
        let comparison = context.model.comparison
        guard comparison.isAvailable, !context.model.video.isOn else { return nil }
        return QuickControlItem(
            id: "compare", title: ComparisonText.title, systemImage: "rectangle.split.2x1",
            kind: .toggle(isOn: comparison.isOn) { context.send(.comparison(.setOn($0))) })
    }
}

extension StatePills {
    /// The comparison shot, while it is on.
    ///
    /// - Parameter context: The model and settings.
    static func compare(_ context: CameraControlContext) -> StatePill? {
        guard context.model.comparison.isOn else { return nil }
        return StatePill(
            id: "compare", systemImage: "rectangle.split.2x1", text: ComparisonText.title, label: ComparisonText.title,
            actions: [
                StatePill.Action(
                    id: "off", title: Text("Turn Off Compare", bundle: .module, comment: "Action of the Compare pill on the camera: turns the comparison shot off.")
                ) {
                    context.send(.comparison(.setOn(false)))
                }
            ])
    }
}

/// The hint before a comparison shot: two photos are taken, so hold still (issue #221, form 3, the
/// hint; release-1.1-final.md, 3.3). Announced when it appears.
struct ComparisonHint: View {
    /// The camera model.
    let model: CameraModel

    /// Creates the hint.
    ///
    /// - Parameter model: The camera model.
    init(model: CameraModel) {
        self.model = model
    }

    /// The hint, while the next photo is a comparison shot, never in Video.
    var body: some View {
        if model.comparisonAppliesToNextPhoto {
            NoticeHint(
                systemImage: "rectangle.split.2x1",
                sentence: String(
                    localized: "Hold the camera steady or use a tripod. Two photos are taken, a moment apart.", bundle: .module,
                    comment: "Hint on the camera while the comparison shot is on: the app takes its photo and then one with the phone's processing."))
        }
    }
}

/// Covers the screen with the compare view while the comparison is presented.
///
/// The cover follows the model on the main actor's next turn, through its own state: presented
/// in the same update as the saved photo's status, the camera's reaction to that status (the
/// thumbnail and the "saved" announcement) was dropped as the cover hid the camera (issue #55).
struct ComparisonCover: ViewModifier {
    /// The camera model.
    let model: CameraModel

    /// Whether night mode is on, so the view is red too.
    let isNightMode: Bool

    /// Whether the cover is shown.
    @State private var isShown = false

    /// Creates the modifier.
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - isNightMode: Whether night mode is on.
    init(model: CameraModel, isNightMode: Bool) {
        self.model = model
        self.isNightMode = isNightMode
    }

    /// The content with the cover.
    ///
    /// - Parameter content: The camera.
    func body(content: Content) -> some View {
        content
            .onChange(of: model.comparison.isPresented, initial: true) {
                // On the main actor's next turn, after this update has been applied.
                let model = model
                Task { @MainActor in isShown = model.comparison.isPresented }
            }
            // The camera's elements changed while they were covered (the new thumbnail); tell
            // VoiceOver and the other assistive technologies to read the screen again.
            .fullScreenCover(isPresented: $isShown, onDismiss: { AccessibilityNotification.ScreenChanged().post() }) {
                ComparisonScreen(model: model)
                    .nightCoverStyle(isNightMode)
            }
            .onChange(of: isShown) { _, isShown in
                if !isShown && model.comparison.isPresented { Task { await model.send(.comparison(.close)) } }
            }
    }
}

extension View {
    /// Covers the screen with the compare view while the comparison is presented
    /// (``ComparisonCover``).
    ///
    /// - Parameters:
    ///   - model: The camera model.
    ///   - isNightMode: Whether night mode is on, so the view is red too.
    func comparisonCover(_ model: CameraModel, isNightMode: Bool) -> some View {
        modifier(ComparisonCover(model: model, isNightMode: isNightMode))
    }
}
