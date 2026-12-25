import UIKit
import WebKit

// Locally bundled account marks. The switcher never requests remote favicons.
private let providerPNG: [String:String] = [
  "cue":"iVBORw0KGgoAAAANSUhEUgAAAFQAAABUCAMAAAArteDzAAAArlBMVEUAAAD////+/v74+Pjy8vLw8PDv7++4uLiGhoZ0dHTHx8fp6emYmJgmJiceHh03NzfX19dHR0elpaX29vZlZWVWVlYfHyD8/PyCtupqqemcw+vq6urg7vt7uvo+mfZAlu7o8/5BnPmXyPuhzvza6/622f2o0fyJwftJoPpUpvppsftirfqBvfvM4/o5fcI3dbU+kOMoQVsxY5UlN0k8iNYiKjMsTXA6g8wvWoZMovpHEGIPAAAAAXRSTlMAQObYZgAABCJJREFUWMPtmIlyozgQhg0SiCDE4YA9OxtjY5s4dpLJNTn2/V9sWwJhbglXbdVOVf6kLM7PfdGSmc2+9a0/VIZhGlwmSHzwUe7XRn6ZLhGZE4Q0uMYUoJTxHzAV1MuQXJcxVYGe4DtC8C+EkRSGTe0IGF0iBlmWJT7EiOWINKkdZolqyubi4A5Wx1BA2taQOBhpmGp0mJW41xh3uEgNbfkug8fTgrsS2BZVaWhJtIhz5bhWi0g9jwqsytQmFNnibvuKMeYzj9tbWs2LiwZBCPttUw2F94WdyPMj4s4DRpCkYkgQopGAYgsr/G+eFoZe04gRqFYv8kjsmvTKsaiTJA4FKOWRbvmvcL/wHoUsoNdwL7Ucf26GLKIxi2N2JaHYvgDqAqZ4egQ0SAhLwjBmJNGEtvPEExKKhKCQhCXU84MoCtg8iagI8XQoQlbsOxjZse85vme6LJkvYtcl85AQS6SuVVPK7ItuRAIWOzGLQigDL/aTMAoISRI3jilvW9Y0KLZFj8MkgUJNXBTCGAeJTSLGgrkoKThvq0qqU/xF86QucW1e78SlYchHEmLMt8BQ5XNq9Jja6Mu1vXJsG6pynzeUOlNSr4WKbavT/FRQCICFRtVlqqGCWu0szSWID3y79MScDoX7bDlpLKV55RloUD1MZaLkvUL0x1+lfv5dHOmZojShcj69WaVS65+ifaH+VYCG+2U0l5tVmp21vV4OXaoPNTerrKHd4FpFNZ2YaJ/fFmoxs+xQnsj3E6H71Z0ApFlX1bHjdjMFujn10bo6oAnQrRYSlOsnanOvyUwf9KE3R11LT0gbuteFpveXQMVjNEJVQI0+9+9Oh+22rK5LoH0xPT0i8Rw8NEDrX0/Pl0NXsrZRrcTWTy+MvUjq/WYi9MRvwJRPw+hQQ/qg1+nQIlG8sGGBk8yxPCKRZ+hRG1rYxa93AwAwD449QA384sjFAg69/ZbR2CI9aMFMV9A3Y2FWQE3zNsue3vkOMN9en88xrlOHoWX80gMENBFQFppmnq1fxM7i7fV3VteZOtxQZE441CqhLoc+C0P9jyayTh2EVnnmvQI3oG/cdf/943OIOgitKjJdwTeUMRXuZ6+LIktd7G4cWmslvATnooJiqKltmq2/igAA9mvdgB73o4nKz1fePYL/Dl9JgqHoxA99frzz9MPfU9PUfBS6O7ekdAWhgqW5a9W+rMT6Xw1muhvtUnn92l01w9eiIrCsZemtbkwhAOVsucwbTfvz66PFLGPa84u3lf0iWdvH/WM+1lCLmhrwXppa1Wll7l2mmq4fNkOGdqpfWyWz/32HeRlVMvvf9xgXUSum4nXPFOpKwTy3v432YuJYrfxmMwVVe9lznk5mIzKmQm/Gfa9R0USoxhtUA02B6ryULfSPtjSB3/rW/0//ApJN+hlN84GUAAAAAElFTkSuQmCC",
  "dot":"iVBORw0KGgoAAAANSUhEUgAAAFQAAABUCAMAAAArteDzAAAAjVBMVEUAAADT2enk5/HK0eXZ3uzg5PDV2+rO1efFzePn6vfk5vDd4vHd4e7Z3+/h5PHs7vbu8Pnu8Pry8/rN1Of39/zk5/Lc4Ozf4ezW3OzR1+jx8/rQ092Ki5FjZGiEhotWV1hMTVAmJidHSElxcnU3NzgWFhbL0eENDQzGzd64usNbXGB7fYJ+gIWusLjM0+b9BXA1AAAAAXRSTlMAQObYZgAABK9JREFUWMOtmItW6joQhrEtlCSNJE3lxI2IIAX3Rd7/8U7uSdv0gmVcy0vUj39m/klCF4vheErSLMuWq3zxsFjnQASEqMB5mjyC+LyRREKIweJsPnZJqAj5yanF2UxmXqoQWKADIoFls8TCsqqqCBWvZjArFYpKHFWVYKkLnrysVtu7dP9XBdAmtcA8y/JCBsaY5+nzROamqjyVtqkyEIS6GoI7zRRJGUJDqZKKJBBCq1thn8ahedWnVGEh0FDVOoQUdlRsIDQCBTB8AUlVateTK+qhIRU0ZButxYjVaNUqaT/UiJVUPFiBVvYjUOBdMNimdu8VlIxChzaG14hQRe2tq8qfM170FSBpdUkLHYQaKmM9Ute/yjIKFZuK+BiUijkvIjOwIVUjSt8morfrfihS0I6tXkHVYbrUwWCYuWK8nf+m6jKDJg1CtVdlq3p91BBqWmTAg60SUDjCrDQzhA4MgO4/h6GpNmVP7grl+jQkVG8AAfSFllEmtUlrWr/SGBREoCZ3IA5ofUY7tFgjEanimAmhG0K950tfTimU7t727zvqXUp372Ihbn8cNAoIpKSWLqjTudsfPo6nnTMr3X1+nOvThXaowvyBpdYy+7LsIiXn8/RxOtd72yUKPg8Cet2DGBT7W1wOSEgMmfTrfD4ej/XxyyijX6fzsa7r428ag24s81mWS1CcRO9OQN+OElHXbxZqF97b0ELOfupmXhxkhDaCODvtax0m3c6C95S4ZvHCzf4SqtZSQrxI+wUcrgpx/WOhfwz00IbKgSqAtVQOzbgE06gPJeHPvYF6pc2FUKnwKfzVgEpnt8dcSP1rGH9tTe3CP9qCqnOqgFkDauU2tmL6XQvI9Vp/03BBxDdtS9VzCrQBMgQCavNPKfy4yvgoDIO4hb7p12VNG1CTuPmO0N9HgQhc2VloTL8cfzWq26JJDdqmIIfzIUQQtQA6YaCcQ3WrYij8JQFhr4RWwJu7klqIQKGhaqkZAkNBKZgSyN4pcPEi88cITvq/wYC6ABKa6fzRyH+QKVhkTj+sNsAVj1MnoVpQ2Sp9rc7xqNYJr+KharNK+CPKaqDiQ89qKqhzmdBDzQGQoWkFGNapOsUZs6dK/kio3aufxn01AnWNYsydKssHQrfuoC5m9t9mL6DuQp3ONFWkpLL/D4AqJvOXdP4Ipob6C9UsodZPqqSu94vnOdCA2RCazHFUqNP7aRbUIrVOn7xM/2dQhPx8tpmLRfGjoqJGixi7Nd9I8Z9IDTKXyJZOtfn9CKqJCnnpvDV/QT/I3/tIICOPZp4mnlPt7I3K2+siFvfn73X2PppL8F1HCtLQtt/bcbunAN5KHR81g4VUNAFp9rrhB1Icm7916fmf+4TycAeJxYpz1BMhKxikxjHXR2VObJwapm6Fjj6U3TLxZhBje4PX4bit19HTeRtjihnImJw6rodPR494M/GTnh4nF6a4TE8fY0p8D5OPVtRGnl4sj13SG/Ml6eqckHygd7tebxOdWtrBuq3pcg+zbQqmyuxbaHa7GUyhO9d1NnbgPLrP3x2ppvoQzLFn2xPE3pjjqhamE57tj8dzYIrbfJWeu01vt3SdjIn8H15BAurg1GiGAAAAAElFTkSuQmCC",
  "gemini":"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",
  "grok":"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",
  "hark":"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",
  "instinct":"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",
  "perplexity":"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",
  "muse":"iVBORw0KGgoAAAANSUhEUgAAAFQAAABUCAMAAAArteDzAAAArlBMVEUAAAD09PT39/f5+fn29vb8/f3x8O7i4uP8/Pvu8PHU1NW61PNkmvBChe5OkO+myfODq/EZaO4CWu12qPDF2vMreO7m7PNoqPMXdO8BaO4Lb++UvvHY5POZw/NWmPE2ivEAbfAqde5tq/F3s/TV4vCFte+zzPMlh/RHmPMBdvaNwfScw+87he7J2+8UevIXhvmHuvKmyvE3lfcqkvpXpvYBgv5Jofjs7O3q6urr6+s0ok2FAAAAAXRSTlMAQObYZgAABKBJREFUWMPtmItyokoQhjW0LCOJRiVoBA2rRrxfMbrv/2Lb3cMARi5Gd7fOqcpfW8o4Mx9/X4bKUip961v/Z5UL9SXag6ZB5SrpmvZwDfuHdh0vlvajyOWXkYzNdVu+BUkq/wVmDvUOZgWyqDflM8prRt3vYVYq6T2g3wdNtXpPRllpWX24F/rwp8uUFf9fgd5ZJ3y6pECNi1WGuPJhJQWXzCpRUJXo23x8qtUvbmWEOh/zZTW1oxLQinhuNJvNRv2cmAXlcRo0Xoxf0GqyahDSwKpbEDOMcySPy5lQnCbms2Q2X2zp3253XrttOwk1PikVmryz01BQl8ei/UpyjExVMqDxClMx0Sn/0OsytA9GDjYvfMNwXxSz+cRQ9+21GGrkQsVjxGz2BVft1UOk58VQgC9CZZF+st0BbbY67DOGWsP+cPQlaJjQ1lMTQe/kqs9EVFsuGvt4PXGNT7bToAA8aT/JBrVeENqtE6MTMj30jYss35uiZgZEUNwJeVAZfMM0G+ivY+JdaorpDQlqT7yph9hBBSrSYw40TJcM/tmYUxqpTeddxHU7BHUI4KBLsjqA0IY6helQut+j6qQWQRe2YS8IV3vDj2kdKSN/ykanQ0gqBwrLnxz8GLg62JjgkNGVQ7Xp4s8wmIb6BIVs6Jijb2HmFgQdgEsWvb65IrQFYK4VdAPnSoNyuoFTunAxSupNbwMbYna3DPWXYPcVczq7Gipaje4CDYFJp707ttnoxOZqvbnQW0XQnmSJYigIa+zSt0PRd6wNl34O71gcb2e7O8LtKQWrOi+vB4FZCFXi4r+ZoVFoY8G9idgQc73Z0ydVDWbI37m5UF2oYAQfzVqLM9rDITaRF1g+QQMu1poM4tXhsDbzobqCUvE974kaiVJJpwjbndtpbUooZt4OkFkEBekU0SOfjuaKjTqAjUW4CbdTW9TpG1sBegdSQfhcSoECs+MpoVFY+lHRfUu2wH4Eoz0ZPWxkBxQXqt5VzKmDe8y4k/Agcbn2Lgyk0VE2FBLh6/CeNCpgGzHRoBjSxc4er4m57oW7UqGCpWOxUG3FxIxiimeKucJzJNp09THasdFAhDshGxqqljQqYKigExsngynm8mPIzL2lNhZC5ekMM4pSj6b1FoRuTwi65+APM13tMQqg+sgPoTuXNwUhNKBJe8dFl8HbEbTIqb5cSeZqLvdMVDvR0I2h+2XELHbKTzo87X1bZmMXPkJ50t0p5nobM0V+9VGWdLo25SZbOp24ahQyZ2p9Yfi0SD7vV47Q5S/cRD7dgv4NQ+ZGFECrZ+HrWzyXvnOM0oEPu/1WTgkx+uB8zo4iKbj8o7cqzrWcz5dsS4+HcXNsgmBjRR4zoaXz2xJMPxsm9+v68ZgcS+gls6SJO6X9KyjcC00L/yQ4q8eboWn/4S2LI4o/IoUj8XlK8EAk50T6Cw+Z1OONEunvO063Ewl6SoWS1ew9mRMyugyjlNUbrEqoENkvpm6KnzvmV6lU+mNeww7IYfID8NqYoz7Ds1T0uvOUUS5xQZWfOminUrHKJ9C06w6WpsFVL2VDVavVorfHuOR63re+9Z/Tb0xvNwpSh2ygAAAAAElFTkSuQmCC",
  "xiaodou":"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",
]
@MainActor private let paneMarks: [String:UIImage] = providerPNG.reduce(into: [String:UIImage]()) { result, entry in
  guard let bytes = Data(base64Encoded: entry.value), let source = UIImage(data: bytes) else { return }
  let bounds = CGRect(x:0,y:0,width:30,height:30)
  let inset: CGFloat = entry.key == "hark" ? 4 : (entry.key == "dot" ? 2 : 0)
  let image = UIGraphicsImageRenderer(size:bounds.size).image { context in
    UIBezierPath(roundedRect:bounds,cornerRadius:8).addClip()
    UIColor.white.setFill()
    context.fill(bounds)
    let scale = (30 - inset * 2) / max(source.size.width, source.size.height)
    let w = source.size.width * scale
    let h = source.size.height * scale
    source.draw(in:CGRect(x:(30-w)/2,y:(30-h)/2,width:w,height:h))
  }
  result[entry.key] = image.withRenderingMode(.alwaysOriginal)
}

