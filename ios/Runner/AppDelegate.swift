import Flutter
import UIKit
import CoreLocation
import UserNotifications
import AudioToolbox

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let journey = Journey()
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "UmrahJourney") else { return }
    FlutterMethodChannel(name: "umrah/journey", binaryMessenger: registrar.messenger())
      .setMethodCallHandler(journey.handle)
  }
}

// Each sample describes the phone's position relative to the center, independently of its orientation.
private struct Circuit {
  let center: CLLocation
  var previous: (angle: Double, radius: Double, time: Date)?
  var travel = 0.0
  enum Reading { case weak, tracked, lap, gap }

  mutating func update(_ p: CLLocation) -> Reading {
    if let old = previous, p.timestamp.timeIntervalSince(old.time) > 20 { return .gap }
    let radius = p.distance(from: center)
    guard (8...600).contains(radius), p.horizontalAccuracy > 0,
          p.horizontalAccuracy <= min(18, radius * 0.35) else { return .weak }
    let north = p.coordinate.latitude - center.coordinate.latitude
    let east = (p.coordinate.longitude - center.coordinate.longitude) * cos(center.coordinate.latitude * .pi / 180)
    let angle = atan2(north, east) * 180 / .pi
    if let old = previous {
      let dt = p.timestamp.timeIntervalSince(old.time)
      guard dt > 0 else { return .weak }
      let delta = (angle - old.angle + 540).truncatingRemainder(dividingBy: 360) - 180
      let jump = hypot(delta * .pi / 180 * radius, radius - old.radius)
      guard abs(delta) <= 70, jump <= 4 * dt + 2 * p.horizontalAccuracy + 4 else { return .gap }
      travel += delta
    }
    previous = (angle, radius, p.timestamp)
    if travel >= 360 - 1e-7 { travel -= 360; return .lap }
    return .tracked
  }
}

