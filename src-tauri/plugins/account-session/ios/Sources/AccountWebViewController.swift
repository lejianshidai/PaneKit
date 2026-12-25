import Foundation
import Network
import Tauri
import UIKit
import QuartzCore
import WebKit

struct MobileAccountSessionSpec {
  let providerId: String
  let providerName: String
  let uuid: String
  let alias: String
  let autoAlias: Bool
  let entryUrl: String
  let allowedHosts: [String]
  let proxyUrl: String?
  let timezone: String?
  let timezoneInitScript: String?
  let switchSeq: UInt64
  let viewInstanceId: UInt64
  let isColdStart: Bool
  let desktopBridgeScript: String?
}

private final class WeakScriptMessageProxy: NSObject, WKScriptMessageHandler {
  weak var target: WKScriptMessageHandler?
  init(_ target: WKScriptMessageHandler) {
    self.target = target
  }
  func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
    target?.userContentController(userContentController, didReceive: message)
  }
}

final class LegacyCookieVault {
  static let shared = LegacyCookieVault()

  private struct StoredCookie: Codable {
    let name: String
    let value: String
    let domain: String
    let path: String
    let secure: Bool
    let httpOnly: Bool
    let sameSite: String?
    let expiresAt: Double?
  }

  private let lock = NSLock()
  private let baseDir: URL

  private init() {
    let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? FileManager.default.temporaryDirectory
    baseDir = appSupport.appendingPathComponent("maam_ios16_profiles", isDirectory: true)
    try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
  }

  private func fileUrl(for uuid: String) -> URL {
    let clean = uuid.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    return baseDir.appendingPathComponent("\(clean).json")
  }

  func listProfileUuids() -> [String] {
    lock.lock()
    defer { lock.unlock() }
    guard let entries = try? FileManager.default.contentsOfDirectory(
      at: baseDir,
      includingPropertiesForKeys: nil,
      options: [.skipsHiddenFiles]
    ) else {
      return []
    }
    return entries.compactMap { url -> String? in
      guard url.pathExtension.lowercased() == "json" else { return nil }
      let stem = url.deletingPathExtension().lastPathComponent.lowercased()
      return UUID(uuidString: stem) != nil ? stem : nil
    }
  }

  func hasProfile(uuid: String) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    return FileManager.default.fileExists(atPath: fileUrl(for: uuid).path)
  }

  func loadCookies(uuid: String) -> [HTTPCookie] {
    lock.lock()
    defer { lock.unlock() }
    return loadCookiesLocked(uuid: uuid)
  }

  private func loadCookiesLocked(uuid: String) -> [HTTPCookie] {
    guard let data = try? Data(contentsOf: fileUrl(for: uuid)),
          let items = try? JSONDecoder().decode([StoredCookie].self, from: data) else {
      return []
    }
    let now = Date().timeIntervalSince1970
    var result: [HTTPCookie] = []
    for item in items {
      if let exp = item.expiresAt, exp <= now {
        continue
      }
      var props: [HTTPCookiePropertyKey: Any] = [
        .name: item.name,
        .value: item.value,
        .domain: item.domain,
        .path: item.path.isEmpty ? "/" : item.path,
      ]
      if let exp = item.expiresAt {
        props[.expires] = Date(timeIntervalSince1970: exp)
      }
      if item.secure {
        props[.secure] = "TRUE"
      }
      if item.httpOnly {
        props[HTTPCookiePropertyKey("HttpOnly")] = "TRUE"
      }
      if let ss = item.sameSite?.lowercased() {
        if ss == "lax" {
          props[.sameSitePolicy] = HTTPCookieStringPolicy.sameSiteLax
        } else if ss == "strict" {
          props[.sameSitePolicy] = HTTPCookieStringPolicy.sameSiteStrict
        }
      }
      if let cookie = HTTPCookie(properties: props) {
        result.append(cookie)
      }
    }
    return result
  }

  func saveCookies(uuid: String, cookies: [HTTPCookie]) {
    guard !cookies.isEmpty else {
      return
    }
    lock.lock()
    defer { lock.unlock() }
    var merged = loadCookiesLocked(uuid: uuid).filter { old in
      let oldDom = old.domain.lowercased()
      return !cookies.contains { inc in
        inc.name == old.name
          && inc.domain.lowercased() == oldDom
          && inc.path == old.path
      }
    }
    merged.append(contentsOf: cookies)
    try? saveCookiesLocked(uuid: uuid, cookies: merged)
  }

  private func saveCookiesLocked(uuid: String, cookies: [HTTPCookie]) throws {
    let now = Date().timeIntervalSince1970
    let items: [StoredCookie] = cookies.compactMap { cookie in
      if let exp = cookie.expiresDate, exp.timeIntervalSince1970 <= now {
        return nil
      }
      var sameSite: String? = nil
      if let ss = cookie.sameSitePolicy?.rawValue.lowercased(), ss == "lax" || ss == "strict" || ss == "none" {
        sameSite = ss
      }
      return StoredCookie(
        name: cookie.name,
        value: cookie.value,
        domain: cookie.domain.lowercased(),
        path: cookie.path.isEmpty ? "/" : cookie.path,
        secure: cookie.isSecure,
        httpOnly: cookie.isHTTPOnly,
        sameSite: sameSite,
        expiresAt: cookie.expiresDate?.timeIntervalSince1970
      )
    }
    try FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
    let data = try JSONEncoder().encode(items)
    try data.write(to: fileUrl(for: uuid), options: .atomic)
  }

  func mergeAndSaveCookies(
    uuid: String,
    incoming: [HTTPCookie],
    replaceConflicts: [(String, String, String)],
    clearHosts: [String] = []
  ) throws {
    lock.lock()
    defer { lock.unlock() }
    var merged = loadCookiesLocked(uuid: uuid).filter { old in
      let oldName = old.name
      let oldDom = old.domain.lowercased()
      let cleanDom = oldDom.trimmingCharacters(in: CharacterSet(charactersIn: " ."))
      if !clearHosts.isEmpty && clearHosts.contains(where: {
        let ch = $0.trimmingCharacters(in: CharacterSet(charactersIn: " .")).lowercased()
        return !ch.isEmpty && (cleanDom == ch || cleanDom.hasSuffix("." + ch))
      }) {
        return false
      }
      if replaceConflicts.contains(where: { $0.0 == oldName && $0.1 == oldDom && $0.2 == old.path }) {
        return false
      }
      return !incoming.contains(where: {
        $0.name == oldName && $0.domain.lowercased() == oldDom && $0.path == old.path
      })
    }
    merged.append(contentsOf: incoming)
    try saveCookiesLocked(uuid: uuid, cookies: merged)
  }

  func deleteProfile(uuid: String) {
    lock.lock()
    defer { lock.unlock() }
    try? FileManager.default.removeItem(at: fileUrl(for: uuid))
  }
}

final class AccountSessionCoordinator {
  static let shared = AccountSessionCoordinator()

  private let lock = NSLock()
  private var eventChannel: Channel?
  private var latestSwitchSeq: UInt64 = 0
  private var activeSpec: MobileAccountSessionSpec?
  private weak var controllerRef: AccountWebViewController?
  private weak var managerWebView: WKWebView?

  private init() {}

  // The manager is the app-owned WKWebView, not the remote account page.
  // Only use this on the main queue after the native account window dismisses.
  func attachManagerWebView(_ webView: WKWebView) {
    managerWebView = webView
  }

  func showManagerHome(settings: Bool = false) {
    DispatchQueue.main.async { [weak self] in
      self?.managerWebView?.evaluateJavaScript("window.__maamReturnFromIosWindow && window.__maamReturnFromIosWindow(\(settings));", completionHandler: nil)
    }
  }

  func showAccountSwitcher() {
    DispatchQueue.main.async { [weak self] in
      self?.managerWebView?.evaluateJavaScript("window.__maamOpenIosWindowSwitcher && window.__maamOpenIosWindowSwitcher();", completionHandler: nil)
    }
  }

  func setEventChannel(_ channel: Channel) {
    lock.lock()
    eventChannel = channel
    lock.unlock()
  }

  @MainActor func applyUiAppearance() {
    lock.lock()
    let vc = controllerRef
    lock.unlock()
    vc?.applyUiAppearance()
  }

  func attachController(_ vc: AccountWebViewController) {
    lock.lock()
    controllerRef = vc
    lock.unlock()
  }

  func detachController(_ vc: AccountWebViewController) {
    lock.lock()
    if controllerRef === vc {
      controllerRef = nil
    }
    lock.unlock()
  }

  func beginSession(_ spec: MobileAccountSessionSpec) -> AccountWebViewController? {
    lock.lock()
    defer { lock.unlock() }
    if spec.switchSeq < latestSwitchSeq {
      return nil
    }
    latestSwitchSeq = spec.switchSeq
    activeSpec = spec
    return controllerRef
  }

  func isCurrent(_ switchSeq: UInt64, _ viewInstanceId: UInt64) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    guard let cur = activeSpec else { return false }
    return latestSwitchSeq == switchSeq
      && cur.switchSeq == switchSeq
      && cur.viewInstanceId == viewInstanceId
  }

  func isUuidActive(_ uuid: String) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    return activeSpec?.uuid.lowercased() == uuid.lowercased()
  }

  func activeWebViewIfMatching(uuid: String) -> WKWebView? {
    lock.lock()
    let matched = activeSpec?.uuid.lowercased() == uuid.lowercased()
    let vc = matched ? controllerRef : nil
    lock.unlock()
    return vc?.currentMainWebView
  }

  func activeWebViewForSwitchSeq(_ switchSeq: UInt64) -> WKWebView? {
    lock.lock()
    let matched = latestSwitchSeq == switchSeq && activeSpec?.switchSeq == switchSeq
    let vc = matched ? controllerRef : nil
    lock.unlock()
    return vc?.currentMainWebView
  }

  func markCommittedAndReveal(_ switchSeq: UInt64, title: String) {
    lock.lock()
    let cur = activeSpec
    let vc = controllerRef
    let valid = cur != nil && latestSwitchSeq == switchSeq && cur?.switchSeq == switchSeq
    lock.unlock()
    guard valid, let spec = cur else { return }
    vc?.revealCommittedSession(switchSeq: spec.switchSeq, viewInstanceId: spec.viewInstanceId, title: title)
  }

  func invalidateAndClose(_ nextSeq: UInt64) -> AccountWebViewController? {
    lock.lock()
    defer { lock.unlock() }
    if nextSeq < latestSwitchSeq {
      return nil
    }
    latestSwitchSeq = nextSeq
    activeSpec = nil
    return controllerRef
  }

  func hostMatchesAllowed(_ url: URL?, allowedHosts: [String]) -> Bool {
    guard let url = url,
          let scheme = url.scheme?.lowercased(),
          scheme == "https",
          let host = url.host?.lowercased(),
          !host.isEmpty else {
      return false
    }
    if allowedHosts.contains("*") {
      return true
    }
    return allowedHosts.contains { allowed in
      let clean = allowed.lowercased()
      return host == clean || host.hasSuffix(".\(clean)")
    }
  }

  func isGoogleOAuthHost(_ url: URL?) -> Bool {
    guard let host = url?.host?.lowercased() else { return false }
    return host == "accounts.google.com" || host.hasSuffix(".accounts.google.com")
  }

  func isGoogleAuthSupportHost(_ url: URL?) -> Bool {
    guard let host = url?.host?.lowercased() else { return false }
    let hosts = [
      "accounts.google.com",
      "accounts.youtube.com",
      "myaccount.google.com",
      "consent.google.com",
      "oauth2.googleapis.com",
      "gds.google.com",
      "apis.google.com",
      "ssl.gstatic.com",
      "www.gstatic.com",
    ]
    return hosts.contains { target in
      host == target || host.hasSuffix(".\(target)")
    }
  }

  private func sendEvent(switchSeq: UInt64, viewInstanceId: UInt64, _ payload: JsonObject) {
    lock.lock()
    let valid = activeSpec != nil
      && latestSwitchSeq == switchSeq
      && activeSpec?.switchSeq == switchSeq
      && activeSpec?.viewInstanceId == viewInstanceId
    let ch = valid ? eventChannel : nil
    lock.unlock()
    ch?.send(.dictionary(payload))
  }

  func emitPageCommitVisible(spec: MobileAccountSessionSpec, url: String) {
    sendEvent(switchSeq: spec.switchSeq, viewInstanceId: spec.viewInstanceId, [
      "kind": "pageCommitVisible",
      "providerId": spec.providerId,
      "uuid": spec.uuid,
      "switchSeq": spec.switchSeq,
      "viewInstanceId": spec.viewInstanceId,
      "url": url,
    ])
  }

  func emitIdentityDetected(
    spec: MobileAccountSessionSpec,
    identity: String,
    avatarUrl: String?,
    quotaText: String?,
    quotaPercent: Int?,
    quotaDetailJson: String?
  ) {
    var payload: JsonObject = [
      "kind": "identityDetected",
      "providerId": spec.providerId,
      "uuid": spec.uuid,
      "switchSeq": spec.switchSeq,
      "viewInstanceId": spec.viewInstanceId,
      "identity": identity,
    ]
    if let avatarUrl = avatarUrl, !avatarUrl.isEmpty { payload["avatarUrl"] = avatarUrl }
    if let quotaText = quotaText, !quotaText.isEmpty { payload["quotaText"] = quotaText }
    if let quotaPercent = quotaPercent { payload["quotaPercent"] = quotaPercent }
    if let quotaDetailJson = quotaDetailJson, !quotaDetailJson.isEmpty {
      payload["quotaDetailJson"] = quotaDetailJson
    }
    sendEvent(switchSeq: spec.switchSeq, viewInstanceId: spec.viewInstanceId, payload)
  }

  func emitSessionLoggedOut(spec: MobileAccountSessionSpec) {
    sendEvent(switchSeq: spec.switchSeq, viewInstanceId: spec.viewInstanceId, [
      "kind": "sessionLoggedOut",
      "providerId": spec.providerId,
      "uuid": spec.uuid,
      "switchSeq": spec.switchSeq,
      "viewInstanceId": spec.viewInstanceId,
    ])
  }

  func emitSessionFailed(spec: MobileAccountSessionSpec, reason: String) {
    sendEvent(switchSeq: spec.switchSeq, viewInstanceId: spec.viewInstanceId, [
      "kind": "sessionFailed",
      "switchSeq": spec.switchSeq,
      "viewInstanceId": spec.viewInstanceId,
      "reason": reason,
    ])
  }

  func emitAppForegrounded() {
    lock.lock()
    let ch = eventChannel
    lock.unlock()
    ch?.send(.dictionary([
      "kind": "appForegrounded",
    ]))
  }

  func emitExternalAuthUnavailable(spec: MobileAccountSessionSpec, reason: String, url: String? = nil) {
    var payload: JsonObject = [
      "kind": "externalAuthUnavailable",
      "switchSeq": spec.switchSeq,
      "viewInstanceId": spec.viewInstanceId,
      "reason": reason,
    ]
    if let url = url, !url.isEmpty {
      payload["url"] = url
    }
    sendEvent(switchSeq: spec.switchSeq, viewInstanceId: spec.viewInstanceId, payload)
  }

  func emitActivityClosed(spec: MobileAccountSessionSpec) {
    lock.lock()
    if latestSwitchSeq == spec.switchSeq && activeSpec?.viewInstanceId == spec.viewInstanceId {
      activeSpec = nil
    }
    let ch = eventChannel
    lock.unlock()
    ch?.send(.dictionary([
      "kind": "activityClosed",
      "switchSeq": spec.switchSeq,
      "viewInstanceId": spec.viewInstanceId,
    ]))
  }

  func emitDesktopActionRequested(
    spec: MobileAccountSessionSpec,
    requestId: String,
    rawJson: String,
    approvedByUser: Bool
  ) {
    sendEvent(switchSeq: spec.switchSeq, viewInstanceId: spec.viewInstanceId, [
      "kind": "desktopActionRequested",
      "switchSeq": spec.switchSeq,
      "viewInstanceId": spec.viewInstanceId,
      "requestId": requestId,
      "rawJson": rawJson,
      "approvedByUser": approvedByUser,
    ])
  }
}

// Two overlapping window panes, echoing PaneKit's identity without
// recoloring the approved icon. Real UIKit glass on supported systems.
@MainActor
private final class PaneLoadingGlyph: UIView {
  private let backPane = UIVisualEffectView(effect: nil)
  private let frontPane = UIVisualEffectView(effect: nil)

  override init(frame: CGRect) {
    super.init(frame: frame)
    isAccessibilityElement = false
    for pane in [backPane, frontPane] {
      if #available(iOS 26.0, *) {
        pane.effect = UIGlassEffect(style: .regular)
      } else {
        pane.effect = UIBlurEffect(style: .systemThinMaterial)
      }
      pane.layer.cornerRadius = 13
      pane.layer.cornerCurve = .continuous
      pane.clipsToBounds = true
      pane.layer.borderWidth = 1 / max(UIScreen.main.scale, 1)
      pane.contentView.backgroundColor = UIColor.label.withAlphaComponent(pane === frontPane ? 0.035 : 0.065)
      addSubview(pane)
      let line = UIView()
      line.backgroundColor = .quaternaryLabel
      line.layer.cornerRadius = 1
      line.frame = CGRect(x: 11, y: 10, width: 19, height: 2)
      pane.contentView.addSubview(line)
    }
  }
  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
  override var intrinsicContentSize: CGSize { CGSize(width: 88, height: 72) }
  override func layoutSubviews() {
    super.layoutSubviews()
    // Position by bounds/center so a running transform is never reset.
    let size = CGSize(width: 56, height: 43)
    backPane.bounds = CGRect(origin: .zero, size: size)
    frontPane.bounds = CGRect(origin: .zero, size: size)
    backPane.center = CGPoint(x: bounds.midX - 9, y: bounds.midY - 8)
    frontPane.center = CGPoint(x: bounds.midX + 9, y: bounds.midY + 8)
    let rim = UIColor.separator.resolvedColor(with: traitCollection).cgColor
    backPane.layer.borderColor = rim
    frontPane.layer.borderColor = rim
  }

  func startMotion(since origin: CFTimeInterval) {
    guard !UIAccessibility.isReduceMotionEnabled else { return }
    // Continue at the same phase when the bridge hands off to the web view.
    let phase = max(0, CACurrentMediaTime() - origin)
    let duration: CFTimeInterval = 0.52
    func pose(_ x: CGFloat, _ y: CGFloat, _ scale: CGFloat, _ turn: CGFloat) -> NSValue {
      var t = CATransform3DIdentity
      t.m34 = -1.0 / 430.0
      t = CATransform3DTranslate(t,x,y,0)
      t = CATransform3DRotate(t,turn,0,1,0)
      return NSValue(caTransform3D: CATransform3DScale(t,scale,scale,1))
    }
    let rest = pose(0,0,1,0)
    if phase < duration {
      for pane in [backPane, frontPane] {
        let move = CAKeyframeAnimation(keyPath:"transform")
        if pane === backPane {
          move.values = [pose(9,8,1.10,0),pose(-14,-4,0.85,-0.34),pose(-2,0,0.97,-0.04),rest]
        } else {
          move.values = [pose(42,1,0.76,0.62),pose(12,-3,0.98,0.2),pose(-2,0,1.028,-0.04),rest]
        }
        move.keyTimes = [0,0.36,0.76,1]
        move.timingFunctions = Array(repeating:CAMediaTimingFunction(name:.easeOut),count:3)
        move.duration = duration
        move.timeOffset = phase
        pane.layer.add(move,forKey:"paneShift")
      }
    }
    let sheen = CAGradientLayer()
    sheen.frame = CGRect(x:-46,y:0,width:42,height:43)
    sheen.colors = [UIColor.clear.cgColor, UIColor.label.resolvedColor(with: traitCollection).withAlphaComponent(0.085).cgColor, UIColor.clear.cgColor]
    sheen.startPoint = CGPoint(x:0,y:0.4)
    sheen.endPoint = CGPoint(x:1,y:0.6)
    sheen.name = "pk-sheen"
    frontPane.contentView.layer.sublayers?.filter { $0.name == "pk-sheen" }.forEach { $0.removeFromSuperlayer() }
    frontPane.contentView.layer.addSublayer(sheen)
    let glide = CAKeyframeAnimation(keyPath:"transform.translation.x")
    glide.values = [0,108,108]
    glide.keyTimes = [0,0.55,1]
    glide.duration = 1.65
    glide.repeatCount = .infinity
    glide.timeOffset = phase.truncatingRemainder(dividingBy:1.65)
    sheen.add(glide,forKey:"glide")
  }

  func stopMotion() {
    backPane.layer.removeAnimation(forKey:"paneShift")
    frontPane.layer.removeAnimation(forKey:"paneShift")
    frontPane.contentView.layer.sublayers?.filter { $0.name == "pk-sheen" }.forEach { $0.removeFromSuperlayer() }
  }
}

// Opaque semantic background, not a snapshot of another account.
// Brief switches never wait for a full animation cycle.
@MainActor
final class PaneWindowLoadingCover: UIView {
  private let indicator = PaneLoadingGlyph(frame: .zero)
  private let caption = UILabel()
  private let retry = UIButton(type: .system)
  private var retryAction: (() -> Void)?
  private var motionOrigin = CACurrentMediaTime()
  private static weak var bridge: PaneWindowLoadingCover?
  private static var bridgeID = UUID()
  private static var observedSwitch = false

  static func refreshAppearance() {
    bridge?.overrideUserInterfaceStyle = AccountSessionAppearance.style
  }

