import SwiftUI

// MARK: - 通用打卡页（健身 / 练枪共用）

struct CheckInTabView: View {
    @EnvironmentObject var store: DataStore
    let category: String
    let parts: [String]          // 为空则不显示部位选择（练枪）
    let accent: Color

    @State private var selected: Set<String> = []
    @State private var duration: Int = 0
    @State private var note: String = ""

    private var canSubmit: Bool {
        parts.isEmpty || !selected.isEmpty
    }

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            checkInCard
                .frame(width: 300)
            VStack(alignment: .leading, spacing: 16) {
                statsRow
                heatmapCard
                historyCard
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 4)
    }

    // 左侧打卡卡片
    private var checkInCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !parts.isEmpty {
                Text("今天练了哪里")
                    .font(.headline)
                FlowLayout(spacing: 8) {
                    ForEach(parts, id: \.self) { p in
                        PartButton(title: p, isOn: selected.contains(p), accent: accent) {
                            if selected.contains(p) { selected.remove(p) } else { selected.insert(p) }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Stepper(value: $duration, in: 0...600, step: 5) {
                    Text(duration == 0 ? "时长：不记录" : "时长：\(duration) 分钟")
                        .font(.subheadline)
                        .foregroundStyle(duration == 0 ? .secondary : .primary)
                }
                TextField("备注（可选）", text: $note)
                    .textFieldStyle(.roundedBorder)
            }

            Button {
                store.addCheckIn(category: category,
                                 parts: parts.filter { selected.contains($0) },
                                 durationMin: duration > 0 ? duration : nil,
                                 note: note)
                note = ""
            } label: {
                Text("打卡 · \(Fmt.time.string(from: Date()))")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .tint(accent)
            .controlSize(.large)
            .disabled(!canSubmit)

            let today = store.todayEntries(category: category)
            if !today.isEmpty {
                Label("今天已打卡 \(today.count) 次 · 最近 \(Fmt.time.string(from: today.first!.date))",
                      systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
            }
        }
        .padding(20)
        .background(cardBackground)
    }

    // 统计
    private var statsRow: some View {
        HStack(spacing: 12) {
            StatCard(title: "本周", value: "\(store.weekCount(category: category)) 次", accent: accent)
            StatCard(title: "连续", value: "\(store.currentStreak(category: category)) 天", accent: accent)
            StatCard(title: "累计", value: "\(store.totalCount(category: category)) 次", accent: accent)
        }
    }

    // 热力图
    private var heatmapCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("近 16 周")
                .font(.headline)
            HeatmapView(counts: store.heatmapCounts(category: category), accent: accent)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    // 历史
    private var historyCard: some View {
        let entries = Array(store.entries(for: category).prefix(50))
        return VStack(alignment: .leading, spacing: 10) {
            Text("历史记录")
                .font(.headline)
            if entries.isEmpty {
                Text("还没有记录，去打卡吧")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                List {
                    ForEach(entries) { c in
                        HStack(spacing: 8) {
                            Text(Fmt.fullDay.string(from: c.date))
                                .font(.subheadline)
                                .frame(width: 104, alignment: .leading)
                            Text(Fmt.time.string(from: c.date))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(width: 44, alignment: .leading)
                            Text(detailText(c))
                                .font(.subheadline)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { offsets in
                        let ids = Set(offsets.map { entries[$0].id })
                        store.deleteCheckIns(ids: ids)
                    }
                }
                .listStyle(.plain)
                .frame(minHeight: 140)
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private func detailText(_ c: CheckIn) -> String {
        var seg: [String] = []
        if !c.parts.isEmpty { seg.append(c.parts.joined(separator: " ")) }
        if let d = c.durationMin { seg.append("\(d) 分钟") }
        if !c.note.isEmpty { seg.append(c.note) }
        return seg.isEmpty ? "—" : seg.joined(separator: " · ")
    }
}

// MARK: - 部位选择按钮

struct PartButton: View {
    let title: String
    let isOn: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule().fill(isOn ? accent : Color(nsColor: .controlBackgroundColor))
                )
                .foregroundStyle(isOn ? .white : .primary)
                .overlay(Capsule().stroke(isOn ? Color.clear : Color.gray.opacity(0.3)))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 统计小卡片

struct StatCard: View {
    let title: String
    let value: String
    let accent: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold))
                .foregroundStyle(accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(cardBackground)
    }
}

// MARK: - 热力图（GitHub 风格，周一起）

struct HeatmapView: View {
    let counts: [Date: Int]
    let accent: Color
    var weeks: Int = 16

    private var cal: Calendar { Calendar.current }

    var body: some View {
        let today = cal.startOfDay(for: Date())
        let weekday = (cal.component(.weekday, from: today) + 5) % 7  // 周一 = 0
        let gridStart = cal.date(byAdding: .day, value: -(weekday + (weeks - 1) * 7), to: today)!

        HStack(alignment: .top, spacing: 3) {
            ForEach(0..<weeks, id: \.self) { w in
                VStack(spacing: 3) {
                    ForEach(0..<7, id: \.self) { d in
                        let date = cal.date(byAdding: .day, value: w * 7 + d, to: gridStart)!
                        cell(for: date, today: today)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func cell(for date: Date, today: Date) -> some View {
        if date > today {
            RoundedRectangle(cornerRadius: 2.5).fill(Color.clear).frame(width: 12, height: 12)
        } else {
            let n = counts[date] ?? 0
            RoundedRectangle(cornerRadius: 2.5)
                .fill(color(for: n))
                .frame(width: 12, height: 12)
                .help("\(Fmt.day.string(from: date)) · \(n) 次")
        }
    }

    private func color(for n: Int) -> Color {
        switch n {
        case 0: return Color.gray.opacity(0.15)
        case 1: return accent.opacity(0.4)
        case 2: return accent.opacity(0.7)
        default: return accent
        }
    }
}

// MARK: - 简单流式布局（部位按钮换行）

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxW: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > width, x > 0 {
                y += rowH + spacing
                x = 0
                rowH = 0
            }
            x += s.width + spacing
            rowH = max(rowH, s.height)
            maxW = max(maxW, x - spacing)
        }
        return CGSize(width: min(maxW, width), height: y + rowH)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowH: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX, x > bounds.minX {
                y += rowH + spacing
                x = bounds.minX
                rowH = 0
            }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowH = max(rowH, s.height)
        }
    }
}

// MARK: - 通用卡片背景

var cardBackground: some View {
    RoundedRectangle(cornerRadius: 12)
        .fill(Color(nsColor: .controlBackgroundColor))
        .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
}
