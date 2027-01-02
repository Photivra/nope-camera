extension AsyncStream where Element: Sendable {
    /// A stream that makes the one it reads from only when it is read itself.
    ///
    /// A stream made with a task that forwards another one starts that other one at once, before anyone
    /// reads. For the location, that would turn it on with nobody to use it (AGENTS.md, "Battery").
    ///
    /// The source ends when the reading task is cancelled, or when this stream is let go. Like every
    /// `AsyncStream`, it has one reader.
    ///
    /// - Parameters:
    ///   - makeSource: Makes the stream to read from. Called once, at the first read.
    ///   - transform: What this stream gives for an element of the source, or `nil` to leave it out.
    /// - Returns: The stream.
    @_spi(NopeInternals) public static func whenRead<Source: Sendable>(
        _ makeSource: @escaping @Sendable () -> AsyncStream<Source>, _ transform: @escaping @Sendable (Source) -> Element?
    ) -> AsyncStream<Element> {
        let source = SourceWhenRead(makeSource)
        return AsyncStream<Element>(unfolding: {
            while let element = await source.next() {
                if let result = transform(element) { return result }
            }
            return nil
        })
    }
}

/// The source of a stream made with ``AsyncStream/whenRead(_:_:)``.
///
/// `@unchecked Sendable`: only the stream's one reader uses it, one read after another.
private final class SourceWhenRead<Element: Sendable>: @unchecked Sendable {
    /// Makes the source.
    private let make: @Sendable () -> AsyncStream<Element>

    /// Reads the source, once it is made.
    private var iterator: AsyncStream<Element>.Iterator?

    /// Creates a source that isn't made yet.
    ///
    /// - Parameter make: Makes it.
    init(_ make: @escaping @Sendable () -> AsyncStream<Element>) {
        self.make = make
    }

    /// The next element, from a source made now when this is the first read.
    ///
    /// - Returns: `nil` when the source has ended or the reading task is cancelled.
    func next() async -> Element? {
        // A copy reads the same stream: an iterator holds only a reference to it.
        var reader = iterator ?? make().makeAsyncIterator()
        iterator = reader
        return await reader.next()
    }
}
