import SwiftUI
import Testing

@testable import NopeUI

/// A menu's item with an icon. How the menu colors the icon needs the running app
/// (`testTheIconsOfAStylesMenuHaveTheirWordsColors`).
@MainActor
struct NopeMenuButtonTests {
    @Test func theItemKeepsItsRoleAndAction() {
        var used = 0
        let rename = NopeMenuButton(Text(verbatim: "Rename"), systemImage: "pencil") { used += 1 }
        let delete = NopeMenuButton(Text(verbatim: "Delete"), systemImage: "trash", role: .destructive) { used += 10 }
        #expect(rename.role == nil)
        #expect(delete.role == .destructive)
        rename.action()
        delete.action()
        #expect(used == 11)
        #expect(ImageRenderer(content: rename).uiImage != nil)
        #expect(ImageRenderer(content: delete).uiImage != nil)
    }
}
