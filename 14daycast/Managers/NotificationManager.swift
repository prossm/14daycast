import Foundation
import UserNotifications
import CoreLocation

class NotificationManager: NSObject, ObservableObject {
    @Published var isAuthorized = false
    @Published var notificationSettings: UNNotificationSettings?
    
    private let center = UNUserNotificationCenter.current()
    
    override init() {
        super.init()
        center.delegate = self
        checkAuthorizationStatus()
    }
    
    func requestPermission() {
        center.requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] granted, error in
            DispatchQueue.main.async {
                self?.isAuthorized = granted
                if granted {
                    self?.scheduleStormAlertChecks()
                }
            }
        }
    }
    
    private func checkAuthorizationStatus() {
        center.getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.notificationSettings = settings
                self?.isAuthorized = settings.authorizationStatus == .authorized
            }
        }
    }
    
    func scheduleStormAlert(for location: CLLocation, forecast: DailyForecast) {
        guard isAuthorized else { return }
        
        let content = UNMutableNotificationContent()
        content.title = "Storm Alert"
        
        if forecast.stormRisk > 0.7 {
            content.body = "High storm risk (\(Int(forecast.stormRisk * 100))%) expected on \(formatDate(forecast.date)). Prepare for severe weather."
            content.sound = .defaultCritical
        } else if forecast.stormRisk > 0.5 {
            content.body = "Moderate storm risk (\(Int(forecast.stormRisk * 100))%) expected on \(formatDate(forecast.date)). Monitor weather conditions."
            content.sound = .default
        } else {
            return
        }
        
        content.userInfo = [
            "latitude": location.coordinate.latitude,
            "longitude": location.coordinate.longitude,
            "stormRisk": forecast.stormRisk,
            "date": forecast.date.timeIntervalSince1970
        ]
        
        let alertTime = Calendar.current.date(byAdding: .hour, value: -6, to: forecast.date) ?? forecast.date
        let triggerDate = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: alertTime)
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerDate, repeats: false)
        
        let identifier = "storm-alert-\(forecast.date.timeIntervalSince1970)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        
        center.add(request) { error in
            if let error = error {
                print("Failed to schedule storm alert: \(error.localizedDescription)")
            }
        }
    }
    
    func scheduleStormAlertChecks() {
        let content = UNMutableNotificationContent()
        content.title = "Weather Check"
        content.body = "Checking for upcoming storms in your area..."
        content.sound = nil
        
        var triggerDate = DateComponents()
        triggerDate.hour = 8
        triggerDate.minute = 0
        
        let trigger = UNCalendarNotificationTrigger(dateMatching: triggerDate, repeats: true)
        let request = UNNotificationRequest(
            identifier: "daily-weather-check",
            content: content,
            trigger: trigger
        )
        
        center.add(request) { error in
            if let error = error {
                print("Failed to schedule daily weather check: \(error.localizedDescription)")
            }
        }
    }
    
    func sendImmediateStormAlert(stormRisk: Double, location: CLLocation) {
        guard isAuthorized && stormRisk > 0.6 else { return }
        
        let content = UNMutableNotificationContent()
        content.title = "Severe Weather Alert"
        content.body = "High storm risk (\(Int(stormRisk * 100))%) detected in your area. Take shelter immediately."
        content.sound = .defaultCritical
        content.badge = NSNumber(value: 1)
        
        content.userInfo = [
            "latitude": location.coordinate.latitude,
            "longitude": location.coordinate.longitude,
            "stormRisk": stormRisk,
            "immediate": true
        ]
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(
            identifier: "immediate-storm-alert-\(Date().timeIntervalSince1970)",
            content: content,
            trigger: trigger
        )
        
        center.add(request) { error in
            if let error = error {
                print("Failed to send immediate storm alert: \(error.localizedDescription)")
            }
        }
    }
    
    func cancelAllNotifications() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
    
    func cancelStormAlerts(for date: Date) {
        let identifier = "storm-alert-\(date.timeIntervalSince1970)"
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
    }
    
    func processStormDetection(forecasts: [DailyForecast], userLocation: CLLocation) {
        center.removeAllPendingNotificationRequests()
        
        let calendar = Calendar.current
        let currentDate = Date()
        
        for forecast in forecasts {
            let daysDifference = calendar.dateComponents([.day], from: currentDate, to: forecast.date).day ?? 0
            
            if daysDifference >= 0 && daysDifference <= 7 && forecast.stormRisk > 0.5 {
                scheduleStormAlert(for: userLocation, forecast: forecast)
            }
        }
        
        let immediateRisk = forecasts.first?.stormRisk ?? 0.0
        if immediateRisk > 0.8 {
            sendImmediateStormAlert(stormRisk: immediateRisk, location: userLocation)
        }
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}

extension NotificationManager: UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        
        if let latitude = userInfo["latitude"] as? Double,
           let longitude = userInfo["longitude"] as? Double,
           let stormRisk = userInfo["stormRisk"] as? Double {
            
            print("User tapped storm alert for location: \(latitude), \(longitude) with risk: \(stormRisk)")
            
        }
        
        completionHandler()
    }
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        openSettingsFor notification: UNNotification?
    ) {
        print("Opening notification settings")
    }
}