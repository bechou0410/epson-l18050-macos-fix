import Cocoa

// MARK: - Shared Authentic Epson UT4 Sub-Window Header Helper
// Exact coordinates from STMwithMTank2NoInkMeter.nib / PIFCheckBox2.nib / PrinterInfo4.nib / PrinterSettings4.nib:
// - EPSON logo: (20, H-41, 110x27)
// - Printer Name: (150, H-38, W-170, 20) Bold 15pt
// - Tool Icon: (20, H-87, 32x32)
// - Tool Title: (68, H-80, W-88, 18) Semibold 13pt

@MainActor
func buildUT4DialogHeader(in root: NSView, width W: CGFloat, height H: CGFloat, printerName: String, iconName: String, toolTitle: String) {
    let logo = AdaptiveEpsonLogoView(frame: NSRect(x: 20, y: H - 41, width: 110, height: 27))
    root.addSubview(logo)

    let pLbl = makeLabel(printerName, size: 15.0, bold: true, color: .labelColor)
    pLbl.frame = NSRect(x: 150, y: H - 38, width: W - 170, height: 20)
    root.addSubview(pLbl)

    let iv = NSImageView(frame: NSRect(x: 20, y: H - 87, width: 32, height: 32))
    iv.image = bundledImage(named: iconName, fallbackSymbol: "wrench.and.screwdriver")
    iv.imageScaling = .scaleProportionallyUpOrDown
    root.addSubview(iv)

    let tLbl = makeLabel(toolTitle, size: 13.5, bold: true, color: .labelColor)
    tLbl.frame = NSRect(x: 66, y: H - 80, width: W - 86, height: 18)
    root.addSubview(tLbl)
}

// MARK: - Authentic Vertical Maintenance Box Gauge (Cloned from STMwithMTank2NoInkMeter.nib)

class MaintenanceBoxGaugeView: NSView {
    var remainingPercent: Int? = nil { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        let frameRect = bounds.insetBy(dx: 1, dy: 1)
        NSColor.textBackgroundColor.setFill()
        NSBezierPath(roundedRect: frameRect, xRadius: 3, yRadius: 3).fill()

        NSColor.separatorColor.setStroke()
        let border = NSBezierPath(roundedRect: frameRect, xRadius: 3, yRadius: 3)
        border.lineWidth = 1.0
        border.stroke()

        guard let pct = remainingPercent else { return }
        let clamped = max(0, min(100, pct))
        // Note: Epson's gauge shows REMAINING free space in Maintenance Box (full bar = 100% free, low bar = nearly full!)
        let inner = frameRect.insetBy(dx: 2, dy: 2)
        let fillH = inner.height * CGFloat(clamped) / 100.0
        if fillH > 0.5 {
            let fillRect = NSRect(x: inner.minX, y: inner.minY, width: inner.width, height: fillH)
            let fillColor: NSColor
            if clamped <= 15 {
                fillColor = .systemRed
            } else if clamped <= 30 {
                fillColor = .systemOrange
            } else {
                fillColor = NSColor(calibratedRed: 0.24, green: 0.44, blue: 0.78, alpha: 1.0)
            }
            fillColor.setFill()
            NSBezierPath(roundedRect: fillRect, xRadius: 1.5, yRadius: 1.5).fill()
        }
    }
}

// MARK: - Live Progress Sheet (Cloned from UT4 Progress Sheet)

@MainActor
class HardwareProgressSheet {
    let sheet: NSWindow
    let titleLabel: NSTextField
    let detailLabel: NSTextField
    let indicator: NSProgressIndicator
    private weak var hostWindow: NSWindow?

    init(title: String, detail: String) {
        let W: CGFloat = 410, H: CGFloat = 132
        sheet = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H), styleMask: [.titled], backing: .buffered, defer: false)
        let v = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        sheet.contentView = v

        titleLabel = makeLabel(title, size: 13.5, bold: true)
        titleLabel.frame = NSRect(x: 20, y: H - 38, width: W - 40, height: 19)
        v.addSubview(titleLabel)

        detailLabel = NSTextField(wrappingLabelWithString: detail)
        detailLabel.font = NSFont.systemFont(ofSize: 11.5)
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.frame = NSRect(x: 20, y: 48, width: W - 40, height: 38)
        v.addSubview(detailLabel)

        indicator = NSProgressIndicator(frame: NSRect(x: 20, y: 20, width: W - 40, height: 18))
        indicator.style = .bar
        indicator.isIndeterminate = true
        indicator.startAnimation(nil)
        v.addSubview(indicator)
    }

    func present(on parent: NSWindow) {
        hostWindow = parent
        parent.beginSheet(sheet, completionHandler: nil)
    }

    func update(title: String? = nil, detail: String) {
        if let t = title { titleLabel.stringValue = t }
        detailLabel.stringValue = detail
    }

    func dismiss() {
        indicator.stopAnimation(nil)
        hostWindow?.endSheet(sheet)
    }
}

// MARK: - 1. EPSON Status Monitor (1:1 Clone of STMwithMTank2NoInkMeter.nib, 520 x 444)

@MainActor
class StatusMonitorWindowController: NSObject, NSWindowDelegate {
    let window: NSWindow
    let queue: PrinterQueue
    private var pollTimer: Timer?

    private var statusScrollTV: NSTextView!
    private var serialLabel: NSTextField!
    private var mboxGauge: MaintenanceBoxGaugeView!
    private var mboxPercentLabel: NSTextField!
    private var mboxNoteLabel: NSTextField!
    private var liveLamp: NSImageView!
    private var liveStateLabel: NSTextField!

