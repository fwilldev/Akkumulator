import Charts
import SwiftUI
import UniformTypeIdentifiers

nonisolated enum HealthForecast {
    /// When a least-squares line through the last year of health readings crosses `threshold`, if it's still ahead.
    // ponytail: linear fit; batteries wear faster early and slower later, so this is a rough date, not a promise.
    static func date(_ points: [(date: Date, health: Double)], threshold: Double = 0.8) -> Date? {
        guard let last = points.map(\.date).max() else { return nil }
        let recent = points.filter { $0.date > last.addingTimeInterval(-365 * 86400) }
        guard recent.count >= 5, let first = recent.map(\.date).min(), last.timeIntervalSince(first) >= 60 * 86400 else { return nil }
        let xs = recent.map { $0.date.timeIntervalSince(first) }
        let ys = recent.map(\.health)
        let n = Double(xs.count)
        let mx = xs.reduce(0, +) / n, my = ys.reduce(0, +) / n
        let sxx = xs.reduce(0) { $0 + ($1 - mx) * ($1 - mx) }
        let sxy = zip(xs, ys).reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) }
        guard sxx > 0, sxy < 0 else { return nil }
        let date = first.addingTimeInterval(mx + (threshold - my) / (sxy / sxx))
        // Already below, or so far out that the straight line means nothing.
        guard date > last, date < last.addingTimeInterval(15 * 365 * 86400) else { return nil }
        return date
    }

    static func date(_ samples: [BatterySample]) -> Date? {
        date(samples.compactMap { s in s.health.map { (s.date, $0) } })
    }

    static func text(_ date: Date) -> String {
        String(localized: "At this rate, health reaches 80 % around \(date.formatted(.dateTime.month(.wide).year())).")
    }
}

struct BatteryReport: View {
    let info: BatteryInfo
    let samples: [BatterySample]
    let tempUnit: TemperatureUnit
    private let created = Date.now

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Battery Report").font(.largeTitle.bold())
                    Text(info.name).font(.title2)
                    Text([info.productName, info.model, info.osVersion].compactMap(\.self).joined(separator: " · "))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: info.kind.symbol).font(.system(size: 48))
            }

            HStack(spacing: 12) {
                figure("Health", info.health?.formatted(.percent.precision(.fractionLength(1))) ?? "–", color: healthColor(info.health))
                figure("Cycle Count", info.cycleCount.map { c in info.designCycleCount.map { "\(c) / \($0)" } ?? "\(c)" } ?? "–")
                figure("Full charge capacity", format(info.fullChargeCapacity, "mAh"))
            }

            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 6) {
                row("Design capacity", format(info.designCapacity, "mAh"))
                row("Charge", info.chargePercent.map { "\($0) %" })
                row("Temperature", info.temperature.map { format($0, tempUnit) })
                row("Operating time", info.operatingHours.map { formatHours($0) })
                row("First use", info.firstUse?.formatted(date: .long, time: .omitted))
                row("Manufacture date", info.manufactureDate?.formatted(date: .long, time: .omitted))
                row("Serial number", info.batterySerial)
                row("Identifier", info.id)
            }

            let history = samples.compactMap { s in s.health.map { (date: s.date, health: $0 * 100) } }
            if history.count > 1 {
                Text("Health History").font(.headline)
                Chart {
                    ForEach(history, id: \.date) { point in
                        LineMark(x: .value("Date", point.date), y: .value("Health", point.health))
                            .interpolationMethod(.monotone)
                    }
                    RuleMark(y: .value("Health", 80))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(.orange)
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartYAxisLabel("%")
                .frame(height: 180)
            }
            if let forecast = HealthForecast.date(samples) {
                Text(HealthForecast.text(forecast))
            }

            Divider()
            Text("Created with Akkumulator on \(created.formatted(date: .long, time: .shortened)).")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(40)
        .frame(width: 595)
        .background(.white)
        .environment(\.colorScheme, .light)
    }

    private func figure(_ title: LocalizedStringKey, _ value: String, color: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.semibold)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(white: 0.95), in: .rect(cornerRadius: 10))
    }

    @ViewBuilder private func row(_ title: LocalizedStringKey, _ value: String?) -> some View {
        if let value, !value.isEmpty, value != "–" {
            GridRow {
                Text(title).foregroundStyle(.secondary)
                Text(value)
            }
        }
    }

    /// Asks where to save, then writes the report as a single-page PDF.
    @MainActor func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = String(localized: "Battery Report") + " – \(info.name).pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if !writePDF(to: url) { NSAlert(error: CocoaError(.fileWriteUnknown, userInfo: [NSFilePathErrorKey: url.path])).runModal() }
    }

    @MainActor func writePDF(to url: URL) -> Bool {
        var written = false
        ImageRenderer(content: self).render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            pdf.beginPDFPage(nil)
            draw(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
            written = true
        }
        return written
    }
}
