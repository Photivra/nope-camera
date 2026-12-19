// LT-S6-readback.swift: reads a DNG from spike S6's device probe on a Mac and lists which DNG
// camera-profile tags survived, with their values (docs/plans/notes-1.2/DB-LT.md, section 9).
//
// Usage, from the repository root:
//   swift docs/plans/notes-1.2/LT-S6-readback.swift <file.dng>
//
// 1. The project's own tag reader, scripts/dump-tags.swift, walks the file's TIFF structure
//    (run with --redact, into a temporary folder that is deleted afterward). Each profile tag
//    is looked up by its tag number in every IFD, and its count and first values are compared
//    with what the probe asked for.
// 2. ImageIO's {DNG} dictionary of the same file gives the full values, compared in full.
// 3. If exiftool is installed, its reading of the same tags is printed for comparison.
//
// The expected values must match DNGProfileProbe in Sources/NopeCapture/SystemCaptureHardware.swift
// (the probe branch db-LT-S6probe only). Native frameworks only; reads one local file.

import Foundation
import ImageIO

/// One profile tag the probe writes.
struct ProbeTag {
    let number: UInt16
    let name: String
    let imageIOKey: String
    let expected: [Double]?
    let expectedText: String?

    var expectedCount: Int { expectedText.map { $0.utf8.count + 1 } ?? expected?.count ?? 0 }
}

/// The probe's values (DNGProfileProbe).
enum Probe {
    static let dims: [Double] = [6, 2, 2]

    static func table(hueShift: Double, saturationStep: Double, valueStep: Double) -> [Double] {
        var values: [Double] = []
        for value in 0..<2 {
            for hue in 0..<6 {
                for saturation in 0..<2 {
                    values += [
                        hueShift * Double(hue), 1 + saturationStep * Double(saturation),
                        1 + valueStep * Double(value * saturation),
                    ]
                }
            }
        }
        return values
    }

    static let lookTable = table(hueShift: 4, saturationStep: 0.0625, valueStep: -0.03125)
    static let hueSatMap = table(hueShift: -2, saturationStep: 0.125, valueStep: 0)

    static let tags = [
        ProbeTag(number: 50936, name: "ProfileName", imageIOKey: "DNGProfileName", expected: nil, expectedText: "S6 probe"),
        ProbeTag(
            number: 50940, name: "ProfileToneCurve", imageIOKey: "ProfileToneCurve",
            expected: [0, 0, 0.25, 0.1875, 0.5, 0.5, 0.75, 0.8125, 1, 1], expectedText: nil),
        ProbeTag(number: 50981, name: "ProfileLookTableDims", imageIOKey: "ProfileLookTableDims", expected: dims, expectedText: nil),
        ProbeTag(number: 50982, name: "ProfileLookTableData", imageIOKey: "ProfileLookTableData", expected: lookTable, expectedText: nil),
        ProbeTag(number: 51108, name: "ProfileLookTableEncoding", imageIOKey: "ProfileLookTableEncoding", expected: [0], expectedText: nil),
        ProbeTag(number: 50937, name: "ProfileHueSatMapDims", imageIOKey: "ProfileHueSatMapDims", expected: dims, expectedText: nil),
        ProbeTag(number: 50938, name: "ProfileHueSatMapData1", imageIOKey: "ProfileHueSatMapData1", expected: hueSatMap, expectedText: nil),
        ProbeTag(number: 50939, name: "ProfileHueSatMapData2", imageIOKey: "ProfileHueSatMapData2", expected: hueSatMap, expectedText: nil),
        ProbeTag(number: 51107, name: "ProfileHueSatMapEncoding", imageIOKey: "ProfileHueSatMapEncoding", expected: [0], expectedText: nil),
    ]
}

/// Whether two lists of numbers match within 32-bit float precision.
func matches(_ found: [Double], _ expected: [Double]) -> Bool {
    found.count == expected.count && zip(found, expected).allSatisfy { abs($0 - $1) <= 1e-6 * max(1, abs($1)) }
}

