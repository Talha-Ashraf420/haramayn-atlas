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
  var wraps = true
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
    if wraps && travel >= 360 - 1e-7 { travel -= 360; return .lap }
    return .tracked
  }
}

// Require two consecutive fixes beyond the line by more than their angular uncertainty.
struct TawafCueGate {
  private var confirmations = 0

  mutating func reset() { confirmations = 0 }

  mutating func crossed(travel: Double, line: Double, radius: Double, accuracy: Double) -> Bool {
    let uncertainty = asin(min(1, accuracy / radius)) * 180 / .pi
    if accuracy > 8 || travel < line + uncertainty + 1 {
      reset()
      return false
    }
    confirmations += 1
    return confirmations >= 2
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
  private var guidedStarted = false
  private var duaShown = false
  private var yamaniLine: Double?
  private var gate = TawafCueGate()
  private var cuePause = true

  private var guided: Bool { mode == "guided" }
  private var pocketCues: Bool { guided || mode == "practice" }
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
             "anchored": circuit != nil, "guidedStarted": guidedStarted, "duaShown": duaShown,
             "cuePaused": cuePause, "yamaniCalibrated": yamaniLine != nil,
             "estimatedAngle": guided && !cuePause ? (circuit?.travel).map { $0 as Any } ?? NSNull() : NSNull(),
             "laps": laps, "log": store.string(forKey: "log") ?? "",
             "stage": store.integer(forKey: "stage"), "lastMode": store.string(forKey: "lastMode") ?? ""] as [String: Any])
    case "stage":
      store.set(max(0,min(6,call.arguments as? Int ?? 0)), forKey: "stage"); reply(nil)
    case "adjust":
      let previousCount = laps
      let updated = max(0,min(7,laps + (call.arguments as? Int ?? 0)))
      if updated != laps { laps = updated; log("Manual count → \(laps)") }
      if laps == 7 && !mode.isEmpty && mode != "road" { stop("Seven circuits recorded.") }
      else if guided && updated != previousCount {
        guidedStarted = false; duaShown = false; loseLine()
        message = "Count corrected. Confirm the Black Stone to resume guidance."
      }
      reply(nil)
    case "reset":
      if mode.isEmpty { laps = 0; store.removeObject(forKey: "log"); store.removeObject(forKey: "lastMode") }
      reply(nil)
    case "anchor": anchor(); reply(nil)
    case "confirmBlackStone": if guided { confirmBlackStone() }; reply(nil)
    case "confirmYamani": if guided && guidedStarted && !duaShown { confirmYamani() }; reply(nil)
    case "playTawafCue": playCue(lap: call.arguments as? String == "lap"); reply(nil)
    case "stop": stop("Session stopped."); reply(nil)
    case "start":
      guard let kind = call.arguments as? String, ["practice","tawaf","road","guided"].contains(kind),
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
    if !mode.isEmpty && (!allowed || manager.accuracyAuthorization != .fullAccuracy) {
      if guided { location.stopUpdatingLocation(); loseLine() }
      else { stop("Precise location unavailable. Last count saved.") }
    }
  }
  private var allowed: Bool { [.authorizedAlways,.authorizedWhenInUse].contains(location.authorizationStatus) }
  private func authorize() {
    guard let request = pending else { return }
    pending = nil
    guard allowed, location.accuracyAuthorization == .fullAccuracy else {
      if request.mode == "guided" {
        begin(request.mode, useLocation: false); request.reply(nil); return
      }
      request.reply(error("Enable precise location while using Haramayn Atlas in iPhone Settings.")); return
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
  private func begin(_ kind: String, useLocation: Bool = true) {
    mode = kind; practiceCenter = nil; circuit = nil; fix = nil; reminderLevel = 0; needsLine = false
    guidedStarted = false; duaShown = false; yamaniLine = kind == "practice" ? 270 : nil
    gate.reset(); cuePause = true
    lastReliable = Date(); store.set(true,forKey:"active")
    if kind != "road" {
      laps = 0; store.removeObject(forKey:"log"); store.set(kind,forKey:"lastMode"); log("Session started · \(kind)")
    } else { alert("Prepare for ihram before reaching Dhul Hulayfah.") }
    message = guided ? "Align with the Black Stone and confirm to begin." : "Waiting for a precise GPS fix."
    if !useLocation { return }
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
    mode = ""; circuit = nil; cuePause = true; message = reason; store.set(false,forKey:"active")
  }
  private func anchor() {
    guard mode == "practice" || mode == "tawaf", circuit == nil else { return }
    guard let p = fix, abs(p.timestamp.timeIntervalSinceNow) < 6, p.horizontalAccuracy <= (pocketCues ? 8 : 12) else {
      message = "Wait for a more precise GPS fix, then retry."; return
    }
    if mode == "practice" && practiceCenter == nil {
      practiceCenter = p; message = "Center saved. Walk at least 40 m to your start line."; return
    }
    var candidate = Circuit(center: practiceCenter ?? kaaba)
    candidate.wraps = !pocketCues
    guard candidate.update(p) == .tracked else { message = "Start line unclear. Use a wider loop or count manually."; return }
    needsLine = false; cuePause = false; circuit = candidate; lastReliable = Date(); log("Start line marked")
    message = "Tracking. You can lock your iPhone."
  }
  private func confirmBlackStone() {
    let completedLap = guidedStarted && duaShown
    guard !guidedStarted || completedLap || circuit == nil || cuePause else { return }
    guidedStarted = true; duaShown = false; gate.reset()
    circuit = nil; cuePause = true
    if let p = fix, abs(p.timestamp.timeIntervalSinceNow) < 5, p.horizontalAccuracy <= 8 {
      var candidate = Circuit(center: kaaba)
      candidate.wraps = false
      if candidate.update(p) == .tracked {
        circuit = candidate; cuePause = false; lastReliable = Date()
      }
    }
    if completedLap { recordGuidedLap(manual: true) }
    else { log("Black Stone confirmed") }
    if !mode.isEmpty {
      message = cuePause ? "Manual guidance. Confirm the Yemeni Corner when you reach it." :
        "Walk counterclockwise. Confirm the Yemeni Corner to calibrate its cue."
    }
  }

  private func confirmYamani() {
    if yamaniLine == nil, let c = circuit, let position = c.previous,
       let p = fix, abs(p.timestamp.timeIntervalSinceNow) < 4, p.horizontalAccuracy <= 8,
       !cuePause, (230...320).contains(c.travel), position.time == p.timestamp {
      yamaniLine = c.travel
      log("Yemeni Corner line calibrated")
    }
    showDua(manual: true)
  }

  private func showDua(manual: Bool) {
    duaShown = true; gate.reset()
    message = "Dua stretch · Yemeni Corner to the Black Stone"
    log(manual ? "Yemeni Corner confirmed" : "Estimated dua stretch")
    playCue(lap: false)
  }

  private func recordGuidedLap(manual: Bool) {
    laps = min(7, laps + 1); duaShown = false; gate.reset()
    log(manual ? "Confirmed lap \(laps)" : "Estimated lap \(laps)")
    playCue(lap: true)
    message = "Lap \(laps) recorded."
    if laps == 7 { stop("Seven circuits recorded. Compare with your independent count.") }
  }

  private func guidedFix(_ p: CLLocation, circuit c: inout Circuit) {
    cuePause = p.horizontalAccuracy > 8
    guard !cuePause, let radius = c.previous?.radius else {
      gate.reset(); message = "GPS weak. Use manual corner confirmation."; return
    }
    if duaShown {
      if c.travel > 400 { loseLine(); return }
      if gate.crossed(travel: c.travel, line: 360, radius: radius, accuracy: p.horizontalAccuracy) {
        c.travel -= 360
        recordGuidedLap(manual: false)
      } else { message = "Dua stretch · Yemeni Corner to the Black Stone" }
    } else if let line = yamaniLine, c.travel < 355,
              gate.crossed(travel: c.travel, line: line, radius: radius, accuracy: p.horizontalAccuracy) {
      showDua(manual: false)
    } else if c.travel >= 355 {
      loseLine()
    } else {
      message = yamaniLine == nil ? "Confirm the Yemeni Corner when you reach it." :
        "Estimated position · walking toward the Yemeni Corner"
    }
  }

  private func playCue(lap: Bool) {
    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    if lap {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
      }
    }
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
        if pocketCues && p.horizontalAccuracy > 8 {
          cuePause = true; gate.reset(); message = "GPS weak. Use manual corner confirmation."
          checkFreshness()
          continue
        }
        let event = c.update(p)
        if pocketCues {
          switch event {
          case .gap: loseLine()
          case .weak: cuePause = true; gate.reset(); message = "GPS weak. Use manual corner confirmation."
          case .tracked, .lap:
            lastReliable = Date()
            guidedFix(p, circuit: &c)
            if circuit != nil && !mode.isEmpty { circuit = c }
          }
          continue
        }
        circuit = c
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
      } else if !guided && !needsLine && p.horizontalAccuracy <= 12 && practiceCenter == nil {
        message = "GPS ready. Mark your position when ready."
      }
    }
  }
  func locationManager(_ manager: CLLocationManager, didFailWithError err: Error) {
    if (err as NSError).code == CLError.denied.rawValue {
      if guided { loseLine() } else { stop("Location unavailable. Last count saved.") }
    }
    else { checkFreshness() }
  }
  private func loseLine() {
    circuit = nil; needsLine = true; cuePause = true; gate.reset()
    message = guided ? "GPS paused. Use manual corner confirmation." : "Tracking paused. Check the count and mark the start line again."
    log("Gap · automatic cues paused")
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
