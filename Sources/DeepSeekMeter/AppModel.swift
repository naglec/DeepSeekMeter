import Foundation
import Combine

/// Состояние приложения: баланс по официальному API-ключу DeepSeek.
@MainActor
final class AppModel: ObservableObject {
    let settings: SettingsStore

    @Published var lastBalance: BalanceInfo?
    @Published var lastUpdate: Date?
    @Published var lastError: String?
    @Published var isFetching = false
    @Published var currency: String = "CNY"

    var status: DataStatus {
        dataStatus(
            token: settings.platformToken,
            tokenExpired: false,
            hasData: lastBalance != nil,
            hasError: lastError != nil
        )
    }

    private let platformService = PlatformService()
    private var timer: Timer?

    init(settings: SettingsStore) {
        self.settings = settings
    }

    // MARK: - Опрос

    func startPolling() {
        timer?.invalidate()
        let interval = settings.refreshInterval
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
        refresh()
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

    private func performRefresh() async {
        guard !isFetching else { return }
        isFetching = true
        defer { isFetching = false }
        await fetchBalance()
    }

    private func fetchBalance() async {
        guard !settings.platformToken.isEmpty else {
            lastBalance = nil
            return
        }
        do {
            let summary = try await platformService.fetchSummary(token: settings.platformToken)
            guard let wallet = summary.normalWallets.first else {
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
            lastError = (error as? PlatformError)?.message ?? error.localizedDescription
        }
    }

    // MARK: - API-ключ

    /// Сохраняет API-ключ DeepSeek (sk-…) и сразу проверяет его балансом.
    @discardableResult
    func savePlatformToken(_ token: String) async -> Bool {
        let trimmed = Self.normalizeToken(token)
        guard !trimmed.isEmpty else {
            lastError = PlatformError.emptyToken.message
            return false
        }
        guard PlatformService.isApiKey(trimmed) else {
            lastError = "Нужен API-ключ DeepSeek (sk-…). Вход через браузер и userToken не поддерживаются."
            return false
        }
        do {
            let user = try await platformService.fetchCurrentUser(token: trimmed)
            settings.platformToken = trimmed
            settings.platformUserName = user.email
            currency = user.currency
            lastError = nil
            await fetchBalance()
            return lastError == nil
        } catch {
            lastError = (error as? PlatformError)?.message ?? error.localizedDescription
            return false
        }
    }

    private static func normalizeToken(_ raw: String) -> String {
        var t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.lowercased().hasPrefix("bearer ") {
            t = String(t.dropFirst(7)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if t.count >= 2, t.hasPrefix("\""), t.hasSuffix("\"") {
            t = String(t.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return t
    }

    func clearPlatformToken() {
        settings.clearPlatformToken()
        lastBalance = nil
        lastError = nil
        lastUpdate = nil
        currency = "CNY"
    }
}
