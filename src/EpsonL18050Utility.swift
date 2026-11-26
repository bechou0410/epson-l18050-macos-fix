import Cocoa
import Carbon

// MARK: - Data Models

struct PrinterQueue {
    let queueName: String
    let displayName: String
    let ppdPath: String
    let uri: String
}

struct ChoiceItem {
    let code: String
    let label: String
}

struct PrinterDefaultsState {
    var paper: String = "A3"
    var media: String = "12"
    var quality: String = "Normal"
    var slot: String = "Standard"
    var resolution: String = "720x720dpi"
    var gamma: String = "0"       // 0 = 2.2, 1 = 1.8
    var bidi: String = "1"        // 1 = High Speed On, 0 = Off
    var mirror: String = "0"      // 0 = Off, 1 = Mirror Image
    var quiet: String = "0"       // 0 = Off, 1 = Quiet Mode
    var skipBlank: String = "0"   // 0 = Off, 1 = Skip Blank Page
    var thickPaper: String = "0"  // 0 = Off, 1 = Thick Paper & Envelopes
    var rmMargin: String = "0"    // 0 = Off, 1 = Remove White Borders
    var isSystemDefault: Bool = false
}

struct SavedPreset: Codable {
    let name: String
    let paper: String
    let media: String
    let quality: String
    let slot: String
    let mirror: String
    let bidi: String
    let gamma: String
    let isBuiltIn: Bool
}

struct MediaSpecInfo {
    let code: String
    let name: String
    let profileSpec: Int
    let isPhotoOrMatte: Bool
    let qDraft: Int
    let resDraft: String
    let qNormal: Int
    let resNormal: String
    let qHigh: Int
    let resHigh: String
}

let kMediaSpecs: [MediaSpecInfo] = [
    MediaSpecInfo(code: "12",  name: "Epson Matte",                 profileSpec: 7, isPhotoOrMatte: true,  qDraft: 305, resDraft: "720x720dpi", qNormal: 305, resNormal: "720x720dpi", qHigh: 306, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "0",   name: "Plain paper",                 profileSpec: 1, isPhotoOrMatte: false, qDraft: 302, resDraft: "180x180dpi", qNormal: 303, resNormal: "360x360dpi", qHigh: 304, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "13",  name: "Epson Premium Glossy",        profileSpec: 3, isPhotoOrMatte: true,  qDraft: 305, resDraft: "720x720dpi", qNormal: 305, resNormal: "720x720dpi", qHigh: 306, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "145", name: "Photo Paper Glossy",          profileSpec: 5, isPhotoOrMatte: true,  qDraft: 305, resDraft: "720x720dpi", qNormal: 305, resNormal: "720x720dpi", qHigh: 306, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "92",  name: "Epson Ultra Glossy",          profileSpec: 2, isPhotoOrMatte: true,  qDraft: 305, resDraft: "720x720dpi", qNormal: 305, resNormal: "720x720dpi", qHigh: 306, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "15",  name: "Epson Premium Semigloss",     profileSpec: 4, isPhotoOrMatte: true,  qDraft: 305, resDraft: "720x720dpi", qNormal: 305, resNormal: "720x720dpi", qHigh: 306, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "2",   name: "Epson Photo Quality Ink Jet", profileSpec: 6, isPhotoOrMatte: true,  qDraft: 305, resDraft: "720x720dpi", qNormal: 305, resNormal: "720x720dpi", qHigh: 306, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "75",  name: "Epson Photo Stickers",        profileSpec: 1, isPhotoOrMatte: true,  qDraft: 305, resDraft: "720x720dpi", qNormal: 305, resNormal: "720x720dpi", qHigh: 305, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "142", name: "Letterhead",                  profileSpec: 1, isPhotoOrMatte: false, qDraft: 302, resDraft: "180x180dpi", qNormal: 303, resNormal: "360x360dpi", qHigh: 304, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "93",  name: "Envelope",                    profileSpec: 1, isPhotoOrMatte: false, qDraft: 303, resDraft: "360x360dpi", qNormal: 303, resNormal: "360x360dpi", qHigh: 304, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "26",  name: "Disc Label",                  profileSpec: 1, isPhotoOrMatte: true,  qDraft: 306, resDraft: "720x720dpi", qNormal: 306, resNormal: "720x720dpi", qHigh: 306, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "198", name: "PVC ID Card (Borders)",       profileSpec: 1, isPhotoOrMatte: true,  qDraft: 302, resDraft: "720x720dpi", qNormal: 306, resNormal: "720x720dpi", qHigh: 306, resHigh: "720x720dpi"),
    MediaSpecInfo(code: "199", name: "PVC ID Card (Borderless)",    profileSpec: 1, isPhotoOrMatte: true,  qDraft: 302, resDraft: "720x720dpi", qNormal: 306, resNormal: "720x720dpi", qHigh: 306, resHigh: "720x720dpi"),
]

let kSlotChoices: [ChoiceItem] = [
    ChoiceItem(code: "Standard",       label: "Rear Feed — EPSON Vivid (Màu Windows)"),
    ChoiceItem(code: "Standard_PE",    label: "Rear Feed — PhotoEnhance (Tối ưu ảnh)"),
    ChoiceItem(code: "Standard_Std",   label: "Rear Feed — EPSON Standard (Trung tính)"),
    ChoiceItem(code: "Standard_ICC",   label: "Rear Feed — App ICC (Dùng ICC riêng)"),
    ChoiceItem(code: "Borderless",     label: "Borderless — EPSON Vivid (Tràn lề)"),
    ChoiceItem(code: "Borderless_PE",  label: "Borderless — PhotoEnhance (Tràn lề)"),
    ChoiceItem(code: "Borderless_ICC", label: "Borderless — App ICC (Tràn lề ICC)"),
    ChoiceItem(code: "CDDVD",          label: "Disc / ID Card Tray (Khay đĩa / PVC)"),
]

let kBuiltInPresets: [SavedPreset] = [
    SavedPreset(name: "A3 — Epson Matte · Normal · EPSON Vivid",               paper: "A3",      media: "12", quality: "Normal", slot: "Standard",     mirror: "0", bidi: "1", gamma: "0", isBuiltIn: true),
    SavedPreset(name: "A3 — Epson Matte · High · App ICC (Chuyển nhiệt)",      paper: "A3",      media: "12", quality: "High",   slot: "Standard_ICC", mirror: "0", bidi: "1", gamma: "0", isBuiltIn: true),
    SavedPreset(name: "A3 — Epson Matte · High · App ICC + In gương (Mirror)", paper: "A3",      media: "12", quality: "High",   slot: "Standard_ICC", mirror: "1", bidi: "0", gamma: "0", isBuiltIn: true),
    SavedPreset(name: "A4 — Epson Matte · Normal · EPSON Vivid",               paper: "A4",      media: "12", quality: "Normal", slot: "Standard",     mirror: "0", bidi: "1", gamma: "0", isBuiltIn: true),
    SavedPreset(name: "A4 — Premium Glossy · High · EPSON Vivid (Ảnh bóng)",   paper: "A4",      media: "13", quality: "High",   slot: "Standard",     mirror: "0", bidi: "1", gamma: "0", isBuiltIn: true),
    SavedPreset(name: "A4 — Plain Paper · Normal · EPSON Vivid (Văn bản)",     paper: "A4",      media: "0",  quality: "Normal", slot: "Standard",     mirror: "0", bidi: "1", gamma: "0", isBuiltIn: true),
    SavedPreset(name: "A3+ (13×19) — Epson Matte · High · EPSON Vivid",        paper: "EP13x19", media: "12", quality: "High",   slot: "Standard",     mirror: "0", bidi: "1", gamma: "0", isBuiltIn: true),
]

let kUserPresetsKey = "L18050UtilityCustomPresets_v2"

// MARK: - Helpers

func runCommand(_ launchPath: String, args: [String]) -> (status: Int32, stdout: String, stderr: String) {
    let proc = Process()
    proc.executableURL = URL(fileURLWithPath: launchPath)
    proc.arguments = args
    let outPipe = Pipe()
    let errPipe = Pipe()
    proc.standardOutput = outPipe
    proc.standardError = errPipe
    do {
        try proc.run()
        proc.waitUntilExit()
    } catch {
        return (-1, "", error.localizedDescription)
    }
    let outStr = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    let errStr = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
    return (proc.terminationStatus, outStr, errStr)
}

func isValidToken(_ s: String) -> Bool {
    guard !s.isEmpty, s.count <= 64 else { return false }
    let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.-")
    return s.unicodeScalars.allSatisfy { allowed.contains($0) }
}

func bundledImage(named name: String, fallbackSymbol: String) -> NSImage? {
    if let path = Bundle.main.path(forResource: name, ofType: nil),
       let img = NSImage(contentsOfFile: path) {
        return img
    }
    return NSImage(systemSymbolName: fallbackSymbol, accessibilityDescription: nil)
}

