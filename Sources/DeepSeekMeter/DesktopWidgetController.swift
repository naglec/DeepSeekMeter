import AppKit
import SwiftUI
import Combine

/// Панель виджета: принимает клики, не активируя приложение.
private final class WidgetPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Кнопка закрытия не нужна отдельным NSButton: клик по «✕» обрабатывает контейнер.
private final class WidgetContainerView: NSView {
    var onClose: (() -> Void)?
    let hostingView: NSView

    init(hostingView: NSView) {
        self.hostingView = hostingView
        super.init(frame: .zero)
        addSubview(hostingView)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Виджет только отображает данные: все клики обрабатывает контейнер.
    override func hitTest(_ point: NSPoint) -> NSView? {
        return super.hitTest(point) != nil ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if p.x >= bounds.width - 26 && p.y >= bounds.height - 26 {
            onClose?()
        } else {
            window?.performDrag(with: event)
        }
    }

    override func layout() {
        super.layout()
        hostingView.frame = bounds
    }
}

/// Плавающий виджет баланса на рабочем столе (без WidgetKit-расширения).
@MainActor
final class DesktopWidgetController: NSObject, NSWindowDelegate {
    private weak var model: AppModel?
    private let settings: SettingsStore
    private var panel: NSPanel?
    private var container: WidgetContainerView?
    private var hostingView: NSHostingView<DesktopWidgetView>?
    private var cancellables: Set<AnyCancellable> = []
    private static let originKey = "settings.widgetOrigin"

    init(model: AppModel, settings: SettingsStore) {
        self.model = model
        self.settings = settings
        super.init()
        model.objectWillChange
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.updateVisibility()
                    self?.resizeToFit()
                }
            }
            .store(in: &cancellables)
        settings.objectWillChange
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.updateVisibility()
                    self?.applyOpacity()
                }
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
        if let panel {
            applyOpacity()
            resizeToFit()
            return
        }
        guard let model else { return }
        let hosting = NSHostingView(rootView: DesktopWidgetView(model: model))
        hostingView = hosting
        let container = WidgetContainerView(hostingView: hosting)
        container.onClose = { [weak self] in
            guard let self else { return }
            self.settings.showDesktopWidget = false
            self.model?.objectWillChange.send()
        }
        self.container = container
        let size = fittingSize() ?? NSSize(width: 150, height: 64)
        let origin = savedOrigin() ?? defaultOrigin(size: size)
        let panel = WidgetPanel(
            contentRect: NSRect(origin: origin, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        container.frame = NSRect(origin: .zero, size: size)
        panel.contentView = container
        panel.alphaValue = CGFloat(settings.widgetOpacity)
        panel.orderFrontRegardless()
        self.panel = panel
    }

    private func hide() {
        panel?.orderOut(nil)
        panel = nil
        container = nil
        hostingView = nil
    }

    private func applyOpacity() {
        panel?.alphaValue = CGFloat(settings.widgetOpacity)
    }

    private func fittingSize() -> NSSize? {
        guard let hosting = hostingView else { return nil }
        hosting.layoutSubtreeIfNeeded()
        let size = hosting.fittingSize
        guard size.width > 10, size.height > 10 else { return nil }
        // + запас справа/сверху под кнопку закрытия
        return NSSize(width: ceil(size.width) + 6, height: ceil(size.height))
    }

    /// Подгоняет окно под содержимое, сохраняя верхний левый угол на месте.
    private func resizeToFit() {
        guard let panel, let container = container, let size = fittingSize() else { return }
        guard panel.frame.size != size else { return }
        var frame = panel.frame
        frame.origin.y += frame.height - size.height
        frame.size = size
        panel.setFrame(frame, display: true)
        container.frame = NSRect(origin: .zero, size: size)
        container.needsLayout = true
    }

    func windowDidMove(_ notification: Notification) {
        guard let panel else { return }
        UserDefaults.standard.set(NSStringFromPoint(panel.frame.origin), forKey: Self.originKey)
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

/// Содержимое виджета: баланс, статус и время.
struct DesktopWidgetView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 7, height: 7)
                Text("DeepSeek Meter")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize()
                Spacer(minLength: 12)
                Text("✕")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
                    .fixedSize()
            }
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(currencySymbol(model.lastBalance?.currency ?? model.currency))
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.secondary)
                if let balance = model.lastBalance {
                    Text(format(balance.total))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .monospacedDigit()
                } else {
                    Text("—")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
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
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .fixedSize()
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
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
