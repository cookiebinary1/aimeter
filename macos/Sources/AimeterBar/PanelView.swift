import AimeterCore
import SwiftUI

struct PanelView: View {
    let panel: Panel
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Circle()
                    .fill(panel.error == nil ? Color.green : .red)
                    .frame(width: 7, height: 7)
                Text(panel.provider).fontWeight(.semibold)
                Text(panel.note ?? "").foregroundStyle(.secondary)
                Spacer()
                Text(panel.cost ?? "").foregroundStyle(.secondary)
            }
            .font(.callout)
            .lineLimit(1)

            if let error = panel.error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(Array(panel.gauges.enumerated()), id: \.offset) { _, gauge in
                    GaugeRow(gauge: gauge, now: now)
                }
            }
        }
    }
}

private struct GaugeRow: View {
    let gauge: AimeterCore.Gauge
    let now: Date

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(gauge.label)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: 52, alignment: .leading)
            if let percent = gauge.percent {
                VStack(alignment: .leading, spacing: 3) {
                    Bar(percent: percent, color: Level(percent: percent).color, height: 8)
                    if let elapsed = gauge.elapsedPercent(now: now) {
                        Bar(percent: elapsed, color: .blue, height: 3)
                            .help(String(format: "%.0f%% of the window elapsed", elapsed))
                            .accessibilityLabel("Window elapsed")
                    }
                    if !caption.isEmpty {
                        Text(caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                .padding(.top, 3)
                Text(String(format: "%.0f%%", percent))
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .frame(width: 38, alignment: .trailing)
            } else {
                Text(gauge.detail ?? "")
                Spacer()
            }
        }
        .font(.caption)
    }

    private var caption: String {
        [gauge.detail, gauge.resetText(now: now)].compactMap { $0 }.joined(separator: " · ")
    }
}

private struct Bar: View {
    let percent: Double
    let color: Color
    let height: CGFloat

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle().fill(.quaternary)
                Rectangle().fill(color).frame(width: proxy.size.width * percent / 100)
            }
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: min(height / 2, 3)))
        .accessibilityElement()
        .accessibilityValue(String(format: "%.0f%%", percent))
    }
}

private extension Level {
    var color: Color {
        switch self {
        case .ok: .green
        case .elevated: .yellow
        case .high: .orange
        case .critical: .red
        }
    }
}
