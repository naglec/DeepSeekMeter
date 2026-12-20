import Foundation
import Combine

/// 应用状态中枢：轮询余额 + 用量、暴露给 SwiftUI 视图
@MainActor
final class AppModel: ObservableObject {
    let settings: SettingsStore

    @Published var lastBalance: BalanceInfo?
    @Published var lastUpdate: Date?
    @Published var lastError: String?

    @Published var monthUsage: MonthUsage?
    @Published var usageError: String?
    @Published var platformTokenExpired = false

    @Published var isFetching = false

    /// 当前账户币种（余额/登录接口返回，用于费用展示，不再写死 CNY）
    @Published var currency: String = "CNY"

    /// 数据可信度状态（托盘/悬浮窗/错误提示共用，保证一致）
    var status: DataStatus {
        dataStatus(
            token: settings.platformToken,
            tokenExpired: platformTokenExpired,
            hasData: lastBalance != nil || monthUsage != nil,
            hasError: lastError != nil || usageError != nil
        )
    }

    private let platformService = PlatformService()
    private var timer: Timer?

    /// Режим официального API-ключа: доступен только баланс (публичный API не отдаёт историю расходов).
    var isApiKeyMode: Bool {
        PlatformService.isApiKey(settings.platformToken)
    }

    init(settings: SettingsStore) {
        self.settings = settings
    }

    // MARK: - 轮询

    func startPolling() {
        timer?.invalidate()
        let interval = settings.refreshInterval
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
        refresh() // 启动时立即拉一次
    }

    func stopPolling() {
        timer?.invalidate()
        timer = nil
    }

    func setRefreshInterval(_ interval: TimeInterval) {
        settings.refreshInterval = interval
        startPolling()
    }

    func refresh() {
        Task { await performRefresh() }
    }

    // MARK: - 拉取

    private func performRefresh() async {
        guard !isFetching else { return }
        isFetching = true
        defer { isFetching = false }

        await fetchBalance()
    }

    /// 余额（平台侧 get_user_summary）
    private func fetchBalance() async {
        guard !settings.platformToken.isEmpty else {
            lastBalance = nil
            return
        }
        do {
            let summary = try await platformService.fetchSummary(token: settings.platformToken)
            guard let wallet = summary.normalWallets.first else {
                // 接口成功但钱包列表为空：识别为明确空状态，不保留旧余额
                lastBalance = nil
                lastError = "Данные баланса пусты"
                return
            }
            let bonus = summary.bonusWallets.first?.value ?? 0
            lastBalance = BalanceInfo(
                currency: wallet.currency,
                totalBalance: String(wallet.value),
                grantedBalance: String(bonus),
                toppedUpBalance: String(max(0, wallet.value - bonus))
            )
            currency = wallet.currency
            lastUpdate = Date()
            lastError = nil
        } catch {
            // 保留旧余额，仅标记错误（旧数据由 status=stale 标注「可能过期」）
            lastError = (error as? PlatformError)?.message ?? error.localizedDescription
            if case PlatformError.api(let code, _) = error, code == 40002 || code == 40003 {
                platformTokenExpired = true
            }
        }
    }

    // MARK: - Платформенный API-ключ (только официальный API)

    /// Сохраняет API-ключ DeepSeek (sk-…) и сразу проверяет его балансом; возвращает успех
    @discardableResult
    func savePlatformToken(_ token: String) async -> Bool {
        let trimmed = Self.normalizeToken(token)
        guard !trimmed.isEmpty else {
            usageError = PlatformError.emptyToken.message
            return false
        }
        guard PlatformService.isApiKey(trimmed) else {
            usageError = "Нужен API-ключ DeepSeek (sk-…). Вход через браузер и userToken больше не поддерживаются."
            return false
        }
        Self.logTokenShape(trimmed)
        do {
            let user = try await platformService.fetchCurrentUser(token: trimmed)
            settings.platformToken = trimmed
            settings.platformUserName = user.email
            currency = user.currency
            usageError = nil
            monthUsage = nil
            platformTokenExpired = false
            await fetchBalance()
            return usageError == nil && lastError == nil
        } catch {
            let message = (error as? PlatformError)?.message ?? error.localizedDescription
            NSLog("[DeepSeekMeter] savePlatformToken failed: \(message)")
            usageError = message
            return false
        }
    }

    /// Нормализует вставленный токен: убирает Bearer/кавычки и разворачивает
    /// localStorage-обёртку `{"value":"...","__version":"0"}` (её копирует DevTools).
    private static func normalizeToken(_ raw: String) -> String {
        var t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.lowercased().hasPrefix("bearer ") {
            t = String(t.dropFirst(7)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if t.count >= 2, t.hasPrefix("\""), t.hasSuffix("\"") {
            t = String(t.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        for _ in 0..<3 {
            guard let data = t.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let v = obj["value"] as? String, !v.isEmpty else { break }
            t = v.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return t
    }

    /// Диагностика структуры токена без вывода самого секрета: длина, JWT-части, exp/iat.
    private static func logTokenShape(_ token: String) {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        var info = "len=\(token.count) parts=\(parts.count) prefix=\(token.prefix(3))"
        if parts.count == 3 {
            var payload = String(parts[1])
            while payload.count % 4 != 0 { payload += "=" }
            payload = payload.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
            if let data = Data(base64Encoded: payload),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let keys = obj.keys.sorted().joined(separator: ",")
                let exp = obj["exp"].map { "\($0)" } ?? "nil"
                let iat = obj["iat"].map { "\($0)" } ?? "nil"
                info += " claims=[\(keys)] exp=\(exp) iat=\(iat)"
                if let exp = obj["exp"] as? TimeInterval {
                    info += " expDate=\(Date(timeIntervalSince1970: exp))"
                }
            }
        }
        NSLog("[DeepSeekMeter] token shape: \(info)")
    }

    func clearPlatformToken() {
        settings.clearPlatformToken()
        monthUsage = nil
        usageError = nil
        lastBalance = nil
        lastError = nil
        platformTokenExpired = false
        currency = "CNY"
    }
}
