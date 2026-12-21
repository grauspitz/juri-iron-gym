import SwiftUI
import CoreText
import UIKit
import OSLog

// 实机重新签名与安装：
// 1. 连接并解锁 iPhone，在 Xcode 的 Settings > Accounts 登录开发者账号。
// 2. 打开项目，检查 BarbellTraining 和 BarbellWidget 的 Signing & Capabilities，
//    确认均启用自动签名且选择正确的 Team。
// 3. 如果自动签名继续使用即将过期的描述文件，先备份主应用和小组件对应的
//    本地描述文件，再移出 ~/Library/Developer/Xcode/UserData/Provisioning Profiles，
//    让 Xcode 重新生成。
//    保留其他项目的描述文件；操作后恢复备份，不覆盖新生成的文件。
// 4. 选择连接的 iPhone，构建并安装应用；如果构建仍引用已移出的描述文件，
//    使用新的 DerivedData 目录重新构建。安装时不要先卸载已有应用。
// 5. 检查构建产物中主应用及 PlugIns/BarbellWidget.appex 的 embedded.mobileprovision，
//    确认 ExpirationDate 已更新，并确认实机安装成功。
@main
struct BarbellTrainingApp: App {
    @UIApplicationDelegateAdaptor(TrainingAppDelegate.self) private var appDelegate
    @StateObject private var store = TrainingStore()

    init() {
        for name in ["Orbitron", "ZCOOLQingKeHuangYou-Regular", "BaoCanMouHuiTing-Regular"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "ttf") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store)
        }
    }
}

enum ShareShortcutLog {
    private static let logger = Logger(subsystem: "com.personal.barbelltraining", category: "ShareShortcut")
    static func write(_ event: String, _ fields: [String: Any] = [:]) {
        var payload = fields
        payload["event"] = event
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]),
              let json = String(data: data, encoding: .utf8) else { return }
        logger.info("\(json, privacy: .public)")
    }
}

@MainActor final class TrainingShortcuts: ObservableObject {
    static let shared = TrainingShortcuts()
    static let shareToday = "com.personal.barbelltraining.shareToday"
    @Published var pendingShare = false
    private var lastURLReceivedAt: TimeInterval = 0

    func receiveURL(_ url: URL, source: String) {
        let matches = url.scheme?.lowercased() == "barbelltraining" && url.host?.lowercased() == "share-today"
        ShareShortcutLog.write("url_received", ["source": source, "scheme": url.scheme ?? "", "host": url.host ?? "", "matches": matches])
        guard matches else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastURLReceivedAt > 1 else {
            ShareShortcutLog.write("url_duplicate_ignored", ["source": source])
            return
        }
        lastURLReceivedAt = now
        pendingShare = true
    }

    func receive(_ item: UIApplicationShortcutItem) -> Bool {
        guard item.type == Self.shareToday else { return false }
        pendingShare = true
        return true
    }
}

final class TrainingAppDelegate: NSObject, UIApplicationDelegate {
    static var orientationMask: UIInterfaceOrientationMask = .all

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        Self.orientationMask
    }

    @MainActor static func setTrainingOrientation(_ enabled: Bool) {
        orientationMask = enabled ? .portrait : .all
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) where scene.activationState == .foregroundActive {
            for window in scene.windows {
                window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            if enabled {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
            }
        }
        if !enabled { UIViewController.attemptRotationToDeviceOrientation() }
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        application.shortcutItems = [UIApplicationShortcutItem(type: TrainingShortcuts.shareToday,
            localizedTitle: "分享今日卡片", localizedSubtitle: nil,
            icon: UIApplicationShortcutIcon(systemImageName: "square.and.arrow.up"), userInfo: nil)]
        return true
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        configuration.delegateClass = TrainingSceneDelegate.self
        return configuration
    }
}

final class TrainingSceneDelegate: NSObject, UIWindowSceneDelegate {
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        if let item = connectionOptions.shortcutItem { _ = TrainingShortcuts.shared.receive(item) }
        for context in connectionOptions.urlContexts {
            TrainingShortcuts.shared.receiveURL(context.url, source: "scene_connect")
        }
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        for context in URLContexts {
            TrainingShortcuts.shared.receiveURL(context.url, source: "scene_open")
        }
    }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        completionHandler(TrainingShortcuts.shared.receive(shortcutItem))
    }
}
