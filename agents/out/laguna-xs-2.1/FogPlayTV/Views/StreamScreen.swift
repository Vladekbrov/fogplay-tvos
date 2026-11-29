import SwiftUI

/// Fullscreen streaming screen with video surface and metrics overlay.
struct StreamScreen: View {
    @EnvironmentObject private var controller: SessionController
    @Environment(\.dismiss) private var dismiss
    
    @State private var showMenu = false
    @State private var selectedMenuItem = 0
    
    private let menuItems = [
        MenuItem(title: "Метрики", icon: "chart.bar", action: toggleMetrics),
        MenuItem(title: "Заполнение экрана", icon: "rectangle.portrait", action: toggleVideoFill),
        MenuItem(title: "Выйти", icon: "xmark.circle.fill", action: exitStream, isDestructive: true)
    ]
    
    var body: some View {
        ZStack {
            // Video surface fills the entire screen
            VideoSurface(fill: controller.videoFill) { view in
                controller.attachVideoView(view)
            }
            .ignoresSafeArea()
            
            // Metrics overlay (only when enabled)
            if controller.metricsEnabled {
                MetricsOverlay(metrics: controller.streamMetrics)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, Theme.safeArea)
                    .padding(.horizontal, Theme.safeArea)
            }
            
            // Stream menu
            if controller.streamMenuOpen {
                StreamMenu(items: menuItems, selectedIndex: $selectedMenuItem)
                    .onAppear {
                        // Focus first item when menu opens
                        selectedMenuItem = 0
                    }
            }
        }
        .background {
            Color.clear
        }
        .onReceive(controller.$streamMenuOpen) { isOpen in
            if isOpen {
                DispatchQueue.main.async {
                    selectedMenuItem = 0
                }
            }
        }
    }
    
    private func toggleMetrics() {
        controller.toggleMetrics()
        controller.closeStreamMenu()
    }
    
    private func toggleVideoFill() {
        controller.toggleVideoFill()
        controller.closeStreamMenu()
    }
    
    private func exitStream() {
        controller.closeStreamMenu()
        controller.stopStream()
    }
}

// MARK: - Supporting Views

struct MenuItem {
    let title: String
    let icon: String
    let action: () -> Void
    let isDestructive: Bool
}

struct StreamMenu: View {
    let items: [MenuItem]
    @Binding var selectedIndex: Int
    
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            
            VStack(spacing: 12) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    MenuItemRow(
                        item: item,
                        isSelected: selectedIndex == index,
                        isFocused: selectedIndex == index
                    )
                    .onTapGesture {
                        item.action()
                    }
                    .focused($selectedIndex == index)
                }
            }
            .padding(.horizontal, Theme.safeArea)
            .padding(.bottom, Theme.safeArea)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
    }
}

struct MenuItemRow: View {
    let item: MenuItem
    let isSelected: Bool
    let isFocused: Bool
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: item.icon)
                .font(.title2)
                .foregroundColor(item.isDestructive ? .red : Theme.textPrimary)
            
            Text(item.title)
                .font(.title3)
                .foregroundColor(item.isDestructive ? .red : Theme.textPrimary)
            
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .fill(Color.black.opacity(0.3))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .stroke(item.isDestructive ? Color.red : Color.clear, lineWidth: 2)
        )
        .scaleEffect(isFocused ? 1.05 : 1.0)
        .shadow(
            color: isFocused ? Theme.focusHighlight : .clear,
            radius: isFocused ? Theme.focusShadowRadius : 0,
            x: 0,
            y: 0
        )
    }
}

struct MetricsOverlay: View {
    let metrics: StreamMetrics
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 30) {
                MetricItem(title: "Ping", value: "\(metrics.ping) мс")
                MetricItem(title: "FPS", value: "\(metrics.fps)")
                MetricItem(title: "Потери", value: "\(metrics.frameDrops)%")
            }
            
            Text("Разрешение: \(metrics.resolution.0)×\(metrics.resolution.1)")
                .font(.caption)
                .monospacedDigit()
                .foregroundColor(Theme.textPrimary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .trailing)
        .background(Color.clear)
    }
}

struct MetricItem: View {
    let title: String
    let value: String
    
    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(Theme.textSecondary)
            
            Text(value)
                .font(.caption)
                .monospacedDigit()
                .foregroundColor(Theme.textPrimary)
        }
    }
}