// Let UIKit own selection, gesture tracking, material and accessibility.
@MainActor
final class DiehaoTabBar: UITabBar, UITabBarDelegate {
  var onPick: ((Int)->Void)?
  private var lastPick = -1
  func configure(labels:[String], selected:Int, badges:[String] = [], updateBadges:[Bool] = []) {
    delegate = self
    if items?.map({ $0.title ?? "" }) != labels {
      let icons = ["person.2","square.on.square","gearshape"]
      let entries = labels.enumerated().map { index, name in
        UITabBarItem(title:name,image:UIImage(systemName:icons[index]),selectedImage:UIImage(systemName:icons[index]+".fill"))
      }
      setItems(entries,animated:false)
    }
    guard let entries = items, entries.indices.contains(selected) else { return }
    for (index,item) in entries.enumerated() {
      item.tag = index
      let available=updateBadges.indices.contains(index) && updateBadges[index]
      let unread=badges.indices.contains(index) ? badges[index] : ""
      item.badgeValue = available ? "" : (unread.isEmpty ? nil : unread)
      item.badgeColor = .systemRed
      item.accessibilityValue = available ? AccountSessionLanguage.text("发现新版本","Update available","新しいバージョン","새 버전 사용 가능") : nil
    }
    if selectedItem !== entries[selected] { selectedItem = entries[selected] }
    lastPick = selected
  }
  func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
    if item.tag != lastPick { UISelectionFeedbackGenerator().selectionChanged() }
    lastPick = item.tag
    onPick?(item.tag)
  }
}

