#if DEBUG
// Temporary diagnosis for issue #422; not for merging.

import UIKit

/// Logs what the system's swipe back gestures do, to a file a UI test reads.
@MainActor
final class PopProbe: NSObject {
    static let shared = PopProbe()
    static let isOn = ProcessInfo.processInfo.arguments.contains("-NopePopProbe")
    static let path = "/tmp/nope-pop-probe.log"

    private var lines: [String] = []
    private var seen = Set<ObjectIdentifier>()
    private var link: CADisplayLink?
    private var lastTick: CFTimeInterval = 0
    private var ticks = 0

    func start() {
        guard Self.isOn, link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func log(_ text: String) {
        lines.append(String(format: "%.3f ", CACurrentMediaTime()) + text)
    }

    private func flush() {
        guard !lines.isEmpty else { return }
        let data = Data((lines.joined(separator: "\n") + "\n").utf8)
        lines = []
        if let handle = FileHandle(forWritingAtPath: Self.path) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: data)
            try? handle.close()
        } else {
            FileManager.default.createFile(atPath: Self.path, contents: data)
        }
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = CACurrentMediaTime()
        if lastTick > 0, now - lastTick > 0.06 { log(String(format: "gap %.3f", now - lastTick)) }
        lastTick = now
        ticks += 1
        if ticks % 15 == 0 { attach() }
        if ticks % 30 == 0 { flush() }
    }

    private func attach() {
        for scene in UIApplication.shared.connectedScenes {
            for window in (scene as? UIWindowScene)?.windows ?? [] { visit(window.rootViewController) }
        }
    }

    private func visit(_ controller: UIViewController?) {
        guard let controller else { return }
        if let navigation = controller as? UINavigationController, seen.insert(ObjectIdentifier(navigation)).inserted {
            log("attached \(type(of: navigation))")
            navigation.interactivePopGestureRecognizer?.addTarget(self, action: #selector(edge(_:)))
            navigation.interactiveContentPopGestureRecognizer?.addTarget(self, action: #selector(content(_:)))
        }
        for child in controller.children { visit(child) }
        visit(controller.presentedViewController)
    }

    @objc private func edge(_ recognizer: UIGestureRecognizer) { report("edge", recognizer) }
    @objc private func content(_ recognizer: UIGestureRecognizer) { report("content", recognizer) }

    private func report(_ name: String, _ recognizer: UIGestureRecognizer) {
        var text = "\(name) state \(recognizer.state.rawValue) at \(Int(recognizer.location(in: nil).x))"
        if let pan = recognizer as? UIPanGestureRecognizer {
            text += String(format: " moved %.0f velocity %.0f", pan.translation(in: nil).x, pan.velocity(in: nil).x)
        }
        log(text)
        guard recognizer.state == .began || recognizer.state == .ended || recognizer.state == .cancelled else { return }
        var responder: UIResponder? = recognizer.view
        while let current = responder, !(current is UINavigationController) { responder = current.next }
        guard let navigation = responder as? UINavigationController else { return log("no navigation controller") }
        log("\(name) coordinator \(navigation.transitionCoordinator != nil) pages \(navigation.viewControllers.count)")
        guard recognizer.state == .began else { return }
        navigation.transitionCoordinator?.notifyWhenInteractionChanges { context in
            let text = String(
                format: "interaction ended: cancelled %d percent %.2f velocity %.2f", context.isCancelled ? 1 : 0,
                context.percentComplete, context.completionVelocity)
            MainActor.assumeIsolated { PopProbe.shared.log(text) }
        }
    }
}
#endif
