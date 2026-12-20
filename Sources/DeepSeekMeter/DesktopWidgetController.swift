import AppKit
import SwiftUI
import Combine

/// Плавающий виджет баланса на рабочем столе (без WidgetKit-расширения).
@MainActor
final class DesktopWidgetController: NSObject, NSWindowDelegate {
    private weak var model: AppModel?
    private let settings: SettingsStore
    private var panel: NSPanel?
    private var cancellables: Set<AnyCancellable> = []
    private static let originKey = "settings.widgetOrigin"

    init(model: AppModel, settings: SettingsStore) {
        self.model = model
        self.settings = settings
        super.init()
        model.objectWillChange
            .sink { [weak self] _ in
                Task { @MainActor in self?.updateVisibility() }
            }
            .store(in: &cancellables)
        settings.objectWillChange
            .sink { [weak self] _ in
                Task { @MainActor in self?.updateVisibility() }
            }
            .store(in: &cancellables)
        updateVisibility()
    }

    private func updateVisibility() {
        if settings.showDesktopWidget {
            show()
        } else {
            hide()
        }
    }

    private func show() {
        if panel != nil { return }
        guard let model else { return }
        let size = NSSize(width: 190, height: 96)
        let origin = savedOrigin() ?? defaultOrigin(size: size)
        let panel = NSPanel(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        let hosting = NSHostingView(rootView: DesktopWidgetView(model: model))
        hosting.frame = NSRect(origin: .zero, size: size)
        panel.contentView = hosting
        panel.orderFrontRegardless()
        self.panel = panel
    }

    private func hide() {
        panel?.orderOut(nil)
        panel = nil
    }

    func windowDidMove(_ notification: Notification) {
        guard let panel else { return }
        let origin = panel.frame.origin
        UserDefaults.standard.set(NSStringFromPoint(origin), forKey: Self.originKey)
    }

    private func savedOrigin() -> NSPoint? {
        guard let raw = UserDefaults.standard.string(forKey: Self.originKey) else { return nil }
        let point = NSPointFromString(raw)
        guard NSScreen.screens.contains(where: { $0.visibleFrame.contains(point) }) else { return nil }
        return point
    }

    private func defaultOrigin(size: NSSize) -> NSPoint {
        let frame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(x: frame.maxX - size.width - 24, y: frame.maxY - size.height - 24)
    }
}

/// Содержимое виджета: баланс и статус.
struct DesktopWidgetView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text("DeepSeek Meter")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(currencySymbol(model.lastBalance?.currency ?? model.currency))
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.secondary)
                if let balance = model.lastBalance {
                    Text(format(balance.total))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                } else {
                    Text("—")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                }
            }
            if let date = model.lastUpdate {
                Text(date.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            } else if model.settings.platformToken.isEmpty {
                Text("Нет API-ключа")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(width: 190, height: 96, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }

    private var statusColor: Color {
        switch model.status {
        case .fresh: return .green
        case .stale: return .orange
        case .error, .tokenExpired: return .red
        default: return .gray
        }
    }
}
