import SwiftUI
import AppKit

/// 悬浮窗主界面
struct PopoverView: View {
    @ObservedObject var model: AppModel
    @State private var trendMetric: TrendMetric = .output
    @State private var showTokenInput = false
    @State private var manualToken = ""
    @State private var tokenSaving = false

    private var balance: BalanceInfo? { model.lastBalance }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                balanceSection
                usageSection
                if let error = model.lastError {
                    errorBanner(error)
                }
                Divider()
                settingsSection
                footer
            }
            .padding(16)
            .frame(width: 340)
        }
        .frame(width: 340)
        .scrollIndicators(.hidden)
    }

    // MARK: - 头部

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.blue)
            Text("DeepSeek Meter")
                .font(.system(size: 14, weight: .semibold))
            Spacer(minLength: 4)
            statusPill
            if let lastUpdate = model.lastUpdate {
                Text(lastUpdate.formatted(date: .omitted, time: .standard))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var statusPill: some View {
        HStack(spacing: 4) {
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)
            Text(statusText)
                .font(.caption2.weight(.medium))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(statusColor.opacity(0.14), in: Capsule())
    }

    private var statusColor: Color {
        switch model.status {
        case .fresh: return .green
        case .stale: return .orange
        case .error, .tokenExpired: return .red
        default: return .gray
        }
    }

    private var statusText: String {
        switch model.status {
        case .fresh: return "ОК"
        case .stale: return "Данные устарели"
        case .error: return "Ошибка"
        case .tokenExpired: return "Сессия истекла"
        case .loading: return "Загрузка"
        case .notLoggedIn: return "Нет входа"
        }
    }

    // MARK: - 余额

    private var balanceSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Общий баланс")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(currencySymbol(balance?.currency ?? "CNY"))
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text(format(balance?.total ?? 0))
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.snappy, value: balance?.total)
                }
                if let currency = balance?.currency {
                    Text("Валюта: \(currency)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                miniStat(title: "Бонусный", value: balance?.granted, currency: balance?.currency)
                miniStat(title: "Пополненный", value: balance?.toppedUp, currency: balance?.currency)
            }
        }
    }

    private func miniStat(title: String, value: Double?, currency: String?) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value.map { "\(currencySymbol(currency ?? "CNY"))\(format($0))" } ?? "—")
                .font(.callout.weight(.medium))
                .monospacedDigit()
        }
    }

    // MARK: - 本月用量

    private var usageSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.isApiKeyMode {
                HStack(spacing: 6) {
                    Image(systemName: "key.fill")
                        .foregroundStyle(.secondary)
                    Text("Режим API-ключа: официальный API отдаёт только баланс. История расходов и токенов недоступна.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            } else if model.platformTokenExpired {
                // Token 过期最优先：不能被已有 monthUsage 遮住
                expiredOrErrorPrompt
            } else if let usage = model.monthUsage {
                let symbol = currencySymbol(model.currency)
                HStack(spacing: 6) {
                    Text("Расход за \(usage.month).\(usage.year)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Итого \(symbol)\(format(usage.totalCost))")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                }
                HStack(spacing: 10) {
                    statCell(title: "Расход сегодня", value: "\(symbol)\(format(usage.cost(on: Date())))")
                    let today = usage.tokens(on: Date())
                    statCell(title: "Запросы сегодня", value: Self.countString(today.requests))
                    statCell(title: "Вывод сегодня", value: Self.tokenString(today.response))
                }
                HStack(spacing: 10) {
                    statCell(title: "Запросы за месяц", value: Self.countString(usage.totalRequests))
                    statCell(title: "Вывод за месяц", value: Self.tokenString(usage.responseTokens))
                    statCell(title: "Кэш-хит", value: Self.tokenString(usage.cacheHitTokens))
                }
                ForEach(usage.amountModels.filter { $0.requests > 0 }) { item in
                    HStack {
                        Text(Self.modelDisplayName(item.model))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        let cost = usage.costModels.first(where: { $0.model == item.model })?
                            .usage.reduce(0) { $0 + $1.value } ?? 0
                        Text("\(Self.countString(item.requests)) запр. · \(symbol)\(format(cost))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            } else if model.usageError != nil {
                expiredOrErrorPrompt
            } else if model.isFetching {
                HStack(spacing: 6) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Загрузка расхода…")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            } else {
                loginPrompt
            }
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    private var loginPrompt: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "person.badge.key")
                    .foregroundStyle(.secondary)
                Text("Введите API-ключ, чтобы видеть баланс")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            Button {
                showTokenInput = true
            } label: {
                Label("Ввести API-ключ", systemImage: "key.fill")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
    }

    private var expiredOrErrorPrompt: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(model.platformTokenExpired ? "API-ключ недействителен" : (model.usageError ?? "Ошибка получения расхода"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            Button {
                showTokenInput = true
            } label: {
                Label("Изменить API-ключ", systemImage: "key.fill")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private func statCell(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Text(value)
                .font(.callout.weight(.medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Token 用量趋势（本月按天）

    private var tokenTrendSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Динамика токенов")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Picker("", selection: $trendMetric) {
                    ForEach(TrendMetric.allCases) { metric in
                        Text(metric.rawValue).tag(metric)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.mini)
                .frame(width: 138)
            }

            if let usage = model.monthUsage {
                let entries = tokenDailyEntries(usage: usage, metric: trendMetric)
                if entries.isEmpty {
                    Text("Нет данных за этот месяц")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                } else {
                    TokenDailyChart(entries: entries)
                        .frame(height: 42)
                    HStack(spacing: 4) {
                        Text("Сегодня \(Self.tokenString(dailyValue(usage: usage, on: Date(), metric: trendMetric)))")
                        Spacer()
                        if let peak = entries.max(by: { $0.value < $1.value }) {
                            Text("Пик \(Self.tokenString(peak.value)) (\(Self.dayLabel(peak.date)))")
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
            } else if model.usageError == nil && !model.isFetching {
                Text("Войдите, чтобы видеть динамику токенов")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - 错误提示

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - 设置

    private var settingsSection: some View {
        VStack(spacing: 12) {
            // 平台 Token（一键登录）
            HStack(spacing: 8) {
                Text("Аккаунт")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 58, alignment: .leading)
                if model.settings.platformToken.isEmpty {
                    Text("Нет входа")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Ввести ключ") { showTokenInput.toggle() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                } else {
                    Text("Вход выполнен ✓")
                        .font(.caption)
                        .foregroundStyle(.green)
                    if !model.settings.platformUserName.isEmpty {
                        Text(model.settings.platformUserName)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button("Изменить ключ") { showTokenInput.toggle() }
                        .buttonStyle(.link)
                        .controlSize(.small)
                }
            }

            if showTokenInput {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Вставьте API-ключ DeepSeek (sk-…)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 6) {
                        SecureField("API-ключ или токен платформы", text: $manualToken)
                            .textFieldStyle(.roundedBorder)
                            .controlSize(.small)
                        Button("Вставить") {
                            if let text = NSPasteboard.general.string(forType: .string) {
                                manualToken = text.trimmingCharacters(in: .whitespacesAndNewlines)
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    HStack(spacing: 8) {
                        Button(tokenSaving ? "Проверка…" : "Сохранить") {
                            let token = manualToken
                            tokenSaving = true
                            Task { @MainActor in
                                let ok = await model.savePlatformToken(token)
                                tokenSaving = false
                                if ok {
                                    manualToken = ""
                                    showTokenInput = false
                                }
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .disabled(tokenSaving || manualToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        Button("Отмена") {
                            manualToken = ""
                            showTokenInput = false
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            // 刷新间隔
            HStack(spacing: 8) {
                Text("Интервал")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 58, alignment: .leading)
                Picker("", selection: intervalBinding) {
                    ForEach(SettingsStore.intervalOptions, id: \.self) { interval in
                        Text(Self.intervalLabel(interval)).tag(interval)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.small)
                Spacer(minLength: 0)
            }

            // 开机自启
            HStack(spacing: 8) {
                Text("Автозапуск")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 58, alignment: .leading)
                Toggle("", isOn: launchAtLoginBinding)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Spacer()
                if model.isFetching {
                    ProgressView()
                        .controlSize(.small)
                }
            }
        }
    }

    private var intervalBinding: Binding<TimeInterval> {
        Binding(
            get: { model.settings.refreshInterval },
            set: { model.setRefreshInterval($0) }
        )
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { model.settings.launchAtLogin },
            set: { model.settings.launchAtLogin = $0 }
        )
    }

    private static func intervalLabel(_ interval: TimeInterval) -> String {
        switch interval {
        case 15: return "15с"
        case 30: return "30с"
        case 60: return "1м"
        case 300: return "5м"
        case 600: return "10м"
        default: return "\(Int(interval))s"
        }
    }

    // MARK: - 底部

    private var footer: some View {
        HStack {
            Button {
                model.refresh()
            } label: {
                Label(model.isFetching ? "Обновление…" : "Обновить", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(model.isFetching)

            Spacer()

            if !model.settings.platformToken.isEmpty {
                Button("Выйти из аккаунта") { model.clearPlatformToken() }
                    .buttonStyle(.plain)
                    .controlSize(.small)
                    .foregroundStyle(.secondary)
            }

            Button("Выход") { NSApp.terminate(nil) }
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
    }

    // MARK: - 格式化工具

    private static func countString(_ n: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    private static func tokenString(_ n: Double) -> String {
        if n >= 1e8 { return String(format: "%.2f млн", n / 1e8) }
        if n >= 1e4 { return String(format: "%.1f тыс", n / 1e4) }
        return format(n)
    }

    private static func modelDisplayName(_ model: String) -> String {
        model.replacingOccurrences(of: "deepseek-", with: "")
    }

    // MARK: - Token 趋势工具

    private func tokenDailyEntries(usage: MonthUsage, metric: TrendMetric) -> [TokenDailyEntry] {
        let todayKey = Self.dayParser.string(from: Date())
        return usage.amountDays.compactMap { day -> TokenDailyEntry? in
            guard day.date <= todayKey, let date = Self.dayParser.date(from: day.date) else { return nil }
            return TokenDailyEntry(date: date, value: dailyValue(day: day, metric: metric))
        }
    }

    private func dailyValue(usage: MonthUsage, on date: Date, metric: TrendMetric) -> Double {
        let key = Self.dayParser.string(from: date)
        guard let day = usage.amountDays.first(where: { $0.date == key }) else { return 0 }
        return dailyValue(day: day, metric: metric)
    }

    private func dailyValue(day: UsageDay, metric: TrendMetric) -> Double {
        let resp = day.data.reduce(0) { $0 + $1.value(for: "RESPONSE_TOKEN") }
        let hit = day.data.reduce(0) { $0 + $1.value(for: "PROMPT_CACHE_HIT_TOKEN") }
        let miss = day.data.reduce(0) { $0 + $1.value(for: "PROMPT_CACHE_MISS_TOKEN") }
        switch metric {
        case .output: return resp
        case .cacheHit: return hit
        case .total: return resp + hit + miss
        }
    }

    private static var dayParser: DateFormatter {
        MonthUsage.dayFormatter
    }

    private static func dayLabel(_ date: Date) -> String {
        let cal = Calendar.current
        return "\(cal.component(.day, from: date)).\(cal.component(.month, from: date))"
    }
}

/// Token 趋势指标
enum TrendMetric: String, CaseIterable, Identifiable {
    case output = "Вывод"
    case cacheHit = "Кэш"
    case total = "Всего"
    var id: String { rawValue }
}