// A UIView mask is used directly on the blur view. UIGlassEffect draws its
// own specular rim, which makes a full-height sliding drawer look outlined.
private final class PaneDrawerFadeMask: UIView {
  override class var layerClass: AnyClass { CAGradientLayer.self }
  override init(frame: CGRect) {
    super.init(frame: frame)
    guard let gradient = layer as? CAGradientLayer else { return }
    gradient.startPoint = CGPoint(x: 0, y: 0.5)
    gradient.endPoint = CGPoint(x: 1, y: 0.5)
    gradient.colors = [UIColor.clear.cgColor, UIColor.black.withAlphaComponent(0.18).cgColor,
                       UIColor.black.withAlphaComponent(0.60).cgColor, UIColor.black.cgColor]
    gradient.locations = [0, 0.08, 0.19, 0.32]
    isUserInteractionEnabled = false
  }
  required init?(coder: NSCoder) { return nil }
}

// Only installed on the manager-owned web view. No remote account site has access.
@MainActor
final class NativeManagerChrome: NSObject, WKScriptMessageHandler, UISearchBarDelegate, UIGestureRecognizerDelegate {
  static var parked: AccountWebViewController?
  static weak var windowHost: AccountWebViewController?
  private static weak var current: NativeManagerChrome?
  private weak var openingHost: UIView?
  private var openingDistance: CGFloat = 0
  private var openingRelease: Bool?
  private var openingToken = UUID()
  private var settlingDrawer = false
  private var closingAwaitingBridge = false
  private var managerDrawerEligible = false
  private weak var managerEdge: UIScreenEdgePanGestureRecognizer?
  private weak var closePan: UIPanGestureRecognizer?
  private weak var chipRail: UIScrollView?
  private weak var webView: WKWebView?
  private let systemTabs = DiehaoTabBar()
  private var chrome: [UIView] = []
  private var drawerView: UIView?
  private var drawerBackdrop: UIVisualEffectView?
  private var drawerBlurAnimator: UIViewPropertyAnimator?
  private var drawerRows: [(UIButton, String, String)] = []
  private var platformKey = ""
  private var categoryButtons: [(String, UIButton)] = []
  private weak var noMatch: UILabel?
  private weak var accountScroll: UIScrollView?
  private var lastDrawerKey: Data?
  private var lastTheme = ""
  private var closeID = -1
  private var searchQuery = ""

