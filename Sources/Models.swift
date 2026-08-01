import Foundation

/// 一次打卡记录（健身 / 练枪共用）
struct CheckIn: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var category: String          // "gym" | "aim"
    var parts: [String] = []      // 健身部位：胸/背/肩/腿/手臂
    var durationMin: Int? = nil   // 可选时长
    var note: String = ""
}

/// 一段禁欲周期；end 为 nil 表示进行中
struct AbstinencePeriod: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var start: Date
    var end: Date? = nil
}

/// 一条饮食记录
struct DietEntry: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var date: Date
    var name: String        // 食物名
    var grams: Double       // 分量（克）
    var kcal: Double        // 计算出的热量（千卡）
}

/// 内置食物热量库条目
struct Food: Identifiable, Hashable {
    struct Portion: Hashable {
        let name: String    // 如"碗"、"个"
        let grams: Double
    }
    var id: String { name }
    let name: String
    let kcalPer100g: Double
    var portion: Portion? = nil
}

/// 常见食物热量表（千卡 / 100 克，熟重为主的常见参考值）
enum FoodDB {
    static let all: [Food] = [
        // 主食
        Food(name: "米饭", kcalPer100g: 116, portion: .init(name: "碗", grams: 150)),
        Food(name: "面条(熟)", kcalPer100g: 110, portion: .init(name: "碗", grams: 200)),
        Food(name: "馒头", kcalPer100g: 223, portion: .init(name: "个", grams: 100)),
        Food(name: "全麦面包", kcalPer100g: 246, portion: .init(name: "片", grams: 40)),
        Food(name: "燕麦(干)", kcalPer100g: 338),
        Food(name: "红薯", kcalPer100g: 86, portion: .init(name: "个", grams: 150)),
        Food(name: "玉米", kcalPer100g: 112, portion: .init(name: "根", grams: 200)),
        Food(name: "土豆", kcalPer100g: 77),
        // 蛋白质
        Food(name: "鸡胸肉", kcalPer100g: 133),
        Food(name: "鸡腿(去皮)", kcalPer100g: 181),
        Food(name: "牛肉(瘦)", kcalPer100g: 106),
        Food(name: "猪里脊", kcalPer100g: 143),
        Food(name: "三文鱼", kcalPer100g: 139),
        Food(name: "虾", kcalPer100g: 93),
        Food(name: "鸡蛋", kcalPer100g: 144, portion: .init(name: "个", grams: 55)),
        Food(name: "蛋白", kcalPer100g: 52, portion: .init(name: "个", grams: 33)),
        Food(name: "豆腐", kcalPer100g: 82),
        Food(name: "牛奶", kcalPer100g: 54, portion: .init(name: "杯", grams: 250)),
        Food(name: "无糖酸奶", kcalPer100g: 72, portion: .init(name: "杯", grams: 200)),
        Food(name: "蛋白粉", kcalPer100g: 380, portion: .init(name: "勺", grams: 30)),
        // 蔬菜
        Food(name: "西兰花", kcalPer100g: 34),
        Food(name: "菠菜", kcalPer100g: 23),
        Food(name: "生菜", kcalPer100g: 15),
        Food(name: "番茄", kcalPer100g: 19, portion: .init(name: "个", grams: 150)),
        Food(name: "黄瓜", kcalPer100g: 15, portion: .init(name: "根", grams: 150)),
        Food(name: "胡萝卜", kcalPer100g: 39),
        Food(name: "洋葱", kcalPer100g: 40),
        // 水果
        Food(name: "苹果", kcalPer100g: 53, portion: .init(name: "个", grams: 200)),
        Food(name: "香蕉", kcalPer100g: 93, portion: .init(name: "根", grams: 120)),
        Food(name: "橙子", kcalPer100g: 48, portion: .init(name: "个", grams: 150)),
        Food(name: "蓝莓", kcalPer100g: 57),
        Food(name: "牛油果", kcalPer100g: 171, portion: .init(name: "个", grams: 150)),
        // 坚果油脂
        Food(name: "花生", kcalPer100g: 567),
        Food(name: "杏仁", kcalPer100g: 578),
        Food(name: "核桃", kcalPer100g: 646, portion: .init(name: "个", grams: 10)),
        Food(name: "花生酱", kcalPer100g: 600, portion: .init(name: "勺", grams: 15)),
        Food(name: "橄榄油", kcalPer100g: 899, portion: .init(name: "勺", grams: 10)),
        // 常见外食
        Food(name: "汉堡", kcalPer100g: 250, portion: .init(name: "个", grams: 200)),
        Food(name: "披萨", kcalPer100g: 266, portion: .init(name: "片", grams: 100)),
        Food(name: "炸鸡", kcalPer100g: 290),
        Food(name: "奶茶(全糖)", kcalPer100g: 60, portion: .init(name: "杯", grams: 500)),
        Food(name: "可乐", kcalPer100g: 43, portion: .init(name: "罐", grams: 330)),
    ]

    static func search(_ query: String) -> [Food] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        return all.filter { $0.name.contains(q) }
    }
}

enum Category {
    static let gym = "gym"
    static let aim = "aim"
}

enum Fmt {
    static let day: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日"
        return f
    }()
    static let fullDay: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月d日"
        return f
    }()
    static let time: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "HH:mm"
        return f
    }()
}
