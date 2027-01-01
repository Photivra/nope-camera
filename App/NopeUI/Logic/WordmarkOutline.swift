import Foundation

/// The outlines of the app's wordmark, "nope." (site/assets/wordmark.svg), for the mark a skin etches
/// into the camera's body (issue #449). Outlines, not text: no font (AGENTS.md, "Name and wordmark").
/// scripts/test_build_skin_textures.py checks that they are the brand file's. The wordmark is a
/// trademark and not covered by the GPL (TRADEMARKS.md).
enum WordmarkOutline {
    /// One step of an outline, in the unit square's coordinates across ``aspectRatio``.
    enum Step: Equatable, Sendable {
        /// Starts a contour.
        case move(CGPoint)

        /// A straight line.
        case line(CGPoint)

        /// A curve with one control point.
        case curve(CGPoint, control: CGPoint)

        /// Closes the contour.
        case close
    }

    /// The brand file's view box, in its units.
    static let box = CGSize(width: 5060, height: 1550)

    /// Its width for a height of 1.
    static let aspectRatio = box.width / box.height

    /// The letters, as the brand file writes them.
    static let letters = """
        M300 485V1132H0V14H283L288 293H270Q314 153 403.5 76.5Q493 0 635 0Q751 0 837 50.5Q923 101 971 195.5Q1019 290 1019 421 \
        V1132H719V473Q719 369 665.5 310Q612 251 517 251Q454 251 404.5 278.5Q355 306 327.5 358Q300 410 300 485Z M1682.8 1154 \
        Q1514.8 1154 1391.8 1081.5Q1268.8 1009 1202.3 879.5Q1135.8 750 1135.8 578Q1135.8 404 1202.3 274.5 \
        Q1268.8 145 1391.8 72.5Q1514.8 0 1682.8 0Q1851.8 0 1974.3 72.5Q2096.8 145 2163.3 274.5Q2229.8 404 2229.8 578 \
        Q2229.8 750 2163.3 879.5Q2096.8 1009 1974.3 1081.5Q1851.8 1154 1682.8 1154ZM1682.8 918Q1762.8 918 1816.8 873.5 \
        Q1870.8 829 1897.8 751.5Q1924.8 674 1924.8 577Q1924.8 478 1897.8 401Q1870.8 324 1816.8 280Q1762.8 236 1682.8 236 \
        Q1602.8 236 1549.3 280Q1495.8 324 1468.8 401Q1441.8 478 1441.8 577Q1441.8 674 1468.8 751.5Q1495.8 829 1549.3 873.5 \
        Q1602.8 918 1682.8 918Z M2346.7 1550V14H2641.7V202H2655.7Q2676.7 158 2715.2 111Q2753.7 64 2816.7 32 \
        Q2879.7 0 2974.7 0Q3098.7 0 3201.7 64Q3304.7 128 3366.2 256Q3427.7 384 3427.7 575Q3427.7 761 3367.7 889.5 \
        Q3307.7 1018 3204.7 1084.5Q3101.7 1151 2972.7 1151Q2881.7 1151 2818.7 1120Q2755.7 1089 2716.2 1043.5 \
        Q2676.7 998 2655.7 953H2646.7V1550ZM2880.7 910Q2958.7 910 3012.2 867Q3065.7 824 3093.2 748Q3120.7 672 3120.7 574 \
        Q3120.7 476 3093.2 401Q3065.7 326 3012.7 283Q2959.7 240 2880.7 240Q2803.7 240 2749.7 281.5Q2695.7 323 2667.7 397.5 \
        Q2639.7 472 2639.7 574Q2639.7 675 2668.2 750.5Q2696.7 826 2750.7 868Q2804.7 910 2880.7 910Z M4050.5 1154 \
        Q3879.5 1154 3755.5 1084Q3631.5 1014 3565 885Q3498.5 756 3498.5 579Q3498.5 406 3564.5 276Q3630.5 146 3751.5 73 \
        Q3872.5 0 4035.5 0Q4145.5 0 4240.5 35Q4335.5 70 4407.5 140.5Q4479.5 211 4520 317Q4560.5 423 4560.5 567V651H3621.5 \
        V463H4413.5L4273.5 513Q4273.5 426 4247 361.5Q4220.5 297 4168 261.5Q4115.5 226 4037.5 226Q3960.5 226 3906 262 \
        Q3851.5 298 3823.5 359.5Q3795.5 421 3795.5 500V633Q3795.5 730 3828 796Q3860.5 862 3919 895Q3977.5 928 4055.5 928 \
        Q4108.5 928 4151.5 913Q4194.5 898 4225 868.5Q4255.5 839 4271.5 796L4543.5 847Q4516.5 939 4449.5 1008.5 \
        Q4382.5 1078 4282 1116Q4181.5 1154 4050.5 1154Z
        """

    /// The period, as the brand file writes it.
    static let period = """
        M4887.4 1151Q4814.4 1151 4764.4 1101.5Q4714.4 1052 4714.4 979Q4714.4 906 4764.4 857Q4814.4 808 4887.4 808 \
        Q4960.4 808 5010.4 857Q5060.4 906 5060.4 979Q5060.4 1052 5010.4 1101.5Q4960.4 1151 4887.4 1151Z
        """

    /// The steps of the whole mark, in the brand file's units.
    static let steps = steps(of: letters) + steps(of: period)

    /// Reads an outline written with the commands the brand file uses: M, L, H, V, Q and Z, each
    /// followed by its numbers.
    ///
    /// - Parameter outline: The outline.
    /// - Returns: Its steps.
    static func steps(of outline: String) -> [Step] {
        var steps: [Step] = []
        var point = CGPoint.zero
        var rest = Substring(outline)
        while let command = rest.popFirst() {
            let text = rest.prefix { !$0.isLetter }
            rest = rest.dropFirst(text.count)
            let numbers = text.split(separator: " ").compactMap { Double($0) }.map { CGFloat($0) }
            switch (command, numbers.count) {
            case ("M", 2):
                point = CGPoint(x: numbers[0], y: numbers[1])
                steps.append(.move(point))
            case ("L", 2):
                point = CGPoint(x: numbers[0], y: numbers[1])
                steps.append(.line(point))
            case ("H", 1):
                point.x = numbers[0]
                steps.append(.line(point))
            case ("V", 1):
                point.y = numbers[0]
                steps.append(.line(point))
            case ("Q", 4):
                point = CGPoint(x: numbers[2], y: numbers[3])
                steps.append(.curve(point, control: CGPoint(x: numbers[0], y: numbers[1])))
            default:
                steps.append(.close)
            }
        }
        return steps
    }
}
