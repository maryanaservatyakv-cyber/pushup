import SwiftUI
import UserNotifications

struct Day {
    let items: [String]
    let rest: Bool
    init(_ text: String, rest: Bool = false) { items = text.components(separatedBy: "|"); self.rest = rest }
}

let program: [Day] = [
    Day("Віджимання від стіни 3×12|Віджимання з колін 2×5|Планка 2×20 с|Присідання 2×15"),
    Day("Прогулянка 15 хв|Планка 2×20 с|Розминка рук і плечей 3 хв", rest: true),
    Day("Віджимання з колін 3×6|Віджимання від стіни 2×12|Присідання 3×15|Планка 2×25 с"),
    Day("Присідання 2×15|Тяга легкого рюкзака 2×10|Планка 2×20 с|Розминка 5 хв", rest: true),
    Day("Віджимання з колін 3×8|Віджимання від стіни 2×12|Планка 3×20 с|Присідання 3×15"),
    Day("Прогулянка 15–20 хв|Легка розминка|Розтяжка грудей і плечей", rest: true),
    Day("Віджимання з колін 3×8|Тяга рюкзака 3×12|Згинання рук із рюкзаком 2×10|Планка 3×25 с"),
    Day("Віджимання з колін 3×8|Віджимання від стіни 2×15|Присідання 3×15|Планка 2×30 с"),
    Day("Прогулянка 20 хв|Планка 2×20 с|Легка розминка", rest: true),
    Day("Віджимання з колін 3×10|Тяга рюкзака 3×12|Згинання рук із рюкзаком 3×10|Планка 2×30 с"),
    Day("Прогулянка 15 хв|Розминка плечей|Легка розтяжка", rest: true),
    Day("Віджимання з колін 3×10|Віджимання від стіни 2×15|Присідання 3×15|Планка 3×25 с"),
    Day("Прогулянка 20 хв|Легка розминка|Планка 2×20 с", rest: true),
    Day("Віджимання з колін 3×10|Тяга рюкзака 3×12|Згинання рук із рюкзаком 3×12|Планка 3×30 с"),
    Day("Прогулянка 20 хв|Розтяжка|Легка розминка", rest: true),
    Day("Віджимання з колін 3×10|Звичайні віджимання: 2 підходи з правильною технікою|Тяга рюкзака 2×12|Планка 2×30 с"),
    Day("Віджимання від стіни 2×12|Присідання 2×12|Планка 2×20 с|Не виснажуйся перед фіналом", rest: true),
    Day("Фінал: віджимання, скільки вийде з правильною технікою|Запиши результат")
]

let calendar = Calendar.current
let startDate = calendar.date(from: DateComponents(year: 2026, month: 12, day: 14))!
func date(of index: Int) -> Date { calendar.date(byAdding: .day, value: index, to: startDate)! }
var todayIndex: Int {
    let d = calendar.dateComponents([.day], from: startDate, to: calendar.startOfDay(for: .now)).day ?? 0
    return min(max(d, 0), program.count - 1)
}

final class Store: ObservableObject {
    @Published var done = Set(UserDefaults.standard.stringArray(forKey: "done") ?? []) {
        didSet { UserDefaults.standard.set(Array(done), forKey: "done"); schedule() }
    }
    @Published var time: Date = UserDefaults.standard.object(forKey: "time") as? Date
        ?? calendar.date(bySettingHour: 18, minute: 0, second: 0, of: .now)! {
        didSet { UserDefaults.standard.set(time, forKey: "time"); schedule() }
    }
    @Published var denied = false

    func key(_ d: Int, _ i: Int) -> String { "\(d)-\(i)" }
    func complete(_ d: Int) -> Bool { program[d].items.indices.allSatisfy { done.contains(key(d, $0)) } }
    func toggle(_ d: Int, _ i: Int) { done.formSymmetricDifference([key(d, i)]) }

