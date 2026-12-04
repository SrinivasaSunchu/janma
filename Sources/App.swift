import AppKit
import SwiftUI

@main
struct JanmaApp: App {
    init() {
        if CommandLine.arguments.contains("--self-test") {
            do {
                try runSelfTest()
                print("Chart, civil-time and daśā checks passed.")
                exit(0)
            } catch {
                FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
                exit(1)
            }
        }
    }

    var body: some Scene {
        WindowGroup("Janma") {
            WorkspaceView()
                .frame(minWidth: 900, minHeight: 650)
        }
        .defaultSize(width: 1140, height: 790)
    }
}

private enum ChartStyle: String, CaseIterable, Identifiable {
    case south = "South Indian", north = "North Indian"
    var id: Self { self }
}

@MainActor
private final class WorkspaceModel: ObservableObject {
    @Published var birth = Birth()
    @Published var chart: NatalChart?
    @Published var calculatedBirth: Birth?
    @Published var error: String?
    @Published var style = ChartStyle.south

    func calculate() {
        do {
            chart = try NatalChart.calculate(birth)
            calculatedBirth = birth
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct WorkspaceView: View {
    @StateObject private var model = WorkspaceModel()

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    Text("Janma").font(.system(size: 35, weight: .semibold, design: .serif))
                    Text("Birth details").font(.headline)
                    field("Local date", hint: "YYYY-MM-DD", value: $model.birth.day)
                    field("Local time", hint: "HH:MM:SS", value: $model.birth.time)
                    field("Time zone", hint: "Asia/Kolkata", value: $model.birth.zone)
                    field("Latitude (north +)", hint: "17.3850", value: $model.birth.latitude)
                    field("Longitude (east +)", hint: "78.4867", value: $model.birth.longitude)
                    Divider()
                    Picker("Ayanāṃśa", selection: $model.birth.ayanamsha) {
                        ForEach(Ayanamsha.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Toggle("Use true lunar node", isOn: $model.birth.trueNode)
                    Toggle("Use later time if clocks repeat", isOn: $model.birth.secondOccurrence)
                        .help("Choose the second occurrence of a repeated local time after a clock change.")
                    Button(action: model.calculate) {
                        Text("Calculate chart").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    if let error = model.error { Text(error).font(.callout).foregroundStyle(.red) }
                }
                .padding(25)
            }
            .frame(width: 258)
            .background(.quaternary.opacity(0.45))
            Divider()
            if let chart = model.chart, let calculatedBirth = model.calculatedBirth {
                results(chart, birth: calculatedBirth)
            } else {
                ContentUnavailableView("No chart", systemImage: "circle.grid.cross",
                                       description: Text("Enter birth details to calculate a chart."))
            }
        }
        .tint(Color(red: 0.52, green: 0.32, blue: 0.16))
        .onAppear { if model.chart == nil { model.calculate() } }
    }

    private func field(_ title: String, hint: String, value: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline)
            TextField(hint, text: value)
                .labelsHidden()
                .accessibilityLabel(title)
                .textFieldStyle(.roundedBorder)
        }
    }

    private func results(_ chart: NatalChart, birth: Birth) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Natal chart").font(.system(size: 33, weight: .medium, design: .serif))
            Text("\(chart.date.ISO8601Format()) · \(birth.ayanamsha.rawValue) · \(birth.trueNode ? "True node" : "Mean node")")
                .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                .textSelection(.enabled)
            TabView {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Picker("Chart style", selection: $model.style) {
                            ForEach(ChartStyle.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented).frame(maxWidth: 300)
                        HStack(alignment: .top, spacing: 20) {
                            chartPanel("D1 · Rāśi", note: "Natal placements", chart: chart, division: \.d1)
                            chartPanel("D9 · Navāṃśa", note: "Ninth division", chart: chart, division: \.d9)
                        }
                    }.padding(16)
                }.tabItem { Label("Charts", systemImage: "square.grid.3x3") }

