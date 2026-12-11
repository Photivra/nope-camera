import XCTest

/// One element of the camera screen that the overlap check compares with the others: a button,
/// an element with an identifier, or a labeled container, with its frame clipped to every
/// scrolling container it is in (docs/design/BUILD-SPEC.md, 3.1, "One owner of the picture's
/// space").
struct OverlayUnit: CustomStringConvertible {
    /// The element's position in the flattened snapshot.
    let index: Int

    /// The positions of its ancestors in the flattened snapshot.
    let ancestors: Set<Int>

    /// Its parent's position in the flattened snapshot.
    let parent: Int

    /// The element's type.
    let type: XCUIElement.ElementType

    /// The accessibility identifier, or an empty string.
    let identifier: String

    /// The accessibility label, or an empty string.
    let label: String

    /// The frame on screen, clipped to the scrolling containers it is in.
    let frame: CGRect

    /// The name a failure gives: the type, the identifier and the label, with the frame.
    var description: String {
        let rounded = "(\(Int(frame.minX.rounded())), \(Int(frame.minY.rounded())), \(Int(frame.width.rounded())) × \(Int(frame.height.rounded())))"
        return "\(type.overlapName)[\(identifier)|\(label.prefix(32))] \(rounded)"
    }

    /// Whether the unit is text or a symbol, a part of a label.
    var isLabelPart: Bool { [.staticText, .image].contains(type) }

    /// Whether the unit is named by any of the given identifiers or labels.
    ///
    /// - Parameter names: Identifiers or labels.
    func isNamed(by names: Set<String>) -> Bool {
        names.contains(identifier) || names.contains(label)
    }
}

extension XCUIElement.ElementType {
    /// A short name for a failure message.
    fileprivate var overlapName: String {
        switch self {
        case .button: "Button"
        case .staticText: "Text"
        case .image: "Image"
        case .other: "Other"
        case .group: "Group"
        case .scrollView: "ScrollView"
        case .slider: "Slider"
        case .switch: "Switch"
        case .menu: "Menu"
        case .menuItem: "MenuItem"
        case .popover: "Popover"
        case .sheet: "Sheet"
        case .cell: "Cell"
        default: "Type\(rawValue)"
        }
    }
}

/// The overlap check of the camera screen (docs/design/BUILD-SPEC.md, 3.1): nothing the camera
/// draws over the picture lies on anything else, except the guides drawn on the picture itself.
///
/// It reads the screen in one `snapshot()`, so every frame is from the same moment.
@MainActor
enum OverlapCheck {
    /// The overlap allowed in each direction before two units count as overlapping, in points:
    /// a backing's antialiased edge and rounding of fractional frames.
    nonisolated static let tolerance: CGFloat = 1.5

    /// The units compared by default: the level, a guide drawn on the picture (as the grid and
    /// the focus square, which have no element), may lie under anything.
    static let allowedByDefault: Set<String> = ["Level"]

    /// The containers whose content scrolls, to which every frame inside is clipped.
    private static let scrollingTypes: Set<XCUIElement.ElementType> = [.scrollView, .table, .collectionView]

    /// The presented layers: while one is open only its content is checked.
    private static let presentedTypes: Set<XCUIElement.ElementType> = [.sheet, .popover, .menu]

    /// One element of the flattened snapshot.
    private struct Row {
        let index: Int
        let parent: Int
        let type: XCUIElement.ElementType
        let identifier: String
        let label: String
        var frame: CGRect
    }

