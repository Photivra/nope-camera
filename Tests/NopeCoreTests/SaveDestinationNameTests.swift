import Testing

@testable import NopeCore

/// The save destination's name (decision 182): the Photos app by default, or an app's own two
/// forms.
struct SaveDestinationNameTests {
    @Test func photosHoldsNoName() {
        #expect(SaveDestinationName.photos.name == nil)
        #expect(SaveDestinationName.photos.place == nil)
    }

    @Test func anAppsOwnDestinationKeepsBothForms() {
        let folder = SaveDestinationName(name: "Example Folder", place: "your Example Folder")
        #expect(folder.name == "Example Folder")
        #expect(folder.place == "your Example Folder")
        #expect(folder != .photos)
        #expect(folder == SaveDestinationName(name: "Example Folder", place: "your Example Folder"))
    }
}
