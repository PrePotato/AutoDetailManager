import Foundation
import UserNotifications

/// Schedules and cancels local notifications for appointment reminders.
enum NotificationManager {

    /// Ask the user once for permission to show notifications.
    static func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    /// A stable identifier per appointment + lead time, so rescheduling replaces cleanly.
    private static func identifier(for appointment: Appointment, minutesBefore: Int) -> String {
        "appt-\(appointment.persistentModelID.hashValue)-\(minutesBefore)"
    }

    /// Schedules a reminder a given number of minutes before the appointment start.
    /// Pass `minutesBefore: 0` for a reminder at the exact start time.
    static func schedule(for appointment: Appointment, minutesBefore: Int) {
        let fireDate = appointment.startDate.addingTimeInterval(TimeInterval(-minutesBefore * 60))
        // Don't schedule reminders in the past.
        guard fireDate > Date() else { return }

        let content = UNMutableNotificationContent()
        let name = appointment.customer?.name ?? appointment.title
        content.title = name.isEmpty
            ? NSLocalizedString("notif.title", comment: "")
            : name
        content.body = reminderBody(for: appointment, minutesBefore: minutesBefore)
        content.sound = .default

        let comps = Calendar.current.dateComponents(
            [.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)

        let request = UNNotificationRequest(
            identifier: identifier(for: appointment, minutesBefore: minutesBefore),
            content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    /// Replaces all reminders for an appointment with a single new one (or none).
    static func reschedule(for appointment: Appointment, minutesBefore: Int?) {
        cancel(for: appointment)
        if let m = minutesBefore {
            schedule(for: appointment, minutesBefore: m)
        }
    }

    /// Cancels every reminder previously scheduled for this appointment.
    static func cancel(for appointment: Appointment) {
        let ids = reminderOptions.map { identifier(for: appointment, minutesBefore: $0) }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    /// Reminder lead-time choices offered in the UI (minutes before start).
    static let reminderOptions = [0, 15, 30, 60, 120, 1440] // incl. 1 day

    private static func reminderBody(for appointment: Appointment, minutesBefore: Int) -> String {
        let df = DateFormatter()
        df.timeStyle = .short
        let timeStr = df.string(from: appointment.startDate)
        if minutesBefore == 0 {
            return String(format: NSLocalizedString("notif.bodyNow", comment: ""), timeStr)
        }
        return String(format: NSLocalizedString("notif.body", comment: ""), timeStr)
    }
}
