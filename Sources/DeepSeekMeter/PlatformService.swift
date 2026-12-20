import Foundation

enum PlatformError: LocalizedError {
    case emptyToken
    case network(String)
    case http(Int)
    case api(code: Int, msg: String)
    case decoding(String)

    var errorDescription: String? { message }

    var message: String {
        switch self {
        case .emptyToken:
            return "Сначала укажите API-ключ DeepSeek (sk-…)"
        case .network(let detail):
            return "Ошибка получения баланса: \(detail)"
        case .http(let code):
            return "Ошибка получения баланса (HTTP \(code))"
        case .api(let code, let msg):
            if code == 401 {
                return "API-ключ недействителен"
            }
            return "Ошибка API DeepSeek (\(code)): \(msg)"
        case .decoding(let detail):
            return "Ошибка разбора ответа: \(detail)"
        }
    }
}

/// Официальный API DeepSeek (api.deepseek.com), авторизация API-ключом sk-…
struct PlatformService {
    private static let apiBaseURL = "https://api.deepseek.com"

    static func isApiKey(_ token: String) -> Bool {
        token.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("sk-")
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    /// Проверяет API-ключ запросом баланса.
    func fetchCurrentUser(token: String) async throws -> (email: String, currency: String) {
        let summary = try await fetchSummary(token: token)
        let currency = summary.normalWallets.first?.currency ?? "CNY"
        return ("API-ключ", currency)
    }

    /// GET https://api.deepseek.com/user/balance — единственный эндпоинт для мониторинга аккаунта.
    func fetchSummary(token: String) async throws -> UserSummary {
        struct ApiBalanceInfo: Decodable {
            let currency: String
            let totalBalance: String
            let grantedBalance: String
            let toppedUpBalance: String
        }
        struct ApiBalanceResponse: Decodable {
            let isAvailable: Bool
            let balanceInfos: [ApiBalanceInfo]
        }
        guard !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PlatformError.emptyToken
        }
        guard let url = URL(string: Self.apiBaseURL + "/user/balance") else {
            throw PlatformError.decoding("Неверный URL")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw PlatformError.network(error.localizedDescription)
        }
        if let http = response as? HTTPURLResponse, http.statusCode == 401 || http.statusCode == 403 {
            throw PlatformError.api(code: 401, msg: "Неверный API-ключ")
        }
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw PlatformError.http(http.statusCode)
        }
        let decoded: ApiBalanceResponse
        do {
            decoded = try Self.decoder.decode(ApiBalanceResponse.self, from: data)
        } catch {
            throw PlatformError.decoding(error.localizedDescription)
        }
        guard let info = decoded.balanceInfos.max(by: {
            (Double($0.totalBalance) ?? 0) < (Double($1.totalBalance) ?? 0)
        }) else {
            throw PlatformError.api(code: -1, msg: "Данные баланса пусты")
        }
        return UserSummary(
            normalWallets: [WalletBalance(currency: info.currency, balance: info.totalBalance, tokenEstimation: nil)],
            bonusWallets: [WalletBalance(currency: info.currency, balance: info.grantedBalance, tokenEstimation: nil)]
        )
    }
}