private final class Journey: NSObject, CLLocationManagerDelegate {
  private let location = CLLocationManager()
  private let store = UserDefaults.standard
  private let notifications = UNUserNotificationCenter.current()
  private let mosque = CLLocation(latitude: 24.4137, longitude: 39.5425)
  private let kaaba = CLLocation(latitude: 21.42249, longitude: 39.82621)
  private var mode = ""
  private var message = ""
  private var reminderLevel = 0
  private var fix: CLLocation?
  private var practiceCenter: CLLocation?
  private var circuit: Circuit?
  private var pending: (mode: String, reply: FlutterResult)?
  private var watch: Timer?
  private var lastReliable = Date()
  private var needsLine = false
  private var laps: Int {
    get { store.integer(forKey: "laps") }
    set { store.set(newValue, forKey: "laps") }
  }
  override init() {
    super.init()
    location.delegate = self
    if store.bool(forKey: "active") {
      message = "Session interrupted. Check your saved count."
      store.set(false, forKey: "active")
    }
  }
  func handle(_ call: FlutterMethodCall, reply: @escaping FlutterResult) {
    switch call.method {
    case "shareDayPlan":
      guard let text = call.arguments as? String, !text.isEmpty,
            let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
              .filter({ $0.activationState == .foregroundActive }).flatMap({ $0.windows })
              .first(where: { $0.isKeyWindow }),
            var presenter = window.rootViewController else {
        reply(error("Sharing unavailable.")); return
      }
      while let next = presenter.presentedViewController { presenter = next }
      let sheet = UIActivityViewController(activityItems: [text], applicationActivities: nil)
      if let popover = sheet.popoverPresentationController {
        popover.sourceView = presenter.view
        popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
        popover.permittedArrowDirections = []
      }
      sheet.completionWithItemsHandler = { _, _, _, _ in reply(nil) }
      presenter.present(sheet, animated: true)
    case "readPilgrimTool":
      guard let name = call.arguments as? String else { reply(error("Invalid tool.")); return }
      reply(store.string(forKey: "pilgrimTool." + name))
    case "savePilgrimTool":
      guard let entry = call.arguments as? [String: String], let name = entry["name"], let data = entry["data"] else { reply(error("Invalid tool.")); return }
      store.set(data, forKey: "pilgrimTool." + name); reply(nil)
    case "tripPlan":
      reply(store.string(forKey: "tripPlan"))
    case "saveTripPlan":
      guard let plan = call.arguments as? String else { reply(error("Invalid trip plan.")); return }
      store.set(plan, forKey: "tripPlan"); reply(nil)
    case "prayerHistory":
      reply(store.dictionary(forKey: "prayerDays") ?? [:])
    case "savePrayerDay":
      guard let entry = call.arguments as? [String: Any], let date = entry["date"] as? String,
            let mask = entry["mask"] as? Int, (0...31).contains(mask) else {
        reply(error("Invalid prayer entry.")); return
      }
      var days = store.dictionary(forKey: "prayerDays") ?? [:]
      if mask == 0 { days.removeValue(forKey: date) } else { days[date] = mask }
      store.set(days, forKey: "prayerDays")
      reply(nil)
    case "state":
      reply(["mode": mode, "status": message, "center": practiceCenter != nil,
             "anchored": circuit != nil, "laps": laps, "log": store.string(forKey: "log") ?? "",
             "stage": store.integer(forKey: "stage"), "lastMode": store.string(forKey: "lastMode") ?? ""] as [String: Any])
    case "stage":
      store.set(max(0,min(6,call.arguments as? Int ?? 0)), forKey: "stage"); reply(nil)
    case "adjust":
      let updated = max(0,min(7,laps + (call.arguments as? Int ?? 0)))
      if updated != laps { laps = updated; log("Manual count → \(laps)") }
      if laps == 7 && !mode.isEmpty && mode != "road" { stop("Seven circuits recorded.") }
      reply(nil)
    case "reset":
      if mode.isEmpty { laps = 0; store.removeObject(forKey: "log"); store.removeObject(forKey: "lastMode") }
      reply(nil)
    case "anchor": anchor(); reply(nil)
    case "stop": stop("Session stopped."); reply(nil)
    case "start":
      guard let kind = call.arguments as? String, ["practice","tawaf","road"].contains(kind),
            pending == nil, mode.isEmpty else { reply(error("Finish the current session first.")); return }
      pending = (kind, reply)
      if location.authorizationStatus == .notDetermined { location.requestWhenInUseAuthorization() }
      else { authorize() }
    default: reply(FlutterMethodNotImplemented)
    }
  }
  private func error(_ text: String) -> FlutterError { FlutterError(code:"tracking",message:text,details:nil) }
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if pending != nil && manager.authorizationStatus != .notDetermined { authorize() }
    if !mode.isEmpty && (!allowed || manager.accuracyAuthorization != .fullAccuracy) { stop("Precise location unavailable. Last count saved.") }
  }
  private var allowed: Bool { [.authorizedAlways,.authorizedWhenInUse].contains(location.authorizationStatus) }
  private func authorize() {
    guard let request = pending else { return }
    pending = nil
    guard allowed, location.accuracyAuthorization == .fullAccuracy else {
      request.reply(error("Enable precise location while using Umrah Companion in iPhone Settings.")); return
    }
    notifications.requestAuthorization(options:[.alert,.sound]) { granted, _ in
      DispatchQueue.main.async {
        if request.mode == "road" && !granted {
          request.reply(self.error("Enable notifications for Meeqat reminders in iPhone Settings.")); return
        }
        self.begin(request.mode); request.reply(nil)
      }
    }
  }
  private func begin(_ kind: String) {
    mode = kind; practiceCenter = nil; circuit = nil; fix = nil; reminderLevel = 0; needsLine = false
    lastReliable = Date(); store.set(true,forKey:"active")
    if kind != "road" {
      laps = 0; store.removeObject(forKey:"log"); store.set(kind,forKey:"lastMode"); log("Session started · \(kind)")
    } else { alert("Prepare for ihram before reaching Dhul Hulayfah.") }
    message = "Waiting for a precise GPS fix."
    location.desiredAccuracy = kCLLocationAccuracyBest
    location.distanceFilter = kCLDistanceFilterNone
    location.activityType = kind == "road" ? .automotiveNavigation : .fitness
    location.pausesLocationUpdatesAutomatically = false
    location.allowsBackgroundLocationUpdates = true
    location.showsBackgroundLocationIndicator = true
    location.startUpdatingLocation()
    watch = Timer.scheduledTimer(withTimeInterval:3,repeats:true) { [weak self] _ in self?.checkFreshness() }
  }
  private func checkFreshness() {
    guard Date().timeIntervalSince(lastReliable) > 20 else { return }
    if circuit != nil { loseLine() }
    else if mode == "road" { message = "No reliable location. Follow your group’s Meeqat guidance." }
  }
  private func stop(_ reason: String) {
    watch?.invalidate(); watch = nil; location.stopUpdatingLocation(); location.allowsBackgroundLocationUpdates = false
    mode = ""; circuit = nil; message = reason; store.set(false,forKey:"active")
  }
  private func anchor() {
    guard mode == "practice" || mode == "tawaf", circuit == nil else { return }
    guard let p = fix, abs(p.timestamp.timeIntervalSinceNow) < 6, p.horizontalAccuracy <= 12 else {
      message = "Wait for a fresh GPS fix within 12 m, then retry."; return
    }
    if mode == "practice" && practiceCenter == nil {
      practiceCenter = p; message = "Center saved. Walk at least 40 m to your start line."; return
    }
    var candidate = Circuit(center: practiceCenter ?? kaaba)
    guard candidate.update(p) == .tracked else { message = "Start line unclear. Use a wider loop or count manually."; return }
    needsLine = false; circuit = candidate; lastReliable = Date(); log("Start line marked")
    message = "Tracking. You can lock your iPhone."
  }
  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
    for p in locations where !mode.isEmpty && abs(p.timestamp.timeIntervalSinceNow) < 6 && p.horizontalAccuracy > 0 {
      fix = p
      if mode == "road" {
        guard p.horizontalAccuracy <= 200 else { continue }
        lastReliable = Date()
        let km = p.distance(from:mosque) / 1000
        let level = km <= 3 ? 2 : km <= 12 ? 1 : 0
        if level > reminderLevel { reminderLevel = level; alert(level == 2 ? "Near Dhul Hulayfah. Follow your guide’s ihram instructions." : "Approaching Dhul Hulayfah. Prepare for ihram.") }
        message = String(format:"%.1f km straight-line distance to the mosque.",km)
      } else if var c = circuit {
        let event = c.update(p); circuit = c
        switch event {
        case .gap: loseLine()
        case .weak: message = "Weak position. Waiting for reliable GPS."
        case .tracked: lastReliable = Date(); message = "Tracking your circuit · \(laps)/7"
        case .lap:
          lastReliable = Date(); laps = min(7,laps + 1); log("Detected lap \(laps)")
          AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
          message = "Lap \(laps) detected."
          if laps == 7 { stop("Seven detections. Review against your hand count.") }
        }
      } else if !needsLine && p.horizontalAccuracy <= 12 && practiceCenter == nil {
        message = "GPS ready. Mark your position when ready."
      }
    }
  }
  func locationManager(_ manager: CLLocationManager, didFailWithError err: Error) {
    if (err as NSError).code == CLError.denied.rawValue { stop("Location unavailable. Last count saved.") }
    else { checkFreshness() }
  }
  private func loseLine() {
    circuit = nil; needsLine = true; message = "Tracking paused. Check the count and mark the start line again."; log("Gap · re-mark start line")
  }
  private func log(_ line: String) {
    let formatter = DateFormatter(); formatter.dateFormat = "HH:mm:ss"
    let previous = store.string(forKey:"log") ?? ""
    store.set(previous + (previous.isEmpty ? "" : "\n") + formatter.string(from:Date()) + "  " + line,forKey:"log")
  }
  private func alert(_ body: String) {
    let content = UNMutableNotificationContent()
    content.title = "Meeqat reminder"; content.body = body; content.sound = .default
    notifications.add(UNNotificationRequest(identifier:UUID().uuidString,content:content,trigger:nil))
  }
}
