import SwiftUI
import UserNotifications

/// 每天 17:00 本地通知提醒
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    func setup() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            DispatchQueue.main.async { self.schedule() }
        }
    }

    private func schedule() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["daily-reminder"])

        var comps = DateComponents()
        comps.hour = 17
        comps.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)

        let content = UNMutableNotificationContent()
        content.title = "每日打卡提醒"
        content.body = "健身 / 练枪 / 禁欲 —— 今天打卡了吗？"
        content.sound = .default

        let req = UNNotificationRequest(identifier: "daily-reminder", content: content, trigger: trigger)
        center.add(req)
    }

    // App 在前台时也正常弹出横幅
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

@main
struct DailyCheckInApp: App {
    @StateObject private var store = DataStore()

    init() {
        Notifier.shared.setup()
    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(store)
                .frame(minWidth: 760, minHeight: 540)
        }
        .defaultSize(CGSize(width: 860, height: 600))
    }
}

struct MainView: View {
    var body: some View {
        TabView {
            CheckInTabView(category: Category.gym,
                           parts: ["胸", "背", "肩", "腿", "手臂"],
                           accent: .orange)
                .tabItem { Label("健身", systemImage: "dumbbell") }
            CheckInTabView(category: Category.aim,
                           parts: [],
                           accent: .blue)
                .tabItem { Label("练枪", systemImage: "target") }
            AbstinenceView()
                .tabItem { Label("禁欲", systemImage: "leaf") }
            DietView()
                .tabItem { Label("饮食", systemImage: "fork.knife") }
        }
        .padding(20)
    }
}
