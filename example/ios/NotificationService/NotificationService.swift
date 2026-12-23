import SinchPushSDKNotificationExtension
import UserNotifications

/// Reports the delivery of a Sinch push, also when the app is not running.
class NotificationService: UNNotificationServiceExtension {
  override func didReceive(
    _ request: UNNotificationRequest,
    withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
  ) {
    if let appGroup = Bundle.main.object(forInfoDictionaryKey: "SinchPushAppGroup") as? String {
      SinchPushNotificationExtension.didReceive(request, appGroup: appGroup)
    }
    // Nothing here can take long, so there is no serviceExtensionTimeWillExpire.
    contentHandler(request.content)
  }
}
