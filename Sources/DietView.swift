import SwiftUI

struct DietView: View {
    @EnvironmentObject var store: DataStore

    @State private var search = ""
    @State private var selected: Food? = nil
    @State private var gramsText = ""

    // 自定义食物
    @State private var showCustom = false
    @State private var customName = ""
    @State private var customKcal = ""
    @State private var customGrams = ""

    private var matches: [Food] {
        let r = FoodDB.search(search)
        return Array(r.prefix(6))
    }

    private var grams: Double? {
        Double(gramsText.trimmingCharacters(in: .whitespaces))
    }

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            addCard
                .frame(width: 300)
            VStack(alignment: .leading, spacing: 16) {
                statsRow
                todayCard
                recentCard
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, 4)
    }

    // MARK: 左侧添加卡片

    private var addCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("吃了什么")
                .font(.headline)

            TextField("搜索食物，如：鸡胸肉", text: $search)
                .textFieldStyle(.roundedBorder)

            if !matches.isEmpty {
                VStack(spacing: 4) {
                    ForEach(matches) { f in
                        Button {
                            selected = f
                            search = f.name
                            if let p = f.portion { gramsText = fmt(p.grams) }
                        } label: {
                            HStack {
                                Text(f.name)
                                    .foregroundStyle(selected?.id == f.id ? .white : .primary)
                                Spacer()
                                Text("\(Int(f.kcalPer100g)) 千卡/100g")
                                    .font(.caption)
                                    .foregroundStyle(selected?.id == f.id ? .white.opacity(0.85) : .secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(selected?.id == f.id ? Color.purple : Color.clear)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if let f = selected {
                HStack(spacing: 8) {
                    TextField("分量（克）", text: $gramsText)
                        .textFieldStyle(.roundedBorder)
                    if let p = f.portion {
                        Button("1 \(p.name)") { gramsText = fmt(p.grams) }
                            .buttonStyle(.bordered)
                            .help("1 \(p.name) ≈ \(Int(p.grams)) 克")
                    }
                }
                if let g = grams, g > 0 {
                    Text("≈ \(Int((f.kcalPer100g * g / 100).rounded())) 千卡")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.purple)
                }
                Button {
                    guard let g = grams, g > 0 else { return }
                    store.addDiet(name: f.name, grams: g, kcalPer100g: f.kcalPer100g)
                    search = ""
                    selected = nil
                    gramsText = ""
                } label: {
                    Text("记录 · \(Fmt.time.string(from: Date()))")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .controlSize(.large)
                .disabled(grams == nil || grams! <= 0)
            }

            DisclosureGroup("不在列表里？自定义添加", isExpanded: $showCustom) {
                VStack(spacing: 8) {
                    TextField("食物名", text: $customName)
                        .textFieldStyle(.roundedBorder)
                    TextField("每 100 克热量（千卡）", text: $customKcal)
                        .textFieldStyle(.roundedBorder)
                    TextField("分量（克）", text: $customGrams)
                        .textFieldStyle(.roundedBorder)
                    Button("添加") {
                        guard !customName.trimmingCharacters(in: .whitespaces).isEmpty,
                              let k = Double(customKcal), k >= 0,
                              let g = Double(customGrams), g > 0 else { return }
                        store.addDiet(name: customName.trimmingCharacters(in: .whitespaces),
                                      grams: g, kcalPer100g: k)
                        customName = ""
                        customKcal = ""
                        customGrams = ""
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(.top, 6)
            }
            .font(.caption)

            Divider()

            aiSection
        }
        .padding(20)
        .background(cardBackground)
    }

    // MARK: AI 智能计算（DeepSeek）

    @State private var aiText = ""
    @State private var aiItems: [AIFoodItem] = []
    @State private var aiLoading = false
    @State private var aiError: String? = nil
    @State private var apiKeyInput = ApiConfig.apiKey

    private var aiSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("AI 智能计算 · DeepSeek")
                .font(.subheadline.weight(.semibold))

            if !ApiConfig.isConfigured {
                Text("在 platform.deepseek.com 注册并创建 API Key，填入后直接用一句话描述饮食：")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                SecureField("API Key（sk-...）", text: $apiKeyInput)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: apiKeyInput) { _, new in ApiConfig.apiKey = new }
            } else {
                TextField("如：午饭吃了宫保鸡丁和半碗米饭", text: $aiText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1...3)
                    .onSubmit { runAI() }

                Button {
                    runAI()
                } label: {
                    Group {
                        if aiLoading {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("AI 计算热量")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(.purple)
                .disabled(aiLoading || aiText.trimmingCharacters(in: .whitespaces).isEmpty)

                if let err = aiError {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                if !aiItems.isEmpty {
                    VStack(spacing: 4) {
                        ForEach(aiItems) { item in
                            HStack {
                                Text(item.name)
                                    .font(.subheadline)
                                Text("\(Int(item.grams))g")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("\(Int(item.kcal)) 千卡")
                                    .font(.subheadline)
                                    .foregroundStyle(.purple)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.purple.opacity(0.12))
                            )
                        }
                    }
                    HStack {
                        Text("合计")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text("\(Int(aiItems.reduce(0) { $0 + $1.kcal })) 千卡")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.purple)
                    }
                    .padding(.horizontal, 4)
                    HStack(spacing: 8) {
                        Button("全部记录") {
                            for item in aiItems {
                                store.addDietKcal(name: item.name, grams: item.grams, kcal: item.kcal)
                            }
                            aiItems = []
                            aiText = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.purple)
                        Button("丢弃") {
                            aiItems = []
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private func runAI() {
        let q = aiText.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        aiLoading = true
        aiError = nil
        aiItems = []
        Task {
            do {
                let items = try await DeepSeekNutrition.estimate(q)
                await MainActor.run {
                    aiItems = items
                    aiLoading = false
                }
            } catch {
                await MainActor.run {
                    aiError = error.localizedDescription
                    aiLoading = false
                }
            }
        }
    }

    // MARK: 右侧

    private var statsRow: some View {
        let days = store.recentDailyKcal(7)
        let avg = days.isEmpty ? 0 : days.reduce(0) { $0 + $1.kcal } / days.count
        let yesterday = days.count > 1 ? days[1].kcal : 0
        return HStack(spacing: 12) {
            StatCard(title: "今日摄入", value: "\(store.todayKcal) 千卡", accent: .purple)
            StatCard(title: "昨日", value: "\(yesterday) 千卡", accent: .purple)
            StatCard(title: "近 7 天日均", value: "\(avg) 千卡", accent: .purple)
        }
    }

    private var todayCard: some View {
        let entries = store.todayDiet
        return VStack(alignment: .leading, spacing: 10) {
            Text("今日饮食")
                .font(.headline)
            if entries.isEmpty {
                Text("今天还没有记录")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                List {
                    ForEach(entries) { e in
                        HStack(spacing: 8) {
                            Text(Fmt.time.string(from: e.date))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .frame(width: 44, alignment: .leading)
                            Text(e.name)
                                .font(.subheadline)
                            Text("\(Int(e.grams))g")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(Int(e.kcal)) 千卡")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.purple)
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { offsets in
                        let ids = Set(offsets.map { entries[$0].id })
                        store.deleteDiet(ids: ids)
                    }
                }
                .listStyle(.plain)
                .frame(minHeight: 120)
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private var recentCard: some View {
        let days = store.recentDailyKcal(7).reversed()
        return VStack(alignment: .leading, spacing: 10) {
            Text("近 7 天热量")
                .font(.headline)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(Array(days), id: \.day) { item in
                    let maxKcal = max(days.map(\.kcal).max() ?? 1, 1)
                    VStack(spacing: 4) {
                        Text(item.kcal > 0 ? "\(item.kcal)" : "")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(item.kcal > 0 ? Color.purple.opacity(0.75) : Color.gray.opacity(0.15))
                            .frame(width: 28, height: max(6, 72 * CGFloat(item.kcal) / CGFloat(maxKcal)))
                        Text(shortDay(item.day))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 110)
        }
        .padding(16)
        .background(cardBackground)
    }

    private func shortDay(_ d: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(d) { return "今天" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "E"
        return f.string(from: d)
    }

    private func fmt(_ v: Double) -> String {
        v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(v)
    }
}