  init(webView: WKWebView) {
    self.webView = webView
    super.init()
    Self.current = self
    let edge = UIScreenEdgePanGestureRecognizer(target:self,action:#selector(handleManagerEdge(_:)))
    edge.edges = .right
    edge.delegate = self
    webView.addGestureRecognizer(edge)
    managerEdge = edge
  }

  // Native frame updates stay on the main thread; JS only opens/closes the
  // manager drawer once. If the bridge arrives mid-gesture, use the last
  // distance immediately rather than starting a separate entrance animation.
  private func travel(_ host:UIView) -> CGFloat { max(1, host.bounds.width * 0.78) }
  private func removeDrawerBackdrop() {
    drawerBlurAnimator?.stopAnimation(true)
    drawerBlurAnimator=nil
    drawerBackdrop?.removeFromSuperview()
    drawerBackdrop=nil
  }
  private func prepareDrawerBackdrop(_ host: UIView, theme: String) {
    if let existing=drawerBackdrop, existing.superview === host { return }
    removeDrawerBackdrop()
    guard !UIAccessibility.isReduceTransparencyEnabled else { return }
    let backdrop=UIVisualEffectView(effect:nil)
    backdrop.frame=host.bounds
    backdrop.autoresizingMask=[.flexibleWidth,.flexibleHeight]
    backdrop.isUserInteractionEnabled=false
    backdrop.accessibilityElementsHidden=true
    applyStyle(backdrop,theme:theme)
    host.addSubview(backdrop)
    drawerBackdrop=backdrop
    let animator=UIViewPropertyAnimator(duration:1,curve:.linear) {
      backdrop.effect=UIBlurEffect(style:.systemUltraThinMaterial)
    }
    animator.pausesOnCompletion=true
    animator.startAnimation()
    animator.pauseAnimation()
    animator.fractionComplete=0
    drawerBlurAnimator=animator
  }
  private func updateDrawerBlur(_ progress:CGFloat) {
    drawerBlurAnimator?.fractionComplete=min(1,max(0,progress))*0.72
  }
  private func beginOpening(_ host:UIView, window:AccountWebViewController?) -> Bool {
    guard openingHost == nil, !settlingDrawer, !closingAwaitingBridge, drawerView == nil else { return false }
    openingHost = host
    openingDistance = 0
    openingRelease = nil
    openingToken = UUID()
    Self.windowHost = window
    prepareDrawerBackdrop(host,theme:lastTheme)
    if window != nil { AccountSessionCoordinator.shared.showAccountSwitcher() }
    else { webView?.evaluateJavaScript("window.__maamOpenManagerDrawer?.()",completionHandler:nil) }
    let token = openingToken
    DispatchQueue.main.asyncAfter(deadline:.now()+1.2) { [weak self] in
      guard let self=self, self.openingToken == token, self.openingHost != nil, self.drawerView == nil else { return }
      self.resetOpening()
      self.removeDrawerBackdrop()
      Self.windowHost = nil
      self.webView?.evaluateJavaScript("window.__maamCloseIosWindowSwitcher?.()",completionHandler:nil)
    }
    return true
  }
  static func beginWindowDrawer(_ window:AccountWebViewController) -> Bool {
    current?.beginOpening(window.view,window:window) ?? false
  }
  static func updateWindowDrawer(_ window:AccountWebViewController, distance:CGFloat) {
    guard let chrome=current,chrome.openingHost === window.view else { return }
    chrome.updateOpening(distance)
  }
  static func endWindowDrawer(_ window:AccountWebViewController, distance:CGFloat, velocity:CGFloat, cancelled:Bool) {
    guard let chrome=current,chrome.openingHost === window.view else { return }
    chrome.endOpening(distance,velocity:velocity,cancelled:cancelled)
  }
  private func updateOpening(_ distance:CGFloat) {
    guard let host=openingHost,openingRelease == nil else { return }
    openingDistance=min(travel(host),max(0,distance))
    updateDrawerBlur(openingDistance/travel(host))
    if let drawer=drawerView,drawer.superview === host {
      drawer.transform=CGAffineTransform(translationX:travel(host)-openingDistance,y:0)
    }
  }
  private func endOpening(_ distance:CGFloat, velocity:CGFloat, cancelled:Bool) {
    guard let host=openingHost else { return }
    updateOpening(distance)
    let keep = !cancelled && (openingDistance >= travel(host)*0.42 || (openingDistance >= 20 && velocity > 500))
    openingRelease=keep
    if let drawer=drawerView, drawer.superview === host { finishOpening(keep) }
  }
  private func resetOpening() {
    openingHost=nil;openingDistance=0;openingRelease=nil;openingToken=UUID()
  }
  private func finishOpening(_ keep:Bool) {
    resetOpening()
    settleDrawer(open:keep)
  }
  private func settleDrawer(open:Bool) {
    guard let drawer=drawerView,let host=drawer.superview,!settlingDrawer else { return }
    settlingDrawer=true
    drawer.isUserInteractionEnabled=false
    let destination=open ? CGAffineTransform.identity : CGAffineTransform(translationX:travel(host),y:0)
    let finish: (Bool)->Void = { [weak self,weak drawer] _ in
      guard let self=self,let drawer=drawer,self.drawerView === drawer else { return }
      self.settlingDrawer=false
      if open { drawer.isUserInteractionEnabled=true }
      else {
        self.closingAwaitingBridge=true
        drawer.removeFromSuperview()
        self.removeDrawerBackdrop()
        self.drawerView=nil
        Self.windowHost=nil
        self.webView?.evaluateJavaScript("window.__maamCloseIosWindowSwitcher?.()",completionHandler:nil)
        DispatchQueue.main.asyncAfter(deadline:.now()+0.6) { [weak self] in self?.closingAwaitingBridge=false }
      }
    }
    if UIAccessibility.isReduceMotionEnabled {
      drawer.transform=destination;updateDrawerBlur(open ? 1 : 0);finish(true)
    }else{
      UIView.animate(withDuration:0.22,delay:0,options:[.beginFromCurrentState,.curveEaseOut],animations:{drawer.transform=destination;self.updateDrawerBlur(open ? 1 : 0)},completion:finish)
    }
  }

  @objc private func handleManagerEdge(_ gesture:UIScreenEdgePanGestureRecognizer) {
    guard let host=webView?.superview else { return }
    let distance = -gesture.translation(in:host).x
    switch gesture.state {
    case .began: if beginOpening(host,window:nil) { updateOpening(distance) }
    case .changed: if openingHost === host { updateOpening(distance) }
    case .ended,.cancelled,.failed:
      if openingHost === host { endOpening(distance,velocity:-gesture.velocity(in:host).x,cancelled:gesture.state != .ended) }
    default: break
    }
  }

  @objc private func handleDrawerPan(_ gesture:UIPanGestureRecognizer) {
    guard let drawer=drawerView,let host=drawer.superview, !settlingDrawer,openingHost == nil else { return }
    let offset=max(0,min(travel(host),gesture.translation(in:host).x))
    switch gesture.state {
    case .began,.changed: drawer.transform=CGAffineTransform(translationX:offset,y:0);updateDrawerBlur(1-offset/travel(host))
    case .ended,.cancelled,.failed:
      let close=gesture.state == .ended && (offset>=travel(host)*0.42 || (offset>=20 && gesture.velocity(in:host).x>500))
      settleDrawer(open:!close)
    default:break
    }
  }
  func gestureRecognizerShouldBegin(_ gestureRecognizer:UIGestureRecognizer)->Bool {
    guard let pan=gestureRecognizer as? UIPanGestureRecognizer,let host=pan.view?.superview else { return false }
    let velocity=pan.velocity(in:host)
    if gestureRecognizer === managerEdge {
      return managerDrawerEligible && drawerView == nil && openingHost == nil && !settlingDrawer && !closingAwaitingBridge && velocity.x<0 && -velocity.x>abs(velocity.y)*1.2
    }
    return gestureRecognizer === closePan && !settlingDrawer && openingHost == nil && velocity.x>0 && velocity.x>abs(velocity.y)*1.2
  }
  func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer,shouldReceive touch:UITouch)->Bool {
    guard gestureRecognizer === closePan else { return true }
    if let rail=chipRail,let v=touch.view,v === rail || v.isDescendant(of:rail) { return false }
    var node=touch.view
    while let v=node { if v is UITextField || v is UISearchBar { return false };node=v.superview }
    return true
  }

