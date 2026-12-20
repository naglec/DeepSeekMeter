import Foundation

enum PlatformError: LocalizedError {
    case emptyToken
    case network(String)
    case http(Int)
    case api(code: Int, msg: String)
    case decoding(String)

    var errorDescription: String? { message }

    /// 展示给用户的中文错误信息
    var message: String {
        switch self {
        case .emptyToken:
            return "Сначала укажите токен платформы в настройках"
        case .network(let detail):
            return "Ошибка получения расхода: \(detail)"
        case .http(let code):
            if code == 202 {
                return "Не удалось пройти проверку безопасности DeepSeek (HTTP 202)"
            }
            return "Ошибка получения расхода (HTTP \(code))"
        case .api(let code, let msg):
            if code == 401 {
                return "API-ключ недействителен"
            }
            if code == 40002 || code == 40003 {
                return "Токен платформы недействителен или истёк"
            }
            return "Ошибка API платформы (\(code)): \(msg)"
        case .decoding(let detail):
            return "Ошибка разбора расхода: \(detail)"
        }
    }
}

/// 平台私有接口（platform.deepseek.com，用浏览器登录态 userToken 鉴权）
struct PlatformService {
    private static let baseURL = "https://platform.deepseek.com"
    private static let apiBaseURL = "https://api.deepseek.com"
    private static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36"

    /// Официальный API-ключ (sk-…) вместо веб-сессии userToken (eyJ…).
    static func isApiKey(_ token: String) -> Bool {
        token.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("sk-")
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    // MARK: - 接口

    /// Проверяет токен и возвращает пользователя (email, currency); для API-ключа — только баланс.
    func fetchCurrentUser(token: String) async throws -> (email: String, currency: String) {
        if Self.isApiKey(token) {
            let summary = try await fetchApiBalance(token: token)
            let currency = summary.normalWallets.first?.currency ?? "CNY"
            return ("API-ключ", currency)
        }
        struct CurrentUserData: Decodable {
            let id: String
            let email: String?
            let currency: String?
        }
        struct CurrentUserBiz: Decodable {
            let bizCode: Int
            let bizMsg: String
            let bizData: CurrentUserData?
        }
        struct CurrentUserResponse: Decodable {
            let code: Int
            let msg: String
            let data: CurrentUserBiz?
        }
        let response: CurrentUserResponse = try await get("/auth-api/v0/users/current", token: token)
        try ensureSuccess(response.code, msg: response.msg)
        guard let data = response.data else {
            throw PlatformError.api(code: response.code, msg: "Данные пользователя пусты")
        }
        try ensureBizSuccess(data.bizCode, msg: data.bizMsg)
        guard let user = data.bizData else {
            throw PlatformError.api(code: response.code, msg: "Данные пользователя пусты")
        }
        return (user.email ?? "", user.currency ?? "CNY")
    }

    /// Баланс аккаунта (get_user_summary или официальный /user/balance для API-ключа)
    func fetchSummary(token: String) async throws -> UserSummary {
        if Self.isApiKey(token) {
            return try await fetchApiBalance(token: token)
        }
        struct SummaryBiz: Decodable {
            let bizCode: Int
            let bizMsg: String
            let bizData: UserSummary?
        }
        struct SummaryResponse: Decodable {
            let code: Int
            let msg: String
            let data: SummaryBiz?
        }
        let response: SummaryResponse = try await get("/api/v0/users/get_user_summary", token: token)
        try ensureSuccess(response.code, msg: response.msg)
        guard let data = response.data else {
            throw PlatformError.api(code: response.code, msg: "summary пуст")
        }
        try ensureBizSuccess(data.bizCode, msg: data.bizMsg)
        guard let bizData = data.bizData else {
            throw PlatformError.api(code: response.code, msg: "summary пуст")
        }
        return bizData
    }

    /// 按 API Key 的 token 用量（实时；start/end 为 Unix 秒，tz 为秒偏移，bucket=86400 按天分桶）
    /// 与 usage/amount（当日数据延迟数小时～次日）不同，该接口当日数据实时
    func fetchAPIKeyAmount(token: String, start: Int, end: Int, tz: Int) async throws -> APIKeyAmountData {
        struct Biz: Decodable {
            let bizCode: Int
            let bizMsg: String
            let bizData: APIKeyAmountData?
        }
        struct Resp: Decodable {
            let code: Int
            let msg: String
            let data: Biz?
        }
        let response: Resp = try await get("/api/v0/usage/by_api_key/amount?start=\(start)&end=\(end)&tz=\(tz)&bucket=86400", token: token)
        try ensureSuccess(response.code, msg: response.msg)
        guard let data = response.data else {
            throw PlatformError.api(code: response.code, msg: "by_api_key amount пуст")
        }
        try ensureBizSuccess(data.bizCode, msg: data.bizMsg)
        guard let bizData = data.bizData else {
            throw PlatformError.api(code: response.code, msg: "by_api_key amount пуст")
        }
        return bizData
    }

    /// 按 API Key 的费用（实时；start/end 为 Unix 秒，tz 为秒偏移，bucket=86400 按天分桶）
    func fetchAPIKeyCost(token: String, start: Int, end: Int, tz: Int) async throws -> APIKeyCostData {
        struct Biz: Decodable {
            let bizCode: Int
            let bizMsg: String
            let bizData: APIKeyCostData?
        }
        struct Resp: Decodable {
            let code: Int
            let msg: String
            let data: Biz?
        }
        let response: Resp = try await get("/api/v0/usage/by_api_key/cost?start=\(start)&end=\(end)&tz=\(tz)&bucket=86400", token: token)
        try ensureSuccess(response.code, msg: response.msg)
        guard let data = response.data else {
            throw PlatformError.api(code: response.code, msg: "by_api_key cost пуст")
        }
        try ensureBizSuccess(data.bizCode, msg: data.bizMsg)
        guard let bizData = data.bizData else {
            throw PlatformError.api(code: response.code, msg: "by_api_key cost пуст")
        }
        return bizData
    }

    // MARK: - Официальный API (API-ключ)

    /// GET https://api.deepseek.com/user/balance — единственный балансовый эндпоинт публичного API.
    private func fetchApiBalance(token: String) async throws -> UserSummary {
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
            bonusWallets: [WalletBalance(currency: info.currency, balance: info.grantedBalance, tokenEstimation: nil)],
            totalCosts: []
        )
    }

