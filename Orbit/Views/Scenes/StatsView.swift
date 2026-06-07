import SwiftUI
import FactoryKit

struct StatsView: View {
    @State private var viewModel = Container.shared.statsViewModel()
    @State private var showResetConfirm = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    StatCard(title: "HIGH SCORE",
                             value: "\(viewModel.highScore)",
                             icon: "trophy.fill",
                             color: .orange)

                    LazyVGrid(columns: [
                        GridItem(.flexible()),
                        GridItem(.flexible())
                    ], spacing: 16) {
                        StatCard(title: "GAMES PLAYED",
                                 value: "\(viewModel.gamesPlayed)",
                                 icon: "gamecontroller.fill",
                                 color: .blue)
                        StatCard(title: "RINGS PASSED",
                                 value: "\(viewModel.totalRingsPassed)",
                                 icon: "circle.dashed",
                                 color: .cyan)
                        StatCard(title: "BEST COMBO",
                                 value: "x\(viewModel.bestCombo)",
                                 icon: "flame.fill",
                                 color: .red)
                        StatCard(title: "AVG / GAME",
                                 value: "\(viewModel.avgRingsPerGame)",
                                 icon: "chart.bar.fill",
                                 color: .mint)
                    }

                    Button {
                        showResetConfirm = true
                    } label: {
                        Text("RESET STATS")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 12)
                }
                .padding()
            }
            .navigationTitle("Statistics")
            .confirmationDialog("Reset all stats?",
                                isPresented: $showResetConfirm,
                                titleVisibility: .visible) {
                Button("Reset", role: .destructive) {
                    viewModel.resetStats()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will clear your high score and totals.")
            }
        }
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(color)
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundColor(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    StatsView()
}
