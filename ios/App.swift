import Foundation
import UIKit
import UserNotifications
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene, willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.rootViewController = DemoController()
        self.window = window
        window.makeKeyAndVisible()
    }
}

private struct SavedReply: Codable {
    var status: String
    var reply: String?
}

private struct SampleReply: Decodable {
    let reply: String
}

private final class RejectRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

@MainActor
private final class WebBridge: NSObject, WKScriptMessageHandlerWithReply {
    weak var controller: DemoController?

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping (Any?, String?) -> Void
    ) {
        guard let controller else {
            replyHandler(nil, "App unavailable")
            return
        }
        controller.receive(message, reply: replyHandler)
    }
}

private final class DemoController: UIViewController, WKNavigationDelegate {
    private lazy var siteURL: URL? = {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "DemoSiteURL") as? String,
              let url = URL(string: value), url.scheme == "https",
              url.host != nil, url.user == nil, url.password == nil,
              url.port == nil, url.path == "" || url.path == "/",
              url.query == nil, url.fragment == nil else { return nil }
        return url
    }()

    private let storageURL = URL.applicationSupportDirectory.appendingPathComponent("reply.json")
    private lazy var state: SavedReply = {
        guard let data = try? Data(contentsOf: storageURL),
              let saved = try? JSONDecoder().decode(SavedReply.self, from: data) else {
            return SavedReply(status: "idle")
        }
        return saved
    }()
    private let session = URLSession(
        configuration: .ephemeral, delegate: RejectRedirects(), delegateQueue: nil
    )
    private var requestTask: Task<Void, Never>?
    private var backgroundID: UIBackgroundTaskIdentifier = .invalid
    private var webView: WKWebView?
    private let errorLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        errorLabel.numberOfLines = 0
        errorLabel.textAlignment = .center
        pin(errorLabel, inset: 20)
        guard let siteURL else {
            errorLabel.text = "请在 GitHub Actions 配置 SITE_URL 后重建。"
            return
        }

        let configuration = WKWebViewConfiguration()
        let bridge = WebBridge()
        bridge.controller = self
        configuration.userContentController.addScriptMessageHandler(
            bridge, contentWorld: .page, name: "demo"
        )
        let browser = WKWebView(frame: .zero, configuration: configuration)
        browser.navigationDelegate = self
        webView = browser
        pin(browser, inset: 0)
        view.bringSubviewToFront(errorLabel)
        errorLabel.isHidden = true
        browser.load(URLRequest(url: siteURL, cachePolicy: .reloadRevalidatingCacheData))
    }

    private func pin(_ child: UIView, inset: CGFloat) {
        view.addSubview(child)
        child.translatesAutoresizingMaskIntoConstraints = false
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            child.topAnchor.constraint(equalTo: safe.topAnchor, constant: inset),
            child.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -inset),
            child.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: inset),
            child.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -inset)
        ])
    }

    private func allows(_ url: URL?) -> Bool {
        guard let url, let siteURL else { return false }
        return url.scheme == "https" && url.host?.lowercased() == siteURL.host?.lowercased()
            && (url.port ?? 443) == 443 && url.user == nil && url.password == nil
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        decisionHandler(action.targetFrame?.isMainFrame == true && allows(action.request.url)
            ? .allow : .cancel)
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
        decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
    ) {
        decisionHandler(response.isForMainFrame && allows(response.response.url) ? .allow : .cancel)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        errorLabel.isHidden = true
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        errorLabel.text = "网页加载失败。检查网络和站点地址，再重新打开 App。"
        errorLabel.backgroundColor = .systemBackground
        errorLabel.isHidden = false
    }

    // WKWebView 的消息回调在主线程。异步工作通过控制器继承主 actor。
    func receive(_ message: WKScriptMessage, reply: @escaping (Any?, String?) -> Void) {
        guard let siteURL, message.webView === webView, message.frameInfo.isMainFrame,
              allows(message.frameInfo.request.url),
              message.frameInfo.securityOrigin.protocol == "https",
              message.frameInfo.securityOrigin.host.lowercased() == siteURL.host?.lowercased(),
              [0, 443].contains(message.frameInfo.securityOrigin.port),
              let body = message.body as? [String: String],
              body.count == 1, let command = body["command"] else {
            reply(nil, "Untrusted message")
            return
        }

        switch command {
        case "status":
            reply(snapshot(), nil)
        case "request":
            do {
                try startRequest()
                reply(snapshot(), nil)
            } catch {
                reply(nil, "Could not save the request")
            }
        case "permission":
            Task {
                do {
                    let allowed = try await UNUserNotificationCenter.current()
                        .requestAuthorization(options: [.alert, .sound])
                    reply(["note": allowed ? "已允许通知。" : "通知权限未开启。"], nil)
                } catch {
                    reply(nil, "Notification permission failed")
                }
            }
        case "testNotification":
            Task {
                do {
                    try await addNotification(message: "这条通知由这部 iPhone 发出。", delay: 4)
                    reply(["note": "测试通知已安排，约四秒后送达。"], nil)
                } catch {
                    reply(nil, "Notifications unavailable")
                }
            }
        default:
            reply(nil, "Unknown command")
        }
    }

    private func snapshot() -> [String: String] {
        let status = requestTask != nil ? "running" : state.status
        return ["status": status, "reply": state.reply ?? ""]
    }

    private func save(_ newState: SavedReply) throws {
        try FileManager.default.createDirectory(
            at: storageURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(newState)
        try data.write(to: storageURL, options: .atomic)
        state = newState
    }

    private func startRequest() throws {
        guard requestTask == nil, let siteURL else { return }
        let endpoint = siteURL.appendingPathComponent("sample.json")
        try save(SavedReply(status: "pending", reply: state.reply))
        backgroundID = UIApplication.shared.beginBackgroundTask(withName: "Fetch demo reply") {
            [weak self] in
            MainActor.assumeIsolated {
                self?.requestTask?.cancel()
                self?.endBackgroundTask()
            }
        }

        requestTask = Task {
            defer {
                requestTask = nil
                endBackgroundTask()
            }
            do {
                // 留出切回桌面的时间。实际产品应移除此演示延迟。
                try await Task.sleep(nanoseconds: 3_000_000_000)
                let request = URLRequest(
                    url: endpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12
                )
                let (data, response) = try await session.data(for: request)
                try Task.checkCancellation()
                guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                      allows(http.url), data.count <= 16_384 else { throw URLError(.badServerResponse) }
                let reply = try JSONDecoder().decode(SampleReply.self, from: data).reply
                try save(SavedReply(status: "done", reply: reply))
                if view.window?.windowScene?.activationState != .foregroundActive {
                    try? await addNotification(message: "示例回复已保存。", delay: nil)
                }
            } catch {
                // Interrupted or force-quit work remains pending on disk.
                if !Task.isCancelled {
                    try? save(SavedReply(status: "failed", reply: state.reply))
                }
            }
        }
    }

    private func endBackgroundTask() {
        guard backgroundID != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundID)
        backgroundID = .invalid
    }

    private func addNotification(message: String, delay: TimeInterval?) async throws {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard [.authorized, .provisional, .ephemeral].contains(settings.authorizationStatus) else {
            throw CocoaError(.userCancelled)
        }
        let content = UNMutableNotificationContent()
        content.title = "掌上实验台"
        content.body = message
        content.sound = .default
        let trigger = delay.map { UNTimeIntervalNotificationTrigger(timeInterval: $0, repeats: false) }
        try await center.add(UNNotificationRequest(
            identifier: UUID().uuidString, content: content, trigger: trigger
        ))
    }
}
