import SwiftUI

// MARK: - Game Card

/// Game card for catalog and library views
struct GameCard: View {
    let game: FogplayGame
    let action: () -> Void
    
    var body: some View {
        CardButton(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                // Game image or placeholder
                AsyncImage(url: imageURL) { image in
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } placeholder: {
                    Color.gray.opacity(0.3)
                }
                .frame(height: 120)
                .clipped()
                .cornerRadius(Theme.cardCornerRadius)
                
                // Game info
                VStack(alignment: .leading, spacing: 4) {
                    Text(game.name)
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(2)
                    
                    if let price = game.minPrice {
                        Text("От \(String(format: "%.0f", price)) ₽")
                            .font(.caption)
                            .foregroundColor(Theme.textSecondary)
                    }
                    
                    // Metacritic score
                    if let score = game.metacriticScore {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundColor(.yellow)
                            
                            Text("\(score)")
                                .font(.caption2)
                                .foregroundColor(Theme.textSecondary)
                        }
                    }
                }
                .padding(.top, 4)
            }
            .padding()
        }
    }
    
    private var imageURL: URL? {
        guard let firstImage = game.images.first else { return nil }
        return URL(string: "\(FogPlayHost.fogplay.baseURL)/\(firstImage)")
    }
}

// MARK: - Auto-Pick Card

/// Card for auto-pick candidate selection
struct AutoPickCard: View {
    let candidate: AutoCandidate
    let price: String
    let action: () -> Void
    
    var body: some View {
        CardButton(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                // Server info
                VStack(alignment: .leading, spacing: 4) {
                    Text("Сервер")
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                    
                    Text("ID: \(candidate.id)")
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                }
                
                // Price
                if let priceText = price {
                    Text(priceText)
                        .font(.title3)
                        .foregroundColor(Theme.mtsRed)
                }
                
                // Tariff
                Text("Тариф ID: \(candidate.tariffId)")
                    .font(.caption)
                    .foregroundColor(Theme.textSecondary)
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - Server Row

/// Server row for active sessions
struct ServerRow: View {
    let computer: FogplayComputer
    let session: FogplaySession?
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                // Status indicator
                Circle()
                    .fill(computerStatusColor)
                    .frame(width: 12, height: 12)
                
                // Computer info
                VStack(alignment: .leading, spacing: 4) {
                    Text(computer.name)
                        .font(.title3)
                        .foregroundColor(Theme.textPrimary)
                    
                    Text(cpuGpuInfo)
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                }
                
                Spacer()
                
                // Price
                if let price = computer.displayPrice {
                    Text("\(String(format: "%.0f", price)) ₽")
                        .font(.title3)
                        .foregroundColor(Theme.mtsRed)
                }
                
                // Session indicator
                if let session = session {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                }
            }
            .padding(Theme.padding)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                    .fill(Color.white.opacity(0.05))
            )
        }
        .buttonStyle(ServerRowStyle())
    }
    
    private var computerStatusColor: Color {
        if let ping = computer.bestPing {
            if ping == 32767 {
                return .red // Dead server
            } else if ping < 100 {
                return .green // Good
            } else {
                return .orange // Warning
            }
        }
        return .gray // Unknown
    }
    
    private var cpuGpuInfo: String {
        let parts = [computer.cpu, computer.gpu].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.joined(separator: " • ")
    }
}

struct ServerRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isFocused ? Theme.focusScale : 1.0)
            .shadow(
                color: configuration.isFocused ? Theme.focusHighlight : .clear,
                radius: configuration.isFocused ? Theme.focusShadowRadius : 0,
                x: 0,
                y: 0
            )
    }
}

// MARK: - Metrics Card

/// Metrics display card for streaming
struct MetricsCard: View {
    let metrics: StreamMetrics
    
    var body: some View {
        VStack(spacing: 12) {
            Text("Метрики потока")
                .font(.headline)
                .foregroundColor(Theme.textPrimary)
            
            HStack(spacing: 30) {
                MetricItem(title: "Ping", value: "\(metrics.ping) мс")
                MetricItem(title: "FPS", value: "\(metrics.fps)")
                MetricItem(title: "Потери", value: "\(metrics.frameDrops)%")
            }
            
            Text("Разрешение: \(metrics.resolution.0)×\(metrics.resolution.1)")
                .font(.caption)
                .foregroundColor(Theme.textSecondary)
        }
        .padding(Theme.padding)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .fill(Color.white.opacity(0.05))
        )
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
                .foregroundColor(Theme.textPrimary)
        }
    }
}

// MARK: - Journal Entry Card

/// Journal entry card for uploaded logs
struct JournalEntryCard: View {
    let entry: LogEntry
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.level.description)
                    .font(.caption2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 4)
                            .fill(levelColor.opacity(0.3))
                    )
                    .foregroundColor(levelColor)
                
                Spacer()
                
                Text(entry.time, style: .date)
                    .font(.caption2)
                    .foregroundColor(Theme.textSecondary)
            }
            
            Text(entry.message)
                .font(.caption)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(3)
        }
        .padding(Theme.padding)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius)
                .fill(Color.white.opacity(0.05))
        )
    }
    
    private var levelColor: Color {
        switch entry.level {
        case .debug: return .blue
        case .info: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}

// MARK: - Computer Selection Card

/// Computer selection card for game streaming
struct ComputerSelectionCard: View {
    let computer: FogplayComputer
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        CardButton(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(computer.name)
                        .font(.headline)
                        .foregroundColor(Theme.textPrimary)
                    
                    Spacer()
                    
                    if let ping = computer.bestPing {
                        Text("\(ping) мс")
                            .font(.caption)
                            .foregroundColor(pingColor)
                    }
                }
                
                HStack {
                    Text(cpuGpuInfo)
                        .font(.caption)
                        .foregroundColor(Theme.textSecondary)
                    
                    Spacer()
                    
                    if let price = computer.displayPrice {
                        Text("\(String(format: "%.0f", price)) ₽")
                            .font(.title3)
                            .foregroundColor(Theme.mtsRed)
                    }
                }
            }
            .padding()
        }
    }
    
    private var cpuGpuInfo: String {
        let parts = [computer.cpu, computer.gpu].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.joined(separator: " • ")
    }
    
    private var pingColor: Color {
        guard let ping = computer.bestPing else { return Theme.textSecondary }
        if ping == 32767 { return .red }
        if ping < 100 { return .green }
        return .orange
    }
}