                Table(chart.placements) {
                    TableColumn("Body", value: \.id)
                    TableColumn("D1 sign") { Text(signs[$0.d1]) }
                    TableColumn("Degrees", value: \.degrees)
                    TableColumn("D9 sign") { Text(signs[$0.d9]) }
                    TableColumn("Nakshatra · pāda") { Text("\(nakshatras[$0.nakshatra]) · \($0.pada)") }
                    TableColumn("Motion") { Text($0.id == "Lagna" ? "—" : ($0.retrograde ? "Retrograde" : "Direct")) }
                }.tabItem { Label("Positions", systemImage: "list.bullet") }

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Vimshottari daśā").font(.title2)
                        Text("Dates in UTC · 365.25 days per year · intervals shown from birth")
                            .font(.callout).foregroundStyle(.secondary)
                        ForEach(chart.periods) { period in
                            DisclosureGroup {
                                ForEach(period.subperiods) { subperiod in
                                    periodRow(subperiod).padding(.vertical, 3)
                                }
                            } label: {
                                periodRow(period).fontWeight(.semibold)
                            }
                            Divider()
                        }
                    }.padding(18)
                }.tabItem { Label("Daśā", systemImage: "calendar") }
            }
        }.padding(24)
    }

    private func periodRow(_ period: DashaPeriod) -> some View {
        HStack {
            Text(period.lord)
            Spacer()
            Text("\(utcDay(period.start)) → \(utcDay(period.end))")
                .monospacedDigit().foregroundStyle(.secondary)
        }
    }

    private func utcDay(_ date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day().dateSeparator(.dash))
    }

    private func chartPanel(_ name: String, note: String, chart: NatalChart,
                            division: KeyPath<Placement, Int>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.system(.title2, design: .serif).weight(.semibold))
            Text(note).font(.callout).foregroundStyle(.secondary)
            ChartDiagram(placements: chart.placements, division: division, style: model.style)
                .aspectRatio(1, contentMode: .fit)
                .accessibilityLabel(name)
                .accessibilityValue(chart.placements.map { "\($0.id) in \(signs[$0[keyPath: division]])" }.joined(separator: ", "))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ChartDiagram: View {
    let placements: [Placement]
    let division: KeyPath<Placement, Int>
    let style: ChartStyle

    var body: some View {
        Canvas { context, size in
            let border = Color(red: 0.52, green: 0.32, blue: 0.16)
            let canvas = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
            func point(_ x: Double, _ y: Double) -> CGPoint {
                CGPoint(x: canvas.minX + x * canvas.width, y: canvas.minY + y * canvas.height)
            }
            func line(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Path {
                Path { path in path.move(to: point(x1, y1)); path.addLine(to: point(x2, y2)) }
            }
            context.fill(Path(canvas), with: .color(border.opacity(0.06)))
            context.stroke(Path(canvas), with: .color(border), lineWidth: 1.4)
            let centers: [(Double, Double)]
            let firstSign: Int
            if style == .south {
                let cells = [(1,0), (2,0), (3,0), (3,1), (3,2), (3,3),
                             (2,3), (1,3), (0,3), (0,2), (0,1), (0,0)]
                for (x,y) in cells {
                    let frame = CGRect(origin: point(Double(x)/4, Double(y)/4),
                                       size: CGSize(width: canvas.width/4, height: canvas.height/4))
                    context.stroke(Path(frame), with: .color(border.opacity(0.65)), lineWidth: 0.7)
                }
                centers = cells.map { ((Double($0.0) + 0.5) / 4, (Double($0.1) + 0.5) / 4) }
                firstSign = 0
                context.draw(Text("SIDEREAL").font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary), at: point(0.5, 0.5))
            } else {
                let lines = [(0.0,0.0,1.0,1.0), (1,0,0,1), (0.5,0,1,0.5),
                             (1,0.5,0.5,1), (0.5,1,0,0.5), (0,0.5,0.5,0)]
                for (x1,y1,x2,y2) in lines {
                    context.stroke(line(x1,y1,x2,y2), with: .color(border.opacity(0.7)), lineWidth: 0.85)
                }
                centers = [(0.5,0.25), (0.25,0.09), (0.09,0.25), (0.25,0.5),
                           (0.09,0.75), (0.25,0.91), (0.5,0.75), (0.75,0.91),
                           (0.91,0.75), (0.75,0.5), (0.91,0.25), (0.75,0.09)]
                firstSign = placements.first?[keyPath: division] ?? 0
            }
            for (index, center) in centers.enumerated() {
                let sign = (firstSign + index) % 12
                let members = placements.filter { $0[keyPath: division] == sign }
                let position = point(center.0, center.1)
                let label = style == .south ? String(signs[sign].prefix(3)) : String(sign + 1)
                context.draw(Text(label).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary),
                             at: CGPoint(x: position.x, y: position.y - 8))
                for start in stride(from: 0, to: members.count, by: 2) {
                    let row = members.dropFirst(start).prefix(2).map(\.short).joined(separator: " ")
                    context.draw(Text(row).font(.system(size: 11, weight: .semibold, design: .monospaced)),
                                 at: CGPoint(x: position.x, y: position.y + 6 + CGFloat(start / 2) * 12))
                }
            }
        }
    }
}