  init() {
    super.init(frame: .zero)
    overrideUserInterfaceStyle = AccountSessionAppearance.style
    backgroundColor = .secondarySystemBackground
    accessibilityViewIsModal = true
    caption.text = AccountSessionLanguage.text("正在打开窗口", "Opening window", "ウィンドウを開いています", "창을 여는 중")
    caption.textColor = .secondaryLabel
    caption.font = .preferredFont(forTextStyle: .subheadline)
    caption.adjustsFontForContentSizeCategory = true
    caption.textAlignment = .center
    caption.numberOfLines = 0
    retry.setTitle(AccountSessionLanguage.text("重试", "Retry", "再試行", "다시 시도"), for: .normal)
    retry.isHidden = true
    retry.addAction(UIAction { [weak self] _ in self?.retryAction?() }, for: .touchUpInside)
    let stack = UIStackView(arrangedSubviews: [indicator, caption, retry])
    stack.axis = .vertical
    stack.alignment = .center
    stack.spacing = 12
    stack.translatesAutoresizingMaskIntoConstraints = false
    addSubview(stack)
    NSLayoutConstraint.activate([
      stack.centerXAnchor.constraint(equalTo: centerXAnchor),
      stack.centerYAnchor.constraint(equalTo: safeAreaLayoutGuide.centerYAnchor),
      stack.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -48),
      retry.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
    ])
    // The static glyph is present immediately so there is no blank frame.
    caption.alpha = 1
  }
  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window == nil { indicator.stopMotion(); return }
    guard retry.isHidden else { return }
    motionOrigin = Self.bridge?.motionOrigin ?? CACurrentMediaTime()
    indicator.startMotion(since: motionOrigin)
  }

  func showRetry(_ action: @escaping () -> Void) {
    indicator.stopMotion()
    caption.alpha = 1
    caption.text = AccountSessionLanguage.text("窗口暂未加载，轻点重试", "The window is taking longer. Tap to retry.", "読み込みに時間がかかっています。タップして再試行。", "로드에 시간이 걸립니다. 탭하여 다시 시도하세요.")
    retryAction = action
    retry.isHidden = false
  }

  func fadeAway() {
    let remove = { self.indicator.stopMotion(); self.removeFromSuperview() }
    if UIAccessibility.isReduceMotionEnabled { remove(); return }
    UIView.animate(withDuration: 0.18, delay: 0, options: [.beginFromCurrentState, .curveEaseOut], animations: {
      self.indicator.transform = CGAffineTransform(scaleX:1.16,y:1.16)
      self.alpha = 0
    }, completion: { _ in remove() })
  }

  // Covers the brief dismissal -> manager -> next presentation gap.
  // Only the actual source window is used; no private account screenshot.
  static func beginBridge(in window: UIWindow?, style: UIUserInterfaceStyle) {
    guard let window = window else { return }
    finishBridge(animated: false)
    let id = UUID()
    bridgeID = id
    observedSwitch = false
    let cover = PaneWindowLoadingCover()
    cover.overrideUserInterfaceStyle = AccountSessionAppearance.style == .unspecified ? style : AccountSessionAppearance.style
    cover.frame = window.bounds
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    window.addSubview(cover)
    bridge = cover
    DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
      guard bridgeID == id else { return }
      finishBridge()
    }
  }

  static func managerUpdated(switching: Bool) {
    guard let cover = bridge else { return }
    if switching {
      observedSwitch = true
      cover.superview?.bringSubviewToFront(cover)
    } else if observedSwitch {
      let id = bridgeID
      // Inline accounts or failed opens never present a native web view.
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
        guard bridgeID == id else { return }
        finishBridge()
      }
    }
  }

  static func finishBridge(animated: Bool = true) {
    bridgeID = UUID()
    observedSwitch = false
    let cover = bridge
    bridge = nil
    if animated { cover?.fadeAway() } else { cover?.removeFromSuperview() }
  }
}

final class AccountWebViewController: UIViewController, UIGestureRecognizerDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
  func isDisplaying(provider:String, uuid:String) -> Bool {
    currentSpec.providerId == provider && currentSpec.uuid == uuid.lowercased()
      && mainWebView != nil && committedSent
      && AccountSessionCoordinator.shared.isCurrent(currentSpec.switchSeq,currentSpec.viewInstanceId)
  }
  private var currentSpec: MobileAccountSessionSpec
  private var committedSent = false
  private var consecutiveLoggedOutCount = 0
  private var capturedTypedIdentity: String = ""
  private var probeTimer: Timer?
  private var staleResetDone = false
  private var hasConfirmedAuth = false
  private var lastProcessTerminateReloadAt: TimeInterval = 0

  private weak var windowDock: DiehaoTabBar?
  private weak var actionsColumn: UIStackView?
  private let firstContentTouch = UITapGestureRecognizer()
  private let floatingBall = UIButton(type: .system)
  private var ballCenter: CGPoint?
  private var ballStart: CGPoint = .zero
  private var ballOnRight = true
  private var ballY: CGFloat = 0.72
  private let backButton = UIButton(type: .system)
  private let titleLabel = UILabel()
  private let reloadButton = UIButton(type: .system)
  private let spinner = UIActivityIndicatorView(style: .medium)
  private let contentContainer = UIView()
  private var windowLoadingCover: PaneWindowLoadingCover?
  private var windowLoadingID = UUID()
  private var windowLoadingSince = Date()
  private var loadingCommitted = false
  private var readinessChecks = 0
  private var loadingProbeScheduled = false

  private func beginWindowLoading() {
    windowLoadingCover?.removeFromSuperview()
    windowLoadingID = UUID()
    windowLoadingSince = Date()
    loadingCommitted = false
    readinessChecks = 0
    loadingProbeScheduled = false
    let cover = PaneWindowLoadingCover()
    cover.frame = contentContainer.bounds
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    contentContainer.addSubview(cover)
    windowLoadingCover = cover
    let id = windowLoadingID
    DispatchQueue.main.asyncAfter(deadline: .now() + 18) { [weak self] in
      guard let self = self, self.windowLoadingID == id, let cover = self.windowLoadingCover else { return }
      cover.showRetry { [weak self] in self?.retryWindowLoading() }
    }
  }

  private func retryWindowLoading() {
    guard let wv = mainWebView else { return }
    beginWindowLoading()
    if wv.url != nil { wv.reload() }
    else if let url = URL(string: currentSpec.entryUrl) { wv.load(URLRequest(url: url)) }
  }

  private func finishWindowLoading() {
    windowLoadingID = UUID()
    loadingProbeScheduled = false
    let cover = windowLoadingCover
    windowLoadingCover = nil
    cover?.fadeAway()
  }

  private func scheduleWindowReadinessCheck(_ webView: WKWebView) {
    guard windowLoadingCover != nil, loadingCommitted, !loadingProbeScheduled,
          mainWebView === webView else { return }
    loadingProbeScheduled = true
    let id = windowLoadingID
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self, weak webView] in
      guard let self = self, let webView = webView, self.windowLoadingID == id,
            self.mainWebView === webView,
            AccountSessionCoordinator.shared.isCurrent(self.currentSpec.switchSeq, self.currentSpec.viewInstanceId) else { return }
      // Only a boolean about layout readiness is returned. No account content
      // or screenshot is retained or transported to the manager.
      let script = #"""
      (() => {
        if (!document.body || document.readyState === 'loading') return false;
        const visible = e => {
          const r = e.getBoundingClientRect(), s = getComputedStyle(e);
          return r.width > 4 && r.height > 4 && r.bottom > 0 && r.right > 0 &&
                 r.top < innerHeight && r.left < innerWidth &&
                 s.visibility !== 'hidden' && s.display !== 'none' && s.opacity !== '0';
        };
        return !!document.body.innerText.trim() ||
          Array.from(document.querySelectorAll('img,canvas,svg,video,input,textarea,button,iframe')).some(visible);
      })()
      """#
      webView.evaluateJavaScript(script) { [weak self, weak webView] result, _ in
        guard let self = self, let webView = webView, self.windowLoadingID == id,
              self.mainWebView === webView,
              AccountSessionCoordinator.shared.isCurrent(self.currentSpec.switchSeq, self.currentSpec.viewInstanceId) else { return }
        self.loadingProbeScheduled = false
        self.readinessChecks = self.loadingCommitted && (result as? Bool) == true ? self.readinessChecks + 1 : 0
        if self.readinessChecks >= 2 {
          self.finishWindowLoading()
        } else if Date().timeIntervalSince(self.windowLoadingSince) < 18 {
          self.scheduleWindowReadinessCheck(webView)
        }
      }
    }
  }

  private let popupContainer = UIView()
  private let popupHeader = UIView()
  private let popupDomainLabel = UILabel()
  private let popupCloseButton = UIButton(type: .system)
  private let popupWebSlot = UIView()

  private var mainWebView: WKWebView?
  private var popupWebView: WKWebView?
  private var popupCommitted = false
  private var pendingDismiss = false
  private var activeDownloads: [ObjectIdentifier: (download: AnyObject, file: URL?, hintName: String?, mimeType: String?)] = [:]
  private var jsDownloadSessions: [String: (fileUrl: URL, handle: FileHandle, filename: String, mimeType: String, totalBytes: Int64)] = [:]
  private let jsDownloadLock = NSLock()

  private static let maxJsDownloadBytes: Int64 = 256 * 1024 * 1024

  private static var localizedMuseRemoteTouchScript: String {
    "window.__pkAppLanguage = '\(AccountSessionLanguage.language)';\n" + museRemoteTouchScript
  }

  // Scoped input adapter for Muse's streamed browser, including remote subframes.
  private static let museRemoteTouchScript = #"""
