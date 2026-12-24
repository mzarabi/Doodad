import Foundation

/// The heading an item sits under in the panel's list.
nonisolated enum ClipboardSection {
    static func title(for item: ClipboardItem, now: Date = .now, calendar: Calendar = .current) -> String {
        if item.isPinned { return "Pinned" }
        if calendar.isDate(item.date, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(item.date, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: item.date), to: calendar.startOfDay(for: now)).day ?? 0
        if days < 7 { return "Previous 7 Days" }
        if days < 30 { return "Previous 30 Days" }
        return "Earlier"
    }
}
