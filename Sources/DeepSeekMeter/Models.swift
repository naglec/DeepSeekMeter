import Foundation

// MARK: - Баланс (официальный API DeepSeek: GET /user/balance)

struct BalanceInfo: Equatable {
    let currency: String
    let totalBalance: String
    let grantedBalance: String
    let toppedUpBalance: String

    var total: Double { Double(totalBalance) ?? 0 }
    var granted: Double { Double(grantedBalance) ?? 0 }
    var toppedUp: Double { Double(toppedUpBalance) ?? 0 }
}

struct UserSummary: Decodable {
    let normalWallets: [WalletBalance]
    let bonusWallets: [WalletBalance]
}

struct WalletBalance: Decodable {
    let currency: String
    let balance: String
    let tokenEstimation: String?
    var value: Double { Double(balance) ?? 0 }
}

// MARK: - Статус данных

enum DataStatus: Equatable {
    case notLoggedIn
    case loading
    case fresh
    case stale
    case error
    case tokenExpired
}

func dataStatus(token: String?, tokenExpired: Bool, hasData: Bool, hasError: Bool) -> DataStatus {
    if token?.isEmpty ?? true { return .notLoggedIn }
    if tokenExpired { return .tokenExpired }
    if hasError { return hasData ? .stale : .error }
    if hasData { return .fresh }
    return .loading
}