/// Runs a command and returns its exit status and standard output.
func run(_ executable: String, _ arguments: [String]) -> (status: Int32, output: String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    do { try process.run() } catch { return (-1, "") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return (process.terminationStatus, String(decoding: data, as: UTF8.self))
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 1, FileManager.default.fileExists(atPath: arguments[0]) else {
    print("usage: swift docs/plans/notes-1.2/LT-S6-readback.swift <file.dng>")
    exit(2)
}
let file = URL(fileURLWithPath: arguments[0])
let scriptFolder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let dumper = scriptFolder.appendingPathComponent("../../../scripts/dump-tags.swift").standardizedFileURL.path

// 1. The project's tag reader.
let out = FileManager.default.temporaryDirectory.appendingPathComponent("s6-readback-\(UUID().uuidString)")
defer { try? FileManager.default.removeItem(at: out) }
let dump = run("/usr/bin/env", ["swift", dumper, "--redact", "--out", out.path, file.path])
guard dump.status == 0,
    let json = try? Data(contentsOf: out.appendingPathComponent("tags-report.json")),
    let report = (try? JSONSerialization.jsonObject(with: json)) as? [[String: Any]],
    let tiff = report.first?["tiff"] as? [String: Any],
    let directories = tiff["directories"] as? [[String: Any]]
else {
    print("The tag reader could not read the file:\n\(dump.output)")
    exit(1)
}

print("== 1. scripts/dump-tags.swift (TIFF structure)")
var walkFound: [String: Bool] = [:]
var walkMatches: [String: Bool] = [:]
for tag in Probe.tags {
    var lines: [String] = []
    for directory in directories {
        for entry in directory["entries"] as? [[String: Any]] ?? [] where (entry["tag"] as? Int) == Int(tag.number) {
            let count = entry["count"] as? Int ?? -1
            let preview = entry["preview"] as? String ?? ""
            var same = count == tag.expectedCount
            if let text = tag.expectedText {
                // ASCII previews are quoted; a BYTE preview is hex of the UTF-8 bytes.
                let hex = (Array(text.utf8) + [0]).map { String(format: "%02x", $0) }.joined(separator: " ")
                same = same && (preview == "\"\(text)\"" || preview.hasPrefix(hex))
            } else if let expected = tag.expected {
                let shown = preview.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                    .compactMap(Double.init)
                same = same && matches(shown, Array(expected.prefix(shown.count)))
            }
            walkFound[tag.name] = true
            walkMatches[tag.name] = (walkMatches[tag.name] ?? false) || same
            lines.append(
                "  \(tag.name) (\(tag.number)) in \(directory["path"] as? String ?? "?"): "
                    + "\(entry["type"] as? String ?? "?")[\(count)] = \(preview)  -> \(same ? "matches the probe" : "DIFFERENT")")
        }
    }
    print(lines.isEmpty ? "  \(tag.name) (\(tag.number)): MISSING" : lines.joined(separator: "\n"))
}

// 2. ImageIO's {DNG} dictionary, full values.
print("\n== 2. ImageIO {DNG} dictionary (full values)")
var imageIOMatches: [String: Bool] = [:]
let source = CGImageSourceCreateWithURL(file as CFURL, nil)
let properties = source.flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, nil) as? [String: Any] }
let dng = properties?["{DNG}"] as? [String: Any] ?? [:]
for tag in Probe.tags {
    guard let value = dng[tag.imageIOKey] else {
        print("  \(tag.imageIOKey): MISSING")
        continue
    }
    var same = false
    if let text = tag.expectedText {
        same = (value as? String) == text
    } else if let expected = tag.expected {
        let numbers = (value as? [NSNumber])?.map(\.doubleValue) ?? (value as? NSNumber).map { [$0.doubleValue] } ?? []
        same = matches(numbers, expected)
    }
    imageIOMatches[tag.name] = same
    print("  \(tag.imageIOKey) = \(value)  -> \(same ? "matches the probe" : "DIFFERENT")")
}

// 3. exiftool, if installed.
print("\n== 3. exiftool")
let exiftool = ["/opt/homebrew/bin/exiftool", "/usr/local/bin/exiftool", "/usr/bin/exiftool"]
    .first { FileManager.default.isExecutableFile(atPath: $0) }
if let exiftool {
    let names = Probe.tags.map { "-\($0.name)" }
    print(run(exiftool, ["-a", "-G1", "-s", "-n"] + names + [file.path]).output)
} else {
    print("  not installed; skipped")
}

// Summary.
print("== Summary")
let survived = Probe.tags.filter { walkMatches[$0.name] == true || imageIOMatches[$0.name] == true }
for tag in Probe.tags {
    let state =
        walkMatches[tag.name] == true || imageIOMatches[tag.name] == true
        ? "survived with the probe's values" : (walkFound[tag.name] == true ? "present, other values" : "missing")
    print("  \(tag.name): \(state)")
}
print("  \(survived.count) of \(Probe.tags.count) profile tags survived.")