    // MARK: - 请求

    private func get<T: Decodable>(_ path: String, token: String) async throws -> T {
        guard !token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PlatformError.emptyToken
        }
        guard let url = URL(string: Self.baseURL + path) else {
            throw PlatformError.decoding("Неверный URL")
        }
        var request = makeRequest(url: url, token: token)
        var (data, response) = try await send(request)

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let headers = http.allHeaderFields.map { "\($0.key)=\($0.value)" }.joined(separator: "; ")
            let body = String(data: data.prefix(400), encoding: .utf8) ?? ""
            NSLog("[DeepSeekMeter] API \(path): HTTP \(http.statusCode); headers=\(headers); body=\(body)")
            throw PlatformError.http(http.statusCode)
        }

        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            let body = String(data: data.prefix(300), encoding: .utf8) ?? ""
            NSLog("[DeepSeekMeter] API \(path): decode error \(error.localizedDescription); body=\(body)")
            throw PlatformError.decoding(error.localizedDescription)
        }
    }

    private func makeRequest(url: URL, token: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue("https://platform.deepseek.com/usage", forHTTPHeaderField: "Referer")
        request.setValue("https://platform.deepseek.com", forHTTPHeaderField: "Origin")
        request.timeoutInterval = 15
        return request
    }

    private func send(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await URLSession.shared.data(for: request)
        } catch {
            throw PlatformError.network(error.localizedDescription)
        }
    }

    private func ensureSuccess(_ code: Int, msg: String) throws {
        guard code == 0 else {
            NSLog("[DeepSeekMeter] API error code=\(code) msg=\(msg)")
            throw PlatformError.api(code: code, msg: msg)
        }
    }

    /// 业务层成功判断：data.biz_code 非 0 时抛 Api 异常（对齐 Windows 版）
    private func ensureBizSuccess(_ code: Int, msg: String) throws {
        guard code == 0 else {
            throw PlatformError.api(code: code, msg: msg)
        }
    }
}
