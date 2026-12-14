// store-page: compares and publishes the App Store page from store/ (Tools/StorePage/README.md).
import Foundation
import StorePageKit

let output = StandardOutput()
do {
    let directory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let options = try Command.parse(Array(CommandLine.arguments.dropFirst()), currentDirectory: directory)
    let key = try Command.key(from: ProcessInfo.processInfo.environment)
    let api = APIClient(transport: NetworkTransport()) { try Token.make(key: key, now: Date()) }
    try await StorePage(api: api, output: output).run(options)
} catch {
    FileHandle.standardError.write(Data("store-page: \(error)\n".utf8))
    exit(1)
}
