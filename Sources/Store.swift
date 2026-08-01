import Foundation

@MainActor
final class DataStore: ObservableObject {
    @Published private(set) var checkIns: [CheckIn] = []
    @Published private(set) var periods: [AbstinencePeriod] = []
    @Published private(set) var dietEntries: [DietEntry] = []

    private let fileURL: URL

    init() {
        let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first!
            .appendingPathComponent("DailyCheckIn", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("data.json")
        load()
    }

    // MARK: - 持久化

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        struct Payload: Codable {
            var checkIns: [CheckIn]
            var periods: [AbstinencePeriod]
            var dietEntries: [DietEntry]? = nil   // 旧数据文件没有该字段
        }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        if let p = try? dec.decode(Payload.self, from: data) {
            checkIns = p.checkIns
            periods = p.periods
            dietEntries = p.dietEntries ?? []
        }
    }

    private func save() {
        struct Payload: Codable {
            var checkIns: [CheckIn]
            var periods: [AbstinencePeriod]
            var dietEntries: [DietEntry]
        }
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(Payload(checkIns: checkIns, periods: periods,
                                              dietEntries: dietEntries)) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: - 饮食

    func addDiet(name: String, grams: Double, kcalPer100g: Double) {
        let e = DietEntry(date: Date(), name: name, grams: grams,
                          kcal: (kcalPer100g * grams / 100).rounded())
        dietEntries.append(e)
        save()
    }

    /// AI 估算结果直接给出总热量
    func addDietKcal(name: String, grams: Double, kcal: Double) {
        dietEntries.append(DietEntry(date: Date(), name: name, grams: grams, kcal: kcal.rounded()))
        save()
    }

    func deleteDiet(ids: Set<UUID>) {
        dietEntries.removeAll { ids.contains($0.id) }
        save()
    }

    var todayDiet: [DietEntry] {
        dietEntries.filter { cal.isDateInToday($0.date) }.sorted { $0.date > $1.date }
    }

    var todayKcal: Int {
        Int(todayDiet.reduce(0) { $0 + $1.kcal })
    }

    func kcal(on day: Date) -> Int {
        let start = cal.startOfDay(for: day)
        return Int(dietEntries.filter { cal.startOfDay(for: $0.date) == start }
            .reduce(0) { $0 + $1.kcal })
    }

    /// 最近 n 天（含今天）每天总热量，按日期倒序
    func recentDailyKcal(_ n: Int = 7) -> [(day: Date, kcal: Int)] {
        let today = cal.startOfDay(for: Date())
        return (0..<n).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: -i, to: today) else { return nil }
            return (d, kcal(on: d))
        }
    }

    // MARK: - 打卡

    func addCheckIn(category: String, parts: [String], durationMin: Int?, note: String) {
        let c = CheckIn(date: Date(), category: category, parts: parts,
                        durationMin: durationMin, note: note.trimmingCharacters(in: .whitespaces))
        checkIns.append(c)
        save()
    }

    func deleteCheckIns(ids: Set<UUID>) {
        checkIns.removeAll { ids.contains($0.id) }
        save()
    }

    func entries(for category: String) -> [CheckIn] {
        checkIns.filter { $0.category == category }.sorted { $0.date > $1.date }
    }

    // MARK: - 统计

    private var cal: Calendar { Calendar.current }

    func weekCount(category: String) -> Int {
        guard let weekStart = cal.dateInterval(of: .weekOfYear, for: Date())?.start else { return 0 }
        return checkIns.filter { $0.category == category && $0.date >= weekStart }.count
    }

    func totalCount(category: String) -> Int {
        checkIns.filter { $0.category == category }.count
    }

    func todayEntries(category: String) -> [CheckIn] {
        entries(for: category).filter { cal.isDateInToday($0.date) }
    }

    /// 连续打卡天数（今天未打卡则从今天的前一天往回数）
    func currentStreak(category: String) -> Int {
        let days = Set(checkIns.filter { $0.category == category }
            .map { cal.startOfDay(for: $0.date) })
        guard !days.isEmpty else { return 0 }
        var day = cal.startOfDay(for: Date())
        if !days.contains(day) {
            guard let y = cal.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = y
        }
        var streak = 0
        while days.contains(day) {
            streak += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return streak
    }

    /// 热力图数据：日期(天) -> 次数
    func heatmapCounts(category: String) -> [Date: Int] {
        var m: [Date: Int] = [:]
        for c in checkIns where c.category == category {
            m[cal.startOfDay(for: c.date), default: 0] += 1
        }
        return m
    }

    // MARK: - 禁欲

    var activePeriod: AbstinencePeriod? {
        periods.first { $0.end == nil }
    }

    var abstinenceDays: Int {
        guard let p = activePeriod else { return 0 }
        let d = cal.dateComponents([.day], from: cal.startOfDay(for: p.start),
                                   to: cal.startOfDay(for: Date())).day ?? 0
        return d + 1
    }

    var bestAbstinenceDays: Int {
        var best = activePeriod.map { _ in abstinenceDays } ?? 0
        for p in periods where p.end != nil {
            let d = (cal.dateComponents([.day], from: cal.startOfDay(for: p.start),
                                        to: cal.startOfDay(for: p.end!)).day ?? 0) + 1
            best = max(best, d)
        }
        return best
    }

    var endedPeriods: [AbstinencePeriod] {
        periods.filter { $0.end != nil }.sorted { $0.start > $1.start }
    }

    func periodLength(_ p: AbstinencePeriod) -> Int {
        let to = p.end ?? Date()
        return (cal.dateComponents([.day], from: cal.startOfDay(for: p.start),
                                   to: cal.startOfDay(for: to)).day ?? 0) + 1
    }

    func startAbstinence(from date: Date = Date()) {
        periods.append(AbstinencePeriod(start: date))
        save()
    }

    /// 破戒重置：当前周期记入历史，从现在开始重新计数
    func resetAbstinence() {
        guard let active = activePeriod,
              let idx = periods.firstIndex(where: { $0.id == active.id }) else { return }
        periods[idx].end = Date()
        periods.append(AbstinencePeriod(start: Date()))
        save()
    }

    func updateActiveStart(_ date: Date) {
        guard let active = activePeriod,
              let idx = periods.firstIndex(where: { $0.id == active.id }) else { return }
        periods[idx].start = date
        save()
    }
}
