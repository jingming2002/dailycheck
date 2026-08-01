import Foundation

// MARK: - DeepSeek API 密钥配置（platform.deepseek.com）

enum ApiConfig {
    private static let keyKey = "deepseek_api_key"

    static var apiKey: String {
        get { UserDefaults.standard.string(forKey: keyKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: keyKey) }
    }

    static var isConfigured: Bool {
        !apiKey.trimmingCharacters(in: .whitespaces).isEmpty
    }
}

// MARK: - DeepSeek AI 自然语言热量计算

struct AIFoodItem: Identifiable, Hashable, Sendable {
    var id: String { "\(name)-\(grams)-\(kcal)" }
    let name: String
    let grams: Double
    let kcal: Double
}

enum AIError: LocalizedError {
    case notConfigured
    case apiError(String)
    case parseError

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "请先填写 DeepSeek API Key"
        case .apiError(let msg): return "接口错误：\(msg)"
        case .parseError: return "AI 返回格式异常，请换个描述再试"
        }
    }
}

enum DeepSeekNutrition {
    static let model = "deepseek-chat"

    static func estimate(_ text: String) async throws -> [AIFoodItem] {
        guard ApiConfig.isConfigured else { throw AIError.notConfigured }

        let system = """
        你是营养计算助手。用户会用中文描述吃了什么，请估算每种食物的分量（克）和总热量（千卡）。
        规则：
        - 只输出 json，格式：{"items":[{"name":"食物名","grams":数值,"kcal":数值}]}
        - 用户给了分量就按用户的（如"半碗米饭"按约 75 克换算）；没给分量就按一人份常见食量估算
        - kcal 是该食物该分量的总热量，不是每 100 克的热量
        - 不要输出 json 以外的任何文字
        """

        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": text],
            ],
            "temperature": 0.3,
            "response_format": ["type": "json_object"],
        ]

        var req = URLRequest(url: URL(string: "https://api.deepseek.com/v1/chat/completions")!)
        req.httpMethod = "POST"
        req.timeoutInterval = 45
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(ApiConfig.apiKey)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, urlResp) = try await URLSession.shared.data(for: req)
        if let http = urlResp as? HTTPURLResponse, http.statusCode != 200 {
            let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            let detail = (obj?["error"] as? [String: Any])?["message"] as? String
            throw AIError.apiError(detail ?? "HTTP \(http.statusCode)")
        }

        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = root["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw AIError.parseError
        }
        return try parseItems(content)
    }

    private static func parseItems(_ content: String) throws -> [AIFoodItem] {
        // 候选文本：先去代码围栏后的全文，再截取首尾大括号之间的部分
        var candidates: [String] = []
        let stripped = content
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        candidates.append(stripped)
        if let start = stripped.firstIndex(of: "{"),
           let end = stripped.lastIndex(of: "}"),
           start <= end {
            candidates.insert(String(stripped[start...end]), at: 0)
        }

        for text in candidates {
            guard let data = text.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let items = obj["items"] as? [[String: Any]] else { continue }
            let result = items.compactMap { d -> AIFoodItem? in
                guard let name = d["name"] as? String, !name.isEmpty else { return nil }
                let grams = (d["grams"] as? NSNumber)?.doubleValue ?? 0
                let kcal = (d["kcal"] as? NSNumber)?.doubleValue ?? 0
                return AIFoodItem(name: name, grams: grams, kcal: kcal)
            }
            if !result.isEmpty { return result }
        }
        throw AIError.parseError
    }
}
