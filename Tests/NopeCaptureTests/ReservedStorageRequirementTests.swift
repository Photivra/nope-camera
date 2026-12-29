import Testing

@testable import NopeCapture

/// Which devices record ProRes to their own storage only in Pro Video Storage (issue #22).
struct ReservedStorageRequirementTests {
    /// The iPhone 16 Pro Max (`iPhone17,2`) saved ProRes inside with the space not set up (2026-12-29).
    @Test(arguments: ["iPhone14,2", "iPhone17,2", "iPhone18,1", "iPad14,3", "iPad17,1"])
    func olderModelsKeepProResInside(model: String) {
        #expect(!ReservedStorageRequirement.applies(to: model))
    }

    /// Starting ProRes without the space ends the app on an iPhone 18 Pro (`iPhone19`).
    @Test(arguments: ["iPhone19,1", "iPhone19,2", "iPhone20,1", "iPad18,1"])
    func theIPhone18ProAndNewerModelsNeedTheSpace(model: String) {
        #expect(ReservedStorageRequirement.applies(to: model))
    }

    @Test(arguments: ["", "iPhone", "arm64", "Other1,1"])
    func anUnknownModelNeedsIt(model: String) {
        #expect(ReservedStorageRequirement.applies(to: model))
    }

    /// The model list is a guess. A ProRes recording iOS refused corrects it for the rest of the run on
    /// an iPhone. On an iPad it changes nothing: the camera says so and keeps the chosen format.
    @Test func aRefusalMakesAnIPhoneNeedIt() {
        let refusals = ReservedStorageRequirement.Refusals()
        #expect(!refusals.wasNoted)
        #expect(!ReservedStorageRequirement.isRequired(on: "iPad17,3", refusals: refusals))
        #expect(ReservedStorageRequirement.isRequired(on: "iPhone19,2", refusals: refusals))
        refusals.note()
        #expect(refusals.wasNoted)
        #expect(!ReservedStorageRequirement.isRequired(on: "iPad17,3", refusals: refusals))
        #expect(ReservedStorageRequirement.isRequired(on: "iPhone17,2", refusals: refusals))
        #expect(ReservedStorageRequirement.isRequired(on: "iPhone19,2", refusals: refusals))
    }

    /// Nothing was refused in a run of the tests, so this run's answer is the model list's.
    @Test func thisRunStartsWithoutARefusal() {
        #expect(ReservedStorageRequirement.isRequired(on: "iPhone17,2") == ReservedStorageRequirement.Refusals.shared.wasNoted)
    }

    @Test func theDevicesModelIsRead() {
        #expect(!ReservedStorageRequirement.deviceModel.isEmpty)
    }
}
