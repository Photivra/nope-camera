import Foundation

extension Bundle {
    /// The bundle of the interface's resources, `NopeUIResources.bundle`: both String Catalogs, the
    /// built manual and its images, and the four notice files (`App/NopeUIResources/`).
    ///
    /// `NopeUI` is a static framework, so its code is linked into the app, the Lock Screen camera
    /// and the unit-test bundle, and each of them carries a copy of the resource bundle. The bundle
    /// is looked for beside the running program (`Bundle.main`) and then beside this module's code,
    /// which in the unhosted unit tests is the test bundle. It takes the place of the accessor that
    /// SwiftPM generated while `NopeUI` was a package target, so every `bundle: .module` stays as it
    /// was (decision 209).
    static let module: Bundle = {
        for host in [Bundle.main, Bundle(for: ModuleBundleToken.self)] {
            if let url = host.url(forResource: "NopeUIResources", withExtension: "bundle"),
               let bundle = Bundle(url: url) {
                return bundle
            }
        }
        fatalError("The interface's resource bundle is missing.")
    }()
}

/// A class of this module, so that `Bundle(for:)` names the bundle its code is linked into.
private final class ModuleBundleToken {}