(() => {
  "use strict";
  if (window.__pkMuseTouchInstalled) return;
  window.__pkMuseTouchInstalled = true;
  const host = location.hostname.toLowerCase();
  const remoteHost = /(?:^|\.)(?:metaaivm\.com|ecto1usercontent\.com|metaaiusercontent\.com|browserbase\.com|novnc\.com|livekit\.cloud|e2b\.(?:dev|app)|daytona\.io|meta-agents-apps\.workers\.dev|d2wd4rtwmj1kpu\.cloudfront\.net)$/.test(host);
  const primaryHost = /(?:^|\.)(?:muse\.ai|museai\.com|hatch\.ai|meta\.ai)$/.test(host);
  const remoteFrame = window.parent !== window && /\b(?:muse\.ai|museai\.com|hatch\.ai|meta\.ai)(?:[/:]|$)/i.test(document.referrer || "");
  // Don't alter unrelated websites, auth popups or standard web controls.
  if (!primaryHost && !remoteHost && !remoteFrame) return;
  const marker = '[id*="novnc" i],[class*="novnc" i],[data-testid*="remote-browser" i],[data-testid*="remote-desktop" i],[data-testid*="browser-screen" i],[data-testid*="browser-view" i],[data-testid*="screencast" i],[aria-label*="remote screen" i],[aria-label*="remote desktop" i],[aria-label*="browser preview" i]';
  const screenSelector = 'canvas,video,img,[role="application"],iframe,[style*="background-image"]' + "," + marker;
  const visible = el => {
    const rect = el.getBoundingClientRect();
    return rect.width >= 160 && rect.height >= 140 && rect.bottom > 0 && rect.right > 0 &&
      rect.top < innerHeight && rect.left < innerWidth;
  };
  const text = el => (el?.textContent || "").trim().replace(/\s+/g, " ");
  const userControls = el => /^(停止|stop|중지)$/i.test(text(el)) || /^(完成|done|finish|完了|終了|완료)$/i.test(text(el));
  let currentToolbar = null;
  let remoteMode = false;
  let previewMode = false;
  let screens = new Set();
  const style = document.createElement("style");
  style.textContent = `
    [data-pk-remote-active], [data-pk-remote-active] *, [data-pk-remote-touch], [data-pk-remote-touch] * { cursor: none !important; }
    [data-pk-remote-keyboard] [hidden] { display: none !important; }
    [data-pk-remote-cursor] { visibility: hidden !important; pointer-events: none !important; }
    [data-pk-remote-fit] { margin-top: var(--pk-fit-margin) !important; clip-path: inset(var(--pk-fit-top) 0 0 0) !important; }
    [data-pk-remote-gap] { height: 0 !important; min-height: 0 !important; max-height: 0 !important; padding: 0 !important; margin: 0 !important; overflow: hidden !important; }
    [data-pk-remote-touch] { touch-action: none !important; -webkit-user-select: none !important; user-select: none !important; -webkit-touch-callout: none !important; }
    [data-pk-remote-toolbar] { padding-block: 6px !important; margin-block: 0 !important; row-gap: 4px !important; min-height: 0 !important; }
    [data-pk-remote-row] { padding-block: 3px !important; margin-block: 0 !important; row-gap: 3px !important; min-height: 0 !important; }
    [data-pk-remote-header-fit] { display: flex !important; flex-flow: row nowrap !important; align-items: center !important; gap: 6px !important; height: auto !important; min-height: 0 !important; padding-block: 6px !important; margin-block: 0 !important; }
    [data-pk-remote-header-fit][data-pk-remote-header-main] { padding-block: 0 !important; }
    [data-pk-remote-header-main] { flex: 1 1 0 !important; min-width: 0 !important; }
    [data-pk-remote-header-label] { flex: 1 1 0 !important; min-width: 0 !important; overflow-wrap: anywhere !important; }
    [data-pk-remote-header-actions] { display: flex !important; flex-flow: row nowrap !important; align-items: center !important; flex: 0 0 auto !important; gap: 4px !important; width: auto !important; min-width: 0 !important; }
    [data-pk-remote-header-action] { flex: 0 0 auto !important; width: auto !important; min-width: 44px !important; min-height: 44px !important; padding-inline: 7px !important; white-space: nowrap !important; font-size: 13px !important; }
    [data-pk-remote-header-close] { flex: 0 0 44px !important; width: 44px !important; min-width: 44px !important; height: 44px !important; min-height: 44px !important; margin: 0 !important; padding: 0 !important; display: flex !important; align-items: center !important; justify-content: center !important; }
    [data-pk-remote-tabs] { padding-block: 2px !important; margin-block: 0 !important; min-height: 44px !important; }
  `;
  function attachStyle() {
    if (!style.isConnected && document.documentElement) document.documentElement.appendChild(style);
  }
  function findToolbar() {
    if (!primaryHost) return null;
    // Match the actual takeover heading, then locate its smallest container
    // with both independent Stop and Done controls. Never hide either action.
    const candidates = document.querySelectorAll('h1,h2,h3,[role="heading"],span,p,div');
    for (const heading of candidates) {
      if (heading.childElementCount > 0 || !/^(全由你掌控|由你掌控|你已接管|あなたが操作中|操作を引き継ぎました|직접 제어 중|사용자가 제어 중|you(?:'|’)?re in control|you are in control|you(?:'|’)?re in charge)$/i.test(text(heading))) continue;
      let box = heading.parentElement;
      for (let depth=0; box && depth<6; depth++, box=box.parentElement) {
        const controls = [...box.querySelectorAll('button,[role="button"]')].filter(userControls);
        if (controls.some(el=>/^(完成|done|finish|完了|終了|완료)$/i.test(text(el)))) {
          const r = box.getBoundingClientRect();
          if (r.height > 0 && r.top < innerHeight*.5 && r.height < innerHeight*.48) return box;
          break;
        }
      }
    }
    return null;
  }
  // A completed browser session shows a still preview and a different title.
  // Recognize that state independently; never enable touch/keyboard until takeover.
  function findPreviewToolbar() {
    if(!primaryHost)return null;
    for(const heading of document.querySelectorAll('h1,h2,h3,[role="heading"],span,p,div')){
      if(heading.childElementCount||!/^(重新打开云端窗口|重新打开浏览器|reopen (?:the )?(?:cloud (?:browser|window)|browser)|クラウドウィンドウを再度開く|클라우드 창 다시 열기)$/i.test(text(heading)))continue;
      for(let box=heading.parentElement,depth=0;box&&depth<6;box=box.parentElement,depth++){
        const control=[...box.querySelectorAll('button,[role="button"]')].find(el=>/^(控制浏览器|接管浏览器|control browser|take control(?: of (?:the )?browser)?|ブラウザを操作|브라우저 제어)$/i.test(text(el)));
        if(control){
          const r=box.getBoundingClientRect();
          if(r.height>0&&r.top<innerHeight*.5&&r.height<innerHeight*.48)return box;
          break;
        }
      }
    }
    return null;
  }
  // The service may move its close (X) button into a separate flex row
  // when Stop is present. Keep the original elements/handlers, but fit
  // the title, Stop, Done and X on the same line. Never touch tab-close.
  const headerFitAttrs=["data-pk-remote-header-fit","data-pk-remote-header-main","data-pk-remote-header-label","data-pk-remote-header-actions","data-pk-remote-header-action","data-pk-remote-header-close"];
  function clearHeaderFit(){
    for(const a of headerFitAttrs)for(const el of document.querySelectorAll("["+a+"]"))el.removeAttribute(a);
  }
  const closeControl=el=>{
    if(el.closest('[role="tab"],[role="tablist"]'))return false;
    const t=text(el),label=[el.getAttribute("aria-label"),el.getAttribute("title"),el.getAttribute("data-testid")].filter(Boolean).join(" ");
    return /^[×✕✖✗x]$/i.test(t)||/^(?:close|dismiss|关闭|关闭窗口|閉じる|닫기)(?:$|[ -])|(?:^|[-_])(?:close|dismiss)(?:$|[-_])/i.test(label)||
      (!t&&Boolean(el.querySelector('svg.lucide-x,svg[data-lucide="x"],svg[data-icon="x"],svg[data-icon="close"]')));
  };
  function fitHeader(toolbar){
    if(innerWidth>600)return;
    const done=[...toolbar.querySelectorAll('button,[role="button"]')].find(el=>/^(完成|done|finish|完了|終了|완료)$/i.test(text(el)));
    if(!done)return;
    const heading=[...toolbar.querySelectorAll('h1,h2,h3,[role="heading"],span,p,div')].find(el=>el.childElementCount===0&&/^(全由你掌控|由你掌控|你已接管|あなたが操作中|操作を引き継ぎました|직접 제어 중|사용자가 제어 중|you(?:'|’)?re in control|you are in control|you(?:'|’)?re in charge)$/i.test(text(el)));
    if(!heading)return;
    let root=toolbar;
    for(let i=0;root&&root!==document.body&&i<4;i++,root=root.parentElement){
      if(root.querySelector('canvas,video,iframe,[role="tablist"],[role="tab"]'))break;
      const r=root.getBoundingClientRect();
      if(r.height>220||r.width<innerWidth*.65)break;
      const buttons=[...root.querySelectorAll('button,[role="button"]')];
      const visibleButtons=buttons.filter(el=>{const b=el.getBoundingClientRect();return b.width>0&&b.height>0;});
      let closes=visibleButtons.filter(closeControl);
      // Some builds ship an unlabeled icon as the only item on the
      // overflow row. Move this same small control, not its handler.
      if(!closes.length){
        const dr=done.getBoundingClientRect();
        closes=visibleButtons.filter(el=>{
          const b=el.getBoundingClientRect();
          return !text(el)&&!el.closest('[role="tab"],[role="tablist"]')&&Boolean(el.querySelector("svg"))&&
            b.top>=dr.bottom-4&&b.width<=70&&b.height<=70&&!el.getAttribute("aria-label")&&!el.getAttribute("title");
        });
      }
      if(closes.length!==1)continue;
      const close=closes[0],actions=buttons.filter(userControls);
      const branch=(ancestor,el)=>{while(el&&el.parentElement!==ancestor)el=el.parentElement;return el;};
      const titleBranch=branch(root,heading),doneBranch=branch(root,done),closeBranch=branch(root,close);
      if(!titleBranch||!doneBranch||!closeBranch)continue;
      // Only flatten a close-only wrapper, never other page controls.
      if(closeBranch!==doneBranch&&closeBranch!==titleBranch&&
        (buttons.some(b=>b!==close&&closeBranch.contains(b))||text(closeBranch)!==text(close)))continue;
      if(closeBranch===titleBranch&&closeBranch!==doneBranch)continue;
      const parts=new Set([titleBranch,doneBranch,closeBranch,...actions.map(a=>branch(root,a))]);
      if([...root.children].some(el=>!parts.has(el)&&getComputedStyle(el).display!=="none"))continue;
      const mark=(el,a)=>el.setAttribute("data-pk-remote-header-"+a,"");
      mark(root,"fit");
      // A nested main row can contain the title and action group.
      let row=titleBranch===doneBranch?titleBranch:root;
      for(let d=0;row&&d<5;d++){
        const label=branch(row,heading),action=branch(row,done);
        if(!label||!action)break;
        if(label===action){mark(row,"main");row=label;continue;}
        if(row!==root){mark(row,"fit");mark(row,"main");}
        mark(label,"label");
        if(action!==done)mark(action,"actions");
        break;
      }
      for(const action of actions)mark(action,"action");
      if(closeBranch!==doneBranch&&closeBranch!==titleBranch){
        if(closeBranch!==close)mark(closeBranch,"close");
        mark(close,"close");
      }else mark(close,"close");
      return;
    }
  }
  function compactToolbar(box) {
    box.setAttribute("data-pk-remote-toolbar","");
    // Compact inner layout rows, not buttons, text or the streamed screen.
    for (const el of [...box.children,...[...box.children].flatMap(n=>[...n.children])]) {
      if (!el.matches("div,section,header") || el.querySelector("canvas,video,iframe") || el.matches("button,[role=button]")) continue;
      const css = getComputedStyle(el);
      if (/flex|grid/.test(css.display)) el.setAttribute("data-pk-remote-row","");
    }
    const bottom=box.getBoundingClientRect().bottom;
    for (const tabs of document.querySelectorAll('[role="tablist"]')) {
      const r=tabs.getBoundingClientRect();
      if (r.top>=bottom-4 && r.top<=bottom+90 && r.height<=110) tabs.setAttribute("data-pk-remote-tabs","");
    }
  }
  // Fit a real streamed surface, not the browser page itself. Detect a
  // uniform top letterbox from the source's pixels (on-device only) or
  // from the element's explicit contain geometry. Never stretch the media.
  let fitted=null, fitCandidate=null, fitRetry=0, fitTimer=0;
  function restoreFit(){
    if(fitted?.box){fitted.box.removeAttribute("data-pk-remote-fit");fitted.box.style.removeProperty("--pk-fit-top");fitted.box.style.removeProperty("--pk-fit-margin");}
    fitted=null;fitCandidate=null;
  }
  const fitSize=el=>el.tagName==="VIDEO"?[el.videoWidth,el.videoHeight]:el.tagName==="IMG"?[el.naturalWidth,el.naturalHeight]:[el.width,el.height];
  function measureLetterbox(el){
    const r=el.getBoundingClientRect(),css=getComputedStyle(el),[w,h]=fitSize(el);
    if(!w||!h||r.width<innerWidth*.70||r.height<180||r.top>innerHeight*.6)return 0;
    let renderedW=r.width,renderedH=r.height,above=0;
    if(css.objectFit==="contain"||css.objectFit==="scale-down"){
      const scale=Math.min(r.width/w,r.height/h,css.objectFit==="scale-down"?1:Infinity);
      renderedW=w*scale;renderedH=h*scale;
      if(renderedW<r.width-3)return 0; // don't guess horizontal letterbox
      const pos=css.objectPosition.trim().split(/\s+/)[1]||"50%";
      const ratio=pos==="center"?.5:pos==="top"?0:pos==="bottom"?1:/^\d+(?:\.\d+)?%$/.test(pos)?parseFloat(pos)/100:NaN;
      if(!Number.isFinite(ratio))return 0;
      above=Math.max(0,r.height-renderedH)*ratio;
    }else if(css.objectFit==="cover"||css.objectFit==="none")return 0;
    let pixels=0;
    try{
      const maxSource=Math.min(Math.floor(h*.22),Math.ceil(112*h/renderedH));
      if(maxSource>4){
        const sample=document.createElement("canvas");
        sample.width=96;sample.height=Math.min(112,maxSource);
        const ctx=sample.getContext("2d",{willReadFrequently:true});
        if(ctx){
          ctx.drawImage(el,0,0,w,maxSource,0,0,sample.width,sample.height);
          const bytes=ctx.getImageData(0,0,sample.width,sample.height).data;
          let edge=0;
          const rowStats=y=>{
            let black=0,light=0;
            for(let x=0;x<96;x++){
              const i=(y*96+x)*4;
              if(bytes[i+3]>245 && Math.max(bytes[i],bytes[i+1],bytes[i+2])<=18)black++;
              if(bytes[i+3]>245 && Math.min(bytes[i],bytes[i+1],bytes[i+2])>=60)light++;
            }
            return {black,light};
          };
          // Allow at most two cursor/edge pixels; a real dark page or toolbar
          // with content isn't a letterbox. Require a clear bright boundary.
          while(edge<sample.height&&rowStats(edge).black>=94)edge++;
          const visibleAfter=edge>0&&edge+6<sample.height&&Array.from({length:6},(_,i)=>rowStats(edge+i).light).filter(n=>n>=65).length>=4;
          if(visibleAfter)pixels=edge*maxSource/sample.height*renderedH/h;
        }
      }
    }catch(_){} // Tainted cross-origin frames are never read or blindly cropped.
    const amount=Math.round(above+pixels);
    return amount>=8&&amount<=Math.min(105,r.height*.24)?amount:0;
  }
  function fitWrapper(el,toolbar){
    const r=el.getBoundingClientRect();let box=el;
    for(let p=el.parentElement,depth=0;p&&p!==document.body&&depth<4;p=p.parentElement,depth++){
      const a=p.getBoundingClientRect();
      if(toolbar&&p.contains(toolbar)||p.querySelector("button,input,textarea,[role=tablist],a")||
         Math.abs(a.width-r.width)>3||Math.abs(a.height-r.height)>3||Math.abs(a.top-r.top)>3||Math.abs(a.left-r.left)>3)break;
      box=p;
    }
    const css=getComputedStyle(box);
    if(!box.parentElement||css.position==="absolute"||css.position==="fixed"||css.transform!=="none"||css.clipPath!=="none"||css.display==="inline")return null;
    // Avoid moving only the media if its sibling overlays receive events.
    if(box===el&&el.parentElement!==document.body&&Array.from(el.parentElement.children).some(s=>s!==el&&visible(s)&&Math.abs(s.getBoundingClientRect().top-r.top)<4))return null;
    return box;
  }
  function applyFit(el,box,amount){
    const before=el.getBoundingClientRect(),old=getComputedStyle(box),margin=parseFloat(old.marginTop)||0;
    box.style.setProperty("--pk-fit-top",amount+"px");
    box.style.setProperty("--pk-fit-margin",(margin-amount)+"px");
    box.setAttribute("data-pk-remote-fit","");
    const after=el.getBoundingClientRect();
    if(Math.abs(after.width-before.width)>1 || Math.abs(after.height-before.height)>1 ||
       Math.abs(after.left-before.left)>1 || Math.abs(after.top-before.top+amount)>3){
      box.removeAttribute("data-pk-remote-fit");box.style.removeProperty("--pk-fit-top");box.style.removeProperty("--pk-fit-margin");return false;
    }
    fitted={el,box,amount,width:before.width,height:before.height};
    return true;
  }
  function updateFit(toolbar,next){
    // Never move geometry during active touch/typing; leave the old viewer
    // alone until a new surface is ready or a real resize occurs.
    if(fitted){
      const r=fitted.el.getBoundingClientRect();
      if(!next.has(fitted.el)||!fitted.box.isConnected||Math.abs(r.width-fitted.width)>2||Math.abs(r.height-fitted.height)>2)restoreFit();
      else return;
    }
    if(!(toolbar||remoteHost||remoteFrame||[...next].some(e=>e.closest(marker))))return;
    const possible=[...next].filter(e=>/^(CANVAS|VIDEO|IMG)$/.test(e.tagName)&&e.getBoundingClientRect().width>=innerWidth*.70)
      .sort((a,b)=>a.getBoundingClientRect().top-b.getBoundingClientRect().top);
    for(const el of possible.slice(0,2)){
      const amount=measureLetterbox(el),box=amount?fitWrapper(el,toolbar):null;
      if(!box)continue;
      if(!fitCandidate||fitCandidate.el!==el||Math.abs(fitCandidate.amount-amount)>2){
        fitCandidate={el,amount,at:performance.now()};return;
      }
      if(performance.now()-fitCandidate.at<250)return;
      if(applyFit(el,box,Math.min(amount,fitCandidate.amount)))return;
    }
    fitCandidate=null;
  }
  function retryFit(){
    if(fitTimer||fitRetry>=9)return;
    fitRetry++;
    fitTimer=setTimeout(()=>{fitTimer=0;schedule();},fitRetry<5?400:900);
  }
  function tidyRemoteChrome(toolbar,next) {
    // Remove DOM software cursors only. A cursor inside the detected letterbox
    // disappears with it; do not erase arbitrary remote-page pixels.
    if (!document.body || !next.size || !(remoteMode || previewMode || remoteHost || remoteFrame)) return;
    for(const el of document.querySelectorAll('[data-testid*="cursor" i],[id*="cursor" i],[class*="cursor" i],img[src*="cursor" i],[data-testid*="pointer" i],[id*="pointer" i],[class*="pointer" i],[aria-label*="mouse cursor" i],[title*="mouse cursor" i],svg,img')){
      if(el.hasAttribute("data-pk-remote-cursor"))continue;
      const label=[el.id,typeof el.className==="string"?el.className:"",el.getAttribute("data-testid"),el.getAttribute("src"),el.getAttribute("aria-label"),el.getAttribute("title")].join(" ");
      const r=el.getBoundingClientRect();
      const css=getComputedStyle(el);
      const namedCursor=/(?:remote|mouse|vnc|pointer|software)[_-]?cursor|cursor[-_](?:overlay|image|layer)|(?:^|[ /])cursor\.(?:png|svg|gif)/i.test(label);
      const neutralCursor=/\b(?:cursor|mouse|pointer)\b/i.test(label)&&/^(absolute|fixed)$/.test(css.position)&&css.pointerEvents==="none";
      const cornerOverlay=(el.tagName.toLowerCase()==="svg"||el.tagName==="IMG")&&
        /^(absolute|fixed)$/.test(css.position)&&css.pointerEvents==="none"&&r.left<=12&&r.top<=innerHeight*.35&&
        r.width<=42&&r.height<=42&&Number(css.zIndex)>0&&el.getAttribute("aria-hidden")==="true"&&
        !toolbar?.contains(el)&&!el.closest('[role="tablist"],[role="tab"],[role="img"],[data-pk-remote-keyboard]');
      if((namedCursor||neutralCursor||cornerOverlay) &&
         r.width>0&&r.height>0&&r.width<=64&&r.height<=64&&!el.closest('button,a,input,textarea,[contenteditable=true]'))
        el.setAttribute("data-pk-remote-cursor","");
    }
    if(!toolbar)return;
    // Collapse only DOM-owned empty black spacers exactly between the native
    // takeover/tabs and the first rendered desktop surface. Never crop canvas,
    // video or image content or change its aspect ratio/coordinate mapping.
    const media=[...next].filter(e=>/^(CANVAS|VIDEO|IMG|IFRAME)$/.test(e.tagName)).map(e=>e.getBoundingClientRect()).filter(r=>r.width>innerWidth*.6);
    if(!media.length)return;
    const top=Math.min(...media.map(r=>r.top));
    let above=toolbar.getBoundingClientRect().bottom;
    for(const tabs of document.querySelectorAll('[role="tablist"]')){const r=tabs.getBoundingClientRect();if(r.top>=above-6&&r.bottom<=top+4)above=Math.max(above,r.bottom);}
    if(top-above<8||top-above>100)return;
    for(const el of document.querySelectorAll('div,section')){
      if(el.childElementCount||text(el)||el.hasAttribute('data-pk-remote-gap')||el.closest('button,a,[role=button]'))continue;
      const r=el.getBoundingClientRect();
      if(r.width<innerWidth*.8||r.height<8||r.height>100||r.top<above-4||r.bottom>top+4)continue;
      const bg=getComputedStyle(el).backgroundColor;
      if(/^rgb\(\s*(?:0|[1-9]|1[0-9]),\s*(?:0|[1-9]|1[0-9]),\s*(?:0|[1-9]|1[0-9])\s*\)$/.test(bg))el.setAttribute('data-pk-remote-gap','');
    }
  }
  function update() {
    attachStyle();
    const liveToolbar=findToolbar(), toolbar=liveToolbar||findPreviewToolbar();
    const nextPreview=Boolean(toolbar&&!liveToolbar);
    if(nextPreview!==previewMode){restoreFit();fitRetry=0;previewMode=nextPreview;}
    if(currentToolbar!==toolbar){
      for(const old of document.querySelectorAll("[data-pk-remote-toolbar],[data-pk-remote-row],[data-pk-remote-tabs]")){
        old.removeAttribute("data-pk-remote-toolbar");old.removeAttribute("data-pk-remote-row");old.removeAttribute("data-pk-remote-tabs");
      }
      clearHeaderFit();currentToolbar=toolbar;fitRetry=0;
    }
    if (toolbar && !toolbar.hasAttribute("data-pk-remote-toolbar")) compactToolbar(toolbar);
    if(liveToolbar)fitHeader(liveToolbar);
    remoteMode=Boolean(liveToolbar);
    const next=new Set();
    for(const el of document.querySelectorAll(screenSelector)){
      if(!visible(el) || (!previewMode && el.closest("button,a,input,textarea,[contenteditable=true]")) || (toolbar && toolbar.contains(el)))continue;
      const explicit=Boolean(el.closest(marker));
      // An image needs an explicit remote-view marker; arbitrary images and
      // normal reading pages must retain the original native scroll behavior.
      if (el.tagName==="IMG" && !explicit && !remoteMode && !previewMode && !remoteHost && !remoteFrame) continue;
      if(el.tagName==="IFRAME" && !explicit && !remoteMode && !previewMode)continue;
      if(el.tagName!=="CANVAS" && el.tagName!=="VIDEO" && el.tagName!=="IMG" && el.tagName!=="IFRAME" && !explicit && el.getAttribute("role")!=="application" && !remoteMode && !previewMode)continue;
      if (el.tagName==="VIDEO" && el.controls && !explicit) continue;
      if(!explicit && !remoteMode && !previewMode && !remoteHost && !remoteFrame)continue;
      next.add(el);
      if(previewMode)el.removeAttribute("data-pk-remote-touch");else el.setAttribute("data-pk-remote-touch","");
    }
    for(const old of screens)if(!next.has(old))old.removeAttribute("data-pk-remote-touch");
    if([...next].some(el=>!screens.has(el)&&/^(VIDEO|CANVAS|IMG)$/.test(el.tagName)))fitRetry=0;
    screens=next;
    tidyRemoteChrome(toolbar,next);
    if(!gesture&&!pinch&&(!keyboardEntry||document.activeElement!==keyboardEntry)){
      updateFit(toolbar,next);
      if(!fitted&&next.size&&(toolbar||remoteHost||remoteFrame||[...next].some(e=>e.closest(marker))))retryFit();
    }
    syncKeyboardControls();
  }
  let queued=false,lastScan=0,takeoverUntil=0,takeoverTimer=0;
  // A changing remote frame or chat message must not cause repeated DOM
  // measurements. Input itself stays independent of this slower scan.
  const schedule=()=>{
    if(queued)return;
    queued=true;
    const delay=Date.now()<takeoverUntil?0:Math.max(0,250-(Date.now()-lastScan));
    setTimeout(()=>requestAnimationFrame(()=>{queued=false;lastScan=Date.now();update();}),delay);
  };
  // When the user explicitly clicks Control browser, observe the transition
  // immediately. Do not forward touch events until the live toolbar appears.
  document.addEventListener("click",event=>{
    if(!previewMode)return;
    const control=event.target?.closest?.('button,[role="button"]');
    if(!control||!currentToolbar?.contains(control)||!/^(控制浏览器|接管浏览器|control browser|take control(?: of (?:the )?browser)?|ブラウザを操作|브라우저 제어)$/i.test(text(control)))return;
    takeoverUntil=Date.now()+2500;
    if(takeoverTimer)clearInterval(takeoverTimer);
    const watch=()=>{
      if(remoteMode||Date.now()>=takeoverUntil){clearInterval(takeoverTimer);takeoverTimer=0;return;}
      schedule();
    };
    watch();
    takeoverTimer=setInterval(watch,80);
  },true);
  const observer=new MutationObserver(schedule);
  observer.observe(document,{childList:true,characterData:true,subtree:true});
  document.addEventListener("DOMContentLoaded",schedule,{once:true});
  window.addEventListener("resize",()=>{clearHeaderFit();if(!gesture&&!pinch){restoreFit();fitRetry=0;}schedule();},{passive:true});
  document.addEventListener("loadeddata",()=>{fitRetry=0;schedule();},true);
  document.addEventListener("load",e=>{if(e.target?.tagName==="IMG"){fitRetry=0;schedule();}},true);
  schedule();

  // The viewer is a remote desktop. Do not send mouse-down until we
  // know it was a tap; otherwise the remote browser begins selecting text.
  // Handle Pointer Events first (including WKWebView's compatibility
  // mouse stream), with Touch Events as a fallback on older viewers.
  let gesture=null, blockedUntil=0, replaying=false, multi=false, lastTap=null;
  let pendingWheel=null,wheelFrame=0;
  const blockedControl='button,a,input,textarea,select,[contenteditable=true],[role=button],[role=tab]';
  const clippedHit=(el,rect,x,y)=>hit(rect,x,y)&&(!fitted||!(el===fitted.box||el===fitted.el||fitted.box.contains(el))||y>=fitted.box.getBoundingClientRect().top+fitted.amount);
  const hit=(rect,x,y)=>x>=rect.left && x<=rect.right && y>=rect.top && y<=rect.bottom;
  const targetFor=(target,x,y)=>{
    if(previewMode||!target?.closest || target.closest(blockedControl) || target.closest("[data-pk-remote-keyboard]") || currentToolbar?.contains(target))return null;
    let screen=target.closest("[data-pk-remote-touch]");
    if(screen && screens.has(screen)&&clippedHit(screen,screen.getBoundingClientRect(),x,y))return target;
    // Some streamed viewers put a transparent input overlay over canvas,
    // video or image; pointer events hit that overlay, not the media node.
    for(const el of screens){
      if(el.tagName==="IFRAME" || !el.isConnected)continue;
      const r=el.getBoundingClientRect();
      if(clippedHit(el,r,x,y) && (el.parentElement?.contains(target) || (remoteMode && r.width>innerWidth*.55)))return target;
    }
    return null;
  };
  // Streamed desktops expose pixels, not editable DOM inputs. Provide an
  // on-device keyboard bridge only while the remote viewer is available.
  // Never read or forward text from ordinary website input/auth fields.
  let keyboardTarget=null, keyboardPoint=null, keyboardBar=null, keyboardEntry=null, keyboardToggle=null, keyboardClose=null, pendingKeyboardFocus=null;
  let composing=false, forwardedComposition="", compositionAt=0, forwardingKey=false;
  const keyboardLang=()=>String(window.__pkAppLanguage||document.documentElement?.lang||navigator.language||"en").split("-")[0].toLowerCase();
  const keyboardText=(zh,en,ja,ko)=>({zh,en,ja,ko}[keyboardLang()]||en);
  const keyboardLabel=()=>keyboardText("远程键盘","Remote keyboard","リモートキーボード","원격 키보드");
  function resolveKeyboardTarget(){
    if(previewMode)return null;
    if(keyboardTarget?.isConnected)return keyboardTarget;
    if(keyboardPoint){
      const hitNode=document.elementFromPoint(keyboardPoint.x,keyboardPoint.y);
      const next=targetFor(hitNode,keyboardPoint.x,keyboardPoint.y);
      if(next){keyboardTarget=next;return next;}
    }
    return null;
  }
  function keyPair(key,target=keyboardTarget,code="",shiftKey=false,ctrlKey=false,altKey=false,metaKey=false){
    if(!target?.isConnected)target=resolveKeyboardTarget();
    if(previewMode||!target?.isConnected||typeof KeyboardEvent!=="function")return;
    const legacy={Enter:13,Backspace:8,Tab:9,Escape:27,Delete:46,ArrowLeft:37,ArrowUp:38,ArrowRight:39,ArrowDown:40,Home:36,End:35,PageUp:33,PageDown:34};
    const keyCode=legacy[key]??(key.length===1?key.toUpperCase().charCodeAt(0):0);
    const mapped=code||(/^[a-z]$/i.test(key)?"Key"+key.toUpperCase():/^\d$/.test(key)?"Digit"+key:key===" "?"Space":legacy[key]?key:"");
    forwardingKey=true;
    try{
      for(const type of ["keydown","keyup"]){
        const event=new KeyboardEvent(type,{key,code:mapped,shiftKey,ctrlKey,altKey,metaKey,bubbles:true,cancelable:true,composed:true});
        try{Object.defineProperties(event,{keyCode:{get:()=>keyCode},which:{get:()=>keyCode}});}catch(_){}
        target.dispatchEvent(event);
      }
    }finally{forwardingKey=false;}
  }
  function sendText(value){
    if(!resolveKeyboardTarget() || typeof value!=="string")return;
    for(const ch of value)keyPair(ch==="\n"?"Enter":ch);
  }
  function hideKeyboard(){
    if(keyboardEntry===document.activeElement)keyboardEntry.blur();
    if(keyboardEntry){keyboardEntry.value="";keyboardEntry.hidden=true;}
    if(keyboardClose)keyboardClose.hidden=true;
    if(keyboardToggle)keyboardToggle.hidden=false;
    composing=false;forwardedComposition="";
  }
  function showKeyboard(target){
    if(!target?.isConnected)target=resolveKeyboardTarget();
    if(previewMode||!target?.isConnected||!keyboardEntry)return;
    keyboardTarget=target;
    keyboardEntry.hidden=false;
    keyboardClose.hidden=false;
    keyboardToggle.hidden=true;
    keyboardEntry.focus({preventScroll:true});
  }
  function syncKeyboardControls(){
    if(!document.body)return;
    const candidates=[...screens].filter(e=>e.tagName!=="IFRAME"&&e.isConnected);
    const active=Boolean(!previewMode&&candidates.length&&(remoteMode||remoteHost||remoteFrame));
    document.documentElement?.toggleAttribute("data-pk-remote-active",Boolean(!previewMode&&screens.size&&(remoteMode||remoteHost||remoteFrame)));
    if(!active){if(keyboardBar){hideKeyboard();keyboardBar.remove();keyboardBar=keyboardEntry=keyboardToggle=keyboardClose=null;}keyboardTarget=keyboardPoint=null;return;}
    if(!resolveKeyboardTarget()&&!keyboardPoint)keyboardTarget=candidates.find(e=>/^(CANVAS|VIDEO|IMG)$/.test(e.tagName))||candidates[0];
    if(keyboardBar?.isConnected)return;
    keyboardBar=document.createElement("div");keyboardBar.setAttribute("data-pk-remote-keyboard","");
    keyboardBar.style.cssText="position:fixed;z-index:2147483000;left:8px;bottom:calc(env(safe-area-inset-bottom,0px) + 62px);display:flex;align-items:center;gap:6px;max-width:calc(100vw - 22px);font:14px system-ui;pointer-events:none;";
    keyboardToggle=document.createElement("button");keyboardToggle.type="button";keyboardToggle.textContent="⌨";keyboardToggle.setAttribute("aria-label",keyboardLabel());keyboardToggle.title=keyboardLabel();
    const buttonCSS="pointer-events:auto;color:#123453;background:#f5f8fced;border:1px solid #536f9a70;border-radius:13px;min-width:44px;height:44px;box-shadow:0 2px 8px #0003;font:600 21px system-ui;padding:0 10px;";
    keyboardToggle.style.cssText=buttonCSS;
    keyboardEntry=document.createElement("textarea");keyboardEntry.rows=1;keyboardEntry.hidden=true;keyboardEntry.setAttribute("aria-label",keyboardLabel());
    keyboardEntry.placeholder=keyboardText("远程输入…","Type remotely…","リモート入力…","원격 입력…");keyboardEntry.inputMode="text";keyboardEntry.autocomplete="off";keyboardEntry.autocapitalize="off";keyboardEntry.spellcheck=false;
    keyboardEntry.style.cssText="pointer-events:auto;width:min(210px,62vw);font:16px system-ui;color:#172c45;background:#f5f8fc;border:1px solid #536f9a70;border-radius:12px;height:44px;padding:9px;box-sizing:border-box;resize:none;";
    keyboardClose=document.createElement("button");keyboardClose.type="button";keyboardClose.textContent="×";keyboardClose.hidden=true;keyboardClose.setAttribute("aria-label",keyboardText("收起键盘","Hide keyboard","キーボードを閉じる","키보드 닫기"));keyboardClose.style.cssText=buttonCSS;
    keyboardBar.append(keyboardToggle,keyboardEntry,keyboardClose);document.body.appendChild(keyboardBar);
    for(const type of ["pointerdown","pointerup","mousedown","mouseup","click","touchstart","touchend"]){
      keyboardBar.addEventListener(type,e=>e.stopPropagation());
    }
    keyboardToggle.addEventListener("click",()=>showKeyboard(keyboardTarget));
    keyboardClose.addEventListener("click",hideKeyboard);
    keyboardEntry.addEventListener("blur",()=>{if(!composing)hideKeyboard();});
    // The textarea accepts the user's actual iOS IME. Only committed text
    // is forwarded to the viewer and is immediately cleared locally.
    keyboardEntry.addEventListener("compositionstart",()=>{composing=true;forwardedComposition="";});
    keyboardEntry.addEventListener("compositionend",e=>{composing=false;const value=e.data||keyboardEntry.value||"";if(value){sendText(value);forwardedComposition=value;compositionAt=Date.now();}keyboardEntry.value="";});
    keyboardEntry.addEventListener("input",e=>{
      if(composing||e.isComposing)return;
      const value=e.data??keyboardEntry.value;
      if(forwardedComposition===value&&(e.inputType==="insertCompositionText"||Date.now()-compositionAt<80)){forwardedComposition="";keyboardEntry.value="";return;}
      if(e.inputType==="deleteContentBackward")keyPair("Backspace");
      else if(e.inputType==="insertLineBreak"||e.inputType==="insertParagraph")keyPair("Enter");
      else if(value)sendText(value);
      forwardedComposition="";keyboardEntry.value="";
    });
  }
  window.addEventListener("keydown",e=>{
    if(forwardingKey||e.target!==keyboardEntry)return;
    e.stopImmediatePropagation();
    if(composing||e.isComposing||e.key==="Process")return;
    if(/^(Enter|Backspace|Delete|Tab|Escape|Arrow(?:Up|Down|Left|Right)|Home|End|PageUp|PageDown)$/.test(e.key)||e.ctrlKey||e.metaKey||e.altKey){
      e.preventDefault();keyPair(e.key,keyboardTarget,e.code,e.shiftKey,e.ctrlKey,e.altKey,e.metaKey);
    }
  },true);
  window.addEventListener("keyup",e=>{if(!forwardingKey&&e.target===keyboardEntry)e.stopImmediatePropagation();},true);
  function likelyRemoteText(target,x,y){
    // Prefer actual remote-cursor/ARIA hints; for bitmap-only Chrome use
    // a narrow address-bar band. Other text fields use the keyboard button.
    if(!keyboardEntry)return false;
    if(/^(text|vertical-text)$/.test(target.style?.cursor||getComputedStyle(target).cursor||"")||target.closest('[data-input-focused="true"],[data-remote-input="true"],[class~="cursor-text"]'))return true;
    for(const el of screens){
      if(!/^(CANVAS|VIDEO|IMG)$/.test(el.tagName))continue;
      const r=el.getBoundingClientRect();
      if(!clippedHit(el,r,x,y)||r.width<160)continue;
      const top=r.top+(fitted?.el===el?fitted.amount:0);
      if(x>=r.left+r.width*.21&&x<=r.left+r.width*.91&&y>=top+r.width*.065&&y<=top+r.width*.18)return true;
    }
    return false;
  }
  const stop=e=>{
    if(e.cancelable)e.preventDefault();
    e.stopImmediatePropagation();
  };
  const emitWheel=(target,x,y,dx,dy,ctrlKey=false)=>{
    if(!target?.isConnected)return;
    target.dispatchEvent(new WheelEvent("wheel",{bubbles:true,cancelable:true,composed:true,view:window,
      clientX:x,clientY:y,deltaMode:0,ctrlKey,
      deltaX:Math.max(-220,Math.min(220,dx)),deltaY:Math.max(-220,Math.min(220,dy))}));
  };
  const flushWheel=()=>{
    if(wheelFrame){cancelAnimationFrame(wheelFrame);wheelFrame=0;}
    const p=pendingWheel;pendingWheel=null;
    if(p)emitWheel(p.target,p.x,p.y,p.dx,p.dy,p.ctrlKey);
  };
  const queueWheel=(target,x,y,dx,dy,ctrlKey=false)=>{
    if(pendingWheel && (pendingWheel.target!==target || pendingWheel.ctrlKey!==ctrlKey))flushWheel();
    if(!pendingWheel)pendingWheel={target,x,y,dx:0,dy:0,ctrlKey};
    Object.assign(pendingWheel,{x,y});pendingWheel.dx+=dx;pendingWheel.dy+=dy;
    if(!wheelFrame)wheelFrame=requestAnimationFrame(()=>{wheelFrame=0;flushWheel();});
  };
  const focusRemoteSurface=target=>{
    // Some viewers accept wheel input only while their DOM focus target is active.
    // Focus the actual remote surface (never synthesize a click or focus a form).
    if(!target?.isConnected||previewMode||document.activeElement===keyboardEntry)return;
    let focus=target.closest?.('[tabindex]:not([tabindex="-1"]),[role="application"]');
    if(!focus||!Array.from(screens).some(el=>el===focus||el.contains(focus)||focus.contains(el))){
      focus=Array.from(screens).find(el=>el.isConnected&&el.contains(target)&&el.tabIndex>=0)||
        Array.from(screens).find(el=>el.isConnected&&el.tabIndex>=0&&el.parentElement?.contains(target))||target;
    }
    if(focus?.closest?.(blockedControl)||typeof focus?.focus!=="function")return;
    if(!focus.hasAttribute("tabindex")&&focus.tabIndex<0)focus.setAttribute("tabindex","-1");
    if(document.activeElement!==focus){try{focus.focus({preventScroll:true});}catch(_){}}
  };
  const begin=(e,source,id,x,y)=>{
    // Re-evaluate on the first real gesture after a control transition or a replaced overlay.
    if(previewMode&&findToolbar()||!screens.size||!Array.from(screens).some(el=>el.isConnected)){
      lastScan=Date.now();update();
    }
    let target=targetFor(e.target,x,y);
    if(!target&&!previewMode&&remoteMode&&Date.now()-lastScan>=40){
      lastScan=Date.now();update();target=targetFor(e.target,x,y);
    }
    if(!target)return false;
    focusRemoteSurface(target);
    blockedUntil=Date.now()+800;
    gesture={source,id,target,x,y,startX:x,startY:y,started:Date.now(),scrolling:false};
    stop(e);return true;
  };
  const move=(e,x,y)=>{
    const g=gesture;
    if(!g || !g.target.isConnected){gesture=null;return;}
    stop(e);
    if(!g.scrolling && Math.hypot(x-g.startX,y-g.startY)<7)return;
    const dx=g.x-x,dy=g.y-y;
    if(!g.scrolling){g.scrolling=true;emitWheel(g.target,x,y,dx,dy);}
    else queueWheel(g.target,x,y,dx,dy);
    g.x=x;g.y=y;
    blockedUntil=Date.now()+800;
  };
  const tap=(g,x,y)=>{
    // Replay normal desktop event order on the original viewer's input
    // target, only after lift. A stationary long press is a context click.
    if(!g.target.isConnected)return;
    const long=Date.now()-g.started>=550,button=long?2:0,buttons=long?2:1;
    const double=!long && lastTap && lastTap.target===g.target && Date.now()-lastTap.at<320 && Math.hypot(lastTap.x-x,lastTap.y-y)<18;
    lastTap=long||double?null:{target:g.target,x,y,at:Date.now()};
    replaying=true;
    try{
      const opts={bubbles:true,cancelable:true,composed:true,view:window,clientX:x,clientY:y,button,detail:double?2:1};
      const pointer={...opts,pointerId:1,pointerType:"mouse",isPrimary:true,width:1,height:1};
      if(typeof PointerEvent==="function")g.target.dispatchEvent(new PointerEvent("pointerdown",{...pointer,buttons,pressure:.5}));
      g.target.dispatchEvent(new MouseEvent("mousedown",{...opts,buttons}));
      if(typeof PointerEvent==="function")g.target.dispatchEvent(new PointerEvent("pointerup",{...pointer,buttons:0,pressure:0}));
      g.target.dispatchEvent(new MouseEvent("mouseup",{...opts,buttons:0}));
      g.target.dispatchEvent(new MouseEvent(long?"contextmenu":"click",{...opts,buttons:0}));
      if(double)g.target.dispatchEvent(new MouseEvent("dblclick",{...opts,buttons:0}));
    }finally{replaying=false;}
    keyboardTarget=g.target;keyboardPoint={x,y};
    if(!long&&likelyRemoteText(g.target,x,y)){
      // Focus while still in the trusted pointerup/touchend, instead of relying
      // solely on a later compatibility touchend that may never arrive.
      showKeyboard(g.target);
      if(g.source==="pointer"&&document.activeElement!==keyboardEntry)pendingKeyboardFocus={target:g.target,at:Date.now()};
    }else if(keyboardEntry&&document.activeElement===keyboardEntry&&!long)hideKeyboard();
  };
  const end=(e,x,y,cancelled=false)=>{
    const g=gesture;gesture=null;
    if(!g)return;
    stop(e);flushWheel();blockedUntil=Date.now()+800;
    if(!cancelled && !g.scrolling && !multi)tap(g,x,y);
    else {lastTap=null;pendingKeyboardFocus=null;}
  };
  const options={capture:true,passive:false};
  const isTouchPointer=e=>e.pointerType==="touch" || e.pointerType==="pen" ||
    (e.pointerType==="mouse" && (e.sourceCapabilities?.firesTouchEvents || navigator.maxTouchPoints>0));
  window.addEventListener("pointerdown",e=>{
    if(replaying || !isTouchPointer(e) || e.button>0)return;
    if(gesture && !e.isPrimary){multi=true;end(e,gesture.x,gesture.y,true);return;}
    if(!e.isPrimary)return;
    multi=false;begin(e,"pointer",e.pointerId,e.clientX,e.clientY);
  },options);
  window.addEventListener("pointermove",e=>{
    if(!replaying && gesture?.source==="pointer" && e.pointerId===gesture.id)move(e,e.clientX,e.clientY);
  },options);
  window.addEventListener("pointerup",e=>{
    if(!replaying && gesture?.source==="pointer" && e.pointerId===gesture.id)end(e,e.clientX,e.clientY);
  },options);
  window.addEventListener("pointercancel",e=>{
    if(!replaying && gesture?.source==="pointer" && e.pointerId===gesture.id)end(e,e.clientX,e.clientY,true);
  },options);
  let pinch=null;
  const distance=ts=>Math.hypot(ts[0].clientX-ts[1].clientX,ts[0].clientY-ts[1].clientY);
  const center=ts=>({x:(ts[0].clientX+ts[1].clientX)/2,y:(ts[0].clientY+ts[1].clientY)/2});
  window.addEventListener("touchstart",e=>{
    if(replaying)return;
    if(e.touches.length===2){
      const c=center(e.touches);
      const target=gesture?.target || targetFor(e.target,c.x,c.y);
      if(!target)return;
      if(gesture)end(e,gesture.x,gesture.y,true);
      multi=true;pinch={target,...c,d:distance(e.touches)};
      stop(e);return;
    }
    if(e.touches.length!==1){if(pinch){flushWheel();pinch=null;multi=true;stop(e);}return;}
    if(gesture?.source==="pointer"){stop(e);return;}
    multi=false;const t=e.touches[0];
    begin(e,"touch",t.identifier,t.clientX,t.clientY);
  },options);
  window.addEventListener("touchmove",e=>{
    if(pinch && e.touches.length===2){
      stop(e);
      const c=center(e.touches),d=distance(e.touches);
      if(Math.abs(d-pinch.d)>2)queueWheel(pinch.target,c.x,c.y,0,(pinch.d-d)*2,true);
      else queueWheel(pinch.target,c.x,c.y,pinch.x-c.x,pinch.y-c.y);
      Object.assign(pinch,c,{d});return;
    }
    if(pinch || multi){if(pinch || targetFor(e.target,e.touches[0]?.clientX,e.touches[0]?.clientY))stop(e);return;}
    if(!gesture)return;
    if(gesture.source==="pointer"){stop(e);return;}
    if(gesture.source==="touch" && e.touches.length===1){
      const t=e.touches[0];if(t.identifier===gesture.id)move(e,t.clientX,t.clientY);
    }
  },options);
  window.addEventListener("touchend",e=>{
    if(pendingKeyboardFocus){
      const p=pendingKeyboardFocus;pendingKeyboardFocus=null;
      if(!pinch&&!multi&&Date.now()-p.at<500)showKeyboard(p.target);
    }
    if(pinch || multi){
      if(pinch)stop(e);
      flushWheel();pinch=null;if(!e.touches.length)multi=false;
      blockedUntil=Date.now()+800;return;
    }
    if(gesture?.source==="touch"){
      const t=e.changedTouches?.[0];end(e,t?.clientX??gesture.x,t?.clientY??gesture.y);
    }else if(gesture?.source==="pointer" || (Date.now()<blockedUntil && targetFor(e.target,e.changedTouches?.[0]?.clientX,e.changedTouches?.[0]?.clientY)))stop(e);
  },options);
  window.addEventListener("touchcancel",e=>{
    pendingKeyboardFocus=null;
    if(gesture)end(e,gesture.x,gesture.y,true);
    flushWheel();pinch=null;multi=false;
  },options);
  // Mouse-only fallback for WebKit/viewers that supply only mouse input.
  window.addEventListener("mousedown",e=>{
    if(!replaying && !gesture && Date.now()>=blockedUntil && navigator.maxTouchPoints>0 && e.button===0)begin(e,"mouse",0,e.clientX,e.clientY);
  },options);
  window.addEventListener("mousemove",e=>{
    if(!replaying && gesture?.source==="mouse")move(e,e.clientX,e.clientY);
  },options);
  window.addEventListener("mouseup",e=>{
    if(!replaying && gesture?.source==="mouse")end(e,e.clientX,e.clientY);
  },options);
  // Older remote viewers may only see compatibility mouse events; prevent
  // these from reaching the remote app after a handled touch/pointer stream.
  for(const type of ["mousedown","mousemove","mouseup","click","dblclick","contextmenu","selectstart","dragstart"]){
    window.addEventListener(type,e=>{
      if(replaying)return;
      const target=targetFor(e.target,e.clientX,e.clientY);
      if(!target)return;
      if(gesture || pinch || Date.now()<blockedUntil){
        stop(e);
      }
    },options);
  }
})();
"""#

  private static let downloadBridgeScript = #"""