    func askPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in
            DispatchQueue.main.async { self.denied = !ok; self.schedule() }
        }
    }

    func schedule() {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        let hm = calendar.dateComponents([.hour, .minute], from: time)
        for (d, day) in program.enumerated() where !complete(d) {
            var c = calendar.dateComponents([.year, .month, .day], from: date(of: d))
            c.hour = hm.hour; c.minute = hm.minute
            guard let fire = calendar.date(from: c), fire > .now else { continue }
            send("day\(d)", "День \(d + 1): час тренуватись 💪", day.items.joined(separator: ", "),
                 UNCalendarNotificationTrigger(dateMatching: c, repeats: false))
        }
    }

    func send(_ id: String, _ title: String, _ body: String, _ trigger: UNNotificationTrigger) {
        let content = UNMutableNotificationContent()
        content.title = title; content.body = body; content.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}

final class NotificationDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

@main
struct PushUpApp: App {
    @UIApplicationDelegateAdaptor(NotificationDelegate.self) var delegate
    @StateObject var store = Store()
    @Environment(\.scenePhase) var phase
    @State var now = Date()

    var body: some Scene {
        WindowGroup {
            TabView {
                Tab("Сьогодні", systemImage: "flame.fill") {
                    NavigationStack { DayView(index: todayIndex).id(now) }
                }
                Tab("Програма", systemImage: "calendar") { NavigationStack { ProgramView() } }
                Tab("Нагадування", systemImage: "bell.fill") { NavigationStack { SettingsView() } }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            .tint(.orange)
            .environmentObject(store)
            .onAppear { store.askPermission() }
            .onChange(of: phase) { _, value in if value == .active { now = .now } }
        }
    }
}

struct DayView: View {
    @EnvironmentObject var store: Store
    let index: Int

    var body: some View {
        let day = program[index]
        let count = day.items.indices.filter { store.done.contains(store.key(index, $0)) }.count
        List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text(day.rest ? "🟢 Легкий день" : "🔴 Тренування").font(.title2.bold())
                    Text(date(of: index).formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "uk_UA"))))
                        .foregroundStyle(.secondary)
                    ProgressView(value: Double(count), total: Double(day.items.count))
                }
                .padding(.vertical, 6)
            }
            Section("Вправи") {
                ForEach(day.items.indices, id: \.self) { i in
                    let checked = store.done.contains(store.key(index, i))
                    Button { store.toggle(index, i) } label: {
                        Label(day.items[i], systemImage: checked ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(checked ? Color.secondary : Color.primary)
                    }
                }
            }
        }
        .navigationTitle("День \(index + 1) з \(program.count)")
        .safeAreaInset(edge: .bottom) {
            Button {
                for i in day.items.indices { store.done.insert(store.key(index, i)) }
            } label: {
                Text(store.complete(index) ? "Виконано 🎉" : "Виконав усе").frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .disabled(store.complete(index))
            .padding()
        }
        .sensoryFeedback(.success, trigger: store.complete(index))
    }
}

struct ProgramView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        List(program.indices, id: \.self) { d in
            NavigationLink { DayView(index: d) } label: {
                HStack {
                    Text(program[d].rest ? "🟢" : "🔴")
                    Text("День \(d + 1)").fontWeight(d == todayIndex ? .bold : .regular)
                    Spacer()
                    if store.complete(d) { Image(systemName: "checkmark.seal.fill").foregroundStyle(.orange) }
                }
            }
        }
        .navigationTitle("18 днів")
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Form {
            DatePicker("Час нагадування", selection: $store.time, displayedComponents: .hourAndMinute)
            Button("Перевірити (прийде через 5 с)") {
                store.send("test", "Час віджиматися 💪", "Тестове нагадування",
                           UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false))
            }
            if store.denied {
                Text("Сповіщення вимкнені. Увімкни їх у Параметрах iPhone → Сповіщення → Віджимання.")
            }
        }
        .navigationTitle("Нагадування")
    }
}
