import SwiftUI

/// Content that is made in a view's own `body`, after the view around it is done with its own.
///
/// Use it around large content that many modifiers follow. SwiftUI's modifiers wrap the view before
/// them as a value, so a chain of modifiers in one `body` holds a copy of the content for each of them
/// on the main thread's stack, which is about 1 MB on an iPhone. This view holds a closure alone, so the
/// chain stays small, and the content is made once the chain is off the stack.
///
/// It changes nothing on the screen: it has no layout, state or identity of its own, and the content
/// reads the state and the environment of the view that made the closure.
struct OwnBody<Content: View>: View {
    /// Makes the content.
    private let content: () -> Content

    /// Creates the view.
    ///
    /// - Parameter content: Makes the content, each time this view's body is evaluated.
    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    /// The content.
    var body: some View { content() }
}