(() => {
  try {
    if (window.__maamIosDownloadInstalled) return;
    window.__maamIosDownloadInstalled = true;
    const objectUrls = new Map();
    const recent = new Map();
    const createObjectURL = URL.createObjectURL.bind(URL);
    const revokeObjectURL = URL.revokeObjectURL.bind(URL);
    URL.createObjectURL = (obj) => {
      const url = createObjectURL(obj);
      if (obj instanceof Blob && obj.size <= 67108864) {
        if (objectUrls.size >= 32) {
          const oldest = objectUrls.keys().next().value;
          if (oldest) objectUrls.delete(oldest);
        }
        objectUrls.set(url, obj);
      }
      return url;
    };
    URL.revokeObjectURL = (url) => {
      const key = String(url);
      if (objectUrls.has(key)) {
        setTimeout(() => {
          objectUrls.delete(key);
          try { revokeObjectURL(key); } catch (_) {}
        }, 15000);
        return;
      }
      return revokeObjectURL(url);
    };
    const shouldSkipDup = (key) => {
      const now = Date.now();
      const prev = recent.get(key) || 0;
      if (now - prev < 1500) return true;
      recent.set(key, now);
      setTimeout(() => {
        if (recent.get(key) === now) recent.delete(key);
      }, 2000);
      return false;
    };
    const post = (payload) => {
      const handler = window.webkit?.messageHandlers?.maamDownload;
      if (!handler) return false;
      handler.postMessage(payload);
      return true;
    };
    const sendBlob = (blobUrl, hintName) => {
      if (!window.webkit?.messageHandlers?.maamDownload) return false;
      const token = 'dl_' + Date.now() + '_' + Math.random().toString(36).slice(2);
      (async () => {
        try {
          let blob = objectUrls.get(blobUrl);
          if (!blob) {
            const res = await fetch(blobUrl);
            if (!res.ok) throw new Error('HTTP ' + res.status);
            blob = await res.blob();
          }
          if (blob.size > 268435456) throw new Error('File exceeds 256MB limit');
          post({ action: 'begin', token, filename: hintName || '', mimeType: blob.type || '' });
          const chunkSize = 384 * 1024;
          let offset = 0;
          while (offset < blob.size) {
            const buf = await blob.slice(offset, offset + chunkSize).arrayBuffer();
            const bytes = new Uint8Array(buf);
            let binary = '';
            const step = 0x8000;
            for (let i = 0; i < bytes.length; i += step) {
              binary += String.fromCharCode.apply(null, bytes.subarray(i, i + step));
            }
            post({ action: 'chunk', token, data: btoa(binary) });
            offset += chunkSize;
          }
          post({ action: 'finish', token });
        } catch (e) {
          post({ action: 'fail', token, reason: (e && e.message) ? String(e.message) : 'Failed to read blob' });
        }
      })();
      return true;
    };
    const handleAnchor = (link) => {
      const url = link?.href;
      if (!url) return false;
      const hasDownload = link.hasAttribute('download');
      const isBlob = url.startsWith('blob:');
      const isData = url.startsWith('data:');
      if (!hasDownload && !isBlob && !isData) return false;
      const name = link.download || '';
      if (isBlob) {
        if (shouldSkipDup(url)) return true;
        return sendBlob(url, name);
      }
      if (isData || url.startsWith('https://') || url.startsWith('http://')) {
        if (shouldSkipDup(url)) return true;
        return post({ action: 'url', url, filename: name });
      }
      return false;
    };
    const origClick = HTMLAnchorElement.prototype.click;
    HTMLAnchorElement.prototype.click = function () {
      if (handleAnchor(this)) return;
      return origClick.call(this);
    };
    document.addEventListener('click', (event) => {
      const path = typeof event.composedPath === 'function' ? event.composedPath() : null;
      let link = path ? path.find((el) => el instanceof HTMLAnchorElement && el.hasAttribute('href')) : null;
      if (!link) link = event.target?.closest?.('a[href]');
      if (link instanceof HTMLAnchorElement && handleAnchor(link)) {
        event.preventDefault();
        event.stopPropagation();
      }
    }, true);
  } catch (_) {}
})();
"""#

  var currentMainWebView: WKWebView? { mainWebView }

  private static var safariUserAgent: String {
    if UIDevice.current.userInterfaceIdiom == .pad {
      return "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.3 Safari/605.1.15"
    }
    return "Mozilla/5.0 (iPhone; CPU iPhone OS 18_3 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.3 Mobile/15E148 Safari/604.1"
  }

  init(initialSpec: MobileAccountSessionSpec) {
    self.currentSpec = initialSpec
    super.init(nibName: nil, bundle: nil)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }

  func applyUiAppearance() {
    let style = AccountSessionAppearance.style
    overrideUserInterfaceStyle = style
    if isViewLoaded {
      view.backgroundColor = UIColor.systemBackground
      contentContainer.backgroundColor = UIColor.systemBackground
      windowLoadingCover?.overrideUserInterfaceStyle = style
      updateFloatingBallAppearance()
      setNeedsStatusBarAppearanceUpdate()
    }
  }

  override var preferredStatusBarStyle: UIStatusBarStyle {
    let selected = AccountSessionAppearance.style
    if selected == .dark { return .lightContent }
    if selected == .light { return .darkContent }
    return .default
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    applyUiAppearance()
    setupUI()
    let accountSwitcherGesture = UIScreenEdgePanGestureRecognizer(target: self, action: #selector(handleAccountSwitcherSwipe(_:)))
    accountSwitcherGesture.edges = .right
    view.addGestureRecognizer(accountSwitcherGesture)
    bindSessionSpec(currentSpec)
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    applyUiAppearance()
    PaneWindowLoadingCover.finishBridge(animated: false)
    if pendingDismiss {
      pendingDismiss = false
      if presentingViewController != nil {
        dismiss(animated: true)
      }
    }
  }

  deinit {
    let timer = probeTimer
    let wv = mainWebView
    let pendingDownloads = Array(activeDownloads.values)
    activeDownloads.removeAll()
    jsDownloadLock.lock()
    let jsEntries = Array(jsDownloadSessions.values)
    jsDownloadSessions.removeAll()
    jsDownloadLock.unlock()
    for s in jsEntries {
      try? s.handle.close()
      try? FileManager.default.removeItem(at: s.fileUrl.deletingLastPathComponent())
    }
    let cleanup = {
      timer?.invalidate()
      wv?.configuration.userContentController.removeScriptMessageHandler(forName: "diehaoDesktop")
      wv?.configuration.userContentController.removeScriptMessageHandler(forName: "maamDownload")
      for entry in pendingDownloads {
        if #available(iOS 14.5, *), let wk = entry.download as? WKDownload {
          wk.delegate = nil
          wk.cancel(nil)
        }
        if let file = entry.file {
          try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
        }
      }
    }
    if Thread.isMainThread {
      cleanup()
    } else {
      DispatchQueue.main.async(execute: cleanup)
    }
    AccountSessionCoordinator.shared.detachController(self)
  }

  private func dismissSafely() {
    if isBeingPresented || presentingViewController == nil {
      pendingDismiss = true
    } else {
      dismiss(animated: true)
    }
  }

  private func cancelAllDownloads() {
    let entries = activeDownloads.values
    activeDownloads.removeAll()
    for entry in entries {
      if #available(iOS 14.5, *), let wk = entry.download as? WKDownload {
        wk.delegate = nil
        wk.cancel(nil)
      }
      if let file = entry.file {
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
      }
    }
    jsDownloadLock.lock()
    let jsEntries = Array(jsDownloadSessions.values)
    jsDownloadSessions.removeAll()
    jsDownloadLock.unlock()
    for entry in jsEntries {
      try? entry.handle.close()
      try? FileManager.default.removeItem(at: entry.fileUrl.deletingLastPathComponent())
    }
  }

  private func setupUI() {
    view.backgroundColor = .systemBackground

    // The actual account web page owns the entire content area. Keep the
    // system status bar and safe area, not a redundant application toolbar.
    spinner.hidesWhenStopped = true
    contentContainer.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(contentContainer)

    popupContainer.isHidden = true
    popupContainer.backgroundColor = .systemBackground
    popupContainer.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(popupContainer)

    popupHeader.backgroundColor = .tertiarySystemBackground
    popupHeader.translatesAutoresizingMaskIntoConstraints = false
    popupContainer.addSubview(popupHeader)

    popupDomainLabel.font = .systemFont(ofSize: 13, weight: .medium)
    popupDomainLabel.textColor = .secondaryLabel
    popupDomainLabel.lineBreakMode = .byTruncatingMiddle
    popupDomainLabel.translatesAutoresizingMaskIntoConstraints = false
    popupHeader.addSubview(popupDomainLabel)

    popupCloseButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
    popupCloseButton.addTarget(self, action: #selector(handleClosePopupTapped), for: .touchUpInside)
    popupCloseButton.translatesAutoresizingMaskIntoConstraints = false
    popupHeader.addSubview(popupCloseButton)

    popupWebSlot.translatesAutoresizingMaskIntoConstraints = false
    popupContainer.addSubview(popupWebSlot)

    NSLayoutConstraint.activate([
      contentContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      contentContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      contentContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      contentContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

      popupContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
      popupContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      popupContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      popupContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

      popupHeader.topAnchor.constraint(equalTo: popupContainer.topAnchor),
      popupHeader.leadingAnchor.constraint(equalTo: popupContainer.leadingAnchor),
      popupHeader.trailingAnchor.constraint(equalTo: popupContainer.trailingAnchor),
      popupHeader.heightAnchor.constraint(equalToConstant: 40),

      popupDomainLabel.leadingAnchor.constraint(equalTo: popupHeader.leadingAnchor, constant: 12),
      popupDomainLabel.centerYAnchor.constraint(equalTo: popupHeader.centerYAnchor),
      popupDomainLabel.trailingAnchor.constraint(lessThanOrEqualTo: popupCloseButton.leadingAnchor, constant: -8),

      popupCloseButton.trailingAnchor.constraint(equalTo: popupHeader.trailingAnchor, constant: -12),
      popupCloseButton.centerYAnchor.constraint(equalTo: popupHeader.centerYAnchor),

      popupWebSlot.topAnchor.constraint(equalTo: popupHeader.bottomAnchor),
      popupWebSlot.leadingAnchor.constraint(equalTo: popupContainer.leadingAnchor),
      popupWebSlot.trailingAnchor.constraint(equalTo: popupContainer.trailingAnchor),
      popupWebSlot.bottomAnchor.constraint(equalTo: popupContainer.bottomAnchor),
    ])
    installFloatingBall()
    firstContentTouch.delegate = self
    firstContentTouch.cancelsTouchesInView = false
    firstContentTouch.delaysTouchesBegan = false
    firstContentTouch.delaysTouchesEnded = false
    contentContainer.addGestureRecognizer(firstContentTouch)
  }

  private let floatingBallDiameter: CGFloat = 46
  private let floatingBallEdgeInset: CGFloat = 6

  override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
    super.traitCollectionDidChange(previousTraitCollection)
    if isViewLoaded, previousTraitCollection?.hasDifferentColorAppearance(comparedTo: traitCollection) ?? true {
      updateFloatingBallAppearance()
    }
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    let safe = view.safeAreaLayoutGuide.layoutFrame
    let diameter = floatingBallDiameter
    let edgeOffset = diameter / 2 + floatingBallEdgeInset
    let x = ballOnRight ? safe.maxX - edgeOffset : safe.minX + edgeOffset
    let y = min(safe.maxY - diameter/2 - 12, max(safe.minY + diameter/2 + 12, safe.minY + safe.height * ballY))
    floatingBall.bounds = CGRect(x: 0, y: 0, width: diameter, height: diameter)
    let target = ballCenter ?? CGPoint(x: x, y: y)
    floatingBall.center = CGPoint(x: min(safe.maxX - edgeOffset, max(safe.minX + edgeOffset, target.x)),
                                  y: min(safe.maxY - diameter/2 - 12, max(safe.minY + diameter/2 + 12, target.y)))
    floatingBall.layer.shadowPath = UIBezierPath(ovalIn: floatingBall.bounds).cgPath
  }

  private func updateFloatingBallAppearance() {
    // Keep a clear glass sphere with a visible contrast ring in both themes.
    let style = AccountSessionAppearance.style
    let dark = style == .dark || (style == .unspecified && traitCollection.userInterfaceStyle == .dark)
    var config: UIButton.Configuration
    if #available(iOS 26.0, *) {
      config = .glass()
    } else {
      config = .plain()
      config.background.visualEffect = UIBlurEffect(style: .systemMaterial)
      config.background.cornerRadius = floatingBallDiameter / 2
    }
    config.cornerStyle = .capsule
    config.image = nil
    config.contentInsets = .zero
    config.baseForegroundColor = dark ? .white : UIColor(red: 0.09, green: 0.22, blue: 0.35, alpha: 1)
    floatingBall.configuration = config
    floatingBall.alpha = 1
    floatingBall.layer.cornerRadius = floatingBallDiameter / 2
    floatingBall.layer.masksToBounds = false
    floatingBall.layer.backgroundColor = (dark ? UIColor(white: 0.11, alpha: 0.80) : UIColor(white: 1, alpha: 0.78)).cgColor
    floatingBall.layer.borderColor = (dark ? UIColor.white.withAlphaComponent(0.50) : UIColor(white: 0.16, alpha: 0.44)).cgColor
    floatingBall.layer.borderWidth = 1
    floatingBall.layer.shadowColor = UIColor.black.cgColor
    floatingBall.layer.shadowOpacity = dark ? 0.45 : 0.25
    floatingBall.layer.shadowRadius = 6
    floatingBall.layer.shadowOffset = CGSize(width: 0, height: 2)
  }

  private func installFloatingBall() {
    updateFloatingBallAppearance()
    floatingBall.accessibilityLabel = AccountSessionLanguage.text("窗口操作", "Window actions", "ウィンドウ操作", "창 작업")
    floatingBall.addAction(UIAction { [weak self] _ in self?.showWindowControls() }, for: .touchUpInside)
    let drag = UIPanGestureRecognizer(target: self, action: #selector(moveFloatingBall(_:)))
    floatingBall.addGestureRecognizer(drag)
    view.addSubview(floatingBall)
  }

  @objc private func moveFloatingBall(_ gesture: UIPanGestureRecognizer) {
    let safe = view.safeAreaLayoutGuide.layoutFrame
    switch gesture.state {
    case .began:
      ballStart = floatingBall.center
    case .changed:
      let delta = gesture.translation(in: view)
      let edgeOffset = floatingBallDiameter / 2 + floatingBallEdgeInset
      let yOffset = floatingBallDiameter / 2 + 12
      ballCenter = CGPoint(x: min(safe.maxX-edgeOffset,max(safe.minX+edgeOffset,ballStart.x+delta.x)),
                           y: min(safe.maxY-yOffset,max(safe.minY+yOffset,ballStart.y+delta.y)))
      view.setNeedsLayout()
      view.layoutIfNeeded()
    case .ended, .cancelled:
      ballOnRight = floatingBall.center.x >= safe.midX
      ballY = (floatingBall.center.y-safe.minY)/max(1,safe.height)
      ballCenter = nil
      UIView.animate(withDuration: 0.22, delay: 0, options: [.beginFromCurrentState, .curveEaseOut]) {
        self.view.setNeedsLayout()
        self.view.layoutIfNeeded()
      }
    default: break
    }
  }

  func bindSessionSpec(_ spec: MobileAccountSessionSpec) {
    if mainWebView != nil {
      persistLegacyCookiesIfNeeded()
    }
    beginWindowLoading()
    currentSpec = spec
    showWindowControls(expanded:false)
    committedSent = false
    consecutiveLoggedOutCount = 0
    capturedTypedIdentity = ""
    staleResetDone = false
    hasConfirmedAuth = false
    backButton.setTitle(AccountSessionLanguage.text("← 返回", "← Back", "← 戻る", "← 뒤로"), for: .normal)
    reloadButton.setTitle(AccountSessionLanguage.text("刷新", "Refresh", "更新", "새로 고침"), for: .normal)
    popupCloseButton.setTitle(AccountSessionLanguage.text("关闭弹窗", "Close", "ポップアップを閉じる", "팝업 닫기"), for: .normal)
    titleLabel.text = AccountSessionLanguage.localizeTitle("\(spec.providerName) · \(spec.alias)")

    closePopupWebView()
    cancelAllDownloads()
    pendingDismiss = false
    probeTimer?.invalidate()
    mainWebView?.configuration.userContentController.removeScriptMessageHandler(forName: "diehaoDesktop")
    mainWebView?.configuration.userContentController.removeScriptMessageHandler(forName: "maamDownload")
    mainWebView?.removeFromSuperview()
    mainWebView = nil

    guard let uuid = UUID(uuidString: spec.uuid) else {
      AccountSessionCoordinator.shared.emitSessionFailed(
        spec: spec,
        reason: AccountSessionLanguage.text("iOS 多资料隔离初始化失败", "Failed to initialize iOS isolated profile", "iOS の独立プロファイルを初期化できませんでした", "iOS 독립 프로필을 초기화하지 못했습니다")
      )
      dismissSafely()
      return
    }

    let dataStore: WKWebsiteDataStore
    if #available(iOS 17.0, *) {
      let persistentStore = WKWebsiteDataStore(forIdentifier: uuid)
      if let proxyRaw = spec.proxyUrl, !proxyRaw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        guard let proxyCfg = Self.buildHttpConnectProxyConfig(raw: proxyRaw) else {
          AccountSessionCoordinator.shared.emitSessionFailed(
            spec: spec,
            reason: AccountSessionLanguage.text("iOS WebView 无法应用账号代理", "iOS WebView could not apply the account proxy", "iOS WebView でアカウントのプロキシを適用できません", "iOS WebView에서 계정 프록시를 적용할 수 없습니다")
          )
          dismissSafely()
          return
        }
        persistentStore.proxyConfigurations = [proxyCfg]
      } else {
        persistentStore.proxyConfigurations = []
      }
      dataStore = persistentStore
    } else {
      if let proxyRaw = spec.proxyUrl, !proxyRaw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        AccountSessionCoordinator.shared.emitSessionFailed(
          spec: spec,
          reason: AccountSessionLanguage.text("网页账号代理需要 iOS 17 或更新版本", "Web account proxies require iOS 17 or later", "Web アカウントのプロキシは iOS 17 以降が必要です", "웹 계정 프록시에는 iOS 17 이상이 필요합니다")
        )
        dismissSafely()
        return
      }
      dataStore = WKWebsiteDataStore.nonPersistent()
    }

    let config = WKWebViewConfiguration()
    config.websiteDataStore = dataStore
    config.allowsInlineMediaPlayback = true
    config.mediaTypesRequiringUserActionForPlayback = []
    config.preferences.javaScriptCanOpenWindowsAutomatically = true
    if #available(iOS 14.0, *) {
      config.defaultWebpagePreferences.allowsContentJavaScript = true
      if UIDevice.current.userInterfaceIdiom == .pad {
        config.defaultWebpagePreferences.preferredContentMode = .desktop
      }
    } else {
      config.preferences.javaScriptEnabled = true
    }
    config.userContentController.add(WeakScriptMessageProxy(self), name: "diehaoDesktop")
    config.userContentController.add(WeakScriptMessageProxy(self), name: "maamDownload")
    if spec.providerId != "perplexity" {
      config.userContentController.addUserScript(
        WKUserScript(source: Self.hookInitScript, injectionTime: .atDocumentStart, forMainFrameOnly: true)
      )
    }
    config.userContentController.addUserScript(
      WKUserScript(source: Self.downloadBridgeScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
    )
    if spec.providerId == "muse" {
      config.userContentController.addUserScript(
        WKUserScript(source: Self.localizedMuseRemoteTouchScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
      )
    }
    if let tzScript = spec.timezoneInitScript, !tzScript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      config.userContentController.addUserScript(
        WKUserScript(source: tzScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
      )
    }
    if let bridgeScript = spec.desktopBridgeScript, !bridgeScript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      config.userContentController.addUserScript(
        WKUserScript(source: bridgeScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
      )
    }

    let wv = WKWebView(frame: .zero, configuration: config)
    wv.underPageBackgroundColor = .secondarySystemBackground
    wv.navigationDelegate = self
    wv.uiDelegate = self
    wv.allowsBackForwardNavigationGestures = true
    wv.customUserAgent = Self.safariUserAgent
    wv.translatesAutoresizingMaskIntoConstraints = false
    contentContainer.addSubview(wv)
    NSLayoutConstraint.activate([
      wv.topAnchor.constraint(equalTo: contentContainer.topAnchor),
      wv.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
      wv.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
      wv.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),
    ])
    mainWebView = wv
    if let cover = windowLoadingCover { contentContainer.bringSubviewToFront(cover) }

    if let entryUrl = URL(string: spec.entryUrl) {
      spinner.startAnimating()
      if #available(iOS 17.0, *) {
        let uuid = spec.uuid
        let switchSeq = spec.switchSeq
        let viewInstanceId = spec.viewInstanceId
        dataStore.httpCookieStore.getAllCookies { [weak self, weak wv] existing in
          DispatchQueue.main.async {
            guard let self = self, let wv = wv, self.mainWebView === wv else { return }
            guard AccountSessionCoordinator.shared.isCurrent(switchSeq, viewInstanceId) else { return }
            let savedCookies = existing.isEmpty ? LegacyCookieVault.shared.loadCookies(uuid: uuid) : []
            if savedCookies.isEmpty {
              wv.load(URLRequest(url: entryUrl))
            } else {
              let group = DispatchGroup()
              for cookie in savedCookies {
                group.enter()
                dataStore.httpCookieStore.setCookie(cookie) {
                  group.leave()
                }
              }
              group.notify(queue: .main) { [weak self, weak wv] in
                guard let self = self, let wv = wv, self.mainWebView === wv else { return }
                guard AccountSessionCoordinator.shared.isCurrent(switchSeq, viewInstanceId) else { return }
                wv.load(URLRequest(url: entryUrl))
              }
            }
          }
        }
      } else {
        let savedCookies = LegacyCookieVault.shared.loadCookies(uuid: spec.uuid)
        if savedCookies.isEmpty {
          wv.load(URLRequest(url: entryUrl))
        } else {
          let group = DispatchGroup()
          for cookie in savedCookies {
            group.enter()
            dataStore.httpCookieStore.setCookie(cookie) {
              group.leave()
            }
          }
          group.notify(queue: .main) { [weak self, weak wv] in
            guard let self = self, let wv = wv, self.mainWebView === wv else { return }
            guard AccountSessionCoordinator.shared.isCurrent(spec.switchSeq, spec.viewInstanceId) else { return }
            wv.load(URLRequest(url: entryUrl))
          }
        }
      }
    }

    if spec.providerId != "perplexity" {
      probeTimer = Timer.scheduledTimer(withTimeInterval: 1.1, repeats: true) { [weak self] _ in self?.runProbeTick() }
    }
  }

  private func persistLegacyCookiesIfNeeded() {
    guard let cookieStore = mainWebView?.configuration.websiteDataStore.httpCookieStore else {
      return
    }
    let uuid = currentSpec.uuid
    cookieStore.getAllCookies { cookies in
      if !cookies.isEmpty {
        LegacyCookieVault.shared.saveCookies(uuid: uuid, cookies: cookies)
      }
    }
  }

  func revealCommittedSession(switchSeq: UInt64, viewInstanceId: UInt64, title: String) {
    guard currentSpec.switchSeq == switchSeq, currentSpec.viewInstanceId == viewInstanceId else {
      return
    }
    titleLabel.text = AccountSessionLanguage.localizeTitle(title)
  }

  func closeFromManager() {
    if NativeManagerChrome.parked === self { NativeManagerChrome.parked = nil }
    persistLegacyCookiesIfNeeded()
    probeTimer?.invalidate()
    probeTimer = nil
    closePopupWebView()
    cancelAllDownloads()
    mainWebView?.stopLoading()
    if presentingViewController != nil {
      dismiss(animated: true)
    }
  }

  private func isDesktopActionReadOnly(tool: String, args: [String: Any]?) -> Bool {
    switch tool.lowercased() {
    case "desktop_ui_tree", "desktop_screenshot", "desktop_browser":
      return true
    case "desktop_file":
      let action = (args?["action"] as? String ?? "read").lowercased()
      return action != "write"
    case "desktop_clipboard":
      let action = (args?["action"] as? String ?? "read").lowercased()
      return action == "read"
    default:
      return false
    }
  }

  private func parseDesktopActionBatch(_ rawJson: String) -> (allReadOnly: Bool, summary: String)? {
    guard let data = rawJson.trimmingCharacters(in: .whitespacesAndNewlines).data(using: .utf8),
          let parsed = try? JSONSerialization.jsonObject(with: data) else {
      return nil
    }
    let items: [[String: Any]]
    if let arr = parsed as? [[String: Any]] {
      items = arr
    } else if let obj = parsed as? [String: Any] {
      items = [obj]
    } else {
      return nil
    }
    guard !items.isEmpty, items.count <= 6 else { return nil }

    var allReadOnly = true
    var lines: [String] = []
    for item in items {
      let rawTool = (item["tool"] as? String) ?? (item["name"] as? String) ?? ""
      let tool = rawTool.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !tool.isEmpty else { return nil }
      let args = (item["args"] as? [String: Any]) ?? (item["arguments"] as? [String: Any])
      if !isDesktopActionReadOnly(tool: tool, args: args) {
        allReadOnly = false
      }
      let target = ((item["target"] as? String) ?? (item["device"] as? String) ?? (item["host"] as? String) ?? "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
      let detail: String
      switch tool.lowercased() {
      case "desktop_shell":
        detail = String(((args?["command"] as? String) ?? "").prefix(120))
      case "desktop_file", "desktop_send_file":
        detail = String(((args?["path"] as? String) ?? "").prefix(120))
      case "desktop_open":
        detail = String(((args?["target"] as? String) ?? "").prefix(120))
      default:
        detail = ""
      }
      let head = target.isEmpty ? tool : "\(tool) @ \(target)"
      lines.append(detail.isEmpty ? "• \(head)" : "• \(head): \(detail)")
    }
    return (allReadOnly, lines.joined(separator: "\n"))
  }

  private func notifyDesktopActionRejected(requestId: String) {
    let reqData = (try? JSONSerialization.data(withJSONObject: [requestId])) ?? Data("[\"\"]".utf8)
    let reqArrStr = String(data: reqData, encoding: .utf8) ?? "[\"\"]"
    let payload: [String: Any] = [
      "ok": false,
      "hostName": AccountSessionLanguage.text("本机", "Local", "このデバイス", "이 기기"),
      "summaryText": AccountSessionLanguage.text("用户已拒绝在远程电脑执行该操作", "User declined remote desktop action", "ユーザーがリモート操作を拒否しました", "사용자가 원격 작업을 거부했습니다"),
    ]
    let payloadData = (try? JSONSerialization.data(withJSONObject: payload)) ?? Data("{}".utf8)
    let payloadStr = String(data: payloadData, encoding: .utf8) ?? "{}"
    let js = "window.__diehaoOnDesktopResult && window.__diehaoOnDesktopResult((\(reqArrStr))[0], \(payloadStr));"
    mainWebView?.evaluateJavaScript(js, completionHandler: nil)
  }

  func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
    if message.name == "maamDownload" {
      handleJsDownloadMessage(message.body, webView: message.webView)
      return
    }
    guard message.name == "diehaoDesktop" else { return }
    guard let bodyStr = message.body as? String,
          let data = bodyStr.data(using: .utf8),
          let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let requestId = dict["requestId"] as? String,
          let rawJson = dict["rawJson"] as? String else {
      return
    }
    guard let parsed = parseDesktopActionBatch(rawJson) else {
      DispatchQueue.main.async { [weak self] in
        self?.notifyDesktopActionRejected(requestId: requestId)
      }
      return
    }
    let spec = currentSpec
    if parsed.allReadOnly {
      AccountSessionCoordinator.shared.emitDesktopActionRequested(
        spec: spec,
        requestId: requestId,
        rawJson: rawJson,
        approvedByUser: false
      )
      return
    }
    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.viewIfLoaded?.window != nil else {
        self?.notifyDesktopActionRejected(requestId: requestId)
        return
      }
      let alert = UIAlertController(
        title: AccountSessionLanguage.text("确认远程执行电脑操作", "Confirm Remote Desktop Action", "リモートコンピュータの操作を確認", "원격 컴퓨터 작업 확인"),
        message: parsed.summary,
        preferredStyle: .alert
      )
      alert.addAction(UIAlertAction(
        title: AccountSessionLanguage.text("拒绝", "Deny", "拒否", "거부"),
        style: .cancel
      ) { [weak self] _ in
        self?.notifyDesktopActionRejected(requestId: requestId)
      })
      alert.addAction(UIAlertAction(
        title: AccountSessionLanguage.text("允许执行", "Allow", "実行を許可", "실행 허용"),
        style: .destructive
      ) { _ in
        AccountSessionCoordinator.shared.emitDesktopActionRequested(
          spec: spec,
          requestId: requestId,
          rawJson: rawJson,
          approvedByUser: true
        )
      })
      if self.presentedViewController == nil && !self.isBeingDismissed && !self.isBeingPresented {
        self.present(alert, animated: true)
      } else {
        AccountSessionCoordinator.shared.emitDesktopActionRequested(
          spec: spec,
          requestId: requestId,
          rawJson: rawJson,
          approvedByUser: false
        )
      }
    }
  }

  // Observe only touches inside the page. Declining recognition lets WebKit
  // handle the very first link, text field or scroll normally.
  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
    guard gestureRecognizer === firstContentTouch else { return true }
    if windowDock != nil { hideDock() }
    return false
  }

  private func hideDock() {
    actionsColumn?.removeFromSuperview()
    windowDock?.removeFromSuperview()
    windowDock = nil
    floatingBall.isHidden = false
  }

  private func showWindowControls(expanded:Bool = true) {
    hideDock()
    floatingBall.isHidden = expanded
    let tabs = DiehaoTabBar()
    windowDock = tabs
    tabs.configure(labels:[AccountSessionLanguage.text("账号", "Accounts", "アカウント", "계정"),AccountSessionLanguage.text("窗口", "Window", "ウィンドウ", "창"),AccountSessionLanguage.text("设置", "Settings", "設定", "설정")],selected:1)
    tabs.onPick = { [weak self] index in
      if index == 1 { self?.showWindowControls(expanded:false) }
      else { self?.leaveWindow(settings:index == 2) }
    }
    tabs.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(tabs)
    NSLayoutConstraint.activate([
      tabs.leadingAnchor.constraint(equalTo:view.leadingAnchor),
      tabs.trailingAnchor.constraint(equalTo:view.trailingAnchor),
      tabs.bottomAnchor.constraint(equalTo:view.bottomAnchor),
      tabs.topAnchor.constraint(equalTo:view.safeAreaLayoutGuide.bottomAnchor,constant:-72)
    ])
    guard expanded else { return }
    let column = UIStackView()
    actionsColumn = column
    column.axis = .vertical
    column.alignment = .center
    column.spacing = 9
    column.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(column)
    let safe = view.safeAreaLayoutGuide
    let width = column.widthAnchor.constraint(equalToConstant: 340)
    width.priority = .defaultHigh
    NSLayoutConstraint.activate([width, column.widthAnchor.constraint(lessThanOrEqualTo:safe.widthAnchor,constant:-24),
      column.centerXAnchor.constraint(equalTo:safe.centerXAnchor),
      column.bottomAnchor.constraint(equalTo:tabs.topAnchor,constant:-6)])
    let tools = UIStackView()
    tools.distribution = .fillEqually
    tools.spacing = 6
    column.addArrangedSubview(tools)
    tools.widthAnchor.constraint(equalTo:column.widthAnchor).isActive = true
    tools.heightAnchor.constraint(equalToConstant:46).isActive = true
    func item(_ row:UIStackView, _ cn:String, _ en:String, _ ja:String, _ ko:String, _ icon:String, _ action:@escaping (AccountWebViewController)->Void) {
      var c = UIButton.Configuration.plain()
      if #available(iOS 26.0, *) { c = .glass() }
      else { c.background.visualEffect = UIBlurEffect(style:.systemMaterial) }
      c.cornerStyle = .capsule
      c.title = AccountSessionLanguage.text(cn,en,ja,ko)
      c.image = UIImage(systemName:icon)
      c.imagePlacement = .leading
      c.imagePadding = 4
      c.contentInsets = .zero
      c.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
        var a = attrs
        a.font = UIFont.systemFont(ofSize:14,weight:.medium)
        return a
      }
      c.baseForegroundColor = .label
      let button = UIButton(configuration:c)
      button.addAction(UIAction { [weak self] _ in
        guard let self = self else { return }
        self.showWindowControls(expanded:false)
        action(self)
      },for:.touchUpInside)
      row.addArrangedSubview(button)
    }
    item(tools,"返回","Back","戻る","뒤로","arrow.uturn.backward") { vc in
      if let web = vc.mainWebView, vc.popupContainer.isHidden, web.canGoBack { web.goBack() }
      else { vc.handleBackTapped() }
    }
    item(tools,"刷新","Reload","更新","새로 고침","arrow.clockwise") { $0.handleReloadTapped() }
    item(tools,"切号","Switch","切り替え","계정 전환","person.2") { $0.openSwitcher() }
    if expanded && !UIAccessibility.isReduceMotionEnabled {
      column.transform = CGAffineTransform(translationX:0,y:32)
      UIView.animate(withDuration:0.2) { column.transform = .identity }
    }
  }

  @objc private func handleAccountSwitcherSwipe(_ recognizer: UIScreenEdgePanGestureRecognizer) {
    let distance = -recognizer.translation(in:view).x
    switch recognizer.state {
    case .began:
      guard !floatingBall.isHidden,popupContainer.isHidden,presentedViewController == nil,!isBeingDismissed else { return }
      if NativeManagerChrome.beginWindowDrawer(self) { NativeManagerChrome.updateWindowDrawer(self,distance:distance) }
    case .changed:
      NativeManagerChrome.updateWindowDrawer(self,distance:distance)
    case .ended,.cancelled,.failed:
      NativeManagerChrome.endWindowDrawer(self,distance:distance,velocity:-recognizer.velocity(in:view).x,cancelled:recognizer.state != .ended)
    default: break
    }
  }

  private func openSwitcher() {
    guard popupContainer.isHidden, presentedViewController == nil, !isBeingDismissed else { return }
    NativeManagerChrome.windowHost = self
    AccountSessionCoordinator.shared.showAccountSwitcher()
  }

  // A tab change is not a session change. Keep the same view hierarchy and
  // scroll position until another session supersedes this one.
  private func parkWindow(settings:Bool) {
    guard let presenter = presentingViewController, !isBeingDismissed,
          !isBeingPresented, presentedViewController == nil else { return }
    resumePresenter = presenter
    NativeManagerChrome.parked = self
    view.endEditing(true)
    mainWebView?.pauseAllMediaPlayback(completionHandler:nil)
    popupWebView?.pauseAllMediaPlayback(completionHandler:nil)
    probeTimer?.invalidate()
    probeTimer = nil
    hideDock()
    dismiss(animated:false) {
      AccountSessionCoordinator.shared.showManagerHome(settings:settings)
    }
  }

  private weak var resumePresenter: UIViewController?
  func resumeWindow(provider:String,uuid:String) -> Bool {
    guard NativeManagerChrome.parked === self,
          currentSpec.providerId == provider, currentSpec.uuid == uuid.lowercased(),
          AccountSessionCoordinator.shared.isCurrent(currentSpec.switchSeq,currentSpec.viewInstanceId),
          let host = resumePresenter,host.viewIfLoaded?.window != nil,
          host.presentedViewController == nil, !host.isBeingDismissed, !isBeingDismissed,
          mainWebView != nil else { return false }
    NativeManagerChrome.parked = nil
    resumePresenter = nil
    showWindowControls(expanded:false)
    probeTimer?.invalidate()
    if currentSpec.providerId != "perplexity" {
      probeTimer = Timer.scheduledTimer(withTimeInterval:1.1,repeats:true) { [weak self] _ in self?.runProbeTick() }
    }
    host.present(self,animated:false)
    return true
  }

  override func didReceiveMemoryWarning() {
    super.didReceiveMemoryWarning()
    if NativeManagerChrome.parked === self {
      NativeManagerChrome.parked = nil
      AccountSessionCoordinator.shared.emitActivityClosed(spec:currentSpec)
      closeFromManager()
    }
  }

  func leaveWindow(settings:Bool, completion:(()->Void)? = nil) {
    if completion == nil { parkWindow(settings:settings); return }
    persistLegacyCookiesIfNeeded()
    probeTimer?.invalidate()
    probeTimer = nil
    cancelAllDownloads()
    AccountSessionCoordinator.shared.emitActivityClosed(spec:currentSpec)
    dismiss(animated:false) {
      if let completion = completion { completion() }
      else { AccountSessionCoordinator.shared.showManagerHome(settings:settings) }
    }
  }

  @objc private func handleBackTapped() {
    if !popupContainer.isHidden {
      closePopupWebView()
      return
    }
    persistLegacyCookiesIfNeeded()
    probeTimer?.invalidate()
    probeTimer = nil
    cancelAllDownloads()
    let spec = currentSpec
    AccountSessionCoordinator.shared.emitActivityClosed(spec: spec)
    dismiss(animated: true) {
      AccountSessionCoordinator.shared.showManagerHome()
    }
  }

  @objc private func handleReloadTapped() {
    if let popup = popupWebView, !popupContainer.isHidden {
      popup.reload()
    } else {
      mainWebView?.reload()
    }
  }

  @objc private func handleClosePopupTapped() {
    closePopupWebView()
  }

  private func closePopupWebView() {
    if let popup = popupWebView,
       popup.configuration.userContentController !== mainWebView?.configuration.userContentController {
      popup.configuration.userContentController.removeScriptMessageHandler(forName: "maamDownload")
    }
    popupWebView?.stopLoading()
    popupWebView?.removeFromSuperview()
    popupWebView = nil
    popupCommitted = false
    popupContainer.isHidden = true
  }

  private func safeFrameRequestUrl(_ frame: WKFrameInfo?) -> URL? {
    guard let frameObj = frame as NSObject? else { return nil }
    guard let rawReq = frameObj.value(forKey: "request") else { return nil }
    if let urlReq = rawReq as? URLRequest {
      return urlReq.url
    }
    if let nsReq = rawReq as? NSURLRequest {
      return nsReq.url
    }
    return nil
  }

  func webView(
    _ webView: WKWebView,
    decidePolicyFor navigationAction: WKNavigationAction,
    decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
  ) {
    guard let url = navigationAction.request.url else {
      decisionHandler(.allow)
      return
    }
    let scheme = url.scheme?.lowercased() ?? ""
    let targetIsAllowed = AccountSessionCoordinator.shared.hostMatchesAllowed(url, allowedHosts: currentSpec.allowedHosts)
    let resolveSourceIsAllowed: () -> Bool = { [weak self, weak webView] in
      guard let self else { return false }
      let sourceFrame = (navigationAction as NSObject).value(forKey: "sourceFrame") as? WKFrameInfo
      let sourceUrl = self.safeFrameRequestUrl(sourceFrame)
      let isPopupInitialFromAllowed = webView === self.popupWebView
        && !self.popupCommitted
        && (sourceUrl == nil || sourceUrl?.absoluteString == "about:blank")
        && AccountSessionCoordinator.shared.hostMatchesAllowed(self.mainWebView?.url, allowedHosts: self.currentSpec.allowedHosts)
      return isPopupInitialFromAllowed || AccountSessionCoordinator.shared.hostMatchesAllowed(
        sourceUrl, allowedHosts: self.currentSpec.allowedHosts
      )
    }
    let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
    if #available(iOS 14.5, *),
       (navigationAction.shouldPerformDownload || (isMainFrame && shouldTreatUrlAsDirectDownload(url, isPopup: webView === popupWebView))),
       (scheme == "https" || scheme == "blob" || scheme == "data"),
       targetIsAllowed || resolveSourceIsAllowed() {
      decisionHandler(.download)
      return
    }
    let abs = url.absoluteString
    if abs == "about:blank" || abs.hasPrefix("about:srcdoc") || abs.hasPrefix("blob:null/") || abs.hasPrefix("blob:https://") {
      decisionHandler(.allow)
      return
    }
    if !isMainFrame {
      let policy: WKNavigationActionPolicy =
        (scheme == "https" || scheme == "http" || scheme == "about" || scheme == "blob" || scheme == "data") ? .allow : .cancel
      decisionHandler(policy)
      return
    }
    if scheme != "https" {
      if webView === popupWebView && !popupCommitted {
        closePopupWebView()
      }
      decisionHandler(.cancel)
      return
    }
    if AccountSessionCoordinator.shared.isGoogleOAuthHost(url) && !currentSpec.allowedHosts.contains("*") {
      if currentSpec.providerId == "perplexity" {
        if webView === popupWebView { closePopupWebView() }
        showPerplexityLoginHint()
        decisionHandler(.cancel)
        return
      }
      if currentSpec.providerId != "muse" {
        if webView === popupWebView {
          closePopupWebView()
        }
        AccountSessionCoordinator.shared.emitExternalAuthUnavailable(
          spec: currentSpec,
          reason: AccountSessionLanguage.text("iOS 内置窗口暂不支持 Google OAuth，请使用 Chrome 登录后导入 Cookie", "Google OAuth is unavailable in embedded iOS WebView. Sign in via Chrome and import cookies.", "iOS の内蔵画面では Google OAuth に未対応です。Chrome でログインして Cookie をインポートしてください。", "iOS 내장 화면에서는 Google OAuth를 지원하지 않습니다. Chrome에서 로그인한 후 쿠키를 가져오세요."),
          url: url.absoluteString
        )
        decisionHandler(.cancel)
        return
      }
    }
    if targetIsAllowed
      || (currentSpec.providerId == "muse" && AccountSessionCoordinator.shared.isGoogleAuthSupportHost(url)) {
      if webView === popupWebView, let host = url.host {
        popupDomainLabel.text = "🔒 \(host)"
      }
      decisionHandler(.allow)
      return
    }
    if navigationAction.request.httpMethod == "GET",
       (navigationAction.navigationType == .linkActivated || navigationAction.navigationType == .other),
       resolveSourceIsAllowed() {
      decisionHandler(.allow)
      return
    }
    if webView === popupWebView && !popupCommitted {
      closePopupWebView()
    }
    decisionHandler(.cancel)
  }

  func webView(
    _ webView: WKWebView,
    decidePolicyFor navigationResponse: WKNavigationResponse,
    decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void
  ) {
    let response = navigationResponse.response
    let http = response as? HTTPURLResponse
    let disposition = http?.value(forHTTPHeaderField: "Content-Disposition")?
      .split(separator: ";", maxSplits: 1).first?.trimmingCharacters(in: .whitespacesAndNewlines)
    let isAttachment = disposition?.caseInsensitiveCompare("attachment") == .orderedSame
    let targetIsAllowed = AccountSessionCoordinator.shared.hostMatchesAllowed(
      response.url, allowedHosts: currentSpec.allowedHosts
    )
    let pageIsAllowed = AccountSessionCoordinator.shared.hostMatchesAllowed(
      webView.url, allowedHosts: currentSpec.allowedHosts
    )
    let isGoogleAuthSupport =
      currentSpec.providerId == "muse" && AccountSessionCoordinator.shared.isGoogleAuthSupportHost(response.url)
    let mime = response.mimeType?.lowercased() ?? ""
    let isHtmlMime = mime == "text/html" || mime == "application/xhtml+xml"
    let externalNonHtml = navigationResponse.isForMainFrame && !targetIsAllowed && !isGoogleAuthSupport && !mime.isEmpty && !isHtmlMime
    let directMediaResponse = navigationResponse.isForMainFrame && (
      shouldTreatUrlAsDirectDownload(response.url, isPopup: webView === popupWebView) ||
      (webView === popupWebView && !mime.isEmpty && !isHtmlMime && (mime.hasPrefix("image/") || mime.hasPrefix("video/") || mime.hasPrefix("audio/") || mime == "application/pdf"))
    )
    let isDownload = navigationResponse.isForMainFrame
      ? (isAttachment || !navigationResponse.canShowMIMEType || externalNonHtml || directMediaResponse)
      : (isAttachment && (targetIsAllowed || pageIsAllowed))
    let scheme = response.url?.scheme?.lowercased() ?? ""
    if #available(iOS 14.5, *), isDownload, (200..<300).contains(http?.statusCode ?? 200),
       (scheme == "https" || scheme == "blob" || scheme == "data") {
      decisionHandler(.download)
    } else if navigationResponse.isForMainFrame, scheme == "https",
              !targetIsAllowed,
              !isGoogleAuthSupport {
      if webView === popupWebView && !popupCommitted {
        closePopupWebView()
      }
      decisionHandler(.cancel)
    } else {
      decisionHandler(.allow)
    }
  }

  func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
    if webView === mainWebView, windowLoadingCover != nil {
      loadingCommitted = false
      readinessChecks = 0
    }
  }

  func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
    if webView === popupWebView {
      popupCommitted = true
      popupContainer.isHidden = false
      view.bringSubviewToFront(floatingBall)
      return
    }
    guard webView === mainWebView else { return }
    guard let url = webView.url, url.absoluteString != "about:blank" else { return }
    loadingCommitted = true
    scheduleWindowReadinessCheck(webView)
    if !committedSent && AccountSessionCoordinator.shared.hostMatchesAllowed(url, allowedHosts: currentSpec.allowedHosts) {
      committedSent = true
      AccountSessionCoordinator.shared.emitPageCommitVisible(spec: currentSpec, url: url.absoluteString)
    }
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    if webView === mainWebView {
      spinner.stopAnimating()
      scheduleWindowReadinessCheck(webView)
      persistLegacyCookiesIfNeeded()
      runProbeTick()
    }
    if currentSpec.providerId == "muse", AccountSessionCoordinator.shared.isGoogleOAuthHost(webView.url) {
      let checkJs = "(() => { const t = (document.body?.innerText || '').toLowerCase(); return t.includes('disallowed_useragent') || t.includes('403. that’s an error') || t.includes(\"403. that's an error\"); })()"
      webView.evaluateJavaScript(checkJs) { [weak self] result, _ in
        guard let self = self, (result as? Bool) == true else { return }
        DispatchQueue.main.async {
          if webView === self.popupWebView {
            self.closePopupWebView()
          }
          AccountSessionCoordinator.shared.emitExternalAuthUnavailable(
            spec: self.currentSpec,
            reason: AccountSessionLanguage.text("Google 安全策略禁止内置页授权，请改用邮箱/验证码登录，或在电脑端登录后同步登录态", "Google blocks embedded WebView sign-in. Use email/code login or sync your session from desktop.", "Google のセキュリティポリシーにより埋め込み画面で認証できません。メールまたは確認コードでログインするか、デスクトップでログインしてセッションを同期してください。", "Google 보안 정책으로 내장 화면에서 인증할 수 없습니다. 이메일 또는 인증 코드로 로그인하거나 데스크톱에서 로그인하여 세션을 동기화하세요."),
            url: nil
          )
        }
      }
    }
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    DispatchQueue.main.async { [weak self, weak webView] in
      guard let self = self, let webView = webView else { return }
      if webView === self.popupWebView {
        self.closePopupWebView()
        return
      }
      guard webView === self.mainWebView else { return }
      let now = Date().timeIntervalSince1970
      guard now - self.lastProcessTerminateReloadAt >= 2.0 else { return }
      self.lastProcessTerminateReloadAt = now
      self.beginWindowLoading()
      self.spinner.startAnimating()
      if webView.url != nil {
        webView.reload()
      } else if let entry = URL(string: self.currentSpec.entryUrl) {
        webView.load(URLRequest(url: entry))
      }
    }
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
    handleLoadError(webView, error: error)
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
    handleLoadError(webView, error: error)
  }

  private func handleLoadError(_ webView: WKWebView, error: Error) {
    let nsErr = error as NSError
    if webView === popupWebView {
      if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled {
        return
      }
      if nsErr.domain == "WebKitErrorDomain" && nsErr.code == 102 {
        return
      }
      if !popupCommitted {
        closePopupWebView()
      }
      return
    }
    guard webView === mainWebView else { return }
    spinner.stopAnimating()
    if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled {
      return
    }
    if nsErr.domain == "WebKitErrorDomain" && nsErr.code == 102 {
      return
    }
    windowLoadingCover?.showRetry { [weak self] in self?.retryWindowLoading() }
    if !committedSent {
      AccountSessionCoordinator.shared.emitSessionFailed(
        spec: currentSpec,
        reason: AccountSessionLanguage.text("页面加载失败: \(nsErr.localizedDescription)", "Page load failed: \(nsErr.localizedDescription)", "ページの読み込み失敗: \(nsErr.localizedDescription)", "페이지 로드 실패: \(nsErr.localizedDescription)")
      )
    }
  }

  private func showDownloadMessage(title: String, message: String) {
    guard viewIfLoaded?.window != nil, !isBeingDismissed, presentedViewController == nil else { return }
    let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: AccountSessionLanguage.text("确定", "OK", "OK", "확인"), style: .default))
    present(alert, animated: true)
  }

  private func showDownloadFailure(_ error: Error) {
    showDownloadMessage(
      title: AccountSessionLanguage.text("下载失败", "Download failed", "ダウンロード失敗", "다운로드 실패"),
      message: error.localizedDescription
    )
  }

  private func shouldTreatUrlAsDirectDownload(_ url: URL?, isPopup: Bool) -> Bool {
    guard let url = url else { return false }
    let scheme = url.scheme?.lowercased() ?? ""
    if scheme == "data" { return true }
    guard scheme == "https" || scheme == "http" else { return false }
    let pathLower = url.path.lowercased()
    if pathLower.contains("/media/raw/") || pathLower.contains("/fs/raw/") {
      return true
    }
    if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
       let items = components.queryItems {
      for item in items {
        let name = item.name.lowercased()
        if name == "response-content-disposition" ||
           name == "content-disposition" ||
           name == "rscd" ||
           name == "download" ||
           name == "media_grant" ||
           name == "x-amz-signature" {
          return true
        }
      }
    }
    if isPopup {
      let ext = url.pathExtension.lowercased()
      if ["png", "jpg", "jpeg", "gif", "webp", "heic", "bmp", "svg", "mp4", "mov", "webm", "pdf", "zip"].contains(ext) {
        return true
      }
    }
    return false
  }

  private static func sanitizeDownloadFilename(_ rawName: String?, mimeType: String?) -> String {
    let leaf = (rawName ?? "").split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? ""
    var cleaned = leaf.components(separatedBy: .controlCharacters)
      .joined()
      .replacingOccurrences(of: ":", with: "_")
      .replacingOccurrences(of: "*", with: "_")
      .replacingOccurrences(of: "?", with: "_")
      .replacingOccurrences(of: "\"", with: "_")
      .replacingOccurrences(of: "<", with: "_")
      .replacingOccurrences(of: ">", with: "_")
      .replacingOccurrences(of: "|", with: "_")
      .trimmingCharacters(in: CharacterSet(charactersIn: " ."))
    if cleaned.isEmpty {
      cleaned = "download_\(Int(Date().timeIntervalSince1970 * 1000))"
    }
    let ext = (cleaned as NSString).pathExtension
    if ext.isEmpty, let mime = mimeType?.split(separator: ";", maxSplits: 1).first {
      let cleanMime = String(mime).trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
      let mapped: String?
      switch cleanMime {
      case "image/png": mapped = "png"
      case "image/jpeg", "image/jpg": mapped = "jpg"
      case "image/gif": mapped = "gif"
      case "image/webp": mapped = "webp"
      case "image/heic": mapped = "heic"
      case "image/heif": mapped = "heif"
      case "image/svg+xml": mapped = "svg"
      case "image/bmp": mapped = "bmp"
      case "video/mp4": mapped = "mp4"
      case "video/quicktime": mapped = "mov"
      case "video/webm": mapped = "webm"
      case "application/pdf": mapped = "pdf"
      case "application/zip": mapped = "zip"
      case "text/plain": mapped = "txt"
      case "application/json": mapped = "json"
      default: mapped = nil
      }
      if let mapped {
        cleaned += ".\(mapped)"
      }
    }
    return cleaned
  }

  private func persistDownloadedTempFile(_ tempFile: URL, suggestedName: String, mimeType: String?) {
    let fileManager = FileManager.default
    defer { try? fileManager.removeItem(at: tempFile.deletingLastPathComponent()) }
    do {
      let documents = try fileManager.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
      let directory = documents.appendingPathComponent("Downloads", isDirectory: true)
      try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
      let safeName = Self.sanitizeDownloadFilename(suggestedName, mimeType: mimeType)
      let baseUrl = URL(fileURLWithPath: safeName)
      let stem = baseUrl.deletingPathExtension().lastPathComponent
      let suffix = baseUrl.pathExtension.isEmpty ? "" : ".\(baseUrl.pathExtension)"
      var counter = 0
      while true {
        let name = counter == 0 ? safeName : "\(stem) (\(counter))\(suffix)"
        let destination = directory.appendingPathComponent(name, isDirectory: false)
        do {
          try fileManager.moveItem(at: tempFile, to: destination)
          finishSavedFileUi(destination: destination, filename: name, mimeType: mimeType ?? "")
          return
        } catch let error as CocoaError where error.code == .fileWriteFileExists {
          counter += 1
        }
      }
    } catch {
      DispatchQueue.main.async { [weak self] in
        self?.showDownloadFailure(error)
      }
    }
  }

  private func finishSavedFileUi(destination: URL, filename: String, mimeType: String) {
    if let mediaKind = IosMediaSaver.photoLibraryMediaKind(
      mimeType: mimeType,
      pathExtension: destination.pathExtension
    ) {
      IosMediaSaver.saveMediaFileToPhotoLibrary(fileUrl: destination, kind: mediaKind) { [weak self] savedToPhotos in
        guard let self = self else { return }
        if savedToPhotos {
          self.presentDownloadCompletedAlert(
            destination: destination,
            message: AccountSessionLanguage.text("已保存到相册，并备份至「文件」→「PaneKit」→ Downloads：\(filename)", "Saved to Photos and Files → PaneKit → Downloads: \(filename)", "写真と「ファイル」→「PaneKit」→ Downloads に保存しました: \(filename)", "사진 및 파일 → PaneKit → Downloads에 저장했습니다: \(filename)")
          )
        } else {
          IosMediaSaver.presentShareSheet(fileUrl: destination, from: self)
        }
      }
    } else {
      DispatchQueue.main.async { [weak self] in
        self?.presentDownloadCompletedAlert(
          destination: destination,
          message: AccountSessionLanguage.text("已保存到「文件」→「PaneKit」→ Downloads：\(filename)", "Saved in Files → PaneKit → Downloads: \(filename)", "「ファイル」→「PaneKit」→ Downloads に保存しました: \(filename)", "파일 → PaneKit → Downloads에 저장했습니다: \(filename)")
        )
      }
    }
  }

  private func presentDownloadCompletedAlert(destination: URL, message: String) {
    guard viewIfLoaded?.window != nil, !isBeingDismissed, presentedViewController == nil else { return }
    let alert = UIAlertController(
      title: AccountSessionLanguage.text("下载完成", "Download complete", "ダウンロード完了", "다운로드 완료"),
      message: message,
      preferredStyle: .alert
    )
    alert.addAction(UIAlertAction(
      title: AccountSessionLanguage.text("分享 / 存储", "Share / Save", "共有 / 保存", "공유 / 저장"),
      style: .default
    ) { [weak self] _ in
      guard let self = self else { return }
      IosMediaSaver.presentShareSheet(fileUrl: destination, from: self)
    })
    alert.addAction(UIAlertAction(title: AccountSessionLanguage.text("确定", "OK", "OK", "확인"), style: .cancel))
    present(alert, animated: true)
  }

  private func handleJsDownloadMessage(_ body: Any, webView: WKWebView?) {
    guard let dict = body as? [String: Any],
          let action = dict["action"] as? String else { return }
    switch action {
    case "url":
      guard let rawUrl = dict["url"] as? String, !rawUrl.isEmpty else { return }
      let hintName = (dict["filename"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      if rawUrl.lowercased().hasPrefix("data:") {
        saveDataUrlDownload(rawUrl, hintName: hintName)
      } else if let targetUrl = URL(string: rawUrl),
                let scheme = targetUrl.scheme?.lowercased(),
                scheme == "https" || scheme == "http" {
        startNativeUrlDownload(targetUrl, hintName: hintName, webView: webView ?? mainWebView)
      }
    case "begin":
      guard let token = dict["token"] as? String, !token.isEmpty else { return }
      let hintName = (dict["filename"] as? String) ?? ""
      let mimeType = (dict["mimeType"] as? String) ?? ""
      let filename = Self.sanitizeDownloadFilename(hintName.isEmpty ? nil : hintName, mimeType: mimeType)
      let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("maam-jsdl-\(UUID().uuidString)", isDirectory: true)
      do {
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        let tmpFile = tmpDir.appendingPathComponent(filename, isDirectory: false)
        FileManager.default.createFile(atPath: tmpFile.path, contents: nil)
        let handle = try FileHandle(forWritingTo: tmpFile)
        jsDownloadLock.lock()
        jsDownloadSessions[token] = (fileUrl: tmpFile, handle: handle, filename: filename, mimeType: mimeType, totalBytes: 0)
        jsDownloadLock.unlock()
      } catch {
        try? FileManager.default.removeItem(at: tmpDir)
        showDownloadFailure(error)
      }
    case "chunk":
      guard let token = dict["token"] as? String,
            let b64 = dict["data"] as? String,
            let bytes = Data(base64Encoded: b64) else { return }
      jsDownloadLock.lock()
      guard var session = jsDownloadSessions[token] else {
        jsDownloadLock.unlock()
        return
      }
      if session.totalBytes + Int64(bytes.count) > Self.maxJsDownloadBytes {
        jsDownloadSessions.removeValue(forKey: token)
        jsDownloadLock.unlock()
        try? session.handle.close()
        try? FileManager.default.removeItem(at: session.fileUrl.deletingLastPathComponent())
        showDownloadMessage(
          title: AccountSessionLanguage.text("下载失败", "Download failed", "ダウンロード失敗", "다운로드 실패"),
          message: AccountSessionLanguage.text("文件超过 256MB 大小限制", "File exceeds 256MB limit", "ファイルが 256 MB の上限を超えています", "파일이 256MB 제한을 초과했습니다")
        )
        return
      }
      do {
        try session.handle.write(contentsOf: bytes)
      } catch {
        jsDownloadSessions.removeValue(forKey: token)
        jsDownloadLock.unlock()
        try? session.handle.close()
        try? FileManager.default.removeItem(at: session.fileUrl.deletingLastPathComponent())
        showDownloadFailure(error)
        return
      }
      session.totalBytes += Int64(bytes.count)
      jsDownloadSessions[token] = session
      jsDownloadLock.unlock()
    case "finish":
      guard let token = dict["token"] as? String else { return }
      jsDownloadLock.lock()
      let session = jsDownloadSessions.removeValue(forKey: token)
      jsDownloadLock.unlock()
      guard let session else { return }
      try? session.handle.close()
      DispatchQueue.global(qos: .userInitiated).async { [weak self] in
        self?.persistDownloadedTempFile(session.fileUrl, suggestedName: session.filename, mimeType: session.mimeType)
      }
    case "fail":
      guard let token = dict["token"] as? String else { return }
      jsDownloadLock.lock()
      let session = jsDownloadSessions.removeValue(forKey: token)
      jsDownloadLock.unlock()
      if let session {
        try? session.handle.close()
        try? FileManager.default.removeItem(at: session.fileUrl.deletingLastPathComponent())
      }
      let reason = (dict["reason"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
      showDownloadMessage(
        title: AccountSessionLanguage.text("下载失败", "Download failed", "ダウンロード失敗", "다운로드 실패"),
        message: (reason?.isEmpty == false) ? reason! : AccountSessionLanguage.text("读取下载文件失败", "Failed to read download", "ダウンロードファイルを読み取れません", "다운로드 파일을 읽을 수 없습니다")
      )
    default:
      break
    }
  }

  private func saveDataUrlDownload(_ dataUrl: String, hintName: String) {
    guard let commaIdx = dataUrl.firstIndex(of: ",") else { return }
    let meta = String(dataUrl[dataUrl.index(dataUrl.startIndex, offsetBy: 5)..<commaIdx])
    let payload = String(dataUrl[dataUrl.index(after: commaIdx)...])
    let metaParts = meta.split(separator: ";").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
    let isBase64 = metaParts.contains { $0.caseInsensitiveCompare("base64") == .orderedSame }
    let mimeType = metaParts.first.flatMap { $0.isEmpty ? nil : $0 } ?? "application/octet-stream"
    let filename = Self.sanitizeDownloadFilename(hintName.isEmpty ? nil : hintName, mimeType: mimeType)
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      let data: Data?
      if isBase64 {
        data = Data(base64Encoded: payload, options: .ignoreUnknownCharacters)
      } else {
        data = payload.removingPercentEncoding?.data(using: .utf8) ?? payload.data(using: .utf8)
      }
      guard let data else {
        DispatchQueue.main.async {
          self?.showDownloadMessage(
            title: AccountSessionLanguage.text("下载失败", "Download failed", "ダウンロード失敗", "다운로드 실패"),
            message: AccountSessionLanguage.text("无效的数据下载链接", "Invalid data download link", "データのダウンロードリンクが無効です", "데이터 다운로드 링크가 잘못되었습니다")
          )
        }
        return
      }
      let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("maam-datadl-\(UUID().uuidString)", isDirectory: true)
      do {
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        let tmpFile = tmpDir.appendingPathComponent(filename, isDirectory: false)
        try data.write(to: tmpFile)
        self?.persistDownloadedTempFile(tmpFile, suggestedName: filename, mimeType: mimeType)
      } catch {
        try? FileManager.default.removeItem(at: tmpDir)
        DispatchQueue.main.async {
          self?.showDownloadFailure(error)
        }
      }
    }
  }

  private func startNativeUrlDownload(_ url: URL, hintName: String, webView: WKWebView?) {
    if #available(iOS 14.5, *), let wv = webView {
      var req = URLRequest(url: url)
      req.setValue(Self.safariUserAgent, forHTTPHeaderField: "User-Agent")
      wv.startDownload(using: req) { [weak self] download in
        guard let self = self else { return }
        download.delegate = self
        let cleanHint = hintName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.activeDownloads[ObjectIdentifier(download)] = (
          download: download,
          file: nil,
          hintName: cleanHint.isEmpty ? nil : cleanHint,
          mimeType: nil
        )
      }
      return
    }
    let session = URLSession(configuration: .ephemeral)
    let task = session.downloadTask(with: url) { [weak self] location, response, error in
      session.finishTasksAndInvalidate()
      if let error {
        DispatchQueue.main.async { self?.showDownloadFailure(error) }
        return
      }
      guard let location else { return }
      let mime = response?.mimeType
      let suggested = hintName.isEmpty ? (response?.suggestedFilename ?? url.lastPathComponent) : hintName
      let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("maam-urldl-\(UUID().uuidString)", isDirectory: true)
      do {
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        let tmpFile = tmpDir.appendingPathComponent(Self.sanitizeDownloadFilename(suggested, mimeType: mime), isDirectory: false)
        try FileManager.default.moveItem(at: location, to: tmpFile)
        self?.persistDownloadedTempFile(tmpFile, suggestedName: suggested, mimeType: mime)
      } catch {
        try? FileManager.default.removeItem(at: tmpDir)
        DispatchQueue.main.async { self?.showDownloadFailure(error) }
      }
    }
    task.resume()
  }

  func webView(
    _ webView: WKWebView,
    createWebViewWith configuration: WKWebViewConfiguration,
    for navigationAction: WKNavigationAction,
    windowFeatures: WKWindowFeatures
  ) -> WKWebView? {
    if let target = navigationAction.request.url,
       AccountSessionCoordinator.shared.isGoogleOAuthHost(target),
       !currentSpec.allowedHosts.contains("*"),
       currentSpec.providerId != "muse" {
      if currentSpec.providerId == "perplexity" {
        showPerplexityLoginHint()
        return nil
      }
      AccountSessionCoordinator.shared.emitExternalAuthUnavailable(
        spec: currentSpec,
        reason: AccountSessionLanguage.text("iOS 内置窗口暂不支持 Google OAuth，请使用 Chrome 登录后导入 Cookie", "Google OAuth is unavailable in embedded iOS WebView. Sign in via Chrome and import cookies.", "iOS の内蔵画面では Google OAuth に未対応です。Chrome でログインして Cookie をインポートしてください。", "iOS 내장 화면에서는 Google OAuth를 지원하지 않습니다. Chrome에서 로그인한 후 쿠키를 가져오세요."),
        url: target.absoluteString
      )
      return nil
    }
    closePopupWebView()
    configuration.allowsInlineMediaPlayback = true
    configuration.mediaTypesRequiringUserActionForPlayback = []
    if #available(iOS 14.0, *), UIDevice.current.userInterfaceIdiom == .pad {
      configuration.defaultWebpagePreferences.preferredContentMode = .desktop
    }
    let sharesMainContentController =
      mainWebView?.configuration.userContentController === configuration.userContentController
    if !sharesMainContentController {
      configuration.userContentController.removeScriptMessageHandler(forName: "maamDownload")
      configuration.userContentController.add(WeakScriptMessageProxy(self), name: "maamDownload")
      if currentSpec.providerId != "perplexity" {
        configuration.userContentController.addUserScript(
          WKUserScript(source: Self.hookInitScript, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
      }
      configuration.userContentController.addUserScript(
        WKUserScript(source: Self.downloadBridgeScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
      )
      if currentSpec.providerId == "muse" {
        configuration.userContentController.addUserScript(
          WKUserScript(source: Self.localizedMuseRemoteTouchScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        )
      }
      if let tzScript = currentSpec.timezoneInitScript, !tzScript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        configuration.userContentController.addUserScript(
          WKUserScript(source: tzScript, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        )
      }
    }
    let popup = WKWebView(frame: .zero, configuration: configuration)
    popup.navigationDelegate = self
    popup.uiDelegate = self
    popup.customUserAgent = Self.safariUserAgent
    popup.translatesAutoresizingMaskIntoConstraints = false
    popupWebSlot.addSubview(popup)
    NSLayoutConstraint.activate([
      popup.topAnchor.constraint(equalTo: popupWebSlot.topAnchor),
      popup.leadingAnchor.constraint(equalTo: popupWebSlot.leadingAnchor),
      popup.trailingAnchor.constraint(equalTo: popupWebSlot.trailingAnchor),
      popup.bottomAnchor.constraint(equalTo: popupWebSlot.bottomAnchor),
    ])
    popupWebView = popup
    popupCommitted = false
    popupDomainLabel.text = navigationAction.request.url?.host.map { "🔒 \($0)" }
      ?? AccountSessionLanguage.text("登录窗口", "Sign-in window", "ログインウィンドウ", "로그인 창")
    return popup
  }

  func webViewDidClose(_ webView: WKWebView) {
    if webView === popupWebView {
      closePopupWebView()
    }
  }

  @available(iOS 15.0, *)
  func webView(
    _ webView: WKWebView,
    requestMediaCapturePermissionFor origin: WKSecurityOrigin,
    initiatedByFrame frame: WKFrameInfo,
    type: WKMediaCaptureType,
    decisionHandler: @escaping (WKPermissionDecision) -> Void
  ) {
    let url = URL(string: "https://\(origin.host)")
    if AccountSessionCoordinator.shared.hostMatchesAllowed(url, allowedHosts: currentSpec.allowedHosts) {
      decisionHandler(.prompt)
    } else {
      decisionHandler(.deny)
    }
  }

  private func showPerplexityLoginHint() {
    guard presentedViewController == nil else { return }
    let alert = UIAlertController(title: "Perplexity", message: AccountSessionLanguage.text("内置窗口请使用官网邮箱登录。Google 授权暂不支持。", "Use Perplexity’s email sign-in in this window. Google sign-in is not supported here.", "この画面では Perplexity のメールログインをご利用ください。Google ログインには未対応です。", "이 화면에서는 Perplexity 이메일 로그인을 이용하세요. Google 로그인은 지원하지 않습니다."), preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: AccountSessionLanguage.text("知道了", "OK", "了解", "확인"), style: .default))
    present(alert, animated: true)
  }

  private func runProbeTick() {
    let spec = currentSpec
    guard spec.providerId != "perplexity" else { return }
    guard AccountSessionCoordinator.shared.isCurrent(spec.switchSeq, spec.viewInstanceId) else {
      return
    }
    if let popup = popupWebView, !popupContainer.isHidden {
      popup.evaluateJavaScript(Self.identityProbeJs) { [weak self] result, _ in
        guard let self = self,
              let jsonStr = result as? String,
              let data = jsonStr.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
          return
        }
        let email = (dict["email"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let typed = (dict["typed"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !email.isEmpty {
          self.capturedTypedIdentity = email
        } else if !typed.isEmpty {
          self.capturedTypedIdentity = typed
        }
      }
    }

    mainWebView?.evaluateJavaScript(Self.identityProbeJs) { [weak self] result, _ in
      guard let self = self else { return }
      guard AccountSessionCoordinator.shared.isCurrent(spec.switchSeq, spec.viewInstanceId),
            let jsonStr = result as? String,
            let data = jsonStr.data(using: .utf8),
            let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        return
      }
      let typed = (dict["typed"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
      if !typed.isEmpty {
        self.capturedTypedIdentity = typed
      }
      let isAuth = (dict["auth"] as? Bool) ?? false
      let loggedOut = (dict["loggedOut"] as? Bool) ?? false
      let stale = (dict["staleSession"] as? Bool) ?? false

      if isAuth {
        self.hasConfirmedAuth = true
        self.consecutiveLoggedOutCount = 0
        self.staleResetDone = false
        self.persistLegacyCookiesIfNeeded()
        let email = (dict["email"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedId = !email.isEmpty ? email : self.capturedTypedIdentity
        let avatar = dict["avatar"] as? String
        let quotaText = dict["quotaText"] as? String
        let quotaPct = (dict["quotaPct"] as? NSNumber)?.intValue
        var detailJson: String? = nil
        if let detailObj = dict["quotaDetail"], !(detailObj is NSNull),
           let detailData = try? JSONSerialization.data(withJSONObject: detailObj),
           let str = String(data: detailData, encoding: .utf8) {
          detailJson = str
        }
        AccountSessionCoordinator.shared.emitIdentityDetected(
          spec: spec,
          identity: resolvedId,
          avatarUrl: avatar,
          quotaText: quotaText,
          quotaPercent: quotaPct,
          quotaDetailJson: detailJson
        )
      } else if loggedOut {
        self.consecutiveLoggedOutCount += 1
        if self.consecutiveLoggedOutCount >= 2 {
          AccountSessionCoordinator.shared.emitSessionLoggedOut(spec: spec)
          if stale && !self.staleResetDone && self.hasConfirmedAuth && self.capturedTypedIdentity.isEmpty {
            self.staleResetDone = true
            if spec.providerId == "muse", let entryUrl = URL(string: "https://muse.ai/") {
              self.mainWebView?.load(URLRequest(url: entryUrl))
            } else if spec.providerId == "hark", let loginUrl = URL(string: "https://app.hark.com/login") {
              self.mainWebView?.load(URLRequest(url: loginUrl))
            } else if spec.providerId == "cue", let loginUrl = URL(string: "https://cue.im/login?from=desktop&type=signIn&desktopAgents=1&redirectUrl=https%3A%2F%2Fcue.im%2Flogin-success%3FdesktopAgents%3D1%26agentsScheme%3Dcue") {
              self.mainWebView?.load(URLRequest(url: loginUrl))
            }
          }
          self.hasConfirmedAuth = false
        }
      }
    }
  }

  @available(iOS 17.0, *)
  private static func buildHttpConnectProxyConfig(raw: String) -> ProxyConfiguration? {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let url = URL(string: trimmed),
          url.scheme?.lowercased() == "http",
          let host = url.host,
          !host.isEmpty else {
      return nil
    }
    guard let portVal = UInt16(exactly: url.port ?? 80), portVal > 0,
          let nwPort = NWEndpoint.Port(rawValue: portVal) else {
      return nil
    }
    let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host), port: nwPort)
    var cfg = ProxyConfiguration(httpCONNECTProxy: endpoint)
    cfg.allowFailover = false
    return cfg
  }

  private static let hookInitScript = #"""
