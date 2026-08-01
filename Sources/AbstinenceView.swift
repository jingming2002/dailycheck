import SwiftUI

struct AbstinenceView: View {
    @EnvironmentObject var store: DataStore
    @State private var showResetConfirm = false
    @State private var showStartPicker = false

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            counterCard
                .frame(width: 300)
            VStack(alignment: .leading, spacing: 16) {
                statsRow
                historyCard
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 4)
    }

    // 左侧主计数卡
    private var counterCard: some View {
        VStack(spacing: 16) {
            if let active = store.activePeriod {
                Text("第")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Text("\(store.abstinenceDays)")
                    .font(.system(size: 88, weight: .bold, design: .rounded))
                    .foregroundStyle(.green)
                Text("天")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Text("始于 \(Fmt.fullDay.string(from: active.start))")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    Button("修改起始日") { showStartPicker.toggle() }
                        .buttonStyle(.bordered)
                    Button("重置", role: .destructive) { showResetConfirm = true }
                        .buttonStyle(.bordered)
                }

                if showStartPicker {
                    DatePicker("开始日期",
                               selection: Binding(
                                   get: { active.start },
                                   set: { store.updateActiveStart($0) }
                               ),
                               in: ...Date(),
                               displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .labelsHidden()
                }
            } else {
                Image(systemName: "leaf")
                    .font(.system(size: 56))
                    .foregroundStyle(.green)
                Text("还没有开始")
                    .font(.headline)
                Button("从今天开始") { store.startAbstinence() }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(cardBackground)
        .confirmationDialog("确定要重置吗？", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("重置并重新开始", role: .destructive) { store.resetAbstinence() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("当前连续 \(store.abstinenceDays) 天将记入历史，并从今天开始重新计数。")
        }
    }

    private var statsRow: some View {
        HStack(spacing: 12) {
            StatCard(title: "当前连续", value: "\(store.abstinenceDays) 天", accent: .green)
            StatCard(title: "最长纪录", value: "\(store.bestAbstinenceDays) 天", accent: .green)
            StatCard(title: "历史周期", value: "\(store.endedPeriods.count) 段", accent: .green)
        }
    }

    private var historyCard: some View {
        let ended = store.endedPeriods
        return VStack(alignment: .leading, spacing: 10) {
            Text("历史周期")
                .font(.headline)
            if ended.isEmpty {
                Text("还没有历史周期")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                List(ended) { p in
                    HStack(spacing: 8) {
                        Text("\(Fmt.day.string(from: p.start)) – \(Fmt.day.string(from: p.end!))")
                            .font(.subheadline)
                        Spacer()
                        Text("\(store.periodLength(p)) 天")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.green)
                    }
                    .padding(.vertical, 2)
                }
                .listStyle(.plain)
                .frame(minHeight: 140)
            }
        }
        .padding(16)
        .background(cardBackground)
    }
}