  // Resolve by stable identity after dismissal. A snapshot update can reorder
  // the drawer during the transition, invalidating a positional button ID.
  private func selectProfile(_ provider:String, _ uuid:String, fallback:Int) {
    guard let vc = Self.windowHost, drawerView?.superview === vc.view else {
      activate(fallback)
      return
    }
    guard drawerView?.isUserInteractionEnabled == true else { return }
    if vc.isDisplaying(provider:provider,uuid:uuid) {
      closeDrawer()
      return
    }
    guard let encoded = try? JSONSerialization.data(withJSONObject:[provider,uuid]),
          let keys = String(data:encoded,encoding:.utf8) else { return }
    drawerView?.isUserInteractionEnabled = false
    Self.windowHost = nil
    UISelectionFeedbackGenerator().selectionChanged()
    PaneWindowLoadingCover.beginBridge(in: vc.view.window, style: lastTheme == "dark" ? .dark : .light)
    vc.leaveWindow(settings:false) { [weak self] in
      guard let webView = self?.webView else {
        PaneWindowLoadingCover.finishBridge()
        return
      }
      webView.evaluateJavaScript("window.__maamSelectProfile?.(...\(keys))") { result, error in
        if error != nil || (result as? Bool) != true {
          PaneWindowLoadingCover.finishBridge()
        }
      }
    }
  }

  private func activate(_ id: Int) {
    guard id >= 0 else { return }
    if id == closeID, drawerView != nil { closeDrawer(); return }
    if let vc = Self.windowHost, drawerView?.superview === vc.view {
      Self.windowHost = nil
      if id != closeID {
        drawerView?.isUserInteractionEnabled = false
        vc.leaveWindow(settings:false) { [weak self] in self?.activate(id) }
        return
      }
    }
    webView?.evaluateJavaScript("window.__maamNativeChromeActivate && window.__maamNativeChromeActivate(\(id));", completionHandler: nil)
  }

  private func number(_ data: [String: Any], _ key: String) -> CGFloat {
    CGFloat((data[key] as? NSNumber)?.doubleValue ?? 0)
  }

  private func frame(_ data: [String: Any]) -> CGRect {
    CGRect(x: number(data,"x"), y: number(data,"y"), width: number(data,"w"), height: number(data,"h"))
  }