(() => {
  try {
    if (location.protocol !== 'https:') return;
    if (window !== window.top) return;
    if (window.__maamNetHooked) return;
    window.__maamNetHooked = true;
    const initHost = (location.hostname || '').toLowerCase();
    const isPrimaryHost = initHost === 'muse.ai' || initHost.endsWith('.muse.ai') || initHost === 'app.hark.com' || initHost.endsWith('.hark.com') || initHost === 'cue.im' || initHost.endsWith('.cue.im') || initHost === 'manus.im' || initHost.endsWith('.manus.im') || initHost === 'doubao.com' || initHost.endsWith('.doubao.com');
    const authCheck = window.__maamAuthCheck || { status: 'unknown', checkedAt: 0, inflight: false };
    window.__maamAuthCheck = authCheck;
    const markAuthInvalid = () => {
      authCheck.status = 'invalid';
      authCheck.checkedAt = Date.now();
      window.__maamQuota = null;
      window.__maamQuotaDetail = null;
      try {
        localStorage.removeItem('__maam_cached_quota__');
        localStorage.removeItem('__maam_cached_quota_detail_v2__');
      } catch (_) {}
    };
    const markAuthOk = () => {
      authCheck.status = 'ok';
      authCheck.checkedAt = Date.now();
    };
    const setQuota = (text, pct) => {
      if (!text) return;
      const cleanPct = typeof pct === 'number' && Number.isFinite(pct) ? Math.max(0, Math.min(100, Math.round(pct))) : null;
      const obj = { text: String(text).slice(0, 48), pct: cleanPct };
      window.__maamQuota = obj;
      try { localStorage.setItem('__maam_cached_quota__', JSON.stringify(obj)); } catch (_) {}
    };
    const saveDetail = (detail) => {
      if (!detail || !detail.planLabel) return;
      window.__maamQuotaDetail = detail;
      window.__pkQuotaObservedSeq = (window.__pkQuotaObservedSeq || 0) + 1;
      try { localStorage.setItem('__maam_cached_quota_detail_v2__', JSON.stringify(detail)); } catch (_) {}
      const rem = typeof detail.planUsedPercent === 'number' ? Math.max(0, Math.min(100, 100 - detail.planUsedPercent)) : null;
      setQuota(detail.planValue || detail.planLabel, rem);
    };
    const formatHarkReset = (iso) => {
      if (!iso || typeof iso !== 'string') return null;
      const d = new Date(iso);
      if (Number.isNaN(d.getTime())) return null;
      const pad = (n) => String(n).padStart(2, '0');
      const hhmm = pad(d.getHours()) + ':' + pad(d.getMinutes());
      const now = new Date();
      const diffDays = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime() - new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime()) / 86400000);
      if (diffDays === 0) return '今天 ' + hhmm + ' 重置';
      if (diffDays === 1) return '明天 ' + hhmm + ' 重置';
      return (d.getMonth() + 1) + '月' + d.getDate() + '日 ' + hhmm + ' 重置';
    };
    const mapHarkSub = (node) => {
      if (!(location.hostname || '').toLowerCase().endsWith('hark.com')) return null;
      if (!node || typeof node !== 'object') return null;
      const meters = (node.meters && typeof node.meters === 'object' ? (node.meters.harkTokens || node.meters) : null)
        || (node.harkTokens && typeof node.harkTokens === 'object' ? node.harkTokens : null)
        || (('dailyLimit' in node || 'poolLimit' in node) ? node : null);
      if (meters && typeof meters === 'object' && (typeof meters.dailyLimit === 'number' || typeof meters.poolLimit === 'number')) {
        const rawPlan = (node.plan && node.plan.name) || node.planName || (typeof node.plan === 'string' ? node.plan : '') || '';
        const shortPlan = String(rawPlan).replace(/^hark\s+/i, '').trim();
        const hasDaily = typeof meters.dailyLimit === 'number' && meters.dailyLimit > 0 && typeof meters.dailyUsed === 'number';
        const hasMonthly = typeof meters.poolLimit === 'number' && meters.poolLimit > 0 && typeof meters.poolUsed === 'number';
        if (hasDaily || hasMonthly) {
          const dailyPct = hasDaily ? Math.max(0, Math.min(100, Math.round((meters.dailyUsed / meters.dailyLimit) * 100))) : null;
          const monthlyPct = hasMonthly ? Math.max(0, Math.min(100, Math.round((meters.poolUsed / meters.poolLimit) * 100))) : null;
          if (hasDaily) {
            return {
              planLabel: shortPlan ? (shortPlan + ' · 每日') : '每日上限',
              planValue: '已使用 ' + dailyPct + '%',
              planSubtext: formatHarkReset(meters.dailyResetsAt),
              planUsedPercent: dailyPct,
              extraLabel: hasMonthly ? '每月上限' : null,
              extraValue: hasMonthly ? ('已使用 ' + monthlyPct + '%') : null,
              extraSubtext: hasMonthly ? formatHarkReset(meters.poolResetsAt) : null,
              extraUsedPercent: monthlyPct
            };
          }
          return {
            planLabel: shortPlan ? (shortPlan + ' · 每月') : '每月上限',
            planValue: '已使用 ' + monthlyPct + '%',
            planSubtext: formatHarkReset(meters.poolResetsAt),
            planUsedPercent: monthlyPct,
            extraLabel: null, extraValue: null, extraSubtext: null, extraUsedPercent: null
          };
        }
      }
      return null;
    };
    const mapSub = (node) => {
      if (!node || typeof node !== 'object') return null;
      const harkRes = mapHarkSub(node);
      if (harkRes) return harkRes;
      const s = (node.subscription && typeof node.subscription === 'object' && node.subscription.usage) ? node.subscription : node;
      const u = s.usage;
      if (!u || typeof u !== 'object') return null;
      if (!('state' in u) && !('percentUsed' in u) && !('percent_used' in u) && !('quotaStatus' in u) && !('quota_status' in u)) return null;
      const subType = s.subscriptionType || s.subscription_type || '';
      const tierName = (s.tier && typeof s.tier.name === 'string' && s.tier.name.trim()) || '';
      const planLabel = (typeof s.usageRowLabel === 'string' && s.usageRowLabel.trim()) || (typeof s.usage_row_label === 'string' && s.usage_row_label.trim()) || tierName || (subType === 'PAID' ? '订阅版' : subType === 'FREE' ? '免费版' : '基础额度');
      const rawPct = typeof u.percentUsed === 'number' ? u.percentUsed : u.percent_used;
      const qStatus = u.quotaStatus || u.quota_status || '';
      let planUsedPercent = null;
      if (u.state !== 'UNLIMITED' && typeof rawPct === 'number' && Number.isFinite(rawPct)) {
        planUsedPercent = Math.max(0, Math.min(100, Math.round(rawPct)));
      } else if (qStatus === 'DEPLETED') {
        planUsedPercent = 100;
      }
      const rawVal = (typeof s.usageRowValueLabel === 'string' && s.usageRowValueLabel.trim()) || (typeof s.usage_row_value_label === 'string' && s.usage_row_value_label.trim()) || '';
      const planValue = rawVal || (u.state === 'UNLIMITED' ? '无限额度' : planUsedPercent !== null ? ('已使用 ' + planUsedPercent + '%') : qStatus === 'DEPLETED' ? '已用尽' : '额度充足');
      let planSubtext = (typeof s.statusSubtitle === 'string' && s.statusSubtitle.trim()) || (typeof s.status_subtitle === 'string' && s.status_subtitle.trim()) || null;
      const topupVal = (typeof s.topupRowValueLabel === 'string' && s.topupRowValueLabel.trim()) || (typeof s.topup_row_value_label === 'string' && s.topup_row_value_label.trim()) || '';
      const topupBal = typeof s.topupBalance === 'number' ? s.topupBalance : s.topup_balance;
      const topupTot = typeof s.topupTotal === 'number' ? s.topupTotal : s.topup_total;
      let extraLabel = null, extraValue = null, extraSubtext = null, extraUsedPercent = null;
      if (topupVal || (typeof topupTot === 'number' && topupTot > 0) || (typeof topupBal === 'number' && Number.isFinite(topupBal))) {
        extraLabel = (typeof s.topupRowLabel === 'string' && s.topupRowLabel.trim()) || '额外的使用额度';
        if (typeof topupTot === 'number' && topupTot > 0 && typeof topupBal === 'number') {
          extraUsedPercent = Math.max(0, Math.min(100, Math.round(((topupTot - topupBal) / topupTot) * 100)));
        }
        const displayPercent = topupVal.match(/(?:已使用|已用|used)[ ]*([0-9]+(?:[.][0-9]+)?)[ ]*%/i);
        if (displayPercent && Number(displayPercent[1]) <= 100) extraUsedPercent = Math.round(Number(displayPercent[1]));
        // The raw balance uses internal units; never present it as tokens.
        extraValue = topupVal || (extraUsedPercent !== null ? ('已使用 ' + extraUsedPercent + '%') : null);
        extraSubtext = '从不过期';
      }
      return { planLabel, planValue, planSubtext, planUsedPercent, extraLabel, extraValue, extraSubtext, extraUsedPercent };
    };
    const BAD_EMAIL_RE = /^(?:support|privacy|help|legal|press|noreply|no-reply|info|security|contact|abuse|feedback|sales|terms|hello|team|admin)@/i;
    const EMAIL_STRICT_RE = /^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/;
    const recordEmail = (raw) => {
      if (typeof raw !== 'string') return;
      const clean = raw.trim().toLowerCase();
      if (EMAIL_STRICT_RE.test(clean) && !BAD_EMAIL_RE.test(clean) && !clean.endsWith('@example.com')) {
        window.__maamApiEmail = clean;
      }
    };
    const inspectNode = (node, depth, skipSub) => {
      if (!node || typeof node !== 'object' || depth > 8) return;
      if (Array.isArray(node)) {
        for (let i = 0; i < node.length && i < 20; i++) inspectNode(node[i], depth + 1, skipSub);
        return;
      }
      for (const ek of ['email', 'user_email', 'userEmail', 'contact_email', 'primary_email']) {
        if (typeof node[ek] === 'string' && node[ek].includes('@')) recordEmail(node[ek]);
      }
      let nextSkip = Boolean(skipSub);
      if (!nextSkip) {
        const mapped = mapSub(node);
        if (mapped) { saveDetail(mapped); nextSkip = true; }
      }
      const keys = Object.keys(node);
      for (let i = 0; i < keys.length && i < 32; i++) {
        const v = node[keys[i]];
        if (v && typeof v === 'object') inspectNode(v, depth + 1, nextSkip);
      }
    };
    const inspectText = (txt) => {
      if (typeof txt !== 'string' || txt.length < 2 || txt.length > 400000) return;
      if (!/percent_used|percentUsed|quota_status|quotaStatus|usage_row_value_label|usageRowValueLabel|email|credits|billing|subscription|harkTokens|dailyLimit|poolLimit|meters/i.test(txt)) return;
      try { inspectNode(JSON.parse(txt), 0, false); return; } catch (_) {}
      const lines = txt.split('\n');
      for (let i = 0; i < lines.length && i < 200; i++) {
        const idx = lines[i].indexOf(':');
        if (idx > 0 && idx < 12) {
          const rest = lines[i].slice(idx + 1).trim();
          if (rest.startsWith('{') || rest.startsWith('[')) {
            try { inspectNode(JSON.parse(rest), 0, false); } catch (_) {}
          }
        }
      }
    };
    const origFetch = window.fetch;
    if (isPrimaryHost && typeof origFetch === 'function') {
      const UPLOAD_PATH_RE = /\/(?:fs\/|upload|files\/|attachments?\/|media\/|presign|blob)/i;
      const isBinaryReqBody = (body) => {
        if (!body) return false;
        try {
          if (typeof FormData !== 'undefined' && body instanceof FormData) return true;
          if (typeof Blob !== 'undefined' && body instanceof Blob) return true;
          if (body instanceof ArrayBuffer || ArrayBuffer.isView(body)) return true;
          if (typeof ReadableStream !== 'undefined' && body instanceof ReadableStream) return true;
        } catch (_) {}
        return false;
      };
      window.fetch = function(...args) {
        const reqUrl = typeof args[0] === 'string' ? args[0] : (args[0] && args[0].url) || '';
        const reqInit = args[1];
        const reqMethod = String((reqInit && reqInit.method) || (args[0] && args[0].method) || 'GET').toUpperCase();
        const isUploadReq = reqMethod === 'PUT' || isBinaryReqBody(reqInit && reqInit.body);
        const p = origFetch.apply(this, args);
        p.then((res) => {
          try {
            const parsedUrl = new URL(reqUrl || '', location.origin);
            const path = (parsedUrl.origin === location.origin || parsedUrl.hostname === 'api.manus.im') ? parsedUrl.pathname : '';
            if (res.status === 401 && (path.startsWith('/api/') || parsedUrl.hostname === 'api.manus.im')) {
              if (initHost.endsWith('muse.ai') && path !== '/api/auth/check' && path !== '/api/client-version') {
                if (typeof window.__maamVerifySession === 'function') window.__maamVerifySession(true);
              } else {
                markAuthInvalid();
              }
            } else if (res.ok && (path === '/api/client-version' || path === '/api/auth/check' || path === '/api/profile' || path === '/api/billing/summary' || path === '/user.v1.UserService/UserInfo' || path.startsWith('/agents.v1.AgentsService/') || path.startsWith('/api/chat'))) markAuthOk();
            const ct = (res.headers && res.headers.get('content-type')) || '';
            const contentLen = parseInt((res.headers && res.headers.get('content-length')) || '0', 10) || 0;
            const skipBodyClone = !path || isUploadReq || res.bodyUsed || contentLen > 1048576 || UPLOAD_PATH_RE.test(path);
            if (!skipBodyClone && !ct.includes('event-stream') && !ct.includes('ndjson') && !ct.includes('stream') && (ct.includes('json') || ct.includes('text'))) {
              res.clone().text().then(inspectText).catch(() => {});
            }
          } catch (_) {}
        }).catch(() => {});
        return p;
      };
    }
    window.__maamVerifySession = async (force) => {
      if (authCheck.inflight || typeof origFetch !== 'function') return;
      const now = Date.now();
      if (!force && authCheck.checkedAt && now - authCheck.checkedAt < 12000) return;
      authCheck.inflight = true;
      try {
        if (initHost.endsWith('muse.ai')) {
          const r1 = await origFetch.call(window, '/api/client-version', { credentials: 'same-origin', cache: 'no-store' });
          if (r1 && r1.status === 401) { markAuthInvalid(); return; }
          if (r1 && r1.ok) {
            const r2 = await origFetch.call(window, '/api/auth/check', { method: 'POST', credentials: 'include', cache: 'no-store' });
            if (r2 && (r2.status === 401 || r2.status === 403)) { markAuthInvalid(); return; }
            if (r2 && r2.ok) { markAuthOk(); return; }
          }
        } else if (initHost.endsWith('hark.com')) {
          const r = await origFetch.call(window, '/api/profile', { credentials: 'include', cache: 'no-store' });
          if (r && r.status === 401) { markAuthInvalid(); return; }
          if (r && r.ok) { r.clone().text().then(inspectText).catch(() => {}); markAuthOk(); return; }
        } else if (initHost === 'cue.im' || initHost.endsWith('.cue.im') || initHost === 'manus.im' || initHost.endsWith('.manus.im')) {
          const mTok = (document.cookie || '').match(/(?:^|;\s*)(?:cue_session_id|session_id)=([^;]+)/);
          const tok = mTok ? decodeURIComponent(mTok[1]).trim() : '';
          if (!tok) { markAuthInvalid(); return; }
          const r = await origFetch.call(window, 'https://api.manus.im/user.v1.UserService/UserInfo', {
            method: 'POST',
            credentials: 'include',
            cache: 'no-store',
            headers: {
              'Content-Type': 'application/json',
              'Connect-Protocol-Version': '1',
              'x-product-name': 'manus-agents',
              'x-client-type': 'web',
              authorization: 'Bearer ' + tok
            },
            body: '{}'
          });
          if (r && (r.status === 401 || r.status === 403)) { markAuthInvalid(); return; }
          if (r && r.ok) {
            const j = await r.json().catch(() => null);
            if (j && j.userId) {
              if (typeof j.email === 'string' && j.email.includes('@')) window.__maamApiEmail = j.email.trim().toLowerCase();
              markAuthOk();
              return;
            }
            markAuthInvalid();
            return;
          }
        } else if (initHost === 'doubao.com' || initHost.endsWith('.doubao.com')) {
          const r = await origFetch.call(window, 'https://www.doubao.com/passport/account/info/v2/?aid=1068172', { credentials: 'include', cache: 'no-store' });
          if (r && (r.status === 401 || r.status === 403)) { markAuthInvalid(); return; }
          if (r && r.ok) {
            const j = await r.json().catch(() => null);
            const uid = j && j.data && j.data.user_id_str ? String(j.data.user_id_str).trim() : '';
            if (j && j.message === 'success' && uid) {
              const nm = String(j.data.screen_name || j.data.name || j.data.mobile || '').trim();
              if (nm) window.__maamApiEmail = nm;
              markAuthOk();
              return;
            }
            markAuthInvalid();
            return;
          }
        }
        authCheck.checkedAt = Date.now();
      } catch (_) { authCheck.checkedAt = Date.now(); } finally { authCheck.inflight = false; }
    };
    const capture = (el) => {
      if (!el || typeof el.value !== 'string') return;
      const v = el.value.trim();
      if (/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/.test(v)) {
        window.__maamTypedIdentity = v.toLowerCase();
        try { sessionStorage.setItem('__maam_typed_identity__', window.__maamTypedIdentity); } catch (_) {}
      }
    };
    document.addEventListener('input', (e) => capture(e.target), true);
    document.addEventListener('change', (e) => capture(e.target), true);
    document.addEventListener('submit', () => document.querySelectorAll('input').forEach(capture), true);
  } catch (_) {}
})();
"""#

  private static let identityProbeJs = #"""
