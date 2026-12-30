import Cocoa
import WebKit

let app = NSApplication.shared
let web = CommandLine.arguments.contains("webkit")
let bench = CommandLine.arguments.contains("bench")
let rect = NSRect(x: 0, y: 0, width: 960, height: 640)
let window = NSWindow(
  contentRect: NSRect(x: 0, y: 0, width: 960, height: 688),
  styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
let process = Process()
let input = Pipe()
let output = Pipe()
let picker = NSPopUpButton(frame: NSRect(x: 14, y: 649, width: 180, height: 28))
var tabs = [WKWebView]()
var count = 0
var current = 0
func send(_ s: String) { input.fileHandleForWriting.write(Data((s + "\n").utf8)) }
class Surface: NSImageView {
  override var acceptsFirstResponder: Bool { true }
  override func mouseDown(with e: NSEvent) {
    window?.makeFirstResponder(self)
    let p = convert(e.locationInWindow, from: nil)
    send("click \(current) \(Int(p.x)) \(640-Int(p.y))")
  }
  override func scrollWheel(with e: NSEvent) {
    let dy = Int(-e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 1 : 25))
    if dy != 0 { send("scroll \(current) \(dy)") }
  }
  override func keyDown(with e: NSEvent) {
    if e.keyCode == 51 {
      send("delete \(current)")
    } else if let s = e.characters, !s.isEmpty {
      send("type \(current) " + Data(s.utf8).base64EncodedString())
    }
  }
}
let surface = Surface(frame: rect)
class Controller: NSObject, NSApplicationDelegate, WKNavigationDelegate {
  func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
  func applicationWillTerminate(_ notification: Notification) {
    input.fileHandleForWriting.closeFile()
  }
  @objc func selectTab() {
    current = picker.indexOfSelectedItem
    if web {
      tabs.forEach { $0.isHidden = true }
      tabs[current].isHidden = false
    } else {
      send("frame \(current)")
    }
  }
  @objc func add() {
    guard count < 50 else { return }
    count += 1
    picker.addItem(withTitle: "Field Notes  ·  \(count)")
    picker.selectItem(at: count - 1)
    current = count - 1
    if web {
      let v = WKWebView(frame: rect, configuration: config)
      tabs.append(v)
      window.contentView!.addSubview(v)
      selectTab()
      v.navigationDelegate = self
      v.loadHTMLString(html.replacingOccurrences(of: "INDEX", with: String(count)), baseURL: nil)
    } else {
      send("open \(current)")
    }
  }
  func webView(_ v: WKWebView, didFinish navigation: WKNavigation!) {
    v.evaluateJavaScript("document.querySelectorAll('article').length") { value, error in
      precondition(value as? Int == 60)
      v.takeSnapshot(with: nil) { image, error in
        precondition(image != nil)
        if count == 1 {
          try! NSBitmapImageRep(data: image!.tiffRepresentation!)!.representation(
            using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "webkit.png"))
        }
        self.ready()
      }
    }
  }
  var frames = 0
  var start = 0.0
  func scroll() {
    if frames == 30 {
      print("SCROLL", (ProcessInfo.processInfo.systemUptime - start) * 1000 / 30)
      fflush(stdout)
      app.terminate(nil)
      return
    }
    frames += 1
    if web {
      let v = tabs[0]
      v.evaluateJavaScript("window.scrollBy(0,80)") { _, _ in
        v.takeSnapshot(with: nil) { image, _ in
          precondition(image != nil)
          self.scroll()
        }
      }
    } else {
      send("scroll 0 80")
    }
  }
  func ready() {
    if CommandLine.arguments.contains("motion") {
      if frames == 0 { start = ProcessInfo.processInfo.systemUptime }
      scroll()
      return
    }
    guard bench else { return }
    if [1, 10, 25, 50].contains(count) {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
        let ids = tabs.map { String($0.value(forKey: "_webProcessIdentifier") as! Int) }.joined(
          separator: ",")
        print("READY", count, ids)
        fflush(stdout)
        DispatchQueue.main.asyncAfter(deadline: .now() + (count == 50 ? 12 : 0.7)) {
          if count == 50 { app.terminate(nil) } else { self.add() }
        }
      }
    } else {
      add()
    }
  }
}
let config = WKWebViewConfiguration()
config.websiteDataStore = .nonPersistent()
let html = try! String(contentsOfFile: "page.html", encoding: .utf8)
let controller = Controller()
app.delegate = controller
app.setActivationPolicy(.regular)
window.title = "Barc Lab   /   " + (web ? "WebKit" : "Blood") + "   ·   Offline"
window.center()
picker.target = controller
picker.action = #selector(Controller.selectTab)
window.contentView!.addSubview(picker)
let plus = NSButton(title: "New tab", target: controller, action: #selector(Controller.add))
plus.frame = NSRect(x: 202, y: 649, width: 100, height: 28)
window.contentView!.addSubview(plus)
if !web {
  window.contentView!.addSubview(surface)
  process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
  process.arguments = ["node", "bridge.mjs"]
  process.standardInput = input
  process.standardOutput = output
  try! process.run()
  DispatchQueue.global().async {
    var data = Data()
    while true {
      let chunk = output.fileHandleForReading.availableData
      if chunk.isEmpty { exit(1) }
      data.append(chunk)
      while let n = data.firstIndex(of: 10) {
        let png = Data(base64Encoded: Data(data[..<n]))!
        data.removeSubrange(...n)
        DispatchQueue.main.async {
          surface.image = NSImage(data: png)!
          controller.ready()
        }
      }
    }
  }
}
window.makeKeyAndOrderFront(nil)
if !bench { app.activate(ignoringOtherApps: true) }
controller.add()
app.run()