    init(queue: PrinterQueue) {
        self.queue = queue
        let W: CGFloat = 520, H: CGFloat = 444
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "EPSON Status Monitor — \(queue.displayName)"
        super.init()
        window.delegate = self
        buildUI(W: W, H: H)
        refreshNow()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshNow() }
        }
    }

    private func buildUI(W: CGFloat, H: CGFloat) {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        window.contentView = root

        buildUT4DialogHeader(in: root, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "STM.icns",
                             toolTitle: "EPSON Status Monitor")

        // Box 1: Printer Status & 6-Color EcoTank Visual Guide (exact STMwithMTank2NoInkMeter.nib box at y=166, h=184)
        let topBox = NSBox(frame: NSRect(x: 17, y: 168, width: W - 34, height: 184))
        topBox.boxType = .primary
        topBox.title = "Trạng thái máy in & Hệ thống mực 6 màu EcoTank"
        topBox.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        root.addSubview(topBox)

        if let c1 = topBox.contentView {
            liveLamp = NSImageView(frame: NSRect(x: 14, y: 138, width: 13, height: 13))
            liveLamp.image = bundledImage(named: "Lamp_Green.icns", fallbackSymbol: "circle.fill")
            liveLamp.imageScaling = .scaleProportionallyUpOrDown
            c1.addSubview(liveLamp)

            liveStateLabel = makeLabel("Đang đọc trạng thái từ máy in...", size: 12.5, bold: true)
            liveStateLabel.frame = NSRect(x: 33, y: 136, width: 290, height: 18)
            c1.addSubview(liveStateLabel)

            serialLabel = makeLabel("", size: 11.0, bold: false, color: .secondaryLabelColor)
            serialLabel.alignment = .right
            serialLabel.frame = NSRect(x: 325, y: 137, width: 135, height: 16)
            c1.addSubview(serialLabel)

            // Bezel status description scroll view
            let sv = NSScrollView(frame: NSRect(x: 14, y: 66, width: 448, height: 62))
            sv.borderType = .bezelBorder
            sv.hasVerticalScroller = true
            sv.autohidesScrollers = true
            let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: 446, height: 60))
            tv.isEditable = false
            tv.font = NSFont.systemFont(ofSize: 11.5)
            tv.textContainerInset = NSSize(width: 6, height: 6)
            tv.backgroundColor = .textBackgroundColor
            sv.documentView = tv
            c1.addSubview(sv)
            statusScrollTV = tv

            // 6-color EcoTank 057 indicator strip (L18050 EcoTank has visual tanks without electronic ink chips)
            let colors: [(code: String, col: NSColor, borderCol: NSColor)] = [
                ("BK", NSColor(calibratedWhite: 0.18, alpha: 1), NSColor.secondaryLabelColor),
                ("LC", NSColor(calibratedRed: 0.42, green: 0.80, blue: 0.96, alpha: 1), NSColor(calibratedRed: 0.42, green: 0.80, blue: 0.96, alpha: 1)),
                ("M",  NSColor(calibratedRed: 0.86, green: 0.12, blue: 0.52, alpha: 1), NSColor(calibratedRed: 0.86, green: 0.12, blue: 0.52, alpha: 1)),
                ("C",  NSColor(calibratedRed: 0.00, green: 0.62, blue: 0.88, alpha: 1), NSColor(calibratedRed: 0.00, green: 0.62, blue: 0.88, alpha: 1)),
                ("Y",  NSColor(calibratedRed: 0.95, green: 0.80, blue: 0.08, alpha: 1), NSColor(calibratedRed: 0.95, green: 0.80, blue: 0.08, alpha: 1)),
                ("LM", NSColor(calibratedRed: 0.96, green: 0.56, blue: 0.74, alpha: 1), NSColor(calibratedRed: 0.96, green: 0.56, blue: 0.74, alpha: 1)),
            ]
            let tankTitle = makeLabel("Mực tiếp ngoài EcoTank 057 (kiểm tra mực trực tiếp qua vạch bình trên thân máy):", size: 10.5, bold: false, color: .secondaryLabelColor)
            tankTitle.frame = NSRect(x: 14, y: 44, width: 448, height: 15)
            c1.addSubview(tankTitle)

            for (i, item) in colors.enumerated() {
                let x = 14 + CGFloat(i) * 75
                let swatch = NSBox(frame: NSRect(x: x, y: 12, width: 71, height: 26))
                swatch.boxType = .custom
                swatch.cornerRadius = 5
                swatch.fillColor = item.col.withAlphaComponent(0.18)
                swatch.borderColor = item.borderCol
                swatch.borderWidth = 1.1
                c1.addSubview(swatch)

                let dot = NSBox(frame: NSRect(x: 6, y: 7, width: 11, height: 11))
                dot.boxType = .custom
                dot.cornerRadius = 5.5
                dot.fillColor = item.col
                dot.borderWidth = 0
                swatch.addSubview(dot)

                let lbl = makeLabel("\(item.code) 057", size: 10.0, bold: true)
                lbl.frame = NSRect(x: 20, y: 5, width: 48, height: 15)
                swatch.addSubview(lbl)
            }
        }

        // Box 2: Maintenance Box C9345 Service Life (1:1 clone of STMwithMTank2NoInkMeter.nib box at y=56, h=106)
        let mBox = NSBox(frame: NSRect(x: 17, y: 54, width: W - 34, height: 106))
        mBox.boxType = .primary
        mBox.title = "Hộp bảo trì mực thải (Maintenance Box Service Life)"
        mBox.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        root.addSubview(mBox)

        if let c2 = mBox.contentView {
            let mtImg = NSImageView(frame: NSRect(x: 22, y: 24, width: 84, height: 50))
            mtImg.image = bundledImage(named: "MTank12.png", fallbackSymbol: "tray.full")
            mtImg.imageScaling = .scaleProportionallyUpOrDown
            c2.addSubview(mtImg)

            let modelLbl = makeLabel("C9345", size: 11.5, bold: true)
            modelLbl.alignment = .center
            modelLbl.frame = NSRect(x: 22, y: 6, width: 84, height: 15)
            c2.addSubview(modelLbl)

            mboxGauge = MaintenanceBoxGaugeView(frame: NSRect(x: 122, y: 16, width: 20, height: 60))
            c2.addSubview(mboxGauge)

            mboxPercentLabel = makeLabel("Đang kiểm tra dung lượng trống...", size: 13.0, bold: true)
            mboxPercentLabel.frame = NSRect(x: 156, y: 54, width: 306, height: 18)
            c2.addSubview(mboxPercentLabel)

            mboxNoteLabel = NSTextField(wrappingLabelWithString: "Thanh màu xanh hiển thị phần còn trống của hộp C9345.\nNên chuẩn bị hộp mới khi dung lượng còn dưới 15%.")
            mboxNoteLabel.font = NSFont.systemFont(ofSize: 11.0)
            mboxNoteLabel.textColor = .secondaryLabelColor
            mboxNoteLabel.frame = NSRect(x: 156, y: 8, width: 306, height: 42)
            c2.addSubview(mboxNoteLabel)
        }

        // Bottom Bar (exact STMwithMTank2NoInkMeter.nib: Update + OK on right)
        let updateBtn = NSButton(title: "Cập nhật", target: self, action: #selector(onUpdate))
        updateBtn.bezelStyle = .rounded
        updateBtn.frame = NSRect(x: W - 196, y: 12, width: 92, height: 28)
        root.addSubview(updateBtn)

        let okBtn = NSButton(title: "OK", target: self, action: #selector(onClose))
        okBtn.bezelStyle = .rounded
        okBtn.keyEquivalent = "\r"
        okBtn.frame = NSRect(x: W - 96, y: 12, width: 78, height: 28)
        root.addSubview(okBtn)
    }

    @objc func onUpdate() { refreshNow() }
    @objc func onClose() { window.close() }

    func windowWillClose(_ notification: Notification) {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    func refreshNow() {
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let st = EpsonHardwareEngine.shared.queryLiveStatus(for: q)
            DispatchQueue.main.async {
                self.apply(status: st)
            }
        }
    }

    func apply(status st: EpsonLiveHardwareStatus) {
        liveStateLabel.stringValue = st.statusTitle
        if st.isConnected && !st.hasError {
            liveLamp.image = bundledImage(named: "Lamp_Green.icns", fallbackSymbol: "circle.fill")
        } else {
            liveLamp.image = bundledImage(named: "Lamp_Gray.icns", fallbackSymbol: "circle")
        }
        serialLabel.stringValue = st.serialNumber.isEmpty ? "" : "S/N: \(st.serialNumber)"

        var lines: [String] = [st.statusDetail]
        if st.isConnected {
            if let po = st.autoPowerOffMinutes {
                let poStr = (po == 65535 || po == 0) ? "Tắt" : (po >= 60 ? "\(po/60) giờ" : "\(po) phút")
                let slStr = st.sleepTimerMinutes.map { "\($0) phút" } ?? "—"
                lines.append("Tự tắt nguồn: \(poStr)  ·  Chế độ ngủ: \(slStr)")
            }
            if !st.warningCodes.isEmpty {
                let wStr = st.warningCodes.map { String(format: "0x%02X", $0) }.joined(separator: ", ")
                lines.append("Cảnh báo phần cứng: \(wStr)")
            }
        }
        statusScrollTV.string = lines.joined(separator: "\n")

        mboxGauge.remainingPercent = st.maintenanceBoxPercent
        if let pct = st.maintenanceBoxPercent {
            mboxPercentLabel.stringValue = "Còn trống \(pct)% (Hộp bảo trì C9345)"
            mboxPercentLabel.textColor = pct <= 15 ? .systemRed : (pct <= 30 ? .systemOrange : .labelColor)
        } else {
            mboxPercentLabel.stringValue = st.isConnected ? "Không có dữ liệu hộp mực thải" : "Chưa kết nối máy in"
            mboxPercentLabel.textColor = .secondaryLabelColor
        }
    }
}

// MARK: - 2. Print Head Nozzle Check (1:1 Clone of UTCommon + nozzleResult)

@MainActor
class NozzleCheckWindowController: NSObject {
    let window: NSWindow
    let queue: PrinterQueue
    let onLaunchCleaning: () -> Void
    private let contentArea: NSView

    init(queue: PrinterQueue, onLaunchCleaning: @escaping () -> Void) {
        self.queue = queue
        self.onLaunchCleaning = onLaunchCleaning
        let W: CGFloat = 510, H: CGFloat = 382
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "Print Head Nozzle Check — Kiểm tra đầu phun"
        contentArea = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        super.init()
        window.contentView = contentArea
        showStep1()
    }