    /// The window's frame, and every unit the check compares.
    ///
    /// - Parameter app: The app.
    /// - Returns: The window's frame and the units.
    static func overlayFrames(_ app: XCUIApplication) throws -> (window: CGRect, units: [OverlayUnit]) {
        let snapshot = try app.snapshot()
        var rows: [Row] = []
        flatten(snapshot, parent: -1, into: &rows)
        let window = rows.first(where: { $0.type == .window })?.frame ?? snapshot.frame
        // Each frame clipped to every scrolling ancestor: the scrolling layout's content runs
        // past the screen inside its scroll view.
        for index in rows.indices {
            var ancestor = rows[index].parent
            while ancestor >= 0 {
                if scrollingTypes.contains(rows[ancestor].type) {
                    rows[index].frame = rows[index].frame.intersection(rows[ancestor].frame)
                    if rows[index].frame.isNull { rows[index].frame = .zero }
                }
                ancestor = rows[ancestor].parent
            }
        }
        func ancestors(of index: Int) -> Set<Int> {
            var result: Set<Int> = []
            var current = rows[index].parent
            while current >= 0 {
                result.insert(current)
                current = rows[current].parent
            }
            return result
        }
        // While a sheet, popover or menu is open, only what it holds.
        let presented = rows.last(where: { presentedTypes.contains($0.type) })?.index
        var candidates = rows.filter { row in
            // The window and the bars that hold a sheet's buttons are containers, not parts.
            if [.application, .window, .toolbar, .navigationBar].contains(row.type) { return false }
            if row.frame.width <= 1 || row.frame.height <= 1 { return false }
            if row.identifier.isEmpty && row.label.isEmpty { return false }
            if row.identifier.hasPrefix("camera.layout") || row.label.hasPrefix("Viewfinder") { return false }
            if row.label.contains("scroll bar") { return false }
            // Containers the size of the window hold the screen, not a part of it.
            if row.frame.width >= window.width * 0.98 && row.frame.height >= window.height * 0.6 { return false }
            if !row.frame.intersects(window) { return false }
            if let presented, row.index != presented, !ancestors(of: row.index).contains(presented) { return false }
            return true
        }
        // Text and images inside a holder (a button, or an element with an identifier or a
        // label of its own) are its parts, not units of their own.
        let holders = candidates.filter { row in
            row.type == .button || (![.staticText, .image].contains(row.type) && (!row.identifier.isEmpty || isLabeledContainer(row.label)))
        }
        let holderIndices = Set(holders.map(\.index))
        candidates = candidates.filter { row in
            guard [.staticText, .image].contains(row.type) else { return true }
            // Held by a holder in the tree (a turned holder's frame doesn't always contain its
            // parts' frames), or inside a holder by frame that shares its parent: XCTest lists
            // some labels beside their button. A holder elsewhere in the tree whose frame covers
            // a text is an overlap, the worst kind, so it isn't taken as the text's holder.
            if !ancestors(of: row.index).isDisjoint(with: holderIndices) { return false }
            return !holders.contains {
                $0.index != row.index && $0.parent == row.parent && $0.frame.insetBy(dx: -1, dy: -1).contains(row.frame)
            }
        }
        var seen: Set<String> = []
        var units: [OverlayUnit] = []
        for row in candidates {
            let key = "\(row.type.rawValue)|\(row.identifier)|\(row.label)|\(row.frame)"
            guard seen.insert(key).inserted else { continue }
            units.append(OverlayUnit(
                index: row.index, ancestors: ancestors(of: row.index), parent: row.parent, type: row.type, identifier: row.identifier,
                label: row.label, frame: row.frame))
        }
        return (window, units)
    }

    /// Whether a label names a container the check treats as one unit.
    private static func isLabeledContainer(_ label: String) -> Bool {
        ["Live Camera Readout", "Histogram", "Level"].contains(label)
    }

    /// Every pair of units that overlap, and every unit that runs off the window's sides.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - allowing: Identifiers or labels of units that may lie under others, besides the
    ///     level.
    /// - Returns: One line per problem; empty when there is none.
    static func problems(_ app: XCUIApplication, allowing: Set<String> = []) throws -> [String] {
        let (window, units) = try overlayFrames(app)
        let allowed = allowedByDefault.union(allowing)
        var problems: [String] = []
        for (offset, first) in units.enumerated() {
            if first.frame.minX < window.minX - tolerance || first.frame.maxX > window.maxX + tolerance {
                problems.append("\(first) runs off the window \(window)")
            }
            for second in units[(offset + 1)...] {
                if first.ancestors.contains(second.index) || second.ancestors.contains(first.index) { continue }
                if first.isNamed(by: allowed) || second.isNamed(by: allowed) { continue }
                // A symbol and its words side by side in one label (the drive mode pill, turned
                // sideways), whose frames XCTest reports overlapping.
                if first.parent == second.parent, first.isLabelPart, second.isLabelPart { continue }
                let overlap = first.frame.intersection(second.frame)
                guard !overlap.isNull, overlap.width > tolerance, overlap.height > tolerance else { continue }
                problems.append("\(first) overlaps \(second) by \(Int(overlap.width.rounded())) × \(Int(overlap.height.rounded()))")
            }
        }
        return problems
    }

    /// Flattens a snapshot into rows, parents first.
    private static func flatten(_ element: any XCUIElementSnapshot, parent: Int, into rows: inout [Row]) {
        let index = rows.count
        rows.append(Row(
            index: index, parent: parent, type: element.elementType, identifier: element.identifier, label: element.label,
            frame: element.frame))
        for child in element.children { flatten(child, parent: index, into: &rows) }
    }
}

extension XCTestCase {
    /// Fails the test for every two units of the camera screen that overlap by more than 1.5
    /// points both ways, unless one holds the other, and for any unit that runs off the
    /// window's sides (``OverlapCheck``). Each failure names both units with their frames, and
    /// a screenshot is attached when there is one.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - state: The state checked, for the failure message and the screenshot's name.
    ///   - allowing: Identifiers or labels of units that may lie under others, besides the level.
    ///   - file: The file a failure is reported in.
    ///   - line: The line a failure is reported at.
    @MainActor
    func assertNoOverlaps(
        _ app: XCUIApplication, _ state: String, allowing: Set<String> = [], file: StaticString = #filePath, line: UInt = #line
    ) {
        do {
            let problems = try OverlapCheck.problems(app, allowing: allowing)
            guard !problems.isEmpty else { return }
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "overlap \(state)"
            attachment.lifetime = .keepAlways
            add(attachment)
            for problem in problems {
                XCTFail("\(state): \(problem)", file: file, line: line)
            }
        } catch {
            XCTFail("\(state): the screen couldn't be read: \(error)", file: file, line: line)
        }
    }

    /// The element with this identifier or label, of any type.
    ///
    /// - Parameters:
    ///   - app: The app.
    ///   - name: The identifier or label.
    @MainActor
    func overlapElement(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ OR label == %@", name, name)).firstMatch
    }
}