  private func glassEffect(clear: Bool = false) -> UIVisualEffect {
    if #available(iOS 26.0, *) {
      let effect = UIGlassEffect(style: clear ? .clear : .regular)
      effect.isInteractive = true
      return effect
    }
    return UIBlurEffect(style: .systemMaterial)
  }

  private func makeGlassButton(_ item: [String: Any], clear: Bool = true) -> UIButton {
    let b = UIButton(type: .system)
    var cfg: UIButton.Configuration
    if #available(iOS 26.0, *) {
      cfg = clear ? .clearGlass() : .glass()
    } else {
      cfg = .plain()
      cfg.background.visualEffect = UIBlurEffect(style: .systemMaterial)
      cfg.background.cornerRadius = 22
    }
    cfg.cornerStyle = .capsule
    let symbol = item["symbol"] as? String ?? ""
    let label = item["label"] as? String ?? ""
    if let image = UIImage(systemName: symbol), !symbol.isEmpty {
      cfg.image = image.withConfiguration(UIImage.SymbolConfiguration(pointSize: 20, weight: .medium))
    } else { cfg.title = label }
    cfg.baseForegroundColor = .label
    cfg.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10)
    b.configuration = cfg
    b.accessibilityLabel = label
    let id = item["id"] as? Int ?? -1
    b.addAction(UIAction { [weak self] _ in self?.activate(id) }, for: .touchUpInside)
    return b
  }

  private func applyStyle(_ v: UIView, theme: String) {
    v.overrideUserInterfaceStyle = theme == "dark" ? .dark : .light
  }

  func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
    guard message.frameInfo.isMainFrame, let wv = webView, let host = wv.superview,
          let data = message.body as? [String: Any] else { return }
    let theme = data["theme"] as? String ?? "light"
    AccountSessionAppearance.setDark(theme == "dark")
    let d = data["drawer"] as? [String: Any]
    managerDrawerEligible = data["drawerGestureEnabled"] as? Bool ?? false
    let tabs = data["tabs"] as? [[String: Any]] ?? []
    let headers = data["headers"] as? [[String: Any]] ?? []
    chrome.forEach { $0.removeFromSuperview() }
    chrome.removeAll()
    if data["dock"] is [String:Any], tabs.count == 3 {
      if systemTabs.superview !== host {
        systemTabs.removeFromSuperview()
        host.addSubview(systemTabs)
        systemTabs.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
          systemTabs.leadingAnchor.constraint(equalTo:wv.leadingAnchor),
          systemTabs.trailingAnchor.constraint(equalTo:wv.trailingAnchor),
          systemTabs.bottomAnchor.constraint(equalTo:wv.bottomAnchor),
          systemTabs.topAnchor.constraint(equalTo:wv.safeAreaLayoutGuide.bottomAnchor,constant:-72)
        ])
      }
      applyStyle(systemTabs,theme:theme)
      systemTabs.configure(labels:tabs.map { $0["label"] as? String ?? "" },
        selected:tabs.firstIndex(where:{ $0["selected"] as? Bool == true }) ?? 1,
        badges:tabs.map { $0["badge"] as? String ?? "" },
        updateBadges:tabs.map { $0["updateBadge"] as? Bool ?? false })
      systemTabs.onPick = { [weak self] index in
        guard tabs.indices.contains(index), let id = tabs[index]["id"] as? Int else { return }
        if index == 1, let identity = data["resume"] as? [String:String],
           let provider = identity["provider"], let uuid = identity["uuid"],
           Self.parked?.resumeWindow(provider:provider,uuid:uuid) == true { return }
        self?.activate(id)
      }
      systemTabs.isHidden = false
    } else { systemTabs.isHidden = true }
    if let filter = data["filter"] as? [[String:Any]], filter.count == 3,
       let raw = data["filterFrame"] as? [String:Any] {
      let selector = UISegmentedControl(items:filter.map { $0["label"] as? String ?? "" })
      selector.frame = wv.convert(frame(raw),to:host)
      selector.selectedSegmentIndex = filter.firstIndex(where:{ $0["selected"] as? Bool == true }) ?? 0
      selector.addAction(UIAction { [weak self, weak selector] _ in
        guard let index = selector?.selectedSegmentIndex,filter.indices.contains(index),
              let id = filter[index]["id"] as? Int else { return }
        self?.activate(id)
      },for:.valueChanged)
      applyStyle(selector,theme:theme)
      host.addSubview(selector)
      chrome.append(selector)
    }
    for item in headers {
      guard let raw = item["frame"] as? [String: Any] else { continue }
      let b = makeGlassButton(item,clear:false)
      b.frame = wv.convert(frame(raw), to: host)
      applyStyle(b, theme: theme)
      host.addSubview(b)
      chrome.append(b)
    }
    if let data = d {
      if closingAwaitingBridge { return }
      let key = try? JSONSerialization.data(withJSONObject: data, options: [.sortedKeys])
      if drawerView == nil || (!settlingDrawer && openingHost == nil && closePan?.state != .changed && (key != lastDrawerKey || theme != lastTheme)) {
        showDrawer(data, on: Self.windowHost?.view ?? host, webView: wv, theme: theme)
        lastDrawerKey = key
      } else if let drawerView = drawerView {
        if let backdrop=drawerBackdrop, backdrop.superview === drawerView.superview {
          backdrop.superview?.bringSubviewToFront(backdrop)
        }
        drawerView.superview?.bringSubviewToFront(drawerView)
      }
    } else {
      removeDrawerBackdrop()
      drawerView?.removeFromSuperview()
      drawerView = nil
      settlingDrawer=false
      closingAwaitingBridge=false
      drawerRows.removeAll()
      lastDrawerKey = nil
      searchQuery = ""
      platformKey = ""
      categoryButtons.removeAll()
    }
    lastTheme = theme
    PaneWindowLoadingCover.managerUpdated(switching: data["switching"] as? Bool ?? false)
    let drawerClass = d == nil ? "false" : "true"
    wv.evaluateJavaScript("document.documentElement.classList.add('native-chrome-live');document.documentElement.classList.toggle('native-drawer-live',\(drawerClass));", completionHandler: nil)
  }

  private func showDrawer(_ data: [String: Any], on host: UIView, webView: WKWebView, theme: String) {
    drawerView?.removeFromSuperview()
    drawerRows.removeAll()
    let isInteractive = openingHost === host
    prepareDrawerBackdrop(host,theme:theme)
    updateDrawerBlur(isInteractive ? openingDistance/travel(host) : 1)
    let wrapper = UIView(frame: host.bounds)
    wrapper.autoresizingMask = [.flexibleWidth,.flexibleHeight]
    applyStyle(wrapper, theme: theme)
    host.addSubview(wrapper)
    drawerView = wrapper
    // Native adaptive blur without a glass capsule border. Glass buttons stay native.
    let material = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    material.frame = wrapper.bounds
    material.backgroundColor = .clear
    material.layer.borderWidth = 0
    if isInteractive {
      wrapper.transform=CGAffineTransform(translationX:travel(host)-openingDistance,y:0)
      wrapper.isUserInteractionEnabled=false
    } else if !UIAccessibility.isReduceMotionEnabled {
      wrapper.transform=CGAffineTransform(translationX:travel(host),y:0)
      UIView.animate(withDuration:0.24,delay:0,options:[.beginFromCurrentState,.curveEaseOut],animations:{wrapper.transform = .identity})
    }
    material.autoresizingMask = [.flexibleWidth,.flexibleHeight]
    material.isUserInteractionEnabled = false
    wrapper.addSubview(material)
    // A transparent gradient on the material, never a painted colored backdrop.
    let fadeMask = PaneDrawerFadeMask(frame: material.bounds)
    fadeMask.autoresizingMask = [.flexibleWidth,.flexibleHeight]
    material.mask = fadeMask
    material.autoresizingMask = [.flexibleHeight,.flexibleWidth]
    wrapper.accessibilityViewIsModal = true
    let panel = UIView()
    panel.translatesAutoresizingMaskIntoConstraints = false
    wrapper.addSubview(panel)
    let close = data["close"] as? [String: Any] ?? [:]
    closeID = close["id"] as? Int ?? -1
    let right = UIButton(type: .custom)
    right.translatesAutoresizingMaskIntoConstraints = false
    right.accessibilityLabel = close["label"] as? String ?? "Close"
    right.addAction(UIAction { [weak self] _ in self?.activate(self?.closeID ?? -1) }, for: .touchUpInside)
    wrapper.addSubview(right)
    let heading = UILabel()
    heading.text = data["title"] as? String ?? ""
    heading.font = .systemFont(ofSize: 29, weight: .bold)
    heading.textColor = .label
    let closeButton = makeGlassButton(close)
    closeButton.widthAnchor.constraint(equalToConstant: 44).isActive = true
    closeButton.heightAnchor.constraint(equalToConstant: 44).isActive = true
    let headingStack = UIStackView(arrangedSubviews:[heading,closeButton])
    headingStack.alignment = .center
    headingStack.distribution = .fill
    let body = UIStackView()
    body.axis = .vertical
    body.spacing = 8
    body.translatesAutoresizingMaskIntoConstraints = false
    panel.addSubview(body)
    body.addArrangedSubview(headingStack)
    if data["search"] as? Bool == true {
      let search = UISearchBar()
      search.searchBarStyle = .minimal
      search.placeholder = AccountSessionLanguage.text("搜索账号", "Search accounts", "アカウントを検索", "계정 검색")
      search.text = searchQuery
      search.delegate = self
      body.addArrangedSubview(search)
    }
    categoryButtons.removeAll()
    let categories = data["categories"] as? [[String:String]] ?? []
    if !categories.contains(where: { $0["key"] == platformKey }) { platformKey = "" }
    let rail = UIScrollView()
    chipRail=rail
    if categories.count > 1 {
      rail.showsHorizontalScrollIndicator = false
      rail.delaysContentTouches = false
      let chips = UIStackView()
      chips.axis = .horizontal
      chips.spacing = 6
      chips.translatesAutoresizingMaskIntoConstraints = false
      rail.addSubview(chips)
      body.addArrangedSubview(rail)
      NSLayoutConstraint.activate([
        rail.heightAnchor.constraint(equalToConstant: 44),
        chips.leadingAnchor.constraint(equalTo: rail.contentLayoutGuide.leadingAnchor),
        chips.trailingAnchor.constraint(equalTo: rail.contentLayoutGuide.trailingAnchor),
        chips.topAnchor.constraint(equalTo: rail.contentLayoutGuide.topAnchor),
        chips.bottomAnchor.constraint(equalTo: rail.contentLayoutGuide.bottomAnchor),
        chips.heightAnchor.constraint(equalTo: rail.frameLayoutGuide.heightAnchor)
      ])
      for category in categories {
        guard let key = category["key"], let name = category["name"] else { continue }
        let button = UIButton(type: .system)
        var cfg = UIButton.Configuration.plain()
        cfg.title = name + "  " + (category["count"] ?? "")
        cfg.titleLineBreakMode = .byTruncatingTail
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 11, bottom: 4, trailing: 11)
        cfg.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { input in
          var out = input
          out.font = .systemFont(ofSize: 14, weight: .medium)
          return out
        }
        button.configuration = cfg
        button.widthAnchor.constraint(lessThanOrEqualToConstant: 185).isActive = true
        button.addAction(UIAction { [weak self, weak rail, weak button] _ in
          guard let self = self, let rail = rail, let button = button else { return }
          self.platformKey = key
          self.searchBarFilter(self.searchQuery)
          rail.scrollRectToVisible(button.convert(button.bounds, to: rail).insetBy(dx:-5,dy:0), animated: !UIAccessibility.isReduceMotionEnabled)
        }, for: .touchUpInside)
        chips.addArrangedSubview(button)
        categoryButtons.append((key,button))
      }
    }
    let scroll = UIScrollView()
    accountScroll = scroll
    scroll.showsVerticalScrollIndicator = false
    scroll.keyboardDismissMode = .interactive
    scroll.isDirectionalLockEnabled = true
    let list = UIStackView()
    list.axis = .vertical
    list.spacing = 0
    list.translatesAutoresizingMaskIntoConstraints = false
    scroll.addSubview(list)
    body.addArrangedSubview(scroll)
    NSLayoutConstraint.activate([
      list.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
      list.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
      list.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
      list.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
      list.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
    ])
    for row in data["rows"] as? [[String: Any]] ?? [] {
      let b = UIButton(type:.system)
      var cfg = UIButton.Configuration.plain()
      let label = row["label"] as? String ?? ""
      let subtitle = row["subtitle"] as? String ?? ""
      cfg.title = label
      if !subtitle.isEmpty { cfg.subtitle = subtitle }
      let customAvatar: UIImage? = {
        guard let value = row["avatar"] as? String, value.count <= 220000,
              let comma = value.firstIndex(of: ","),
              ["data:image/png;base64", "data:image/jpeg;base64"].contains(String(value[..<comma])),
              let bytes = Data(base64Encoded: String(value[value.index(after: comma)...])),
              let source = UIImage(data: bytes) else { return nil }
        let bounds = CGRect(x:0,y:0,width:30,height:30)
        let rendered = UIGraphicsImageRenderer(size:bounds.size).image { _ in
          UIBezierPath(roundedRect:bounds,cornerRadius:8).addClip()
          source.draw(in:bounds)
        }
        return rendered.withRenderingMode(.alwaysOriginal)
      }()
      let mark = customAvatar ?? paneMarks[row["provider"] as? String ?? ""]
      cfg.image = mark ?? UIImage(systemName: row["symbol"] as? String ?? "person.crop.circle", withConfiguration: UIImage.SymbolConfiguration(pointSize:24,weight:.regular))
      cfg.imagePadding = 15
      cfg.titleAlignment = .leading
      cfg.baseForegroundColor = .label
      cfg.contentInsets = NSDirectionalEdgeInsets(top:5,leading:4,bottom:5,trailing:4)
      if row["selected"] as? Bool == true {
        cfg.baseForegroundColor = .systemBlue
        cfg.background.cornerRadius = 16
        cfg.title = label + "  ✓"
        b.accessibilityTraits = [.button,.selected]
      }
      b.contentHorizontalAlignment = .leading
      b.configuration = cfg
      let id = row["id"] as? Int ?? -1
      let provider = row["provider"] as? String ?? ""
      let uuid = row["uuid"] as? String ?? ""
      b.addAction(UIAction { [weak self] _ in
        if !provider.isEmpty && !uuid.isEmpty { self?.selectProfile(provider,uuid,fallback:id) }
        else { self?.activate(id) }
      }, for:.touchUpInside)
      b.heightAnchor.constraint(greaterThanOrEqualToConstant:52).isActive = true
      list.addArrangedSubview(b)
      let lookup = row["lookup"] as? String ?? ""
      drawerRows.append((b, label + " " + subtitle + " " + lookup, provider.isEmpty ? "ext" : "p:" + provider))
    }
    let empty = UILabel()
    empty.text = AccountSessionLanguage.text("未找到匹配的账号", "No matching accounts", "一致するアカウントがありません", "일치하는 계정이 없습니다")
    empty.textColor = .secondaryLabel
    empty.font = .preferredFont(forTextStyle: .subheadline)
    empty.textAlignment = .center
    empty.numberOfLines = 0
    list.addArrangedSubview(empty)
    noMatch = empty
    let footer = UIStackView()
    footer.axis = .horizontal
    footer.spacing = 14
    footer.alignment = .center
    for item in data["footer"] as? [[String: Any]] ?? [] {
      let b = makeGlassButton(item, clear:false)
      var cfg = b.configuration
      cfg?.title = item["label"] as? String
      cfg?.imagePadding = 8
      b.configuration = cfg
      b.heightAnchor.constraint(equalToConstant:48).isActive = true
      footer.addArrangedSubview(b)
    }
    footer.addArrangedSubview(UIView())
    body.addArrangedSubview(footer)
    NSLayoutConstraint.activate([
      panel.trailingAnchor.constraint(equalTo:wrapper.safeAreaLayoutGuide.trailingAnchor,constant:-14),
      panel.topAnchor.constraint(equalTo:wrapper.safeAreaLayoutGuide.topAnchor,constant:18),
      panel.bottomAnchor.constraint(equalTo:wrapper.safeAreaLayoutGuide.bottomAnchor,constant:-14),
      panel.widthAnchor.constraint(equalTo:wrapper.safeAreaLayoutGuide.widthAnchor,multiplier:0.76,constant:-24),
      right.leadingAnchor.constraint(equalTo:wrapper.leadingAnchor),
      right.trailingAnchor.constraint(equalTo:panel.leadingAnchor),
      right.topAnchor.constraint(equalTo:wrapper.topAnchor),
      right.bottomAnchor.constraint(equalTo:wrapper.bottomAnchor),
      body.leadingAnchor.constraint(equalTo:panel.leadingAnchor),
      body.trailingAnchor.constraint(equalTo:panel.trailingAnchor),
      body.topAnchor.constraint(equalTo:panel.topAnchor),
      body.bottomAnchor.constraint(equalTo:panel.bottomAnchor)
    ])
    let pan=UIPanGestureRecognizer(target:self,action:#selector(handleDrawerPan(_:)))
    pan.delegate=self
    pan.maximumNumberOfTouches=1
    wrapper.addGestureRecognizer(pan)
    closePan=pan
    scroll.panGestureRecognizer.require(toFail:pan)
    wrapper.layoutIfNeeded()
    if let chosen = categoryButtons.first(where: { $0.0 == platformKey })?.1 {
      rail.scrollRectToVisible(chosen.convert(chosen.bounds, to: rail), animated:false)
    }
    searchBarFilter(searchQuery)
    if isInteractive,let keep=openingRelease { finishOpening(keep) }
  }

  @objc private func closeDrawer() {
    guard drawerView != nil else { return }
    resetOpening()
    settleDrawer(open:false)
  }

  private func searchBarFilter(_ query:String) {
    searchQuery=query
    let q = query.trimmingCharacters(in:.whitespacesAndNewlines)
    var any = false
    for (button,text,tag) in drawerRows {
      button.isHidden = (!platformKey.isEmpty && tag != platformKey) || (!q.isEmpty && !text.localizedCaseInsensitiveContains(q))
      if !button.isHidden { any = true }
    }
    noMatch?.isHidden = any
    accountScroll?.setContentOffset(.zero, animated:false)
    for (tag,button) in categoryButtons {
      let selected = platformKey == tag
      var cfg = button.configuration
      cfg?.baseForegroundColor = selected ? .systemBlue : .secondaryLabel
      cfg?.background.backgroundColor = selected ? UIColor.systemBlue.withAlphaComponent(0.13) : UIColor.tertiarySystemFill
      cfg?.cornerStyle = .capsule
      button.configuration = cfg
      button.accessibilityTraits = selected ? [.button, .selected] : .button
    }
  }
  func searchBar(_ searchBar: UISearchBar, textDidChange searchText: String) { searchBarFilter(searchText) }
  func searchBarSearchButtonClicked(_ searchBar: UISearchBar) { searchBar.resignFirstResponder() }
}
