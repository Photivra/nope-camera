import XCTest
import notify

extension NopeAppUITests {
    /// Sends the app a simulated low-memory warning (`SimulatedMemoryWarning`, Debug builds only):
    /// the Last Photo viewer's previews and held files are released and the records stay, so the
    /// viewer shows "Saved in Photos". Leaving the app no longer does this, because it drops those
    /// records as well (issue #327, decision 214).
    @MainActor
    func simulateMemoryWarning() {
        notify_post("com.photivra.nope.debug.simulatedMemoryWarning")
        settle()
    }
}
