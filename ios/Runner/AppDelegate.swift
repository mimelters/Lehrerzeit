import ActivityKit
import Flutter
import UIKit

// Mirrors TimerActivityAttributes defined in TimerActivityExtension.
// Both must stay in sync.
@available(iOS 16.2, *)
struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var categoryName: String
        var startTime: Date
    }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {

    private var siriChannel: FlutterMethodChannel?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    @objc private func appDidBecomeActive() {
        Task {
            guard let action = await PendingIntentStore.shared.pendingAction else { return }
            await PendingIntentStore.shared.clear()
            await MainActor.run {
                self.siriChannel?.invokeMethod(action, arguments: [:])
            }
        }
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

        guard let controller = engineBridge.pluginRegistry as? FlutterViewController else {
            let messenger = engineBridge.pluginRegistry.registrar(forPlugin: "LiveActivity")!.messenger()
            setupLiveActivityChannel(binaryMessenger: messenger)
            setupSiriChannel(binaryMessenger: messenger)
            return
        }
        setupLiveActivityChannel(binaryMessenger: controller.binaryMessenger)
        setupSiriChannel(binaryMessenger: controller.binaryMessenger)
    }

    private func setupLiveActivityChannel(binaryMessenger: FlutterBinaryMessenger) {
        let channel = FlutterMethodChannel(
            name: "com.lehrerzeit/live_activity",
            binaryMessenger: binaryMessenger
        )
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self else { return }
            switch call.method {
            case "start":
                guard #available(iOS 16.2, *) else { result(nil); return }
                guard let args = call.arguments as? [String: Any],
                      let name = args["categoryName"] as? String,
                      let startMs = args["startTimeMs"] as? Double
                else {
                    result(FlutterError(code: "BAD_ARGS", message: nil, details: nil))
                    return
                }
                self.startActivity(categoryName: name, startTime: Date(timeIntervalSince1970: startMs / 1000))
                result(nil)
            case "stop":
                self.stopActivity()
                result(nil)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    private func setupSiriChannel(binaryMessenger: FlutterBinaryMessenger) {
        siriChannel = FlutterMethodChannel(
            name: "com.lehrerzeit/siri",
            binaryMessenger: binaryMessenger
        )
        siriChannel?.setMethodCallHandler { _, result in result(nil) }
    }

    @available(iOS 16.2, *)
    private func startActivity(categoryName: String, startTime: Date) {
        stopActivity()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = TimerActivityAttributes.ContentState(
            categoryName: categoryName,
            startTime: startTime
        )
        let content = ActivityContent(state: state, staleDate: nil)
        do {
            _ = try Activity<TimerActivityAttributes>.request(
                attributes: TimerActivityAttributes(),
                content: content,
                pushType: nil
            )
        } catch {
            // Live Activities not available — silent fail
        }
    }

    private func stopActivity() {
        guard #available(iOS 16.2, *) else { return }
        Task {
            for activity in Activity<TimerActivityAttributes>.activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