(() => {
  try {
    document.querySelectorAll('input').forEach((el) => {
      const v = (el.value || '').trim();
      if (/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/.test(v)) {
        window.__maamTypedIdentity = v.toLowerCase();
      }
    });
    let typed = window.__maamTypedIdentity || '';
    try { typed = typed || sessionStorage.getItem('__maam_typed_identity__') || ''; } catch (_) {}
    const host = (location.hostname || '').toLowerCase();
    const path = (location.pathname || '').toLowerCase();
    const isMetaCenter = host === 'accountscenter.meta.com';
    const isPrimary = host === 'muse.ai' || host.endsWith('.muse.ai') || host === 'app.hark.com' || host.endsWith('.hark.com') || host === 'cue.im' || host.endsWith('.cue.im') || host === 'manus.im' || host.endsWith('.manus.im') || host === 'doubao.com' || host.endsWith('.doubao.com');
    const isExtLogin = host === 'meta.com' || host.endsWith('.meta.com') || host === 'facebook.com' || host.endsWith('.facebook.com') || host === 'appleid.apple.com';
    const loginInputs = document.querySelectorAll('input[type="email"], input[type="password"], input[type="tel"], input[autocomplete="one-time-code"], input[autocomplete*="email" i], input[inputmode="email"], input[inputmode="numeric"], input[name*="email" i], input[name*="phone" i], input[name*="code" i], input[name*="otp" i], input[id*="email" i], input[id*="code" i], input[id*="otp" i], input[maxlength="1"], input[maxlength="6"], input[placeholder*="邮箱"], input[placeholder*="手机"], input[placeholder*="验证码"], input[placeholder*="email" i], input[placeholder*="phone" i], input[placeholder*="code" i], input[aria-label*="邮箱"], input[aria-label*="验证码"], input[aria-label*="email" i], input[aria-label*="code" i]');
    const hasLoginInput = Array.from(loginInputs).some((i) => !i.disabled && !i.readOnly && i.getBoundingClientRect().width > 20);
    const activeEl = document.activeElement;
    const hasFocusedInput = Boolean(activeEl && activeEl.tagName === 'INPUT' && !activeEl.disabled && !activeEl.readOnly);
    const hasComposer = Array.from(document.querySelectorAll('textarea, [contenteditable="true"]')).some((el) => !el.disabled && !el.readOnly && el.getBoundingClientRect().width > 100);
    const bodyText = (document.body && document.body.innerText) || '';
    const bad = /^(support|privacy|help|legal|press|noreply|no-reply|info|security|contact|abuse|feedback|sales|terms|hello|team|admin)@/i;
    const providerMail = /@(?:[a-z0-9-]+\.)?(?:muse\.ai|hark\.com|cue\.im|manus\.im|meta\.com|facebook\.com)$/i;
    const re = /[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}/g;
    if (isExtLogin) {
      if (isMetaCenter && document.readyState !== 'loading') {
        const cands = (bodyText.match(re) || []).map((s) => s.toLowerCase()).filter((s) => !bad.test(s) && !s.endsWith('@example.com'));
        const metaEmail = cands.find((e) => !providerMail.test(e)) || cands[0] || '';
        return JSON.stringify({ auth: false, loggedOut: false, staleSession: false, typed, email: metaEmail, avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
      }
      return JSON.stringify({ auth: false, loggedOut: /^\/(login|signin|signup|auth)\b/.test(path) || hasLoginInput || hasFocusedInput, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
    }
    if (!isPrimary || document.readyState !== 'complete') {
      return JSON.stringify({ auth: false, loggedOut: false, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
    }
    if (host === 'doubao.com' || host.endsWith('.doubao.com')) {
      if (typeof window.__maamVerifySession === 'function') window.__maamVerifySession();
      if (!window.__maamAuthCheck || window.__maamAuthCheck.status === 'unknown') {
        return JSON.stringify({ auth: false, loggedOut: false, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
      }
      if (window.__maamAuthCheck.status === 'invalid') {
        return JSON.stringify({ auth: false, loggedOut: true, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
      }
    }
    if (host === 'cue.im' || host.endsWith('.cue.im')) {
      const hasCueTok = /(?:^|;\s*)(?:cue_session_id|session_id)=[^;]+/.test(document.cookie || '');
      if (path === '/' || path === '') {
        if (!hasCueTok) {
          location.replace('/login?from=desktop&type=signIn&desktopAgents=1&redirectUrl=' + encodeURIComponent('https://cue.im/login-success?desktopAgents=1&agentsScheme=cue'));
          return JSON.stringify({ auth: false, loggedOut: true, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
        }
        location.replace('/login-success?desktopAgents=1&agentsScheme=cue');
        return JSON.stringify({ auth: false, loggedOut: false, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
      }
    }
    if (/^\/(login|signin|signup|auth|sso|verify-phone)(?:\/|$)/.test(path)) {
      return JSON.stringify({ auth: false, loggedOut: true, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
    }
    const isDomLoginSuspected = (!hasComposer && (hasLoginInput || hasFocusedInput)) || (!hasComposer && /登录或创建账户|登录\s*Muse|Log in to Muse|使用其他账户|Use another account|Log in or sign up|Sign in to|登录以继续|通过\s*Google\s*继续|Continue with Google|通过\s*Apple\s*继续|Continue with Apple|Continue with email|使用邮箱继续|输入验证码|验证码|verification code|enter the code|Enter code|check your email|检查你的邮箱|手机号或邮箱/i.test(bodyText));
    if (isDomLoginSuspected) {
      if (host.endsWith('muse.ai')) {
        const acMuse = window.__maamAuthCheck;
        if (acMuse && acMuse.status === 'ok') {
        } else if (acMuse && acMuse.status === 'invalid') {
          return JSON.stringify({ auth: false, loggedOut: true, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
        } else {
          if (typeof window.__maamVerifySession === 'function') window.__maamVerifySession(true);
          return JSON.stringify({ auth: false, loggedOut: false, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
        }
      } else {
        return JSON.stringify({ auth: false, loggedOut: true, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
      }
    }
    if (!hasComposer && window.__maamAuthCheck && window.__maamAuthCheck.status === 'invalid') {
      const staleSession = !(hasLoginInput || hasFocusedInput || Boolean(typed));
      return JSON.stringify({ auth: false, loggedOut: true, staleSession, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
    }
    if (!hasComposer && typeof window.__maamVerifySession === 'function') {
      window.__maamVerifySession();
    }
    if (!hasComposer && (!window.__maamAuthCheck || window.__maamAuthCheck.status !== 'ok')) {
      return JSON.stringify({ auth: false, loggedOut: false, staleSession: false, typed, email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
    }
    let detail = window.__maamQuotaDetail || null;
    const muse = host === 'muse.ai' || host.endsWith('.muse.ai');
    // A manual background quota refresh can be newer than a parked page's
    // cache. Send only a newly observed Muse network response, never replay it
    // every 1.1 seconds or re-send localStorage after switching windows.
    const seq=window.__pkQuotaObservedSeq||0;
    const freshMuse = muse && seq>0 && seq!==(window.__pkQuotaEmittedSeq||0);
    if (muse) {
      if(freshMuse)window.__pkQuotaEmittedSeq=seq;
      else detail=null;
    } else if (!detail) {
      try { detail = JSON.parse(localStorage.getItem('__maam_cached_quota_detail_v2__') || 'null'); } catch (_) {}
    }
    let quotaText = (detail && (detail.planValue || detail.planLabel)) || (!muse && window.__maamQuota && window.__maamQuota.text) || '';
    let quotaPct = detail && typeof detail.planUsedPercent === 'number' ? Math.max(0, 100 - detail.planUsedPercent) : (!muse && window.__maamQuota ? window.__maamQuota.pct : null);
    const cands = [];
    if (window.__maamApiEmail) cands.push(window.__maamApiEmail);
    const bm = bodyText.match(re);
    if (bm) cands.push(...bm);
    const clean = cands.map((x) => String(x).toLowerCase()).filter((x) => !bad.test(x) && !x.endsWith('@example.com'));
    const foundEmail = clean.find((e) => !providerMail.test(e)) || clean[0] || '';
    return JSON.stringify({ auth: true, loggedOut: false, staleSession: false, typed, email: foundEmail, avatar: '', quotaText, quotaPct, quotaDetail: detail });
  } catch (_) {
    return JSON.stringify({ auth: false, loggedOut: false, staleSession: false, typed: '', email: '', avatar: '', quotaText: '', quotaPct: null, quotaDetail: null });
  }
})();
"""#
}

@available(iOS 14.5, *)
extension AccountWebViewController: WKDownloadDelegate {
  func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
    download.delegate = self
    activeDownloads[ObjectIdentifier(download)] = (download: download, file: nil, hintName: nil, mimeType: nil)
    if webView === popupWebView && !popupCommitted {
      closePopupWebView()
    }
  }

  func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
    download.delegate = self
    activeDownloads[ObjectIdentifier(download)] = (download: download, file: nil, hintName: nil, mimeType: nil)
    if webView === popupWebView && !popupCommitted {
      closePopupWebView()
    }
  }

  func download(
    _ download: WKDownload,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest,
    decisionHandler: @escaping (WKDownload.RedirectPolicy) -> Void
  ) {
    let scheme = request.url?.scheme?.lowercased() ?? ""
    decisionHandler(scheme == "https" ? .allow : .cancel)
  }

  func download(
    _ download: WKDownload,
    decideDestinationUsing response: URLResponse,
    suggestedFilename: String,
    completionHandler: @escaping (URL?) -> Void
  ) {
    let existing = activeDownloads[ObjectIdentifier(download)]
    let preferredName = (existing?.hintName?.isEmpty == false)
      ? existing?.hintName
      : (suggestedFilename.isEmpty ? response.suggestedFilename : suggestedFilename)
    let filename = Self.sanitizeDownloadFilename(preferredName, mimeType: response.mimeType)
    let temporaryDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(
      "maam-download-\(UUID().uuidString)", isDirectory: true
    )
    do {
      try FileManager.default.createDirectory(at: temporaryDirectory, withIntermediateDirectories: false)
      let file = temporaryDirectory.appendingPathComponent(filename, isDirectory: false)
      activeDownloads[ObjectIdentifier(download)] = (
        download: download,
        file: file,
        hintName: existing?.hintName,
        mimeType: response.mimeType
      )
      completionHandler(file)
    } catch {
      activeDownloads.removeValue(forKey: ObjectIdentifier(download))
      completionHandler(nil)
      showDownloadFailure(error)
    }
  }

  func downloadDidFinish(_ download: WKDownload) {
    guard let entry = activeDownloads.removeValue(forKey: ObjectIdentifier(download)),
          let file = entry.file else { return }
    let filename = file.lastPathComponent
    let mimeType = entry.mimeType
    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
      self?.persistDownloadedTempFile(file, suggestedName: filename, mimeType: mimeType)
    }
  }

  func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
    if let entry = activeDownloads.removeValue(forKey: ObjectIdentifier(download)),
       let file = entry.file {
      try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
    }
    let nsErr = error as NSError
    if nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled {
      return
    }
    showDownloadFailure(error)
  }
}