func discoverEpsonQueues() -> [PrinterQueue] {
    let fm = FileManager.default
    let ppdDir = "/etc/cups/ppd"
    guard let files = try? fm.contentsOfDirectory(atPath: ppdDir) else { return [] }
    let uriOut = runCommand("/usr/bin/lpstat", args: ["-v"]).stdout
    var uriMap: [String: String] = [:]
    for line in uriOut.split(separator: "\n") {
        let s = String(line)
        if s.hasPrefix("device for "), let colon = s.range(of: ": ") {
            let q = String(s[s.index(s.startIndex, offsetBy: 11)..<colon.lowerBound])
            let u = String(s[colon.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            uriMap[q] = u
        }
    }

    var queues: [PrinterQueue] = []
    for file in files.sorted() where file.hasSuffix(".ppd") {
        let qName = String(file.dropLast(4))
        let fullPath = "\(ppdDir)/\(file)"
        guard let content = try? String(contentsOfFile: fullPath, encoding: .utf8) else { continue }
        let nickLine = content.split(separator: "\n").first { $0.hasPrefix("*NickName:") } ?? ""
        let nickStr = String(nickLine)
        if nickStr.range(of: "PrintFab", options: .caseInsensitive) != nil { continue }
        let isL18050 = nickStr.range(of: "L18050", options: .caseInsensitive) != nil ||
                       nickStr.range(of: "ET-18100", options: .caseInsensitive) != nil ||
                       nickStr.range(of: "ET18100", options: .caseInsensitive) != nil ||
                       content.contains("l18050fix")
        if isL18050 {
            let optOut = runCommand("/usr/bin/lpoptions", args: ["-p", qName]).stdout
            var display = qName.replacingOccurrences(of: "_", with: " ")
            if let range = optOut.range(of: "printer-info='") {
                let tail = optOut[range.upperBound...]
                if let end = tail.firstIndex(of: "'") {
                    display = String(tail[..<end])
                }
            }
            queues.append(PrinterQueue(queueName: qName, displayName: display, ppdPath: fullPath, uri: uriMap[qName] ?? "USB"))
        }
    }
    return queues
}

func getSystemDefaultQueue() -> String? {
    let out = runCommand("/usr/bin/lpstat", args: ["-d"]).stdout.trimmingCharacters(in: .whitespacesAndNewlines)
    if let range = out.range(of: "system default destination: ") {
        return String(out[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return nil
}

func parsePPDDefaults(ppdPath: String) -> [String: String] {
    guard let content = try? String(contentsOfFile: ppdPath, encoding: .utf8) else { return [:] }
    var res: [String: String] = [:]
    for line in content.split(separator: "\n") {
        if line.hasPrefix("*Default") {
            guard let colon = line.firstIndex(of: ":") else { continue }
            let keyStart = line.index(line.startIndex, offsetBy: 8)
            let key = String(line[keyStart..<colon])
            let val = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            res[key] = val
        }
    }
    return res
}

func parsePPDPaperSizes(ppdPath: String) -> [ChoiceItem] {
    guard let content = try? String(contentsOfFile: ppdPath, encoding: .utf8) else { return [] }
    var items: [ChoiceItem] = []
    var seen = Set<String>()
    func unescapePPD(_ s: String) -> String {
        return s.replacingOccurrences(of: "<2F>", with: "/")
                .replacingOccurrences(of: "<2E>", with: ".")
                .replacingOccurrences(of: "<3A>", with: ":")
    }
    for line in content.split(separator: "\n") {
        guard line.hasPrefix("*PageSize ") else { continue }
        let rest = String(line.dropFirst(10))
        guard let colon = rest.firstIndex(of: ":") else { continue }
        let spec = String(rest[..<colon])
        let parts = spec.split(separator: "/", maxSplits: 1)
        let code = String(parts[0]).trimmingCharacters(in: .whitespaces)
        let rawLabel = parts.count > 1 ? unescapePPD(String(parts[1])) : code
        if seen.insert(code).inserted {
            let niceLabel: String
            switch code {
            case "A3": niceLabel = "A3 (297 × 420 mm)"
            case "A4": niceLabel = "A4 (210 × 297 mm)"
            case "EP13x19": niceLabel = "A3+ / 13 × 19 in (329 × 483 mm)"
            case "A3.NMgn": niceLabel = "A3 — Tràn lề (Borderless)"
            case "A4.NMgn": niceLabel = "A4 — Tràn lề (Borderless)"
            case "EP13x19.NMgn": niceLabel = "A3+ — Tràn lề (Borderless)"
            case "A5": niceLabel = "A5 (148 × 210 mm)"
            case "A6": niceLabel = "A6 (105 × 148 mm)"
            default: niceLabel = rawLabel
            }
            items.append(ChoiceItem(code: code, label: niceLabel))
        }
    }
    let priority = ["A3", "A4", "EP13x19", "A3.NMgn", "A4.NMgn", "EP13x19.NMgn"]
    let head = priority.compactMap { code in items.first { $0.code == code } }
    let tail = items.filter { !priority.contains($0.code) }
    return head + tail
}

func shortSlotLabel(_ code: String) -> String {
    switch code {
    case "Standard": return "EPSON Vivid"
    case "Standard_PE": return "PhotoEnhance"
    case "Standard_Std": return "EPSON Standard"
    case "Standard_ICC": return "App ICC (No Color Adj)"
    case "Borderless": return "Tràn lề · EPSON Vivid"
    case "Borderless_PE": return "Tràn lề · PhotoEnhance"
    case "Borderless_ICC": return "Tràn lề · App ICC"
    case "CDDVD": return "Khay đĩa / Thẻ PVC"
    default: return code
    }
}

func makeLabel(_ text: String, size: CGFloat, bold: Bool, color: NSColor = .labelColor) -> NSTextField {
    let tf = NSTextField(labelWithString: text)
    tf.font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
    tf.textColor = color
    return tf
}

// MARK: - Adaptive Epson Logo View (Crisp Epson Blue in both Light & Dark Mode)

class AdaptiveEpsonLogoView: NSView {
    private let originalImage: NSImage?
    private let templateImage: NSImage?

    override init(frame: NSRect) {
        self.originalImage = bundledImage(named: "epson.png", fallbackSymbol: "printer.filled.and.paper")
        if let copy = originalImage?.copy() as? NSImage {
            copy.isTemplate = true
            self.templateImage = copy
        } else {
            self.templateImage = nil
        }
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        if isDark, let tmpl = templateImage {
            // Render crisp luminous Epson blue on macOS Dark Mode
            let tinted = NSImage(size: bounds.size, flipped: false) { rect in
                tmpl.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
                NSColor(calibratedRed: 0.36, green: 0.62, blue: 1.0, alpha: 1.0).set()
                rect.fill(using: .sourceAtop)
                return true
            }
            tinted.draw(in: bounds)
        } else {
            originalImage?.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1.0)
        }
    }
}

// MARK: - Authentic macOS Epson Printer Utility 4 Grid Tile
// Exact geometry from Epson Printer Utility 4's buttonRectWithRow:line: & titleTextRectWithRow:line:
// Cell pitch: 118w x 121h | Icon button: 64x64 centered | Title: 102x39 centered bold 10pt

class UT4LauncherTileView: NSView {
    private var isPressed = false { didSet { iconImageView.alphaValue = isPressed ? 0.72 : 1.0 } }
    private let onTap: () -> Void
    private let iconImageView: NSImageView

    init(frame: NSRect, icon: NSImage?, title: String, tip: String, action: @escaping () -> Void) {
        self.onTap = action
        self.iconImageView = NSImageView(frame: NSRect(x: 23, y: 44, width: 64, height: 64))
        super.init(frame: frame)
        self.toolTip = tip

        iconImageView.image = icon
        iconImageView.imageScaling = .scaleProportionallyUpOrDown
        iconImageView.imageFrameStyle = .none
        addSubview(iconImageView)

        let titleLbl = NSTextField(wrappingLabelWithString: title)
        titleLbl.frame = NSRect(x: 4, y: 2, width: 102, height: 38)
        titleLbl.alignment = .center
        titleLbl.font = NSFont.boldSystemFont(ofSize: 10.5)
        titleLbl.textColor = .labelColor
        titleLbl.maximumNumberOfLines = 3
        titleLbl.lineBreakMode = .byWordWrapping
        titleLbl.isEditable = false
        titleLbl.isSelectable = false
        titleLbl.isBordered = false
        titleLbl.drawsBackground = false
        addSubview(titleLbl)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func mouseDown(with event: NSEvent) {
        isPressed = true
    }

    override func mouseUp(with event: NSEvent) {
        let wasPressed = isPressed
        isPressed = false
        let pt = convert(event.locationInWindow, from: nil)
        if wasPressed && bounds.contains(pt) {
            onTap()
        }
    }
}

// MARK: - Printer List Popover (Modern macOS Replacement for UT4's Printer List Drawer)

class PrinterListPopoverController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    let queues: [PrinterQueue]
    let selectedIndex: Int
    let onSelect: (Int) -> Void
    private var tableView: NSTableView!

    init(queues: [PrinterQueue], selectedIndex: Int, onSelect: @escaping (Int) -> Void) {
        self.queues = queues
        self.selectedIndex = selectedIndex
        self.onSelect = onSelect
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let W: CGFloat = 316
        let H: CGFloat = max(126, min(260, CGFloat(max(1, queues.count)) * 50 + 56))
        let root = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))

        let title = makeLabel("Danh sách máy in Epson L18050", size: 12, bold: true)
        title.frame = NSRect(x: 14, y: H - 28, width: W - 28, height: 16)
        root.addSubview(title)

        let scroll = NSScrollView(frame: NSRect(x: 12, y: 12, width: W - 24, height: H - 48))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let tv = NSTableView(frame: scroll.bounds)
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("printer"))
        col.width = W - 40
        tv.addTableColumn(col)
        tv.headerView = nil
        tv.rowHeight = 46
        tv.dataSource = self
        tv.delegate = self
        tv.target = self
        tv.action = #selector(onRowClicked)
        scroll.documentView = tv
        root.addSubview(scroll)
        tableView = tv

        if selectedIndex >= 0 && selectedIndex < queues.count {
            tv.selectRowIndexes(IndexSet(integer: selectedIndex), byExtendingSelection: false)
        }
        self.view = root
    }

    func numberOfRows(in tableView: NSTableView) -> Int { queues.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let q = queues[row]
        let cell = NSTableCellView(frame: NSRect(x: 0, y: 0, width: tableView.bounds.width, height: 44))
        let iv = NSImageView(frame: NSRect(x: 6, y: 6, width: 32, height: 32))
        iv.image = bundledImage(named: "Printer_C454.icns", fallbackSymbol: "printer.filled.and.paper")
        iv.imageScaling = .scaleProportionallyUpOrDown
        cell.addSubview(iv)

        let check = (row == selectedIndex) ? " ✓" : ""
        let nameLbl = makeLabel("\(q.displayName)\(check)", size: 12, bold: row == selectedIndex)
        nameLbl.frame = NSRect(x: 44, y: 22, width: tableView.bounds.width - 52, height: 16)
        cell.addSubview(nameLbl)

        let conn = q.uri.lowercased().contains("usb") ? "USB" : (q.uri.lowercased().contains("ipp") || q.uri.lowercased().contains("dnssd") ? "Mạng / Wi-Fi" : "CUPS")
        let subLbl = makeLabel("\(conn) · \(q.queueName)", size: 10.5, bold: false, color: .secondaryLabelColor)
        subLbl.frame = NSRect(x: 44, y: 6, width: tableView.bounds.width - 52, height: 14)
        cell.addSubview(subLbl)
        return cell
    }

    @objc private func onRowClicked() {
        let r = tableView.selectedRow
        guard r >= 0, r < queues.count else { return }
        onSelect(r)
    }
}

// MARK: - Main Application Controller (Exact macOS Epson Printer Utility 4 UI)

@MainActor
class UtilityAppDelegate: NSObject, NSApplicationDelegate, NSTableViewDataSource, NSTableViewDelegate {
    var window: NSWindow!
    var queues: [PrinterQueue] = []
    var selectedQueueIndex: Int = 0
    var paperChoices: [ChoiceItem] = []
    var allPresets: [SavedPreset] = []
    var currentState = PrinterDefaultsState()
    var appleEventQueueHint: String?

    // Main Window (exact MainWindow.nib controls)
    var printerNameLabel: NSTextField!
    var driverVersionLabel: NSTextField!
    var statusTextView: NSTextView!
    var statusLampView: NSImageView!
    var statusTextLabel: NSTextField!
    var printerListBtn: NSButton!
    var bottomFeedbackLabel: NSTextField!
    var helpBtn: NSButton!
    var toolsTileView: UT4LauncherTileView?
    var activePopover: NSPopover?
    var lastHardwareStatus: EpsonLiveHardwareStatus?

    // Standalone Cloned Hardware Window Controllers (Retained while open)
    var statusMonitorWC: StatusMonitorWindowController?
    var nozzleCheckWC: NozzleCheckWindowController?
    var headCleaningWC: HeadCleaningWindowController?
    var powerCleaningWC: PowerCleaningWindowController?
    var headAlignmentWC: HeadAlignmentWindowController?
    var paperGuideWC: PaperGuideCleaningWindowController?
    var printerInfoWC: PrinterInfoWindowController?
    var hardwareSettingsWC: HardwareSettingsWindowController?
    var appPrefsWC: AppPreferencesWindowController?

    // Active Sheet References
    var activeSheet: NSWindow?
    // Sheet 1 (Printing Preferences)
    var shPaperPopup: NSPopUpButton?
    var shMediaPopup: NSPopUpButton?
    var shQualitySeg: NSSegmentedControl?
    var shSlotPopup: NSPopUpButton?
    var shGammaSeg: NSSegmentedControl?
    var shPreviewLabel: NSTextField?
    var shHintLabel: NSTextField?
    // Sheet 2 (Extended Settings)
    var shBidiCheck: NSButton?
    var shMirrorCheck: NSButton?
    var shQuietCheck: NSButton?
    var shThickCheck: NSButton?
    var shSkipBlankCheck: NSButton?
    var shRmMarginCheck: NSButton?
    var shSysDefaultCheck: NSButton?
    // Sheet 3 (Presets)
    var shPresetsTable: NSTableView?
    var shDeletePresetBtn: NSButton?
    var shApplyPresetBtn: NSButton?

    func applicationWillFinishLaunching(_ notification: Notification) {
        let mgr = NSAppleEventManager.shared()
        mgr.setEventHandler(self, andSelector: #selector(handleAppleEvent(_:withReplyEvent:)),
                            forEventClass: AEEventClass(kCoreEventClass),
                            andEventID: AEEventID(kAEOpenApplication))
        mgr.setEventHandler(self, andSelector: #selector(handleAppleEvent(_:withReplyEvent:)),
                            forEventClass: AEEventClass(kCoreEventClass),
                            andEventID: AEEventID(kAEReopenApplication))
    }

    @objc func handleAppleEvent(_ event: NSAppleEventDescriptor, withReplyEvent reply: NSAppleEventDescriptor) {
        let prdtKey = AEKeyword(0x70726474) // 'prdt' (sent by macOS System Settings / Print Center)
        if let prdt = event.paramDescriptor(forKeyword: prdtKey)?.stringValue, !prdt.isEmpty {
            appleEventQueueHint = prdt
            selectHintedQueueIfLoaded()
        } else if let direct = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue, !direct.isEmpty {
            appleEventQueueHint = direct
            selectHintedQueueIfLoaded()
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()
        loadPresets()
        buildMainWindow()
        reloadPrintersAndState()

        // Support automated offscreen visual snapshot for build verification (--render-preview <dir>)
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--render-preview"), idx + 1 < args.count {
            let outDir = args[idx + 1]
            renderPreviewSnapshots(to: outDir)
            NSApp.terminate(nil)
            return
        }

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func setupMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Về Epson L18050 Utility", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        let prefItem = NSMenuItem(title: "Tùy chọn (Preferences)…", action: #selector(openAppPreferences), keyEquivalent: ",")
        prefItem.target = self
        appMenu.addItem(prefItem)
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Ẩn Epson L18050 Utility", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Thoát Epson L18050 Utility", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu

        let utilityItem = NSMenuItem()
        mainMenu.addItem(utilityItem)
        let utilMenu = NSMenu(title: "Tiện ích")
        let m1 = NSMenuItem(title: "Thiết lập in mặc định (Printing Preferences)…", action: #selector(menuOpenPrefs), keyEquivalent: "1")
        let m2 = NSMenuItem(title: "Tùy chọn mở rộng (Extended Settings)…", action: #selector(menuOpenExtended), keyEquivalent: "2")
        let m3 = NSMenuItem(title: "Preset cấu hình nhanh…", action: #selector(menuOpenPresets), keyEquivalent: "3")
        let m4 = NSMenuItem(title: "EPSON Status Monitor", action: #selector(menuOpenStatusMonitor), keyEquivalent: "4")
        let m5 = NSMenuItem(title: "Cập nhật trạng thái máy in", action: #selector(onRefreshClicked), keyEquivalent: "r")
        let m6 = NSMenuItem(title: "Thông số CUPS & PPD chi tiết…", action: #selector(showDiagnosticsSheet), keyEquivalent: "i")
        for item in [m1, m2, m3, m4, m5, m6] { item.target = self }
        utilMenu.addItem(m1)
        utilMenu.addItem(m2)
        utilMenu.addItem(m3)
        utilMenu.addItem(m4)
        utilMenu.addItem(NSMenuItem.separator())
        utilMenu.addItem(m5)
        utilMenu.addItem(m6)
        utilityItem.submenu = utilMenu

        let maintItem = NSMenuItem()
        mainMenu.addItem(maintItem)
        let maintMenu = NSMenu(title: "Bảo trì")
        let b1 = NSMenuItem(title: "Kiểm tra đầu phun (Nozzle Check)…", action: #selector(menuOpenNozzle), keyEquivalent: "")
        let b2 = NSMenuItem(title: "Vệ sinh đầu phun (Head Cleaning)…", action: #selector(menuOpenCleaning), keyEquivalent: "")
        let b3 = NSMenuItem(title: "Làm sạch mạnh (Power Cleaning)…", action: #selector(menuOpenPowerClean), keyEquivalent: "")
        let b4 = NSMenuItem(title: "Căn chỉnh đầu phun (Print Head Alignment)…", action: #selector(menuOpenAlignment), keyEquivalent: "")
        let b5 = NSMenuItem(title: "Vệ sinh đường dẫn giấy (Paper Guide Cleaning)…", action: #selector(menuOpenPaperGuide), keyEquivalent: "")
        let b6 = NSMenuItem(title: "Thông tin máy in & Bộ đếm…", action: #selector(menuOpenPrinterInfo), keyEquivalent: "")
        let b7 = NSMenuItem(title: "Cài đặt phần cứng (Auto Power Off / Sleep)…", action: #selector(menuOpenHardwareSettings), keyEquivalent: "")
        for item in [b1, b2, b3, b4, b5, b6, b7] { item.target = self }
        maintMenu.addItem(b1); maintMenu.addItem(b2); maintMenu.addItem(b3); maintMenu.addItem(b4)
        maintMenu.addItem(NSMenuItem.separator())
        maintMenu.addItem(b5); maintMenu.addItem(b6); maintMenu.addItem(b7)
        maintItem.submenu = maintMenu

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    @objc func menuOpenPrefs() { presentPrintingPreferencesSheet() }
    @objc func menuOpenExtended() { presentExtendedSettingsSheet() }
    @objc func menuOpenPresets() { presentPresetsSheet() }
    @objc func menuOpenStatusMonitor() { openStatusMonitorWindow() }
    @objc func menuOpenNozzle() { openNozzleCheckWindow() }
    @objc func menuOpenCleaning() { openHeadCleaningWindow() }
    @objc func menuOpenPowerClean() { openPowerCleaningWindow() }
    @objc func menuOpenAlignment() { openHeadAlignmentWindow() }
    @objc func menuOpenPaperGuide() { openPaperGuideCleaningWindow() }
    @objc func menuOpenPrinterInfo() { openPrinterInfoWindow() }
    @objc func menuOpenHardwareSettings() { openHardwareSettingsWindow() }
    @objc func openAppPreferences() {
        let name = currentQueue()?.displayName ?? "EPSON L18050 Series"
        appPrefsWC = AppPreferencesWindowController(printerName: name)
        appPrefsWC?.window.center()
        appPrefsWC?.window.makeKeyAndOrderFront(nil)
    }

    // MARK: - Build Exact macOS Epson Printer Utility 4 Main Window (502 x 598, 4x3 Grid)

    func buildMainWindow() {
        let W: CGFloat = 502
        let rows = 3
        let gridH: CGFloat = CGFloat(rows) * 121 // 363 (exact UT4 row pitch 121)
        let H: CGFloat = 235 + gridH             // 598 (exact UT4 356 + 2*121)

        let rect = NSRect(x: 0, y: 0, width: W, height: H)
        window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Epson L18050 Utility"
        window.center()

        let root = NSView(frame: rect)
        window.contentView = root

        // 1. TOP HEADER (exact MainWindow.nib coordinates: logo (20, H-41, 110x27), title (150, H-38, 335x20), sub (150, H-52, 335x12))
        let logoView = AdaptiveEpsonLogoView(frame: NSRect(x: 20, y: H - 41, width: 110, height: 27))
        root.addSubview(logoView)

        printerNameLabel = makeLabel("EPSON L18050 Series 2", size: 15.0, bold: true, color: .labelColor)
        printerNameLabel.frame = NSRect(x: 150, y: H - 38, width: 335, height: 20)
        root.addSubview(printerNameLabel)

        driverVersionLabel = makeLabel("Driver v13.45 · USB · macOS Utility + Windows Printing Defaults", size: 10.0, bold: false, color: .secondaryLabelColor)
        driverVersionLabel.frame = NSRect(x: 150, y: H - 53, width: 335, height: 14)
        root.addSubview(driverVersionLabel)

        // 2. STATUS GROUP BOX (exact MainWindow.nib NSBox primary at x=17, y=H-178, w=468, h=120)
        let statusBox = NSBox(frame: NSRect(x: 17, y: H - 178, width: 468, height: 120))
        statusBox.boxType = .primary
        statusBox.titlePosition = .noTitle
        root.addSubview(statusBox)

        if let boxContent = statusBox.contentView {
            // Authentic 74x74 3D L18050 Printer Photo (Printer_C454.icns) at UT4 left slot
            let printerIconView = NSImageView(frame: NSRect(x: 11, y: 19, width: 74, height: 74))
            printerIconView.image = bundledImage(named: "Printer_C454.icns", fallbackSymbol: "printer.filled.and.paper")
            printerIconView.imageScaling = .scaleProportionallyUpOrDown
            boxContent.addSubview(printerIconView)

            // Authentic bezel-bordered status scroll view (exact MainWindow.nib NSScrollView + NSTextView)
            let scroll = NSScrollView(frame: NSRect(x: 96, y: 36, width: 350, height: 62))
            scroll.borderType = .bezelBorder
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: 348, height: 60))
            tv.isEditable = false
            tv.isSelectable = true
            tv.drawsBackground = true
            tv.backgroundColor = .textBackgroundColor
            tv.textContainerInset = NSSize(width: 6, height: 5)
            tv.autoresizingMask = [.width]
            scroll.documentView = tv
            boxContent.addSubview(scroll)
            statusTextView = tv

            // Status LED Lamp (12x12) + Status text (11pt) + Update push button (exact MainWindow.nib)
            statusLampView = NSImageView(frame: NSRect(x: 96, y: 12, width: 13, height: 13))
            statusLampView.image = bundledImage(named: "Lamp_Green.icns", fallbackSymbol: "circle.fill")
            statusLampView.imageScaling = .scaleProportionallyUpOrDown
            boxContent.addSubview(statusLampView)

            statusTextLabel = makeLabel("Ready — Sẵn sàng", size: 11.0, bold: false, color: .labelColor)
            statusTextLabel.frame = NSRect(x: 114, y: 11, width: 248, height: 15)
            boxContent.addSubview(statusTextLabel)

            let updateBtn = NSButton(title: "Cập nhật", target: self, action: #selector(onRefreshClicked))
            updateBtn.bezelStyle = .rounded
            updateBtn.controlSize = .regular
            updateBtn.frame = NSRect(x: 364, y: 4, width: 84, height: 28)
            updateBtn.toolTip = "Làm mới trạng thái máy in và đọc lại cấu hình mặc định PPD (⌘R)"
            boxContent.addSubview(updateBtn)
        }

        // 3. AUTHENTIC 4-COLUMN x 3-ROW ICON LAUNCHER GRID (exact UT4 buttonRectWithRow:line: geometry!)
        let gridContainer = NSView(frame: NSRect(x: 0, y: 53, width: W, height: gridH))
        root.addSubview(gridContainer)

        let tiles: [(icon: String, fallback: String, title: String, tip: String, action: () -> Void)] = [
            // Row 0: Windows Driver Settings + Status Monitor
            ("LFP1.icns", "slider.horizontal.3",
             "Thiết lập in\nmặc định",
             "Printing Preferences (giống Windows): Khổ giấy (A3/A4/A3+), Loại giấy (Matte/Glossy), Chất lượng, Chế độ màu & Gamma.",
             { [weak self] in self?.presentPrintingPreferencesSheet() }),
            ("LFP2.icns", "gearshape.2",
             "Tùy chọn\nmở rộng",
             "Extended Settings (giống Windows): High Speed (in 2 chiều), In gương (Mirror), Yên tĩnh, Giấy dày, Bỏ trang trắng & Máy in mặc định.",
             { [weak self] in self?.presentExtendedSettingsSheet() }),
            ("FWUpdater1.icns", "star.square.on.square",
             "Preset\ncấu hình nhanh",
             "Đổi nhanh 1-click giữa các bộ cấu hình (A3 Matte Vivid, Chuyển nhiệt ICC + Mirror, Ảnh bóng…) hoặc lưu Preset riêng.",
             { [weak self] in self?.presentPresetsSheet() }),
            ("STM.icns", "drop.fill",
             "EPSON Status\nMonitor",
             "Giám sát trực tiếp trạng thái phần cứng, bình mực 6 màu EcoTank và dung lượng Hộp mực thải C9345.",
             { [weak self] in self?.openStatusMonitorWindow() }),

            // Row 1: Direct Standalone Epson L18050 Head Maintenance Tools (Zero UT4 dependency!)
            ("Nozzle.icns", "circle.grid.3x3",
             "Kiểm tra\nđầu phun",
             "Print Head Nozzle Check — In trực tiếp mẫu kiểm tra 6 màu và đối chiếu kết quả ngay trong ứng dụng.",
             { [weak self] in self?.openNozzleCheckWindow() }),
            ("Cleaning.icns", "sparkles",
             "Vệ sinh\nđầu phun",
             "Print Head Cleaning — Chạy vệ sinh đầu phun trực tiếp với thanh tiến trình theo dõi thời gian thực.",
             { [weak self] in self?.openHeadCleaningWindow() }),
            ("PIFlushing.icns", "drop.triangle",
             "Làm sạch mạnh\n(Power Clean)",
             "Power Cleaning / Power Ink Flushing — Xả mực làm sạch mạnh kèm danh sách kiểm tra an toàn 3 bước.",
             { [weak self] in self?.openPowerCleaningWindow() }),
            ("Gap.icns", "align.vertical.center",
             "Căn chỉnh\nđầu phun",
             "Print Head Alignment — In mẫu căn chỉnh dọc/ngang (Gap 1/2/5) và ghi thông số hiệu chuẩn trực tiếp vào máy in.",
             { [weak self] in self?.openHeadAlignmentWindow() }),

            // Row 2: Additional Standalone Epson L18050 Tools + Queue / CorelDRAW ICC
            ("PGCleaning.icns", "doc.text.magnifyingglass",
             "Vệ sinh\nđường giấy",
             "Paper Guide Cleaning — Chạy giấy làm sạch trục kéo giấy khi bản in bị dính vết bẩn mực.",
             { [weak self] in self?.openPaperGuideCleaningWindow() }),
            ("PrinterInfo.icns", "info.circle",
             "Thông tin\nmáy in",
             "Printer and Option Information — Xem trực tiếp bộ đếm trang in, số Serial, hộp mực thải và đặt lại bộ đếm trục giấy.",
             { [weak self] in self?.openPrinterInfoWindow() }),
            ("PrinterSettings.icns", "power",
             "Cài đặt\nphần cứng",
             "Printer Settings — Đọc & ghi trực tiếp hẹn giờ tự tắt nguồn (Auto Power Off) và chế độ ngủ (Sleep Timer) vào máy in.",
             { [weak self] in self?.openHardwareSettingsWindow() }),
            ("UTApp.icns", "folder.badge.gearshape",
             "Hàng đợi &\nICC CorelDRAW",
             "Mở Print Center, thư mục ICC CorelDRAW 2026, Cài đặt Máy in macOS, thông số CUPS hoặc Tùy chọn ứng dụng.",
             { [weak self] in self?.showToolsMenu() }),
        ]

        // Exact UT4 grid placement: colPitch=118, rowPitch=121, tileWidth=110 (icon x+23 => 43, 161, 279, 397!)
        for (idx, item) in tiles.enumerated() {
            let row = idx / 4
            let col = idx % 4
            let tileX: CGFloat = 20 + CGFloat(col) * 118
            let tileY: CGFloat = gridH - 120 - CGFloat(row) * 121
            let tile = UT4LauncherTileView(
                frame: NSRect(x: tileX, y: tileY, width: 110, height: 114),
                icon: bundledImage(named: item.icon, fallbackSymbol: item.fallback),
                title: item.title,
                tip: item.tip,
                action: item.action
            )
            gridContainer.addSubview(tile)
            if idx == tiles.count - 1 {
                toolsTileView = tile
            }
        }

        // Subtle separator above bottom bar (clean macOS window footer)
        let bottomSep = NSBox(frame: NSRect(x: 18, y: 50, width: W - 36, height: 1))
        bottomSep.boxType = .separator
        root.addSubview(bottomSep)

        // 4. BOTTOM BAR (exact MainWindow.nib: Printer List button on left, ? Help button on right)
        printerListBtn = NSButton(title: "Danh sách máy in ▾", target: self, action: #selector(onPrinterListClicked))
        printerListBtn.bezelStyle = .rounded
        printerListBtn.controlSize = .regular
        printerListBtn.frame = NSRect(x: 18, y: 12, width: 148, height: 28)
        printerListBtn.toolTip = "Chọn máy in Epson L18050 cần thiết lập (Printer List)"
        root.addSubview(printerListBtn)

        bottomFeedbackLabel = makeLabel("", size: 11.5, bold: true, color: .systemGreen)
        bottomFeedbackLabel.alignment = .center
        bottomFeedbackLabel.frame = NSRect(x: 172, y: 17, width: 280, height: 18)
        root.addSubview(bottomFeedbackLabel)

        helpBtn = NSButton(frame: NSRect(x: W - 43, y: 14, width: 25, height: 25))
        helpBtn.bezelStyle = .helpButton
        helpBtn.title = ""
        helpBtn.toolTip = "Hướng dẫn thiết lập màu CorelDRAW & mẹo sử dụng"
        helpBtn.target = self
        helpBtn.action = #selector(onHelpClicked)
        root.addSubview(helpBtn)
    }

    // MARK: - State Loading

    func loadPresets() {
        var custom: [SavedPreset] = []
        if let data = UserDefaults.standard.data(forKey: kUserPresetsKey),
           let decoded = try? JSONDecoder().decode([SavedPreset].self, from: data) {
            custom = decoded
        }
        allPresets = kBuiltInPresets + custom
    }

    func saveCustomPresets() {
        let custom = allPresets.filter { !$0.isBuiltIn }
        if let data = try? JSONEncoder().encode(custom) {
            UserDefaults.standard.set(data, forKey: kUserPresetsKey)
        }
    }

    func reloadPrintersAndState() {
        let prevQueue = currentQueue()?.queueName
        queues = discoverEpsonQueues()
        if queues.isEmpty {
            selectedQueueIndex = 0
            printerNameLabel.stringValue = "Chưa phát hiện máy in EPSON L18050"
            driverVersionLabel.stringValue = "Hãy kết nối máy in hoặc cài đặt driver Epson v13.45"
            statusLampView.image = bundledImage(named: "Lamp_Gray.icns", fallbackSymbol: "circle")
            statusTextLabel.stringValue = "Không tìm thấy hàng đợi CUPS"
            setStatusText(primary: "Chưa tìm thấy hàng đợi máy in EPSON L18050.",
                          secondary: "Hãy kiểm tra System Settings → Printers & Scanners.",
                          tertiary: "")
            return
        }
        if let prev = prevQueue, let idx = queues.firstIndex(where: { $0.queueName == prev }) {
            selectedQueueIndex = idx
        } else if selectedQueueIndex >= queues.count {
            selectedQueueIndex = 0
        }
        selectHintedQueueIfLoaded()
        loadSelectedQueueState()
    }

    func selectHintedQueueIfLoaded() {
        guard let hint = appleEventQueueHint, !queues.isEmpty else { return }
        if let idx = queues.firstIndex(where: { $0.queueName == hint || $0.displayName == hint }) {
            selectedQueueIndex = idx
            loadSelectedQueueState()
        }
    }

    func currentQueue() -> PrinterQueue? {
        guard selectedQueueIndex >= 0, selectedQueueIndex < queues.count else { return nil }
        return queues[selectedQueueIndex]
    }

    func setStatusText(primary: String, secondary: String, tertiary: String) {
        let attr = NSMutableAttributedString()
        let pStyle = NSMutableParagraphStyle()
        pStyle.lineSpacing = 2.0

        attr.append(NSAttributedString(string: primary + "\n", attributes: [
            .font: NSFont.systemFont(ofSize: 11.5, weight: .semibold),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: pStyle
        ]))
        attr.append(NSAttributedString(string: secondary, attributes: [
            .font: NSFont.systemFont(ofSize: 11.0, weight: .regular),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: pStyle
        ]))
        if !tertiary.isEmpty {
            attr.append(NSAttributedString(string: "\n" + tertiary, attributes: [
                .font: NSFont.systemFont(ofSize: 10.5, weight: .regular),
                .foregroundColor: NSColor.secondaryLabelColor,
                .paragraphStyle: pStyle
            ]))
        }
        statusTextView.textStorage?.setAttributedString(attr)
    }

    func loadSelectedQueueState() {
        guard let q = currentQueue() else { return }
        paperChoices = parsePPDPaperSizes(ppdPath: q.ppdPath)
        let defs = parsePPDDefaults(ppdPath: q.ppdPath)
        let sysDef = getSystemDefaultQueue()

        currentState = PrinterDefaultsState(
            paper: defs["PageSize"] ?? "A3",
            media: defs["MediaType"] ?? "12",
            quality: defs["cupsPrintQuality"] ?? "Normal",
            slot: defs["InputSlot"] ?? "Standard",
            resolution: defs["Resolution"] ?? "720x720dpi",
            gamma: defs["EPIJ_Gamm"] ?? "0",
            bidi: defs["EPIJ_OPT_Bi_D"] ?? "1",
            mirror: defs["EPIJ_Hori"] ?? "0",
            quiet: defs["EPIJ_Silt"] ?? "0",
            skipBlank: defs["EPIJ_BSSv"] ?? "0",
            thickPaper: defs["EPIJ_PGEx"] ?? "0",
            rmMargin: defs["EPIJ_RmMg"] ?? "0",
            isSystemDefault: (sysDef == q.queueName)
        )

        printerNameLabel.stringValue = q.displayName
        let conn = q.uri.lowercased().contains("usb") ? "USB" : (q.uri.lowercased().contains("ipp") || q.uri.lowercased().contains("dnssd") ? "Wi-Fi / Mạng" : "CUPS")
        let defTag = currentState.isSystemDefault ? " · Mặc định macOS" : ""
        driverVersionLabel.stringValue = "Driver v13.45 · \(conn) · \(q.queueName)\(defTag)"

        let mName = kMediaSpecs.first(where: { $0.code == currentState.media })?.name ?? "ID \(currentState.media)"
        let niceRes = currentState.resolution.replacingOccurrences(of: "x", with: "×").replacingOccurrences(of: "dpi", with: " dpi")
        let line1 = "Mặc định: \(currentState.paper) · \(mName) · \(currentState.quality) (\(niceRes))"
        let gammaTxt = currentState.gamma == "1" ? "Gamma 1.8" : "Gamma 2.2"
        let line2 = "Màu: \(shortSlotLabel(currentState.slot)) · \(gammaTxt)"

        var flags: [String] = []
        flags.append(currentState.bidi == "1" ? "High Speed: Bật" : "In 1 chiều (Nét tối đa)")
        if currentState.mirror == "1" { flags.append("In gương: BẬT") }
        if currentState.quiet == "1" { flags.append("Yên tĩnh: BẬT") }
        if currentState.thickPaper == "1" { flags.append("Giấy dày: BẬT") }
        if currentState.skipBlank == "1" { flags.append("Bỏ trang trắng") }
        if currentState.rmMargin == "1" { flags.append("Xóa viền trắng") }
        setStatusText(primary: line1, secondary: line2, tertiary: flags.joined(separator: "  ·  "))

        let lpStat = runCommand("/usr/bin/lpstat", args: ["-p", q.queueName]).stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        if lpStat.contains("is idle") {
            statusLampView.image = bundledImage(named: "Lamp_Green.icns", fallbackSymbol: "circle.fill")
            statusTextLabel.stringValue = "Ready — Đang đồng bộ phần cứng..."
        } else if lpStat.contains("now printing") {
            statusLampView.image = bundledImage(named: "Lamp_Green.icns", fallbackSymbol: "circle.fill")
            statusTextLabel.stringValue = "Printing — Đang in..."
        } else {
            statusLampView.image = bundledImage(named: "Lamp_Gray.icns", fallbackSymbol: "circle")
            statusTextLabel.stringValue = lpStat.isEmpty ? "Chưa sẵn sàng" : "Tạm dừng / Ngoại tuyến"
        }

        // Async live hardware status poll directly via EpsonHardwareEngine (USB / Wi-Fi)
        let autoQuery = (UserDefaults.standard.object(forKey: "L18050AutoHardwareQuery") == nil) || UserDefaults.standard.bool(forKey: "L18050AutoHardwareQuery")
        if autoQuery {
            let targetQ = q
            DispatchQueue.global(qos: .userInitiated).async {
                let hw = EpsonHardwareEngine.shared.queryLiveStatus(for: targetQ)
                DispatchQueue.main.async {
                    guard self.currentQueue()?.queueName == targetQ.queueName else { return }
                    self.lastHardwareStatus = hw
                    self.updateMainWindowWithHardwareStatus(hw, queue: targetQ)
                }
            }
        }
    }

    func updateMainWindowWithHardwareStatus(_ hw: EpsonLiveHardwareStatus, queue q: PrinterQueue) {
        let conn = q.uri.lowercased().contains("usb") ? "USB" : (q.uri.lowercased().contains("ipp") || q.uri.lowercased().contains("dnssd") ? "Wi-Fi / Mạng" : "CUPS")
        let defTag = currentState.isSystemDefault ? " · Mặc định macOS" : ""
        let snTag = hw.serialNumber.isEmpty ? "" : " · S/N \(hw.serialNumber)"
        driverVersionLabel.stringValue = "Driver v13.45 · \(conn)\(snTag)\(defTag)"

        if hw.isConnected {
            if hw.hasError {
                statusLampView.image = bundledImage(named: "Lamp_Gray.icns", fallbackSymbol: "exclamationmark.triangle.fill")
                statusTextLabel.stringValue = hw.statusTitle
            } else {
                statusLampView.image = bundledImage(named: "Lamp_Green.icns", fallbackSymbol: "circle.fill")
                let mboxStr = hw.maintenanceBoxPercent.map { " · Mực thải C9345: \($0)%" } ?? ""
                statusTextLabel.stringValue = "\(hw.statusTitle)\(mboxStr)"
            }
        } else {
            statusLampView.image = bundledImage(named: "Lamp_Gray.icns", fallbackSymbol: "circle")
            statusTextLabel.stringValue = "Ngoại tuyến / Chưa kết nối"
        }
    }

    // MARK: - Printer List Popover Action

    @objc func onPrinterListClicked() {
        if let pop = activePopover, pop.isShown {
            pop.close()
            activePopover = nil
            return
        }
        guard !queues.isEmpty else {
            reloadPrintersAndState()
            return
        }
        let pop = NSPopover()
        pop.behavior = .transient
        let vc = PrinterListPopoverController(queues: queues, selectedIndex: selectedQueueIndex) { [weak self] newIdx in
            guard let self = self else { return }
            self.selectedQueueIndex = newIdx
            self.bottomFeedbackLabel.stringValue = ""
            self.loadSelectedQueueState()
            pop.close()
            self.activePopover = nil
        }
        pop.contentViewController = vc
        pop.show(relativeTo: printerListBtn.bounds, of: printerListBtn, preferredEdge: .maxY)
        activePopover = pop
    }

    // MARK: - Apply Changes via macOS Admin Prompt

    func applyChanges(state: PrinterDefaultsState, onSuccess: @escaping () -> Void) {
        guard let q = currentQueue() else { return }
        guard isValidToken(q.queueName), isValidToken(state.paper),
              isValidToken(state.media), isValidToken(state.quality), isValidToken(state.slot) else {
            showError("Giá trị cấu hình không hợp lệ.")
            return
        }
        guard let helperPath = Bundle.main.path(forResource: "apply_defaults", ofType: "sh") else {
            showError("Không tìm thấy apply_defaults.sh trong gói ứng dụng.")
            return
        }

        bottomFeedbackLabel.textColor = .secondaryLabelColor
        bottomFeedbackLabel.stringValue = "Đang áp dụng cấu hình..."

        let escapedHelper = helperPath.replacingOccurrences(of: "\"", with: "\\\"")
        let setDef = state.isSystemDefault ? "1" : "0"
        let shellCmd = "\\\"\(escapedHelper)\\\" --queue \(q.queueName) --paper \(state.paper) --media \(state.media) --quality \(state.quality) --slot \(state.slot) --gamma \(state.gamma) --bidi \(state.bidi) --mirror \(state.mirror) --quiet \(state.quiet) --skip-blank \(state.skipBlank) --thick-paper \(state.thickPaper) --rm-margin \(state.rmMargin) --set-default \(setDef)"
        let appleScript = "do shell script \"\(shellCmd)\" with administrator privileges with prompt \"Epson L18050 Utility cần quyền quản trị để lưu cấu hình máy in mặc định:\""

        DispatchQueue.global(qos: .userInitiated).async {
            let res = runCommand("/usr/bin/osascript", args: ["-e", appleScript])
            DispatchQueue.main.async {
                if res.status == 0 {
                    self.loadSelectedQueueState()
                    self.bottomFeedbackLabel.textColor = .systemGreen
                    self.bottomFeedbackLabel.stringValue = "✓ Đã lưu mặc định! (Mở lại CorelDRAW)"
                    onSuccess()
                } else if res.stderr.contains("User canceled") || res.stderr.contains("-128") {
                    self.bottomFeedbackLabel.stringValue = ""
                } else {
                    self.bottomFeedbackLabel.textColor = .systemRed
                    self.bottomFeedbackLabel.stringValue = "Lỗi khi lưu cấu hình."
                    self.showError(res.stderr.isEmpty ? res.stdout : res.stderr)
                }
            }
        }
    }

    // MARK: - Sheet Header Helper (Exact Preference.nib / PrinterSettings4.nib Style)

    func addSheetHeader(to view: NSView, width: CGFloat, height: CGFloat, iconName: String, title: String, subtitle: String) {
        let iv = NSImageView(frame: NSRect(x: 20, y: height - 50, width: 34, height: 34))
        iv.image = bundledImage(named: iconName, fallbackSymbol: "gearshape")
        iv.imageScaling = .scaleProportionallyUpOrDown
        view.addSubview(iv)

        let head = makeLabel(title, size: 14.5, bold: true)
        head.frame = NSRect(x: 64, y: height - 35, width: width - 84, height: 20)
        view.addSubview(head)

        let sub = makeLabel(subtitle, size: 11.0, bold: false, color: .secondaryLabelColor)
        sub.frame = NSRect(x: 64, y: height - 51, width: width - 84, height: 15)
        view.addSubview(sub)
    }

    // MARK: - Sheet 1: Printing Preferences (PrinterSettings4.nib Grouped NSBox Aesthetic)

    func buildPrintingPreferencesSheet() -> NSWindow {
        let W: CGFloat = 548
        let H: CGFloat = 398
        let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H), styleMask: [.titled], backing: .buffered, defer: false)
        let v = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        sheet.contentView = v

        addSheetHeader(to: v, width: W, height: H,
                       iconName: "LFP1.icns",
                       title: "Thiết lập in mặc định (Printing Preferences)",
                       subtitle: "Cấu hình tự động nạp khi chọn máy in trong CorelDRAW, Photoshop và Preview.")

        // Group Box 1: Paper & Print Quality
        let box1 = NSBox(frame: NSRect(x: 18, y: 214, width: W - 36, height: 122))
        box1.boxType = .primary
        box1.title = "Giấy & Chất lượng in (Main)"
        box1.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        v.addSubview(box1)

        if let c1 = box1.contentView {
            let lx: CGFloat = 8, lw: CGFloat = 128, cx: CGFloat = 144, cw: CGFloat = 342

            let l1 = makeLabel("Khổ giấy:", size: 12.5, bold: false)
            l1.alignment = .right
            l1.frame = NSRect(x: lx, y: 74, width: lw, height: 18)
            c1.addSubview(l1)

            let pPop = NSPopUpButton(frame: NSRect(x: cx, y: 70, width: cw, height: 25), pullsDown: false)
            for p in paperChoices {
                pPop.addItem(withTitle: p.label)
                pPop.lastItem?.representedObject = p.code
            }
            selectPopup(pPop, code: currentState.paper)
            pPop.target = self; pPop.action = #selector(updatePrefSheetPreview)
            c1.addSubview(pPop)
            shPaperPopup = pPop

            let l2 = makeLabel("Loại giấy:", size: 12.5, bold: false)
            l2.alignment = .right
            l2.frame = NSRect(x: lx, y: 42, width: lw, height: 18)
            c1.addSubview(l2)

            let mPop = NSPopUpButton(frame: NSRect(x: cx, y: 38, width: cw, height: 25), pullsDown: false)
            for m in kMediaSpecs {
                mPop.addItem(withTitle: m.name)
                mPop.lastItem?.representedObject = m.code
            }
            selectPopup(mPop, code: currentState.media)
            mPop.target = self; mPop.action = #selector(updatePrefSheetPreview)
            c1.addSubview(mPop)
            shMediaPopup = mPop

            let l3 = makeLabel("Chất lượng in:", size: 12.5, bold: false)
            l3.alignment = .right
            l3.frame = NSRect(x: lx, y: 11, width: lw, height: 18)
            c1.addSubview(l3)

            let qSeg = NSSegmentedControl(labels: ["Draft", "Normal", "High Quality"], trackingMode: .selectOne, target: self, action: #selector(updatePrefSheetPreview))
            qSeg.frame = NSRect(x: cx, y: 8, width: cw, height: 24)
            qSeg.selectedSegment = currentState.quality.lowercased() == "draft" ? 0 : (currentState.quality.lowercased() == "high" ? 2 : 1)
            c1.addSubview(qSeg)
            shQualitySeg = qSeg
        }

        // Group Box 2: Color Mode & Gamma
        let box2 = NSBox(frame: NSRect(x: 18, y: 114, width: W - 36, height: 92))
        box2.boxType = .primary
        box2.title = "Màu sắc & Khay giấy (Color Management)"
        box2.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        v.addSubview(box2)

        if let c2 = box2.contentView {
            let lx: CGFloat = 8, lw: CGFloat = 128, cx: CGFloat = 144, cw: CGFloat = 342

            let l4 = makeLabel("Chế độ màu / Khay:", size: 12.5, bold: false)
            l4.alignment = .right
            l4.frame = NSRect(x: lx, y: 42, width: lw, height: 18)
            c2.addSubview(l4)

            let sPop = NSPopUpButton(frame: NSRect(x: cx, y: 38, width: cw, height: 25), pullsDown: false)
            for s in kSlotChoices {
                sPop.addItem(withTitle: s.label)
                sPop.lastItem?.representedObject = s.code
            }
            selectPopup(sPop, code: currentState.slot)
            sPop.target = self; sPop.action = #selector(updatePrefSheetPreview)
            c2.addSubview(sPop)
            shSlotPopup = sPop

            let l5 = makeLabel("Gamma màu:", size: 12.5, bold: false)
            l5.alignment = .right
            l5.frame = NSRect(x: lx, y: 11, width: lw, height: 18)
            c2.addSubview(l5)

            let gSeg = NSSegmentedControl(labels: ["Gamma 2.2 (Windows)", "Gamma 1.8 (Sáng hơn)"], trackingMode: .selectOne, target: self, action: #selector(updatePrefSheetPreview))
            gSeg.frame = NSRect(x: cx, y: 8, width: cw, height: 24)
            gSeg.selectedSegment = (currentState.gamma == "1") ? 1 : 0
            c2.addSubview(gSeg)
            shGammaSeg = gSeg
        }

        // Info Footer Box (Primary NSBox)
        let pBox = NSBox(frame: NSRect(x: 18, y: 54, width: W - 36, height: 52))
        pBox.boxType = .primary
        pBox.titlePosition = .noTitle
        v.addSubview(pBox)

        if let pc = pBox.contentView {
            let prevLbl = makeLabel("", size: 11, bold: true, color: .labelColor)
            prevLbl.frame = NSRect(x: 10, y: 24, width: W - 64, height: 16)
            pc.addSubview(prevLbl)
            shPreviewLabel = prevLbl

            let hintLbl = makeLabel("", size: 10.5, bold: false, color: .systemBlue)
            hintLbl.frame = NSRect(x: 10, y: 6, width: W - 64, height: 15)
            pc.addSubview(hintLbl)
            shHintLabel = hintLbl
        }

        let cancelBtn = NSButton(title: "Hủy", target: self, action: #selector(dismissActiveSheet))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: W - 224, y: 14, width: 84, height: 28)
        v.addSubview(cancelBtn)

        let saveBtn = NSButton(title: "Áp dụng & Lưu", target: self, action: #selector(onSavePrefSheet))
        saveBtn.bezelStyle = .rounded
        saveBtn.keyEquivalent = "\r"
        saveBtn.frame = NSRect(x: W - 134, y: 14, width: 116, height: 28)
        v.addSubview(saveBtn)

        updatePrefSheetPreview()
        return sheet
    }

    func presentPrintingPreferencesSheet() {
        guard currentQueue() != nil else { return }
        let sheet = buildPrintingPreferencesSheet()
        activeSheet = sheet
        window.beginSheet(sheet, completionHandler: nil)
    }

    @objc func updatePrefSheetPreview() {
        let paper = (shPaperPopup?.selectedItem?.representedObject as? String) ?? "A3"
        let media = (shMediaPopup?.selectedItem?.representedObject as? String) ?? "12"
        let qIdx = shQualitySeg?.selectedSegment ?? 1
        let qual = qIdx == 0 ? "Draft" : (qIdx == 2 ? "High" : "Normal")
        let slot = (shSlotPopup?.selectedItem?.representedObject as? String) ?? "Standard"
        let ms = kMediaSpecs.first(where: { $0.code == media }) ?? kMediaSpecs[0]
        let epijQ = qIdx == 0 ? ms.qDraft : (qIdx == 2 ? ms.qHigh : ms.qNormal)
        let res = (qIdx == 0 ? ms.resDraft : (qIdx == 2 ? ms.resHigh : ms.resNormal))
            .replacingOccurrences(of: "x", with: "×").replacingOccurrences(of: "dpi", with: " dpi")
        let gammaTxt = (shGammaSeg?.selectedSegment == 1) ? "1.8" : "2.2"

        shPreviewLabel?.stringValue = "Đầu phun: \(paper) · \(ms.name) · \(qual) (Qual \(epijQ), \(res)) · Gamma \(gammaTxt)"
        if slot.lowercased().contains("_icc") {
            shHintLabel?.stringValue = "CorelDRAW Color: chọn Output colors = RGB + ICC riêng (driver tắt chỉnh màu)."
        } else {
            shHintLabel?.stringValue = "CorelDRAW Color: chọn Output colors = RGB, Profile = (Document) sRGB IEC61966-2.1."
        }
    }

    @objc func onSavePrefSheet() {
        var next = currentState
        next.paper = (shPaperPopup?.selectedItem?.representedObject as? String) ?? next.paper
        next.media = (shMediaPopup?.selectedItem?.representedObject as? String) ?? next.media
        let qIdx = shQualitySeg?.selectedSegment ?? 1
        next.quality = qIdx == 0 ? "Draft" : (qIdx == 2 ? "High" : "Normal")
        next.slot = (shSlotPopup?.selectedItem?.representedObject as? String) ?? next.slot
        next.gamma = (shGammaSeg?.selectedSegment == 1) ? "1" : "0"

        dismissActiveSheet()
        applyChanges(state: next) {}
    }

    // MARK: - Sheet 2: Extended Settings (Preference.nib Grouped NSBox Aesthetic)

    func presentExtendedSettingsSheet() {
        guard currentQueue() != nil else { return }
        let W: CGFloat = 500
        let H: CGFloat = 374
        let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H), styleMask: [.titled], backing: .buffered, defer: false)
        let v = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        sheet.contentView = v

        addSheetHeader(to: v, width: W, height: H,
                       iconName: "LFP2.icns",
                       title: "Tùy chọn mở rộng (Extended Settings)",
                       subtitle: "Các tùy chọn nâng cao giống mục More Options & Extended Settings trên Windows.")

        func addCheck(in parent: NSView, y: CGFloat, title: String, tip: String, on: Bool) -> NSButton {
            let cb = NSButton(checkboxWithTitle: title, target: nil, action: nil)
            cb.frame = NSRect(x: 14, y: y, width: parent.bounds.width - 28, height: 19)
            cb.font = NSFont.systemFont(ofSize: 12.5, weight: .regular)
            cb.state = on ? .on : .off
            cb.toolTip = tip
            parent.addSubview(cb)
            return cb
        }

        let box1 = NSBox(frame: NSRect(x: 18, y: 126, width: W - 36, height: 188))
        box1.boxType = .primary
        box1.title = "Tùy chọn đầu phun & giấy (More Options)"
        box1.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        v.addSubview(box1)

        if let c1 = box1.contentView {
            shBidiCheck      = addCheck(in: c1, y: 140, title: "Tốc độ cao / In 2 chiều (High Speed — Bidirectional)", tip: "Bỏ tích để đầu phun in 1 chiều, chậm hơn nhưng nét tối đa.", on: currentState.bidi == "1")
            shMirrorCheck    = addCheck(in: c1, y: 114, title: "In gương — Tự động lật ngang (Mirror Image)", tip: "Tiện cho in chuyển nhiệt ép áo/ly mà không cần lật thủ công.", on: currentState.mirror == "1")
            shQuietCheck     = addCheck(in: c1, y: 88,  title: "Chế độ yên tĩnh (Quiet Mode)", tip: "Giảm tiếng ồn cơ khí khi in.", on: currentState.quiet == "1")
            shThickCheck     = addCheck(in: c1, y: 62,  title: "Giấy dày & Phong bì (Thick Paper and Envelopes)", tip: "Tăng khoảng hở đầu phun để tránh quệt mực lên giấy định lượng cao.", on: currentState.thickPaper == "1")
            shSkipBlankCheck = addCheck(in: c1, y: 36,  title: "Bỏ qua trang trắng (Skip Blank Page)", tip: "Tự động bỏ qua các trang không có nội dung.", on: currentState.skipBlank == "1")
            shRmMarginCheck  = addCheck(in: c1, y: 10,  title: "Xóa viền trắng thừa (Remove White Borders)", tip: "Loại bỏ khoảng trắng thừa quanh viền khi in tràn lề.", on: currentState.rmMargin == "1")
        }

        let box2 = NSBox(frame: NSRect(x: 18, y: 54, width: W - 36, height: 64))
        box2.boxType = .primary
        box2.title = "Hệ thống macOS & CorelDRAW"
        box2.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        v.addSubview(box2)

        if let c2 = box2.contentView {
            shSysDefaultCheck = addCheck(in: c2, y: 14, title: "Đặt EPSON L18050 này làm máy in mặc định của macOS", tip: "Giúp CorelDRAW mở Cmd+P vào thẳng chế độ RGB + A3 thay vì bị kẹt Grayscale từ máy in khác.", on: currentState.isSystemDefault)
        }

        let cancelBtn = NSButton(title: "Hủy", target: self, action: #selector(dismissActiveSheet))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: W - 224, y: 14, width: 84, height: 28)
        v.addSubview(cancelBtn)

        let saveBtn = NSButton(title: "Áp dụng & Lưu", target: self, action: #selector(onSaveExtendedSheet))
        saveBtn.bezelStyle = .rounded
        saveBtn.keyEquivalent = "\r"
        saveBtn.frame = NSRect(x: W - 134, y: 14, width: 116, height: 28)
        v.addSubview(saveBtn)

        activeSheet = sheet
        window.beginSheet(sheet, completionHandler: nil)
    }

    @objc func onSaveExtendedSheet() {
        var next = currentState
        next.bidi            = (shBidiCheck?.state == .on) ? "1" : "0"
        next.mirror          = (shMirrorCheck?.state == .on) ? "1" : "0"
        next.quiet           = (shQuietCheck?.state == .on) ? "1" : "0"
        next.thickPaper      = (shThickCheck?.state == .on) ? "1" : "0"
        next.skipBlank       = (shSkipBlankCheck?.state == .on) ? "1" : "0"
        next.rmMargin        = (shRmMarginCheck?.state == .on) ? "1" : "0"
        next.isSystemDefault = (shSysDefaultCheck?.state == .on)

        dismissActiveSheet()
        applyChanges(state: next) {}
    }

    // MARK: - Sheet 3: Quick Presets

    func presentPresetsSheet() {
        guard currentQueue() != nil else { return }
        let W: CGFloat = 516
        let H: CGFloat = 352
        let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H), styleMask: [.titled], backing: .buffered, defer: false)
        let v = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        sheet.contentView = v

        addSheetHeader(to: v, width: W, height: H,
                       iconName: "FWUpdater1.icns",
                       title: "Preset cấu hình nhanh (1-Click Presets)",
                       subtitle: "Chọn 1 preset (hoặc double-click) để đổi nhanh toàn bộ khổ giấy, loại giấy, chất lượng và màu.")

        let scroll = NSScrollView(frame: NSRect(x: 18, y: 56, width: W - 36, height: H - 122))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let table = NSTableView(frame: scroll.bounds)
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("preset"))
        col.title = "Danh sách Preset"
        col.width = W - 56
        table.addTableColumn(col)
        table.headerView = nil
        table.rowHeight = 28
        table.usesAlternatingRowBackgroundColors = true
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(onApplySelectedPreset)
        scroll.documentView = table
        v.addSubview(scroll)
        shPresetsTable = table

        let addBtn = NSButton(title: "+ Lưu hiện tại", target: self, action: #selector(onSaveCurrentAsPreset))
        addBtn.bezelStyle = .rounded
        addBtn.frame = NSRect(x: 18, y: 14, width: 118, height: 28)
        v.addSubview(addBtn)

        let delBtn = NSButton(title: "Xóa", target: self, action: #selector(onDeleteSelectedPreset))
        delBtn.bezelStyle = .rounded
        delBtn.frame = NSRect(x: 142, y: 14, width: 58, height: 28)
        delBtn.isEnabled = false
        v.addSubview(delBtn)
        shDeletePresetBtn = delBtn

        let closeBtn = NSButton(title: "Đóng", target: self, action: #selector(dismissActiveSheet))
        closeBtn.bezelStyle = .rounded
        closeBtn.keyEquivalent = "\u{1b}"
        closeBtn.frame = NSRect(x: W - 216, y: 14, width: 76, height: 28)
        v.addSubview(closeBtn)

        let applyBtn = NSButton(title: "Áp dụng Preset", target: self, action: #selector(onApplySelectedPreset))
        applyBtn.bezelStyle = .rounded
        applyBtn.keyEquivalent = "\r"
        applyBtn.frame = NSRect(x: W - 134, y: 14, width: 116, height: 28)
        applyBtn.isEnabled = !allPresets.isEmpty
        v.addSubview(applyBtn)
        shApplyPresetBtn = applyBtn

        table.reloadData()
        if !allPresets.isEmpty { table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false) }

        activeSheet = sheet
        window.beginSheet(sheet, completionHandler: nil)
    }

    func numberOfRows(in tableView: NSTableView) -> Int { allPresets.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let p = allPresets[row]
        let cell = NSTableCellView(frame: NSRect(x: 0, y: 0, width: tableView.bounds.width, height: 26))
        let prefix = p.isBuiltIn ? "  " : "★ "
        let lbl = makeLabel("\(prefix)\(p.name)", size: 12, bold: !p.isBuiltIn)
        lbl.frame = NSRect(x: 6, y: 4, width: tableView.bounds.width - 12, height: 18)
        cell.addSubview(lbl)
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard let table = shPresetsTable else { return }
        let row = table.selectedRow
        if row >= 0, row < allPresets.count {
            shDeletePresetBtn?.isEnabled = !allPresets[row].isBuiltIn
            shApplyPresetBtn?.isEnabled = true
        } else {
            shDeletePresetBtn?.isEnabled = false
            shApplyPresetBtn?.isEnabled = false
        }
    }

    @objc func onApplySelectedPreset() {
        guard let row = shPresetsTable?.selectedRow, row >= 0, row < allPresets.count else { return }
        let p = allPresets[row]
        var next = currentState
        next.paper = p.paper
        next.media = p.media
        next.quality = p.quality
        next.slot = p.slot
        next.mirror = p.mirror
        next.bidi = p.bidi
        next.gamma = p.gamma
        dismissActiveSheet()
        applyChanges(state: next) {}
    }

    @objc func onSaveCurrentAsPreset() {
        let alert = NSAlert()
        alert.messageText = "Lưu cấu hình hiện tại thành Preset"
        alert.informativeText = "Đặt tên cho preset mới:"
        alert.addButton(withTitle: "Lưu")
        alert.addButton(withTitle: "Hủy")
        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 280, height: 24))
        let mName = kMediaSpecs.first(where: { $0.code == currentState.media })?.name ?? currentState.media
        input.stringValue = "\(currentState.paper) — \(mName) · \(currentState.quality) · \(shortSlotLabel(currentState.slot))"
        alert.accessoryView = input
        if alert.runModal() == .alertFirstButtonReturn {
            let name = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return }
            let np = SavedPreset(name: name, paper: currentState.paper, media: currentState.media,
                                 quality: currentState.quality, slot: currentState.slot,
                                 mirror: currentState.mirror, bidi: currentState.bidi,
                                 gamma: currentState.gamma, isBuiltIn: false)
            allPresets.append(np)
            saveCustomPresets()
            shPresetsTable?.reloadData()
            shPresetsTable?.selectRowIndexes(IndexSet(integer: allPresets.count - 1), byExtendingSelection: false)
        }
    }

    @objc func onDeleteSelectedPreset() {
        guard let row = shPresetsTable?.selectedRow, row >= 0, row < allPresets.count, !allPresets[row].isBuiltIn else { return }
        allPresets.remove(at: row)
        saveCustomPresets()
        shPresetsTable?.reloadData()
    }

    // MARK: - Sheet Dismiss & Native Epson UT4 Launcher

    @objc func dismissActiveSheet() {
        if let s = activeSheet {
            window.endSheet(s)
            activeSheet = nil
        }
    }

    @objc func onRefreshClicked() {
        bottomFeedbackLabel.stringValue = ""
        reloadPrintersAndState()
    }

    // MARK: - Standalone Cloned Epson UT4 Hardware Window Launchers (100% Independent!)

    func openStatusMonitorWindow() {
        guard let q = currentQueue() else { return }
        statusMonitorWC = StatusMonitorWindowController(queue: q)
        statusMonitorWC?.window.center()
        statusMonitorWC?.window.makeKeyAndOrderFront(nil)
    }

    func openNozzleCheckWindow() {
        guard let q = currentQueue() else { return }
        nozzleCheckWC = NozzleCheckWindowController(queue: q) { [weak self] in
            self?.openHeadCleaningWindow()
        }
        nozzleCheckWC?.window.center()
        nozzleCheckWC?.window.makeKeyAndOrderFront(nil)
    }

    func openHeadCleaningWindow() {
        guard let q = currentQueue() else { return }
        headCleaningWC = HeadCleaningWindowController(queue: q) { [weak self] in
            self?.openNozzleCheckWindow()
        }
        headCleaningWC?.window.center()
        headCleaningWC?.window.makeKeyAndOrderFront(nil)
    }

    func openPowerCleaningWindow() {
        guard let q = currentQueue() else { return }
        powerCleaningWC = PowerCleaningWindowController(queue: q)
        powerCleaningWC?.window.center()
        powerCleaningWC?.window.makeKeyAndOrderFront(nil)
    }

    func openHeadAlignmentWindow() {
        guard let q = currentQueue() else { return }
        headAlignmentWC = HeadAlignmentWindowController(queue: q)
        headAlignmentWC?.window.center()
        headAlignmentWC?.window.makeKeyAndOrderFront(nil)
    }

    func openPaperGuideCleaningWindow() {
        guard let q = currentQueue() else { return }
        paperGuideWC = PaperGuideCleaningWindowController(queue: q)
        paperGuideWC?.window.center()
        paperGuideWC?.window.makeKeyAndOrderFront(nil)
    }

    func openPrinterInfoWindow() {
        guard let q = currentQueue() else { return }
        printerInfoWC = PrinterInfoWindowController(queue: q)
        printerInfoWC?.window.center()
        printerInfoWC?.window.makeKeyAndOrderFront(nil)
    }

    func openHardwareSettingsWindow() {
        guard let q = currentQueue() else { return }
        hardwareSettingsWC = HardwareSettingsWindowController(queue: q)
        hardwareSettingsWC?.window.center()
        hardwareSettingsWC?.window.makeKeyAndOrderFront(nil)
    }

    func showToolsMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: "Mở Hàng đợi in (Print Center)", action: #selector(openPrintQueue), keyEquivalent: "")
        menu.addItem(withTitle: "Mở thư mục ICC CorelDRAW 2026", action: #selector(openCorelICC), keyEquivalent: "")
        menu.addItem(withTitle: "Mở Cài đặt Máy in macOS (System Settings)", action: #selector(openSystemPrinters), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "Tùy chọn ứng dụng (Preferences)…", action: #selector(openAppPreferences), keyEquivalent: "")
        menu.addItem(withTitle: "Xem thông số CUPS & PPD chi tiết…", action: #selector(showDiagnosticsSheet), keyEquivalent: "")
        for item in menu.items { item.target = self }
        if let tv = toolsTileView {
            menu.popUp(positioning: nil, at: NSPoint(x: 10, y: 10), in: tv)
        }
    }

    @objc func openPrintQueue() {
        let printCenter = "/System/Library/CoreServices/Applications/Print Center.app"
        if FileManager.default.fileExists(atPath: printCenter) {
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: printCenter), configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
            return
        }
        openSystemPrinters()
    }

    @objc func openCorelICC() {
        let dir = "\(NSHomeDirectory())/Library/Application Support/Corel/CorelDRAW Graphics Suite 2026/Color"
        NSWorkspace.shared.open(URL(fileURLWithPath: dir))
    }

    @objc func openSystemPrinters() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Print-Scan-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func showDiagnosticsSheet() {
        guard let q = currentQueue() else { return }
        let lpStat = runCommand("/usr/bin/lpstat", args: ["-p", q.queueName]).stdout
        let lpOpts = runCommand("/usr/bin/lpoptions", args: ["-p", q.queueName, "-l"]).stdout
        let filtered = lpOpts.split(separator: "\n").filter {
            $0.hasPrefix("PageSize/") || $0.hasPrefix("MediaType/") || $0.hasPrefix("cupsPrintQuality/") ||
            $0.hasPrefix("InputSlot/") || $0.hasPrefix("Resolution/") || $0.hasPrefix("EPIJ_Hori/") ||
            $0.hasPrefix("EPIJ_OPT_Bi_D/") || $0.hasPrefix("EPIJ_Silt/") || $0.hasPrefix("EPIJ_Gamm/")
        }.joined(separator: "\n")

        let W: CGFloat = 520, H: CGFloat = 340
        let sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H), styleMask: [.titled], backing: .buffered, defer: false)
        let v = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        sheet.contentView = v

        addSheetHeader(to: v, width: W, height: H,
                       iconName: "PrinterInfo.icns",
                       title: "Thông số CUPS & PPD (\(q.queueName))",
                       subtitle: "Kiểm tra nhanh toàn bộ cấu hình mặc định đang áp dụng cho bộ lọc in.")

        let scroll = NSScrollView(frame: NSRect(x: 18, y: 52, width: W - 36, height: H - 116))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        let tv = NSTextView(frame: scroll.bounds)
        tv.isEditable = false
        tv.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        tv.string = "\(lpStat)\nPPD: \(q.ppdPath)\nSystem Default: \(getSystemDefaultQueue() ?? "(none)")\n\n\(filtered)"
        scroll.documentView = tv
        v.addSubview(scroll)

        let closeBtn = NSButton(title: "Đóng", target: self, action: #selector(dismissActiveSheet))
        closeBtn.bezelStyle = .rounded
        closeBtn.keyEquivalent = "\r"
        closeBtn.frame = NSRect(x: W - 98, y: 14, width: 80, height: 28)
        v.addSubview(closeBtn)

        activeSheet = sheet
        window.beginSheet(sheet, completionHandler: nil)
    }

    @objc func onHelpClicked() {
        let pop = NSPopover()
        pop.behavior = .transient
        let vc = NSViewController()
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 364, height: 192))
        let txt = """
        Mẹo thiết lập tab Color trong CorelDRAW 2026:

        1. Khi dùng EPSON Vivid / PhotoEnhance (giống Windows):
           • Output colors: RGB
           • Color profile: (Document) sRGB IEC61966-2.1
           • Preserve pure black: Bỏ tích

        2. Khi dùng ICC riêng (Chuyển nhiệt / ICC hãng Epson):
           • Chọn Chế độ màu = App ICC (No Color Adj)
           • Output colors: RGB · chọn đúng ICC tương ứng

        3. Nếu đổi từ Canon sang Epson bị kẹt Dot Gain 20%:
           • Đảo Output colors: RGB → CMYK → RGB (hoặc tích Máy in mặc định macOS trong Tùy chọn mở rộng).
        """
        let lbl = NSTextField(wrappingLabelWithString: txt)
        lbl.font = NSFont.systemFont(ofSize: 11.5)
        lbl.frame = NSRect(x: 14, y: 12, width: 336, height: 168)
        v.addSubview(lbl)
        vc.view = v
        pop.contentViewController = vc
        pop.show(relativeTo: helpBtn.bounds, of: helpBtn, preferredEdge: .maxY)
    }

    func selectPopup(_ popup: NSPopUpButton, code: String) {
        for i in 0..<popup.numberOfItems {
            if let c = popup.item(at: i)?.representedObject as? String, c == code {
                popup.selectItem(at: i)
                return
            }
        }
    }

    func showError(_ msg: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Không thể hoàn tất"
        alert.informativeText = msg
        alert.runModal()
    }

    // MARK: - Offscreen Visual Preview Snapshot (for automated UI verification)

    func renderPreviewSnapshots(to outDir: String) {
        func captureWindow(_ win: NSWindow, appearance: NSAppearance.Name, filename: String) {
            let appObj = NSAppearance(named: appearance)!
            win.appearance = appObj
            guard let cv = win.contentView else { return }
            cv.wantsLayer = true
            appObj.performAsCurrentDrawingAppearance {
                cv.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
            }
            cv.layoutSubtreeIfNeeded()
            guard let rep = cv.bitmapImageRepForCachingDisplay(in: cv.bounds) else { return }
            cv.cacheDisplay(in: cv.bounds, to: rep)
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: "\(outDir)/\(filename)"))
            }
        }
        // Render live hardware state cleanly synchronously for snapshot
        if let q = currentQueue() {
            let hw = EpsonHardwareEngine.shared.queryLiveStatus(for: q)
            updateMainWindowWithHardwareStatus(hw, queue: q)
            captureWindow(window, appearance: .aqua, filename: "v4_main_light.png")
            captureWindow(window, appearance: .darkAqua, filename: "v4_main_dark.png")

            let stm = StatusMonitorWindowController(queue: q)
            stm.apply(status: hw)
            captureWindow(stm.window, appearance: .aqua, filename: "v4_stm_light.png")
            captureWindow(stm.window, appearance: .darkAqua, filename: "v4_stm_dark.png")

            let info = PrinterInfoWindowController(queue: q)
            info.apply(status: hw)
            captureWindow(info.window, appearance: .darkAqua, filename: "v4_info_dark.png")

            let hwSet = HardwareSettingsWindowController(queue: q)
            captureWindow(hwSet.window, appearance: .darkAqua, filename: "v4_hwset_dark.png")

            let pif = PowerCleaningWindowController(queue: q)
            captureWindow(pif.window, appearance: .darkAqua, filename: "v4_pif_dark.png")
        }
        let prefSheet = buildPrintingPreferencesSheet()
        captureWindow(prefSheet, appearance: .darkAqua, filename: "v4_prefs_dark.png")
    }
}

// MARK: - Entry Point

@main
struct EpsonL18050UtilityApp {
    static func main() {
        MainActor.assumeIsolated {
            let app = NSApplication.shared
            app.setActivationPolicy(.regular)
            let delegate = UtilityAppDelegate()
            app.delegate = delegate
            app.run()
        }
    }
}
