import SwiftUI
import AppKit

/// Поповер в строке меню: только баланс по официальному API-ключу DeepSeek.
struct PopoverView: View {
    @ObservedObject var model: AppModel
    @State private var showTokenInput = false
    @State private var manualToken = ""
    @State private var tokenSaving = false

    private var balance: BalanceInfo? { model.lastBalance }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                balanceSection
                if model.settings.platformToken.isEmpty {
                    loginPrompt
                } else {
                    apiNote
                }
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

    // MARK: - Шапка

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
        case .tokenExpired: return "Ключ недействителен"
        case .loading: return "Загрузка"
        case .notLoggedIn: return "Нет ключа"
        }
    }

    // MARK: - Баланс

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

    private var apiNote: some View {
        HStack(spacing: 6) {
            Image(systemName: "key.fill")
                .foregroundStyle(.secondary)
            Text("Официальный API DeepSeek предоставляет только баланс.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    private var loginPrompt: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "person.badge.key")
                    .foregroundStyle(.secondary)
                Text("Введите API-ключ DeepSeek (sk-…), чтобы видеть баланс")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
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
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Ошибка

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

    // MARK: - Настройки

    private var settingsSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Text("Аккаунт")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 74, alignment: .leading)
                if model.settings.platformToken.isEmpty {
                    Text("Нет ключа")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Ввести ключ") { showTokenInput.toggle() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                } else {
                    Text("Ключ сохранён ✓")
                        .font(.caption)
                        .foregroundStyle(.green)
                    Spacer()
                    Button("Выйти") { model.clearPlatformToken() }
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
                        SecureField("API-ключ (sk-…)", text: $manualToken)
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

            HStack(spacing: 8) {
                Text("Интервал")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 74, alignment: .leading)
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

            HStack(spacing: 8) {
                Text("Автозапуск")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 74, alignment: .leading)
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

            HStack(spacing: 8) {
                Text("Строка")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 74, alignment: .leading)
                Toggle("", isOn: menuBarTextBinding)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Text("баланс в строке меню")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()
            }

            HStack(spacing: 8) {
                Text("Виджет")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 74, alignment: .leading)
                Toggle("", isOn: desktopWidgetBinding)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Text("на рабочем столе")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()
            }

            HStack(spacing: 8) {
                Text("Прозрачность")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(width: 74, alignment: .leading)
                    .fixedSize()
                Slider(value: widgetOpacityBinding, in: 0.35...1.0)
                    .controlSize(.small)
                Text("\(Int((model.settings.widgetOpacity * 100).rounded()))%")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .frame(width: 34, alignment: .trailing)
            }
        }
    }

    private var widgetOpacityBinding: Binding<Double> {
        Binding(
            get: { model.settings.widgetOpacity },
            set: {
                model.settings.widgetOpacity = $0
                model.objectWillChange.send()
            }
        )
    }

    private var menuBarTextBinding: Binding<Bool> {
        Binding(
            get: { model.settings.showMenuBarText },
            set: {
                model.settings.showMenuBarText = $0
                model.objectWillChange.send()
            }
        )
    }

    private var desktopWidgetBinding: Binding<Bool> {
        Binding(
            get: { model.settings.showDesktopWidget },
            set: {
                model.settings.showDesktopWidget = $0
                model.objectWillChange.send()
            }
        )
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

    // MARK: - Низ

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

            Button("Закрыть") { NSApp.terminate(nil) }
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
    }
}
