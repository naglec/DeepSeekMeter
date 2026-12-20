import Foundation
import WebKit

/// Хранилище WAF-cookie (`aws-waf-token`), полученного после прохождения AWS WAF challenge
/// во встроенном WKWebView. Нужно для API-запросов из URLSession: без cookie платформа
/// отвечает HTTP 202 с `x-amzn-waf-action: challenge`.
enum WafCookieStore {
    private static let tokenKey = "settings.wafToken"
    private static let expiryKey = "settings.wafTokenExpiry"

    static func save(_ cookie: HTTPCookie) {
        guard !cookie.value.isEmpty else { return }
        UserDefaults.standard.set(cookie.value, forKey: tokenKey)
        if let expires = cookie.expiresDate {
            UserDefaults.standard.set(expires, forKey: expiryKey)
        } else {
            UserDefaults.standard.removeObject(forKey: expiryKey)
        }
    }

    static func cookieHeader() -> String? {
        guard let value = UserDefaults.standard.string(forKey: tokenKey), !value.isEmpty else {
            return nil
        }
        if let expiry = UserDefaults.standard.object(forKey: expiryKey) as? Date, expiry < Date() {
            return nil
        }
        return "aws-waf-token=\(value)"
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: tokenKey)
        UserDefaults.standard.removeObject(forKey: expiryKey)
    }
}

/// Решает AWS WAF challenge в скрытом WKWebView и возвращает свежий `aws-waf-token`.
/// Вызывается только при получении HTTP 202 (истёкший или отсутствующий cookie).
@MainActor
final class WafChallengeSolver {
    static let shared = WafChallengeSolver()

    private var inFlight: Task<String?, Never>?

    /// Возвращает значение свежего cookie или nil при таймауте.
    func freshCookie() async -> String? {
        if let existing = inFlight {
            return await existing.value
        }
        let task = Task<String?, Never> { @MainActor in
            await self.runChallenge()
        }
        inFlight = task
        let result = await task.value
        inFlight = nil
        return result
    }

    private func runChallenge() async -> String? {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let webView = WKWebView(
            frame: NSRect(x: 0, y: 0, width: 480, height: 600),
            configuration: configuration
        )
        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15"
        webView.load(URLRequest(url: URL(string: "https://platform.deepseek.com/")!))

        // Challenge обычно решается за 1–4 секунды; ждём до 20 секунд.
        for _ in 0..<40 {
            try? await Task.sleep(nanoseconds: 500_000_000)
            if let cookie = await wafCookie(from: configuration.websiteDataStore) {
                WafCookieStore.save(cookie)
                return cookie.value
            }
        }
        _ = webView
        return nil
    }

    private func wafCookie(from store: WKWebsiteDataStore) async -> HTTPCookie? {
        await withCheckedContinuation { continuation in
            store.httpCookieStore.getAllCookies { cookies in
                continuation.resume(returning: cookies.first { $0.name == "aws-waf-token" })
            }
        }
    }
}