    private func showStep1() {
        contentArea.subviews.forEach { $0.removeFromSuperview() }
        let W = contentArea.bounds.width, H = contentArea.bounds.height
        buildUT4DialogHeader(in: contentArea, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "Nozzle.icns",
                             toolTitle: "Kiểm tra đầu phun (Print Head Nozzle Check)")

        let box = NSBox(frame: NSRect(x: 18, y: 60, width: W - 36, height: H - 158))
        box.boxType = .primary
        box.titlePosition = .noTitle
        contentArea.addSubview(box)

        if let c = box.contentView {
            let body = NSTextField(wrappingLabelWithString: """
            Tiện ích này sẽ in một mẫu lưới 6 màu (BK, LC, M, C, Y, LM) để kiểm tra xem vòi phun đầu in có bị tắc nghẽn hay đứt nét hay không.

            Chuẩn bị trước khi in:
            • Bật nguồn máy in EPSON L18050 và đảm bảo không có đèn báo lỗi.
            • Nạp ít nhất 1 tờ giấy thường khổ A4 vào khay nạp giấy phía sau (Rear Feed).
            • Kéo mở khay đỡ giấy đầu ra.

            Bấm "In mẫu kiểm tra (Print)" để gửi lệnh in trực tiếp tới máy in.
            """)
            body.font = NSFont.systemFont(ofSize: 12.5)
            body.frame = NSRect(x: 16, y: 16, width: c.bounds.width - 32, height: c.bounds.height - 32)
            c.addSubview(body)
        }

        let cancelBtn = NSButton(title: "Hủy", target: self, action: #selector(onClose))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: W - 266, y: 14, width: 84, height: 28)
        contentArea.addSubview(cancelBtn)

        let printBtn = NSButton(title: "In mẫu kiểm tra (Print)", target: self, action: #selector(onPrintNozzle))
        printBtn.bezelStyle = .rounded
        printBtn.keyEquivalent = "\r"
        printBtn.frame = NSRect(x: W - 174, y: 14, width: 156, height: 28)
        contentArea.addSubview(printBtn)
    }

    private func showStep2Result() {
        contentArea.subviews.forEach { $0.removeFromSuperview() }
        let W = contentArea.bounds.width, H = contentArea.bounds.height
        buildUT4DialogHeader(in: contentArea, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "Nozzle.icns",
                             toolTitle: "So sánh kết quả mẫu kiểm tra đầu phun")

        let intro = NSTextField(wrappingLabelWithString: "Kiểm tra bản in vừa ra từ máy in và đối chiếu với 2 hình mẫu chính hãng bên dưới:")
        intro.font = NSFont.systemFont(ofSize: 12.0)
        intro.frame = NSRect(x: 20, y: H - 126, width: W - 40, height: 32)
        contentArea.addSubview(intro)

        // Left: Good Pattern (NozzleGoodPattern.png)
        let boxGood = NSBox(frame: NSRect(x: 18, y: 60, width: 230, height: 186))
        boxGood.boxType = .primary
        boxGood.title = "Tốt (Không cần vệ sinh)"
        boxGood.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        contentArea.addSubview(boxGood)
        if let cg = boxGood.contentView {
            let iv = NSImageView(frame: NSRect(x: 14, y: 58, width: 196, height: 96))
            iv.image = bundledImage(named: "NozzleGoodPattern.png", fallbackSymbol: "checkmark.circle")
            iv.imageScaling = .scaleProportionallyUpOrDown
            cg.addSubview(iv)
            let cap = NSTextField(wrappingLabelWithString: "Các nét kẻ 6 màu liền mạch, không bị đứt đoạn. Bấm Hoàn tất.")
            cap.font = NSFont.systemFont(ofSize: 11.0)
            cap.textColor = .secondaryLabelColor
            cap.frame = NSRect(x: 12, y: 8, width: 200, height: 42)
            cg.addSubview(cap)
        }

        // Right: Bad Pattern (NozzleBadPattern.png)
        let boxBad = NSBox(frame: NSRect(x: 262, y: 60, width: 230, height: 186))
        boxBad.boxType = .primary
        boxBad.title = "Bị tắc / Đứt nét (Cần Clean)"
        boxBad.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        contentArea.addSubview(boxBad)
        if let cb = boxBad.contentView {
            let iv = NSImageView(frame: NSRect(x: 14, y: 58, width: 196, height: 96))
            iv.image = bundledImage(named: "NozzleBadPattern.png", fallbackSymbol: "exclamationmark.triangle")
            iv.imageScaling = .scaleProportionallyUpOrDown
            cb.addSubview(iv)
            let cap = NSTextField(wrappingLabelWithString: "Có vạch bị đứt đoạn hoặc mất hẳn màu. Bấm Vệ sinh đầu phun.")
            cap.font = NSFont.systemFont(ofSize: 11.0)
            cap.textColor = .secondaryLabelColor
            cap.frame = NSRect(x: 12, y: 8, width: 200, height: 42)
            cb.addSubview(cap)
        }

        let cleanBtn = NSButton(title: "Vệ sinh đầu phun (Clean)", target: self, action: #selector(onGoClean))
        cleanBtn.bezelStyle = .rounded
        cleanBtn.frame = NSRect(x: 18, y: 14, width: 178, height: 28)
        contentArea.addSubview(cleanBtn)

        let finishBtn = NSButton(title: "Hoàn tất (Finish)", target: self, action: #selector(onClose))
        finishBtn.bezelStyle = .rounded
        finishBtn.keyEquivalent = "\r"
        finishBtn.frame = NSRect(x: W - 150, y: 14, width: 132, height: 28)
        contentArea.addSubview(finishBtn)
    }

    @objc func onPrintNozzle() {
        let prog = HardwareProgressSheet(title: "Đang gửi mẫu kiểm tra đầu phun...",
                                         detail: "Đang truyền lệnh Nozzle Check tới \(queue.displayName). Vui lòng chờ giấy in ra.")
        prog.present(on: window)
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let res = EpsonHardwareEngine.shared.sendCommandFile(named: "Nozzle", to: q)
            DispatchQueue.main.async {
                prog.dismiss()
                switch res {
                case .success:
                    self.showStep2Result()
                case .failure(let err):
                    let alert = NSAlert(error: err)
                    alert.beginSheetModal(for: self.window, completionHandler: nil)
                }
            }
        }
    }

    @objc func onGoClean() {
        window.close()
        onLaunchCleaning()
    }

    @objc func onClose() { window.close() }
}

// MARK: - 3. Print Head Cleaning (1:1 Clone of UTCommon + Live Cleaning Progress Sheet)

@MainActor
class HeadCleaningWindowController: NSObject {
    let window: NSWindow
    let queue: PrinterQueue
    let onLaunchNozzle: () -> Void
    private let contentArea: NSView
    private var pollTimer: Timer?

    init(queue: PrinterQueue, onLaunchNozzle: @escaping () -> Void) {
        self.queue = queue
        self.onLaunchNozzle = onLaunchNozzle
        let W: CGFloat = 510, H: CGFloat = 340
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "Print Head Cleaning — Vệ sinh đầu phun"
        contentArea = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        super.init()
        window.contentView = contentArea
        showStep1()
    }

    private func showStep1() {
        contentArea.subviews.forEach { $0.removeFromSuperview() }
        let W = contentArea.bounds.width, H = contentArea.bounds.height
        buildUT4DialogHeader(in: contentArea, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "Cleaning.icns",
                             toolTitle: "Vệ sinh đầu phun (Print Head Cleaning)")

        let box = NSBox(frame: NSRect(x: 18, y: 60, width: W - 36, height: H - 158))
        box.boxType = .primary
        box.titlePosition = .noTitle
        contentArea.addSubview(box)

        if let c = box.contentView {
            let body = NSTextField(wrappingLabelWithString: """
            Bấm "Bắt đầu (Start)" để vệ sinh đầu phun nếu bản in bị sọc, mờ hoặc mẫu kiểm tra đầu phun bị đứt nét.

            Lưu ý quan trọng:
            • Quá trình vệ sinh tiêu tốn một lượng mực nhỏ và mất khoảng 1–2 phút.
            • Tuyệt đối KHÔNG tắt nguồn hoặc mở nắp máy in khi đèn nguồn đang nhấp nháy.
            • Nếu sau 2–3 lần vệ sinh đầu phun vẫn bị tắc nặng, hãy để máy nghỉ 6 tiếng hoặc dùng Làm sạch mạnh (Power Cleaning).
            """)
            body.font = NSFont.systemFont(ofSize: 12.5)
            body.frame = NSRect(x: 16, y: 14, width: c.bounds.width - 32, height: c.bounds.height - 28)
            c.addSubview(body)
        }

        let cancelBtn = NSButton(title: "Hủy", target: self, action: #selector(onClose))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: W - 236, y: 14, width: 84, height: 28)
        contentArea.addSubview(cancelBtn)

        let startBtn = NSButton(title: "Bắt đầu (Start)", target: self, action: #selector(onStartCleaning))
        startBtn.bezelStyle = .rounded
        startBtn.keyEquivalent = "\r"
        startBtn.frame = NSRect(x: W - 144, y: 14, width: 126, height: 28)
        contentArea.addSubview(startBtn)
    }

    private func showStep2Finished() {
        contentArea.subviews.forEach { $0.removeFromSuperview() }
        let W = contentArea.bounds.width, H = contentArea.bounds.height
        buildUT4DialogHeader(in: contentArea, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "Cleaning.icns",
                             toolTitle: "Đã hoàn tất vệ sinh đầu phun")

        let box = NSBox(frame: NSRect(x: 18, y: 60, width: W - 36, height: H - 158))
        box.boxType = .primary
        box.titlePosition = .noTitle
        contentArea.addSubview(box)

        if let c = box.contentView {
            let body = NSTextField(wrappingLabelWithString: """
            Quá trình vệ sinh đầu phun đã hoàn tất.

            Hãy bấm "In mẫu kiểm tra đầu phun" để xác nhận toàn bộ các tia màu đã thông suốt hoàn toàn trước khi in ấn.
            """)
            body.font = NSFont.systemFont(ofSize: 12.5)
            body.frame = NSRect(x: 16, y: 20, width: c.bounds.width - 32, height: c.bounds.height - 40)
            c.addSubview(body)
        }

        let nozzleBtn = NSButton(title: "In mẫu kiểm tra đầu phun", target: self, action: #selector(onGoNozzle))
        nozzleBtn.bezelStyle = .rounded
        nozzleBtn.frame = NSRect(x: 18, y: 14, width: 194, height: 28)
        contentArea.addSubview(nozzleBtn)

        let finishBtn = NSButton(title: "Hoàn tất (Finish)", target: self, action: #selector(onClose))
        finishBtn.bezelStyle = .rounded
        finishBtn.keyEquivalent = "\r"
        finishBtn.frame = NSRect(x: W - 150, y: 14, width: 132, height: 28)
        contentArea.addSubview(finishBtn)
    }

    @objc func onStartCleaning() {
        let prog = HardwareProgressSheet(title: "Đang vệ sinh đầu phun (Head Cleaning)...",
                                         detail: "Đang gửi lệnh vệ sinh tới \(queue.displayName). Tuyệt đối không tắt nguồn máy in.")
        prog.present(on: window)
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let res = EpsonHardwareEngine.shared.sendCommandFile(named: "Cleaning", to: q)
            DispatchQueue.main.async {
                switch res {
                case .failure(let err):
                    prog.dismiss()
                    NSAlert(error: err).beginSheetModal(for: self.window, completionHandler: nil)
                case .success:
                    self.pollUntilReady(prog: prog, startedAt: Date())
                }
            }
        }
    }

    private func pollUntilReady(prog: HardwareProgressSheet, startedAt: Date) {
        var sawBusy = false
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] timer in
            guard let self = self else { timer.invalidate(); return }
            let q = self.queue
            DispatchQueue.global(qos: .utility).async {
                let st = EpsonHardwareEngine.shared.queryLiveStatus(for: q)
                DispatchQueue.main.async {
                    let elapsed = Int(Date().timeIntervalSince(startedAt))
                    if st.isCleaning || st.isBusy {
                        sawBusy = true
                        let rem = st.cleaningTimeSec > 0 ? " (còn khoảng \(st.cleaningTimeSec) giây)" : " (đã chạy \(elapsed) giây)"
                        prog.update(detail: "Máy in đang thực hiện vệ sinh đầu phun\(rem). Không tắt nguồn máy in.")
                    } else if (sawBusy && st.isReady) || (!sawBusy && elapsed >= 6 && st.isReady) || elapsed >= 180 {
                        timer.invalidate()
                        self.pollTimer = nil
                        prog.dismiss()
                        self.showStep2Finished()
                    }
                }
            }
        }
    }

    @objc func onGoNozzle() {
        window.close()
        onLaunchNozzle()
    }

    @objc func onClose() {
        pollTimer?.invalidate()
        pollTimer = nil
        window.close()
    }
}

// MARK: - 4. Power Cleaning / Power Ink Flushing (1:1 Clone of PIFCheckBox2.nib, 510 x 470)

@MainActor
class PowerCleaningWindowController: NSObject {
    let window: NSWindow
    let queue: PrinterQueue
    private let contentArea: NSView
    private var cb1: NSButton?
    private var cb2: NSButton?
    private var cb3: NSButton?
    private var nextBtn: NSButton?
    private var pollTimer: Timer?

    init(queue: PrinterQueue) {
        self.queue = queue
        let W: CGFloat = 510, H: CGFloat = 468
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "Power Cleaning — Làm sạch mạnh (Power Ink Flushing)"
        contentArea = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        super.init()
        window.contentView = contentArea
        showChecklistStep()
    }

    private func showChecklistStep() {
        contentArea.subviews.forEach { $0.removeFromSuperview() }
        let W = contentArea.bounds.width, H = contentArea.bounds.height
        buildUT4DialogHeader(in: contentArea, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "PIFlushing.icns",
                             toolTitle: "Làm sạch mạnh (Power Cleaning / Power Ink Flushing)")

        // Top warning scroll box (exact PIFCheckBox2.nib NSScrollView at y=310, h=64)
        let sv = NSScrollView(frame: NSRect(x: 20, y: 310, width: W - 40, height: 64))
        sv.borderType = .bezelBorder
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: W - 44, height: 60))
        tv.isEditable = false
        tv.font = NSFont.systemFont(ofSize: 11.5)
        tv.textContainerInset = NSSize(width: 6, height: 6)
        tv.string = "CẢNH BÁO: Power Cleaning sẽ xả một lượng mực lớn để thông tia phun bị tắc nặng và tốn dung lượng hộp mực thải C9345. Hãy kiểm tra và tích xác nhận đầy đủ cả 3 mục dưới đây trước khi bắt đầu:"
        sv.documentView = tv
        contentArea.addSubview(sv)

        func addCheckItem(y: CGFloat, title: String, desc: String) -> NSButton {
            let cb = NSButton(checkboxWithTitle: title, target: self, action: #selector(onCheckToggled))
            cb.font = NSFont.boldSystemFont(ofSize: 12.0)
            cb.frame = NSRect(x: 24, y: y + 42, width: W - 48, height: 20)
            contentArea.addSubview(cb)

            let dLbl = NSTextField(wrappingLabelWithString: desc)
            dLbl.font = NSFont.systemFont(ofSize: 11.0)
            dLbl.textColor = .secondaryLabelColor
            dLbl.frame = NSRect(x: 44, y: y, width: W - 68, height: 40)
            contentArea.addSubview(dLbl)
            return cb
        }

        cb1 = addCheckItem(y: 230,
                           title: "1. Đã kiểm tra mức mực cả 6 bình đều cao hơn 1/3 bình chứa",
                           desc: "Nếu mức mực quá thấp khi thực hiện Power Cleaning, không khí có thể lọt vào ống dẫn và gây hỏng đầu phun.")
        cb2 = addCheckItem(y: 152,
                           title: "2. Hộp bảo trì mực thải (Maintenance Box C9345) còn đủ dung lượng",
                           desc: "Bạn có thể mở EPSON Status Monitor để xem trước dung lượng trống còn lại của hộp C9345.")
        cb3 = addCheckItem(y: 74,
                           title: "3. Đã thử Head Cleaning thường & cách lần Power Clean trước > 12 giờ",
                           desc: "Chỉ sử dụng Power Cleaning khi Head Cleaning thông thường không khắc phục được tình trạng tắc mực.")

        let cancelBtn = NSButton(title: "Hủy", target: self, action: #selector(onClose))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: W - 260, y: 14, width: 84, height: 28)
        contentArea.addSubview(cancelBtn)

        let goBtn = NSButton(title: "Bắt đầu Power Clean", target: self, action: #selector(onStartPowerClean))
        goBtn.bezelStyle = .rounded
        goBtn.keyEquivalent = "\r"
        goBtn.isEnabled = false
        goBtn.frame = NSRect(x: W - 168, y: 14, width: 150, height: 28)
        contentArea.addSubview(goBtn)
        nextBtn = goBtn
    }

    @objc func onCheckToggled() {
        let allOn = (cb1?.state == .on) && (cb2?.state == .on) && (cb3?.state == .on)
        nextBtn?.isEnabled = allOn
    }

    @objc func onStartPowerClean() {
        let prog = HardwareProgressSheet(title: "Đang chạy Power Cleaning (Làm sạch mạnh)...",
                                         detail: "Đang truyền lệnh Power Ink Flushing tới \(queue.displayName). Quá trình này mất vài phút — tuyệt đối không tắt nguồn!")
        prog.present(on: window)
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let res = EpsonHardwareEngine.shared.sendCommandFile(named: "PIFlushing", to: q)
            DispatchQueue.main.async {
                switch res {
                case .failure(let err):
                    prog.dismiss()
                    NSAlert(error: err).beginSheetModal(for: self.window, completionHandler: nil)
                case .success:
                    self.pollUntilReady(prog: prog, startedAt: Date())
                }
            }
        }
    }

    private func pollUntilReady(prog: HardwareProgressSheet, startedAt: Date) {
        var sawBusy = false
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] timer in
            guard let self = self else { timer.invalidate(); return }
            let q = self.queue
            DispatchQueue.global(qos: .utility).async {
                let st = EpsonHardwareEngine.shared.queryLiveStatus(for: q)
                DispatchQueue.main.async {
                    let elapsed = Int(Date().timeIntervalSince(startedAt))
                    if st.isCleaning || st.isBusy {
                        sawBusy = true
                        let rem = st.cleaningTimeSec > 0 ? " (còn khoảng \(st.cleaningTimeSec) giây)" : " (đã chạy \(elapsed) giây)"
                        prog.update(detail: "Máy in đang thực hiện Power Cleaning\(rem). Không tắt nguồn máy in.")
                    } else if (sawBusy && st.isReady) || (!sawBusy && elapsed >= 8 && st.isReady) || elapsed >= 420 {
                        timer.invalidate()
                        self.pollTimer = nil
                        prog.dismiss()
                        let alert = NSAlert()
                        alert.messageText = "Đã hoàn tất Power Cleaning"
                        alert.informativeText = "Hãy để máy ổn định trong vài phút (khuyến nghị chờ sau khi mực lắng) rồi in Kiểm tra đầu phun (Nozzle Check) để đánh giá kết quả."
                        alert.addButton(withTitle: "Đóng")
                        alert.beginSheetModal(for: self.window) { _ in self.window.close() }
                    }
                }
            }
        }
    }

    @objc func onClose() {
        pollTimer?.invalidate()
        pollTimer = nil
        window.close()
    }
}

// MARK: - 5. Print Head Alignment (1:1 Clone of UTInfo.xml Gap1 / Gap2 / Gap5 Wizard)

@MainActor
class HeadAlignmentWindowController: NSObject {
    let window: NSWindow
    let queue: PrinterQueue
    private let contentArea: NSView
    private var stepPopups: [NSPopUpButton] = []

    init(queue: PrinterQueue) {
        self.queue = queue
        let W: CGFloat = 536, H: CGFloat = 456
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "Print Head Alignment — Căn chỉnh đầu phun"
        contentArea = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        super.init()
        window.contentView = contentArea
        showStage1Intro()
    }

    private func showStage1Intro() {
        contentArea.subviews.forEach { $0.removeFromSuperview() }
        let W = contentArea.bounds.width, H = contentArea.bounds.height
        buildUT4DialogHeader(in: contentArea, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "Gap.icns",
                             toolTitle: "Căn chỉnh đầu phun — Bước 1/3: Căn chỉnh dọc cơ bản (Gap 1)")

        let box = NSBox(frame: NSRect(x: 18, y: 60, width: W - 36, height: H - 158))
        box.boxType = .primary
        box.titlePosition = .noTitle
        contentArea.addSubview(box)
        if let c = box.contentView {
            let txt = NSTextField(wrappingLabelWithString: """
            Căn chỉnh đầu phun giúp khắc phục hiện tượng đường thẳng dọc bị răng cưa, mờ viền chữ hoặc xuất hiện sọc ngang khi in.

            Quy trình chuẩn Epson L18050 gồm 3 tờ mẫu:
            • Bước 1 (Gap 1): Căn chỉnh dọc sơ bộ (#1, #2 — giá trị 1–6)
            • Bước 2 (Gap 2): Căn chỉnh dọc tinh chỉnh (#1–#9 — giá trị 1–7)
            • Bước 3 (Gap 5): Căn chỉnh bước giấy ngang (#1 — giá trị 1–7)

            Hãy nạp 3 tờ giấy thường A4 vào khay sau (Rear Feed) rồi bấm "In mẫu Bước 1".
            """)
            txt.font = NSFont.systemFont(ofSize: 12.5)
            txt.frame = NSRect(x: 16, y: 16, width: c.bounds.width - 32, height: c.bounds.height - 32)
            c.addSubview(txt)
        }

        let skipBtn = NSButton(title: "Bỏ qua → Căn chỉnh ngang", target: self, action: #selector(onJumpToStage3))
        skipBtn.bezelStyle = .rounded
        skipBtn.frame = NSRect(x: 18, y: 14, width: 186, height: 28)
        contentArea.addSubview(skipBtn)

        let cancelBtn = NSButton(title: "Hủy", target: self, action: #selector(onClose))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: W - 252, y: 14, width: 78, height: 28)
        contentArea.addSubview(cancelBtn)

        let printBtn = NSButton(title: "In mẫu Bước 1 (Gap 1)", target: self, action: #selector(onPrintGap1))
        printBtn.bezelStyle = .rounded
        printBtn.keyEquivalent = "\r"
        printBtn.frame = NSRect(x: W - 166, y: 14, width: 148, height: 28)
        contentArea.addSubview(printBtn)
    }

    private func showPopupStage(title: String, prompt: String, imageName: String,
                                labels: [String], minVal: Int, maxVal: Int, defaultVal: Int,
                                nextTitle: String, nextAction: Selector, reprintAction: Selector) {
        contentArea.subviews.forEach { $0.removeFromSuperview() }
        stepPopups.removeAll()
        let W = contentArea.bounds.width, H = contentArea.bounds.height
        buildUT4DialogHeader(in: contentArea, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "Gap.icns",
                             toolTitle: title)

        let info = NSTextField(wrappingLabelWithString: prompt)
        info.font = NSFont.systemFont(ofSize: 12.0)
        info.frame = NSRect(x: 20, y: H - 132, width: W - 40, height: 38)
        contentArea.addSubview(info)

        let imgBox = NSBox(frame: NSRect(x: 18, y: 170, width: W - 36, height: 146))
        imgBox.boxType = .primary
        imgBox.titlePosition = .noTitle
        contentArea.addSubview(imgBox)
        if let ci = imgBox.contentView {
            let iv = NSImageView(frame: NSRect(x: 12, y: 10, width: ci.bounds.width - 24, height: ci.bounds.height - 20))
            iv.image = bundledImage(named: imageName, fallbackSymbol: "align.vertical.center")
            iv.imageScaling = .scaleProportionallyUpOrDown
            ci.addSubview(iv)
        }

        let selBox = NSBox(frame: NSRect(x: 18, y: 58, width: W - 36, height: 104))
        selBox.boxType = .primary
        selBox.title = "Chọn ô ít sọc / đều màu nhất trên bản in"
        selBox.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        contentArea.addSubview(selBox)

        if let cs = selBox.contentView {
            let perRow = min(3, labels.count)
            for (i, lblTxt) in labels.enumerated() {
                let r = i / perRow
                let c = i % perRow
                let cellW: CGFloat = (cs.bounds.width - 24) / CGFloat(perRow)
                let x: CGFloat = 12 + CGFloat(c) * cellW
                let y: CGFloat = labels.count <= 3 ? 28 : (r == 0 ? 44 : 10)

                let l = makeLabel("\(lblTxt):", size: 12.0, bold: true)
                l.frame = NSRect(x: x, y: y + 3, width: 32, height: 18)
                cs.addSubview(l)

                let pop = NSPopUpButton(frame: NSRect(x: x + 36, y: y, width: min(96, cellW - 44), height: 24), pullsDown: false)
                for v in minVal...maxVal {
                    pop.addItem(withTitle: "\(v)")
                    pop.lastItem?.tag = v
                }
                pop.selectItem(withTag: defaultVal)
                cs.addSubview(pop)
                stepPopups.append(pop)
            }
        }

        let reprintBtn = NSButton(title: "Lưu & In lại mẫu này", target: self, action: reprintAction)
        reprintBtn.bezelStyle = .rounded
        reprintBtn.frame = NSRect(x: 18, y: 14, width: 158, height: 28)
        contentArea.addSubview(reprintBtn)

        let cancelBtn = NSButton(title: "Hủy", target: self, action: #selector(onClose))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: W - 242, y: 14, width: 78, height: 28)
        contentArea.addSubview(cancelBtn)

        let nextBtn = NSButton(title: nextTitle, target: self, action: nextAction)
        nextBtn.bezelStyle = .rounded
        nextBtn.keyEquivalent = "\r"
        nextBtn.frame = NSRect(x: W - 156, y: 14, width: 138, height: 28)
        contentArea.addSubview(nextBtn)
    }

    private func sendFile(_ name: String, label: String, onDone: @escaping () -> Void) {
        let prog = HardwareProgressSheet(title: "Đang in \(label)...",
                                         detail: "Đang truyền mẫu căn chỉnh \(name) tới \(queue.displayName). Chờ giấy in hoàn tất.")
        prog.present(on: window)
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let res = EpsonHardwareEngine.shared.sendCommandFile(named: name, to: q)
            DispatchQueue.main.async {
                prog.dismiss()
                switch res {
                case .success: onDone()
                case .failure(let err): NSAlert(error: err).beginSheetModal(for: self.window, completionHandler: nil)
                }
            }
        }
    }

    private func writeDA(_ commands: [(paramHex: String, values: [UInt8])], onDone: @escaping () -> Void) {
        let prog = HardwareProgressSheet(title: "Đang lưu thông số căn chỉnh vào máy in...",
                                         detail: "Đang ghi giá trị hiệu chuẩn vào bộ nhớ máy in EPSON L18050.")
        prog.present(on: window)
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let res = EpsonHardwareEngine.shared.sendAlignmentValues(commands: commands, to: q)
            DispatchQueue.main.async {
                prog.dismiss()
                switch res {
                case .success: onDone()
                case .failure(let err): NSAlert(error: err).beginSheetModal(for: self.window, completionHandler: nil)
                }
            }
        }
    }

    private func selectedBytes() -> [UInt8] {
        stepPopups.map { UInt8(clamping: $0.selectedTag()) }
    }

    @objc func onPrintGap1() {
        sendFile("Gap1", label: "mẫu căn chỉnh Bước 1 (Gap 1)") {
            self.showPopupStage(
                title: "Căn chỉnh đầu phun — Bước 1/3: Nhập kết quả Gap 1",
                prompt: "Xem tờ mẫu vừa in, chọn số ô (1–6) có hai đường thẳng khít nhau nhất cho nhóm #1 và #2:",
                imageName: "G001.png",
                labels: ["#1", "#2"], minVal: 1, maxVal: 6, defaultVal: 3,
                nextTitle: "Lưu & Sang Bước 2",
                nextAction: #selector(self.onSaveGap1Next),
                reprintAction: #selector(self.onSaveGap1Reprint)
            )
        }
    }

    @objc func onSaveGap1Next() {
        let v = selectedBytes()
        writeDA([("D00000", v)]) { self.onPrintGap2() }
    }

    @objc func onSaveGap1Reprint() {
        let v = selectedBytes()
        writeDA([("D00000", v)]) { self.onPrintGap1() }
    }

    @objc func onPrintGap2() {
        sendFile("Gap2", label: "mẫu căn chỉnh Bước 2 (Gap 2)") {
            self.showPopupStage(
                title: "Căn chỉnh đầu phun — Bước 2A/3: Nhập #1–#3 (Gap 2)",
                prompt: "Trên tờ mẫu Gap 2, chọn số ô (1–7) đều màu và ít sọc dọc nhất cho các nhóm #1, #2, #3:",
                imageName: "G002.png",
                labels: ["#1", "#2", "#3"], minVal: 1, maxVal: 7, defaultVal: 4,
                nextTitle: "Lưu & Nhập #4–#9",
                nextAction: #selector(self.onSaveGap2ANext),
                reprintAction: #selector(self.onSaveGap2AReprint)
            )
        }
    }

    @objc func onSaveGap2ANext() {
        let v = selectedBytes()
        let cmds: [(String, [UInt8])] = [("000000", [v[0]]), ("010000", [v[1]]), ("020000", [v[2]])]
        writeDA(cmds) {
            self.showPopupStage(
                title: "Căn chỉnh đầu phun — Bước 2B/3: Nhập #4–#9 (Gap 2)",
                prompt: "Tiếp tục chọn số ô (1–7) đều màu nhất trên tờ mẫu Gap 2 cho các nhóm #4 đến #9:",
                imageName: "G002.png",
                labels: ["#4", "#5", "#6", "#7", "#8", "#9"], minVal: 1, maxVal: 7, defaultVal: 4,
                nextTitle: "Lưu & Sang Bước 3",
                nextAction: #selector(self.onSaveGap2BNext),
                reprintAction: #selector(self.onSaveGap2BReprint)
            )
        }
    }

    @objc func onSaveGap2AReprint() {
        let v = selectedBytes()
        let cmds: [(String, [UInt8])] = [("000000", [v[0]]), ("010000", [v[1]]), ("020000", [v[2]])]
        writeDA(cmds) { self.onPrintGap2() }
    }

    @objc func onSaveGap2BNext() {
        let v = selectedBytes()
        let params = ["030100", "040100", "050100", "070100", "080100", "090100"]
        let cmds = zip(params, v).map { ($0.0, [$0.1]) }
        writeDA(cmds) { self.onJumpToStage3() }
    }

    @objc func onSaveGap2BReprint() {
        let v = selectedBytes()
        let params = ["030100", "040100", "050100", "070100", "080100", "090100"]
        let cmds = zip(params, v).map { ($0.0, [$0.1]) }
        writeDA(cmds) { self.onPrintGap2() }
    }

    @objc func onJumpToStage3() {
        sendFile("Gap5", label: "mẫu căn chỉnh ngang Bước 3 (Gap 5)") {
            self.showPopupStage(
                title: "Căn chỉnh đầu phun — Bước 3/3: Căn chỉnh ngang (Gap 5)",
                prompt: "Trên tờ mẫu ngang vừa in, chọn số ô (1–7) không có vạch trắng hoặc vạch đậm chồng lên nhau:",
                imageName: "G003.png",
                labels: ["#1"], minVal: 1, maxVal: 7, defaultVal: 4,
                nextTitle: "Lưu & Hoàn tất",
                nextAction: #selector(self.onSaveGap5Finish),
                reprintAction: #selector(self.onSaveGap5Reprint)
            )
        }
    }

    @objc func onSaveGap5Finish() {
        let v = selectedBytes()
        writeDA([("800000", [v[0]]), ("800100", [v[0]])]) {
            let alert = NSAlert()
            alert.messageText = "Hoàn tất căn chỉnh đầu phun!"
            alert.informativeText = "Toàn bộ thông số căn chỉnh dọc & ngang đã được lưu vào máy in EPSON L18050."
            alert.addButton(withTitle: "Đóng")
            alert.beginSheetModal(for: self.window) { _ in self.window.close() }
        }
    }

    @objc func onSaveGap5Reprint() {
        let v = selectedBytes()
        writeDA([("800000", [v[0]]), ("800100", [v[0]])]) { self.onJumpToStage3() }
    }

    @objc func onClose() { window.close() }
}

// MARK: - 6. Paper Guide Cleaning (1:1 Clone of PGCleaning)

@MainActor
class PaperGuideCleaningWindowController: NSObject {
    let window: NSWindow
    let queue: PrinterQueue

    init(queue: PrinterQueue) {
        self.queue = queue
        let W: CGFloat = 490, H: CGFloat = 310
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "Paper Guide Cleaning — Vệ sinh đường dẫn giấy"
        super.init()
        let root = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        window.contentView = root

        buildUT4DialogHeader(in: root, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "PGCleaning.icns",
                             toolTitle: "Vệ sinh đường dẫn giấy (Paper Guide Cleaning)")

        let box = NSBox(frame: NSRect(x: 18, y: 60, width: W - 36, height: H - 158))
        box.boxType = .primary
        box.titlePosition = .noTitle
        root.addSubview(box)
        if let c = box.contentView {
            let body = NSTextField(wrappingLabelWithString: """
            Sử dụng chức năng này khi bản in bị dính vết bẩn mực ở mặt trước hoặc mặt sau giấy do trục kéo giấy bám mực.

            Cách thực hiện:
            • Nạp 1 tờ giấy thường khổ A4 vào khay sau (Rear Feed).
            • Bấm "Bắt đầu vệ sinh" — máy sẽ chạy giấy qua trục lăn mà không in mực để lau sạch trục.
            • Có thể lặp lại 2–3 lần nếu vết bẩn vẫn còn.
            """)
            body.font = NSFont.systemFont(ofSize: 12.5)
            body.frame = NSRect(x: 16, y: 14, width: c.bounds.width - 32, height: c.bounds.height - 28)
            c.addSubview(body)
        }

        let cancelBtn = NSButton(title: "Đóng", target: self, action: #selector(onClose))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: W - 252, y: 14, width: 78, height: 28)
        root.addSubview(cancelBtn)

        let cleanBtn = NSButton(title: "Bắt đầu vệ sinh", target: self, action: #selector(onClean))
        cleanBtn.bezelStyle = .rounded
        cleanBtn.keyEquivalent = "\r"
        cleanBtn.frame = NSRect(x: W - 166, y: 14, width: 148, height: 28)
        root.addSubview(cleanBtn)
    }

    @objc func onClean() {
        let prog = HardwareProgressSheet(title: "Đang chạy vệ sinh đường dẫn giấy...",
                                         detail: "Đang gửi lệnh Paper Guide Cleaning tới \(queue.displayName).")
        prog.present(on: window)
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let res = EpsonHardwareEngine.shared.sendCommandFile(named: "PGCleaning", to: q)
            DispatchQueue.main.async {
                prog.dismiss()
                switch res {
                case .success:
                    let alert = NSAlert()
                    alert.messageText = "Đã gửi lệnh vệ sinh đường dẫn giấy"
                    alert.informativeText = "Chờ máy in đẩy hết tờ giấy ra ngoài. Bạn có thể bấm Bắt đầu vệ sinh lại nếu cần lau thêm lần nữa."
                    alert.addButton(withTitle: "OK")
                    alert.beginSheetModal(for: self.window, completionHandler: nil)
                case .failure(let err):
                    NSAlert(error: err).beginSheetModal(for: self.window, completionHandler: nil)
                }
            }
        }
    }

    @objc func onClose() { window.close() }
}

// MARK: - 7. Printer and Option Information (1:1 Clone of PrinterInfo4.nib, 510 x 424)

@MainActor
class PrinterInfoWindowController: NSObject {
    let window: NSWindow
    let queue: PrinterQueue

    private var colorPagesField: NSTextField!
    private var monoPagesField: NSTextField!
    private var otherPagesField: NSTextField!
    private var roller1Field: NSTextField!
    private var roller2Field: NSTextField!
    private var serialField: NSTextField!
    private var mboxField: NSTextField!
    private var noteLabel: NSTextField!

    init(queue: PrinterQueue) {
        self.queue = queue
        let W: CGFloat = 510, H: CGFloat = 434
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "Printer and Option Information — Thông tin máy in"
        super.init()
        buildUI(W: W, H: H)
        refreshCounters()
    }

    private func buildUI(W: CGFloat, H: CGFloat) {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        window.contentView = root

        buildUT4DialogHeader(in: root, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "PrinterInfo.icns",
                             toolTitle: "Thông tin máy in & Bộ đếm (Printer and Option Info)")

        func addCounterRow(in parent: NSView, y: CGFloat, label: String) -> NSTextField {
            let l = makeLabel(label, size: 12.5, bold: false)
            l.frame = NSRect(x: 18, y: y + 2, width: 290, height: 18)
            parent.addSubview(l)

            let f = NSTextField(string: "—")
            f.isEditable = false
            f.isSelectable = true
            f.alignment = .right
            f.font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .semibold)
            f.frame = NSRect(x: 318, y: y, width: 132, height: 22)
            parent.addSubview(f)
            return f
        }

        // Box 1: Total Print Pages & Hardware Info (exact PrinterInfo4.nib layout)
        let box1 = NSBox(frame: NSRect(x: 17, y: 204, width: W - 34, height: 138))
        box1.boxType = .primary
        box1.title = "Tổng số trang đã in & Thông tin phần cứng"
        box1.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        root.addSubview(box1)
        if let c1 = box1.contentView {
            colorPagesField = addCounterRow(in: c1, y: 88, label: "Số trang in màu (Color Pages):")
            monoPagesField  = addCounterRow(in: c1, y: 60, label: "Số trang in ảnh / trắng đen / khác:")
            otherPagesField = addCounterRow(in: c1, y: 32, label: "In đĩa CD / Thẻ PVC ID Card:")
            serialField     = addCounterRow(in: c1, y: 4,  label: "Số Serial phần cứng (S/N):")
        }

        // Box 2: Paper Feed Roller Counter + Reset Button (exact PrinterInfo4.nib layout!)
        let box2 = NSBox(frame: NSRect(x: 17, y: 58, width: W - 34, height: 138))
        box2.boxType = .primary
        box2.title = "Bộ đếm trục kéo giấy & Hộp mực thải (Paper Feed Roller)"
        box2.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        root.addSubview(box2)
        if let c2 = box2.contentView {
            roller1Field = addCounterRow(in: c2, y: 88, label: "Số tờ kéo qua trục nạp giấy sau (Rear Feed):")
            roller2Field = addCounterRow(in: c2, y: 60, label: "Tổng lượt kéo giấy toàn máy:")
            mboxField    = addCounterRow(in: c2, y: 32, label: "Dung lượng trống hộp mực thải C9345:")

            let resetBtn = NSButton(title: "Đặt lại bộ đếm trục giấy (Reset)", target: self, action: #selector(onResetRoller))
            resetBtn.bezelStyle = .rounded
            resetBtn.frame = NSRect(x: c2.bounds.width - 232, y: 2, width: 214, height: 26)
            c2.addSubview(resetBtn)
        }

        noteLabel = makeLabel("Đang đọc dữ liệu trực tiếp từ máy in...", size: 11.0, bold: false, color: .secondaryLabelColor)
        noteLabel.frame = NSRect(x: 20, y: 18, width: 290, height: 18)
        root.addSubview(noteLabel)

        let refreshBtn = NSButton(title: "Cập nhật", target: self, action: #selector(onRefresh))
        refreshBtn.bezelStyle = .rounded
        refreshBtn.frame = NSRect(x: W - 190, y: 14, width: 84, height: 28)
        root.addSubview(refreshBtn)

        let okBtn = NSButton(title: "OK", target: self, action: #selector(onClose))
        okBtn.bezelStyle = .rounded
        okBtn.keyEquivalent = "\r"
        okBtn.frame = NSRect(x: W - 98, y: 14, width: 80, height: 28)
        root.addSubview(okBtn)
    }

    @objc func onRefresh() { refreshCounters() }

    func refreshCounters() {
        noteLabel.stringValue = "Đang đọc bộ đếm từ máy in..."
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let st = EpsonHardwareEngine.shared.queryLiveStatus(for: q)
            DispatchQueue.main.async {
                self.apply(status: st)
            }
        }
    }

    private func fmt(_ val: UInt32?) -> String {
        guard let v = val else { return "—" }
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        return nf.string(from: NSNumber(value: v)) ?? "\(v)"
    }

    func apply(status st: EpsonLiveHardwareStatus) {
        if !st.isConnected {
            noteLabel.stringValue = "Không kết nối được với máy in."
            return
        }
        colorPagesField.stringValue = fmt(st.colorPages)
        monoPagesField.stringValue = fmt(st.monoPages)
        otherPagesField.stringValue = fmt(st.otherPages)
        serialField.stringValue = st.serialNumber.isEmpty ? "—" : st.serialNumber
        roller1Field.stringValue = fmt(st.rollerCounter1)
        roller2Field.stringValue = fmt(st.rollerCounter2)
        mboxField.stringValue = st.maintenanceBoxPercent.map { "\($0)%" } ?? "—"
        noteLabel.stringValue = "Đã đồng bộ dữ liệu phần cứng trực tiếp."
    }

    @objc func onResetRoller() {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Đặt lại bộ đếm trục kéo giấy?"
        alert.informativeText = "Chỉ nên đặt lại bộ đếm này sau khi bạn đã thay thế trục kéo giấy (Pickup Roller) mới. Bạn có chắc muốn tiếp tục?"
        alert.addButton(withTitle: "Đặt lại (Reset)")
        alert.addButton(withTitle: "Hủy")
        alert.beginSheetModal(for: window) { resp in
            guard resp == .alertFirstButtonReturn else { return }
            let q = self.queue
            DispatchQueue.global(qos: .userInitiated).async {
                let res = EpsonHardwareEngine.shared.resetRollerCounter(for: q)
                DispatchQueue.main.async {
                    switch res {
                    case .success:
                        self.refreshCounters()
                    case .failure(let err):
                        NSAlert(error: err).beginSheetModal(for: self.window, completionHandler: nil)
                    }
                }
            }
        }
    }

    @objc func onClose() { window.close() }
}

// MARK: - 8. Hardware Printer Settings (1:1 Clone of PrinterSettings4.nib — Live Read/Write Auto Power Off & Sleep Timer)

@MainActor
class HardwareSettingsWindowController: NSObject {
    let window: NSWindow
    let queue: PrinterQueue

    private var currentSettings = EpsonHardwarePowerSettings()
    private var powerOffPopup: NSPopUpButton!
    private var sleepField: NSTextField!
    private var sleepStepper: NSStepper!
    private var statusHintLabel: NSTextField!
    private var applyBtn: NSButton!

    private let powerOffOptions: [(minutes: Int, title: String)] = [
        (65535, "Tắt (Không tự tắt nguồn — Off)"),
        (30,    "30 phút"),
        (60,    "1 giờ"),
        (120,   "2 giờ"),
        (240,   "4 giờ"),
        (480,   "8 giờ"),
        (720,   "12 giờ"),
    ]

    init(queue: PrinterQueue) {
        self.queue = queue
        let W: CGFloat = 500, H: CGFloat = 342
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "Printer Settings — Cài đặt phần cứng máy in"
        super.init()
        buildUI(W: W, H: H)
        loadFromPrinter()
    }

    private func buildUI(W: CGFloat, H: CGFloat) {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        window.contentView = root

        buildUT4DialogHeader(in: root, width: W, height: H,
                             printerName: queue.displayName,
                             iconName: "PrinterSettings.icns",
                             toolTitle: "Cài đặt nguồn điện phần cứng (Printer Settings)")

        // Box 1: Power Off Timer (exact PrinterSettings4.nib layout!)
        let box1 = NSBox(frame: NSRect(x: 17, y: 168, width: W - 34, height: 74))
        box1.boxType = .primary
        box1.title = "Tự động tắt nguồn khi không dùng (Power Off Timer)"
        box1.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        root.addSubview(box1)
        if let c1 = box1.contentView {
            powerOffPopup = NSPopUpButton(frame: NSRect(x: 14, y: 14, width: c1.bounds.width - 28, height: 26), pullsDown: false)
            for opt in powerOffOptions {
                powerOffPopup.addItem(withTitle: opt.title)
                powerOffPopup.lastItem?.tag = opt.minutes
            }
            c1.addSubview(powerOffPopup)
        }

        // Box 2: Sleep Timer with Stepper (exact PrinterSettings4.nib layout: 1..60 min!)
        let box2 = NSBox(frame: NSRect(x: 17, y: 84, width: W - 34, height: 74))
        box2.boxType = .primary
        box2.title = "Hẹn giờ chế độ ngủ (Sleep Timer)"
        box2.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        root.addSubview(box2)
        if let c2 = box2.contentView {
            sleepField = NSTextField(string: "3")
            sleepField.alignment = .right
            sleepField.font = NSFont.monospacedDigitSystemFont(ofSize: 13.0, weight: .regular)
            sleepField.frame = NSRect(x: 16, y: 16, width: 54, height: 22)
            sleepField.target = self
            sleepField.action = #selector(onSleepTextEdited)
            c2.addSubview(sleepField)

            sleepStepper = NSStepper(frame: NSRect(x: 74, y: 14, width: 19, height: 27))
            sleepStepper.minValue = 1
            sleepStepper.maxValue = 60
            sleepStepper.increment = 1
            sleepStepper.integerValue = 3
            sleepStepper.target = self
            sleepStepper.action = #selector(onStepperChanged)
            c2.addSubview(sleepStepper)

            let unitLbl = makeLabel("phút (từ 1 đến 60 phút không hoạt động)", size: 12.5, bold: false)
            unitLbl.frame = NSRect(x: 102, y: 18, width: 340, height: 18)
            c2.addSubview(unitLbl)
        }

        statusHintLabel = makeLabel("Đang đọc thiết lập hiện tại từ máy in...", size: 11.0, bold: false, color: .secondaryLabelColor)
        statusHintLabel.frame = NSRect(x: 20, y: 54, width: W - 40, height: 18)
        root.addSubview(statusHintLabel)

        let cancelBtn = NSButton(title: "Đóng", target: self, action: #selector(onClose))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.frame = NSRect(x: W - 240, y: 14, width: 82, height: 28)
        root.addSubview(cancelBtn)

        applyBtn = NSButton(title: "Áp dụng (Apply)", target: self, action: #selector(onApply))
        applyBtn.bezelStyle = .rounded
        applyBtn.keyEquivalent = "\r"
        applyBtn.isEnabled = false
        applyBtn.frame = NSRect(x: W - 150, y: 14, width: 132, height: 28)
        root.addSubview(applyBtn)
    }

    func loadFromPrinter() {
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let res = EpsonHardwareEngine.shared.queryPowerSettings(for: q)
            DispatchQueue.main.async {
                switch res {
                case .success(let s):
                    self.currentSettings = s
                    self.powerOffPopup.selectItem(withTag: s.autoPowerOffMinutes)
                    if self.powerOffPopup.selectedItem == nil {
                        self.powerOffPopup.selectItem(withTag: 65535)
                    }
                    self.sleepStepper.integerValue = s.sleepTimerMinutes
                    self.sleepField.integerValue = s.sleepTimerMinutes
                    self.applyBtn.isEnabled = true
                    self.statusHintLabel.textColor = .secondaryLabelColor
                    self.statusHintLabel.stringValue = "Đã tải cấu hình phần cứng trực tiếp từ máy in EPSON L18050."
                case .failure(let err):
                    self.applyBtn.isEnabled = false
                    self.statusHintLabel.textColor = .systemRed
                    self.statusHintLabel.stringValue = err.localizedDescription
                }
            }
        }
    }

    @objc func onStepperChanged() {
        sleepField.integerValue = sleepStepper.integerValue
    }

    @objc func onSleepTextEdited() {
        let v = max(1, min(60, sleepField.integerValue))
        sleepField.integerValue = v
        sleepStepper.integerValue = v
    }

    @objc func onApply() {
        onSleepTextEdited()
        var next = currentSettings
        next.autoPowerOffMinutes = powerOffPopup.selectedTag()
        next.sleepTimerMinutes = sleepStepper.integerValue

        let prog = HardwareProgressSheet(title: "Đang lưu cài đặt vào máy in...",
                                         detail: "Đang ghi thiết lập Auto Power Off & Sleep Timer vào bộ nhớ EPSON L18050.")
        prog.present(on: window)
        let q = queue
        DispatchQueue.global(qos: .userInitiated).async {
            let res = EpsonHardwareEngine.shared.writePowerSettings(next, to: q)
            DispatchQueue.main.async {
                prog.dismiss()
                switch res {
                case .success:
                    self.currentSettings = next
                    self.statusHintLabel.textColor = .systemGreen
                    self.statusHintLabel.stringValue = "✓ Đã lưu thành công vào bộ nhớ máy in!"
                case .failure(let err):
                    NSAlert(error: err).beginSheetModal(for: self.window, completionHandler: nil)
                }
            }
        }
    }

    @objc func onClose() { window.close() }
}

// MARK: - 9. App Preferences Window (1:1 Clone of Preference.nib — Cmd+,)

@MainActor
class AppPreferencesWindowController: NSObject {
    let window: NSWindow
    private var autoRefreshCheck: NSButton!
    private var mboxWarnCheck: NSButton!

    init(printerName: String) {
        let W: CGFloat = 449, H: CGFloat = 300
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: W, height: H),
                          styleMask: [.titled, .closable],
                          backing: .buffered, defer: false)
        window.title = "Tùy chọn (Preferences)"
        super.init()

        let root = NSView(frame: NSRect(x: 0, y: 0, width: W, height: H))
        window.contentView = root

        let icon = NSImageView(frame: NSRect(x: 20, y: H - 52, width: 32, height: 32))
        icon.image = bundledImage(named: "Printer_C454.icns", fallbackSymbol: "printer.filled.and.paper")
        icon.imageScaling = .scaleProportionallyUpOrDown
        root.addSubview(icon)

        let titleLbl = makeLabel(printerName, size: 16.0, bold: true)
        titleLbl.frame = NSRect(x: 62, y: H - 46, width: W - 82, height: 22)
        root.addSubview(titleLbl)

        let box1 = NSBox(frame: NSRect(x: 17, y: 124, width: W - 34, height: 112))
        box1.boxType = .primary
        box1.title = "Giám sát trạng thái máy in (Monitoring Preferences)"
        box1.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        root.addSubview(box1)
        if let c1 = box1.contentView {
            autoRefreshCheck = NSButton(checkboxWithTitle: "Tự động đọc trạng thái phần cứng khi mở ứng dụng", target: self, action: #selector(onToggle))
            autoRefreshCheck.frame = NSRect(x: 14, y: 52, width: c1.bounds.width - 28, height: 20)
            autoRefreshCheck.state = UserDefaults.standard.object(forKey: "L18050AutoHardwareQuery") == nil || UserDefaults.standard.bool(forKey: "L18050AutoHardwareQuery") ? .on : .off
            c1.addSubview(autoRefreshCheck)

            mboxWarnCheck = NSButton(checkboxWithTitle: "Cảnh báo khi Hộp mực thải C9345 còn dưới 15%", target: self, action: #selector(onToggle))
            mboxWarnCheck.frame = NSRect(x: 14, y: 22, width: c1.bounds.width - 28, height: 20)
            mboxWarnCheck.state = UserDefaults.standard.object(forKey: "L18050WarnMBoxLow") == nil || UserDefaults.standard.bool(forKey: "L18050WarnMBoxLow") ? .on : .off
            c1.addSubview(mboxWarnCheck)
        }

        let box2 = NSBox(frame: NSRect(x: 17, y: 50, width: W - 34, height: 66))
        box2.boxType = .primary
        box2.title = "Thông tin ứng dụng độc lập"
        box2.titleFont = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        root.addSubview(box2)
        if let c2 = box2.contentView {
            let info = makeLabel("Epson L18050 Utility v4.0 — Độc lập hoàn toàn (thay thế Epson Printer Utility 4)", size: 11.0, bold: false, color: .secondaryLabelColor)
            info.frame = NSRect(x: 14, y: 14, width: c2.bounds.width - 28, height: 18)
            c2.addSubview(info)
        }

        let okBtn = NSButton(title: "Đóng", target: self, action: #selector(onClose))
        okBtn.bezelStyle = .rounded
        okBtn.keyEquivalent = "\r"
        okBtn.frame = NSRect(x: W - 98, y: 12, width: 80, height: 28)
        root.addSubview(okBtn)
    }

    @objc func onToggle() {
        UserDefaults.standard.set(autoRefreshCheck.state == .on, forKey: "L18050AutoHardwareQuery")
        UserDefaults.standard.set(mboxWarnCheck.state == .on, forKey: "L18050WarnMBoxLow")
    }

    @objc func onClose() { window.close() }
}
