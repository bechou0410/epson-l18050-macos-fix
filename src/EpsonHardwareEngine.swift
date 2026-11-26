import Foundation
import Cocoa

// MARK: - Live Hardware Status & Settings Models

struct EpsonLiveHardwareStatus {
    var isConnected: Bool = false
    var stCode: UInt8 = 0xFF
    var errorCode: UInt8 = 0xF0
    var warningCodes: [UInt8] = []
    var cleaningTimeSec: Int = 0
    var maintenanceBoxPercent: Int? = nil   // TLV 0x0d (0..100% remaining capacity on C9345)
    var serialNumber: String = ""           // TLV 0x40
    var colorPages: UInt32? = nil           // TLV 0x36 idx 2
    var monoPages: UInt32? = nil            // TLV 0x36 idx 3
    var otherPages: UInt32? = nil           // TLV 0x36 idx 4
    var totalSheets: UInt32? = nil          // TLV 0x36 idx 0 (if valid)
    var totalPages: UInt32? = nil           // TLV 0x36 idx 1 (if valid)
    var rollerCounter1: UInt32? = nil       // TLV 0x5c entry 1 (Rear Feed roller)
    var rollerCounter2: UInt32? = nil       // TLV 0x5c entry 2 (Total roller passes)
    var autoPowerOffMinutes: Int? = nil     // TLV 0x48 bytes 1..2 (65535 = Off)
    var sleepTimerMinutes: Int? = nil       // TLV 0x48 bytes 3..4 (seconds / 60)
    var errorMessage: String = ""
    var statusTitle: String = "Đang kết nối..."
    var statusDetail: String = ""
    var isBusy: Bool = false
    var isCleaning: Bool = false
    var hasError: Bool = false
    var isReady: Bool = false
}

struct EpsonHardwarePowerSettings {
    var autoPowerOffMinutes: Int = 65535 // 65535=Off, 30, 60, 120, 240, 480, 720
    var sleepTimerMinutes: Int = 3       // 1..60 minutes
    var supportsDisconnectedPowerOff: Bool = false
    var powerOffIfDisconnected: Bool = false
}

// MARK: - Standalone Epson Hardware Engine (Direct UtilityCore4.framework Bidirectional I/O)
// Talks directly to Epson L18050 over USB/Wi-Fi without ever launching Epson Printer Utility 4.app
// and without calling _isSupportUT (so *APPrinterUtilityPath can safely point to our standalone app!).

final class EpsonHardwareEngine: @unchecked Sendable {
    static let shared = EpsonHardwareEngine()

    private typealias FnGetPS2 = @convention(c) (
        UnsafeMutablePointer<UInt8>, CFData, CFString,
        UnsafeMutablePointer<UnsafeMutableRawPointer?>, UInt8, UnsafeMutablePointer<UInt8>
    ) -> Int32
    private typealias FnRelPS = @convention(c) (UnsafeMutablePointer<UnsafeMutableRawPointer?>) -> Void
    private typealias FnGetST = @convention(c) (UnsafeMutablePointer<UInt8>) -> UInt8
    private typealias FnGetErr = @convention(c) (UnsafeMutablePointer<UInt8>) -> UInt8
    private typealias FnGetWarn = @convention(c) (UnsafeMutablePointer<UInt8>, UnsafeMutablePointer<UInt8>) -> Int32
    private typealias FnGetCleanTime = @convention(c) (UnsafeMutablePointer<UInt8>) -> Int32
    private typealias FnSearchBin = @convention(c) (
        UInt8, UnsafeMutablePointer<UInt8>, Int32,
        UnsafeMutablePointer<UInt8>, UnsafeMutablePointer<UInt8>
    ) -> Int32
    private typealias FnIOOpen = @convention(c) (
        UnsafeMutablePointer<UnsafeMutableRawPointer?>, CFData, CFString
    ) -> Int32
    private typealias FnIOWrite = @convention(c) (
        UnsafeMutablePointer<UnsafeMutableRawPointer?>, UnsafeRawPointer, UnsafeMutablePointer<Int>
    ) -> Int16
    private typealias FnIOFlush = @convention(c) (UnsafeMutablePointer<UnsafeMutableRawPointer?>) -> Int16
    private typealias FnIOSendCmd = @convention(c) (
        UnsafeMutablePointer<UnsafeMutableRawPointer?>, CFData,
        UnsafeMutableRawPointer?, UnsafeMutablePointer<Int>?
    ) -> Int16
    private typealias FnIOClose = @convention(c) (UnsafeMutablePointer<UnsafeMutableRawPointer?>) -> Void

    private var libHandle: UnsafeMutableRawPointer?
    private var fnGetPS2: FnGetPS2?
    private var fnRelPS: FnRelPS?
    private var fnGetST: FnGetST?
    private var fnGetErr: FnGetErr?
    private var fnGetWarn: FnGetWarn?
    private var fnGetCleanTime: FnGetCleanTime?
    private var fnSearchBin: FnSearchBin?
    private var fnIOOpen: FnIOOpen?
    private var fnIOWrite: FnIOWrite?
    private var fnIOFlush: FnIOFlush?
    private var fnIOSendCmd: FnIOSendCmd?
    private var fnIOClose: FnIOClose?

    private let ioLock = NSLock()
    let isAvailable: Bool

    private init() {
        let path = "/Library/Printers/EPSON/InkjetPrinter2/Utility/UT4/Libraries/UtilityCore4.framework/Versions/A/UtilityCore4"
        if let h = dlopen(path, RTLD_NOW) {
            libHandle = h
            fnGetPS2 = unsafeBitCast(dlsym(h, "UT4_getPrinterStatus2"), to: FnGetPS2?.self)
            fnRelPS = unsafeBitCast(dlsym(h, "UT4_releaseGetPSIO"), to: FnRelPS?.self)
            fnGetST = unsafeBitCast(dlsym(h, "UT4_getStatusValueST"), to: FnGetST?.self)
            fnGetErr = unsafeBitCast(dlsym(h, "UT4_getStatusValueErrorID"), to: FnGetErr?.self)
            fnGetWarn = unsafeBitCast(dlsym(h, "UT4_getStatusValueWarningID"), to: FnGetWarn?.self)
            fnGetCleanTime = unsafeBitCast(dlsym(h, "UT4_getStatusValueCleaningTime"), to: FnGetCleanTime?.self)
            fnSearchBin = unsafeBitCast(dlsym(h, "UT4_searchStatusFromBinary"), to: FnSearchBin?.self)
            fnIOOpen = unsafeBitCast(dlsym(h, "UT4_IO_Open"), to: FnIOOpen?.self)
            fnIOWrite = unsafeBitCast(dlsym(h, "UT4_IO_Write"), to: FnIOWrite?.self)
            fnIOFlush = unsafeBitCast(dlsym(h, "UT4_IO_Flush"), to: FnIOFlush?.self)
            fnIOSendCmd = unsafeBitCast(dlsym(h, "UT4_IO_SendCommand"), to: FnIOSendCmd?.self)
            fnIOClose = unsafeBitCast(dlsym(h, "UT4_IO_Close"), to: FnIOClose?.self)
            isAvailable = (fnGetPS2 != nil && fnIOOpen != nil && fnIOWrite != nil && fnIOClose != nil)
        } else {
            isAvailable = false
        }
    }

    // MARK: - Build Epson DeviceID XML Plist directly from CUPS URI + PPD (Bypasses _isSupportUT!)

    func buildDeviceIDAndXIO(for queue: PrinterQueue) -> (devID: CFData, xioAttr: CFString)? {
        let uri = queue.uri.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !uri.isEmpty else { return nil }

        // Extract model name from PPD *Product: "(EPSON L18050 Series)" -> "L18050 Series"
        var model = "L18050 Series"
        if let ppd = try? String(contentsOfFile: queue.ppdPath, encoding: .utf8) {
            for line in ppd.split(separator: "\n") {
                if line.hasPrefix("*Product:") {
                    if let q1 = line.firstIndex(of: "("), let q2 = line.lastIndex(of: ")") {
                        let inner = String(line[line.index(after: q1)..<q2])
                        if inner.hasPrefix("EPSON ") {
                            model = String(inner.dropFirst(6))
                        } else if !inner.isEmpty {
                            model = inner
                        }
                    }
                    break
                }
            }
        }

        // Extract serial from usb://EPSON/L18050%20Series?serial=XXXXXXXXXX
        var serial = ""
        if let r = uri.range(of: "serial=") {
            let tail = String(uri[r.upperBound...])
            serial = tail.components(separatedBy: "&").first ?? tail
        }

        var dict: [String: String] = [
            "EPNativeDeviceURI": uri,
            "MANUFACTURER:": "EPSON",
            "MODEL:": model,
        ]
        if uri.lowercased().hasPrefix("usb://") {
            let printerURI = serial.isEmpty ? "usb://EPSON:\(model)" : "usb://EPSON:\(model)/\(serial)"
            dict["Printer URI"] = printerURI
            if !serial.isEmpty {
                dict["SERN:"] = serial
            }
        } else {
            dict["Printer URI"] = uri
        }

        guard let xmlData = try? PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0) else {
            return nil
        }

        // Read XIOAttribute from Epson SupportPrinters Info.plist if present (L18050 = "96")
        var xio = "96"
        let supportInfo = "/Library/Printers/EPSON/InkjetPrinter2/SupportPrinters/\(model).data/Contents/Info.plist"
        if let infoDict = NSDictionary(contentsOfFile: supportInfo),
           let attr = infoDict["XIOAttribute"] as? String, !attr.isEmpty {
            xio = attr
        }

        return (xmlData as CFData, xio as CFString)
    }

    // MARK: - Live Hardware Status Query (@BDC ST2)

    func queryLiveStatus(for queue: PrinterQueue) -> EpsonLiveHardwareStatus {
        var st = EpsonLiveHardwareStatus()
        guard isAvailable,
              let fnGetPS2 = fnGetPS2,
              let fnGetST = fnGetST,
              let fnGetErr = fnGetErr,
              let fnGetCleanTime = fnGetCleanTime,
              let fnSearchBin = fnSearchBin,
              let target = buildDeviceIDAndXIO(for: queue) else {
            st.statusTitle = "Không thể nạp thư viện giao tiếp Epson"
            st.statusDetail = "Kiểm tra driver Epson InkjetPrinter2 v13.45."
            return st
        }

        ioLock.lock()
        defer { ioLock.unlock() }

        var buf = [UInt8](repeating: 0, count: 1024)
        var ctx: UnsafeMutableRawPointer? = nil
        var outFlag: UInt8 = 0
        let ret = fnGetPS2(&buf, target.devID, target.xioAttr, &ctx, 1, &outFlag)
        if ctx != nil { fnRelPS?(&ctx) }

        guard ret == 0 else {
            st.isConnected = false
            st.statusTitle = "Ngoại tuyến / Chưa kết nối máy in"
            st.statusDetail = "Kiểm tra nguồn điện máy in và cáp USB / Wi-Fi kết nối với máy Mac."
            return st
        }

        st.isConnected = true
        let stByte = fnGetST(&buf)
        let errByte = fnGetErr(&buf)
        let cleanSec = Int(fnGetCleanTime(&buf))
        st.stCode = stByte
        st.errorCode = errByte
        st.cleaningTimeSec = cleanSec

        // Decode Warning IDs
        var warnBuf = [UInt8](repeating: 0, count: 64)
        if fnGetWarn?(&buf, &warnBuf) != 0 {
            st.warningCodes = warnBuf.filter { $0 != 0 && $0 != 0xFF }
        }

        // Helper to read binary TLV tag from @BDC ST2 response
        func readTLV(_ tag: UInt8) -> [UInt8]? {
            var outLen: UInt8 = 0
            var val = [UInt8](repeating: 0, count: 256)
            let r = fnSearchBin(tag, &buf, Int32(buf.count), &outLen, &val)
            guard r == 0, outLen > 0 else { return nil }
            return Array(val.prefix(Int(outLen)))
        }

        // TLV 0x0d: Maintenance Box C9345 remaining capacity (%)
        if let mbox = readTLV(0x0d), let pct = mbox.first {
            st.maintenanceBoxPercent = min(100, Int(pct))
        }

        // TLV 0x40: Hardware Serial Number
        if let sn = readTLV(0x40), let snStr = String(bytes: sn, encoding: .ascii) {
            st.serialNumber = snStr.trimmingCharacters(in: .controlCharacters.union(.whitespaces))
        }

        // TLV 0x36: Printed Page Counters (array of UInt32 LE; 0xFFFFFFFF = N/A)
        if let p36 = readTLV(0x36) {
            func u32(_ idx: Int) -> UInt32? {
                let off = idx * 4
                guard off + 4 <= p36.count else { return nil }
                let v = UInt32(p36[off]) | (UInt32(p36[off+1]) << 8) | (UInt32(p36[off+2]) << 16) | (UInt32(p36[off+3]) << 24)
                return v == 0xFFFFFFFF ? nil : v
            }
            st.totalSheets = u32(0)
            st.totalPages = u32(1)
            st.colorPages = u32(2)
            st.monoPages = u32(3)
            st.otherPages = u32(4)
        }

        // TLV 0x5c: Paper Feed Roller Counters (ver, count, [id, u32le], ...)
        if let p5c = readTLV(0x5c), p5c.count >= 7 {
            let count = Int(p5c[1])
            var off = 2
            for _ in 0..<count {
                guard off + 5 <= p5c.count else { break }
                let id = p5c[off]
                let v = UInt32(p5c[off+1]) | (UInt32(p5c[off+2]) << 8) | (UInt32(p5c[off+3]) << 16) | (UInt32(p5c[off+4]) << 24)
                if id == 1 { st.rollerCounter1 = v }
                else if id == 2 { st.rollerCounter2 = v }
                off += 5
            }
        }

        // TLV 0x48: Auto Power Off & Sleep Timer cached in status
        if let p48 = readTLV(0x48), p48.count >= 5 {
            let po = Int(p48[1]) | (Int(p48[2]) << 8)
            let slSec = Int(p48[3]) | (Int(p48[4]) << 8)
            st.autoPowerOffMinutes = po
            if slSec > 0 { st.sleepTimerMinutes = max(1, slSec / 60) }
        }

        // Map ST & ErrorCode to crisp Vietnamese + English status messages
        switch stByte {
        case 0x04:
            st.isReady = true
            st.statusTitle = "Sẵn sàng in (Ready)"
            st.statusDetail = "Máy in EPSON L18050 đang sẵn sàng nhận lệnh in."
        case 0x02:
            st.isBusy = true
            st.statusTitle = "Đang in / Đang xử lý (Printing)"
            st.statusDetail = "Máy in đang xử lý hoặc in tài liệu."
        case 0x03:
            st.isBusy = true
            st.statusTitle = "Đang chờ (Waiting)"
            st.statusDetail = "Máy in đang chờ lệnh tiếp theo."
        case 0x07:
            st.isBusy = true
            st.isCleaning = true
            st.statusTitle = "Đang vệ sinh đầu phun (Cleaning)"
            st.statusDetail = cleanSec > 0 ? "Vui lòng chờ khoảng \(cleanSec) giây — không tắt nguồn máy in." : "Đang làm sạch đầu phun, không tắt nguồn máy in."
        case 0x05:
            st.statusTitle = "Đang tạm dừng (Paused)"
            st.statusDetail = "Hàng đợi máy in đang tạm dừng."
        case 0x01:
            st.isBusy = true
            st.statusTitle = "Đang tự kiểm tra (Self-Test)"
            st.statusDetail = "Máy in đang khởi động hoặc tự kiểm tra đầu phun."
        case 0x0A:
            st.statusTitle = "Đang tắt nguồn (Shutting Down)"
            st.statusDetail = "Máy in đang đóng đầu phun và tắt nguồn."
        case 0x00:
            st.hasError = true
            let errDesc = describeEpsonError(errByte)
            st.statusTitle = errDesc.title
            st.statusDetail = errDesc.detail
            st.errorMessage = errDesc.detail
        default:
            st.statusTitle = "Trạng thái máy in (ST=0x\(String(format: "%02X", stByte)))"
            st.statusDetail = "Đã kết nối với máy in EPSON L18050."
        }

        if let mPct = st.maintenanceBoxPercent, mPct <= 15, !st.hasError {
            st.statusDetail += " Lưu ý: Hộp mực thải C9345 chỉ còn \(mPct)%."
        }
        return st
    }

    func describeEpsonError(_ code: UInt8) -> (title: String, detail: String) {
        switch code {
        case 0x01: return ("Lỗi giao tiếp máy in", "Kiểm tra dây cáp USB hoặc khởi động lại máy in.")
        case 0x04: return ("Kẹt giấy (Paper Jam)", "Mở nắp máy in, nhẹ nhàng rút giấy bị kẹt ra và nhấn nút trên máy in.")
        case 0x05: return ("Hết mực (Ink Out)", "Vui lòng kiểm tra và châm thêm mực vào bình chứa.")
        case 0x06: return ("Hết giấy (Paper Out)", "Nạp thêm giấy vào khay sau rồi bấm nút tiếp tục trên máy in.")
        case 0x10: return ("Hộp mực thải C9345 đã đầy", "Cần thay thế hộp bảo trì mực thải Maintenance Box C9345.")
        case 0x1A: return ("Nắp máy in đang mở (Cover Open)", "Hãy đóng kín nắp máy in trước khi tiếp tục.")
        case 0x29: return ("Khay đĩa / Thẻ PVC đang mở", "Đóng hoặc kiểm tra khay đĩa CD/PVC ID Card.")
        case 0x2A: return ("Đầu phun quá nhiệt / Chờ nguội", "Chờ vài phút để đầu phun ổn định lại nhiệt độ.")
        case 0x2D: return ("Thiếu hộp mực thải C9345", "Kiểm tra lại hộp bảo trì mực thải C9345 đã lắp đúng khớp chưa.")
        default:   return ("Lỗi máy in (Mã 0x\(String(format: "%02X", code)))", "Kiểm tra đèn báo trên thân máy in EPSON L18050.")
        }
    }

    // MARK: - Live Hardware D4 Power Settings Query (Auto Power Off & Sleep Timer)

    func queryPowerSettings(for queue: PrinterQueue) -> Result<EpsonHardwarePowerSettings, NSError> {
        guard isAvailable, let fnIOOpen = fnIOOpen, let fnIOSendCmd = fnIOSendCmd, let fnIOClose = fnIOClose,
              let target = buildDeviceIDAndXIO(for: queue) else {
            return .failure(NSError(domain: "L18050", code: 1, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy thư viện giao tiếp UtilityCore4."]))
        }

        ioLock.lock()
        defer { ioLock.unlock() }

        var io: UnsafeMutableRawPointer? = nil
        let ro = fnIOOpen(&io, target.devID, target.xioAttr)
        guard ro == 0, io != nil else {
            return .failure(NSError(domain: "L18050", code: Int(ro), userInfo: [NSLocalizedDescriptionKey: "Không mở được kết nối hai chiều với máy in (mã \(ro)). Hãy kiểm tra máy in đã bật nguồn và kết nối USB."]))
        }
        defer { fnIOClose(&io) }

        var settings = EpsonHardwarePowerSettings()

        func sendD4(_ bytes: [UInt8]) -> String? {
            let cmd = Data(bytes) as CFData
            var rep = [UInt8](repeating: 0, count: 1024)
            var rlen = rep.count
            let rc = fnIOSendCmd(&io, cmd, &rep, &rlen)
            guard rc == 0, rlen > 0 else { return nil }
            return String(bytes: rep.prefix(rlen), encoding: .ascii)
        }

        // 1. GetAutoPowerOffSettingV3: ot 02 00 01 01 -> "@BDC PS\r\not:01FFFF;\x0c"
        if let otStr = sendD4([0x6f, 0x74, 0x02, 0x00, 0x01, 0x01]),
           let r = otStr.range(of: "ot:") {
            let tail = String(otStr[r.upperBound...]).components(separatedBy: ";").first ?? ""
            // Format: 01<loHex><hiHex> (6 hex chars)
            if tail.count >= 6 {
                let hexPart = String(tail.dropFirst(2).prefix(4))
                let lo = UInt16(hexPart.prefix(2), radix: 16) ?? 0xFF
                let hi = UInt16(hexPart.suffix(2), radix: 16) ?? 0xFF
                settings.autoPowerOffMinutes = Int(lo | (hi << 8))
            }
        }

        // 2. GetSleepTimerSetting: ex 05 00 01 00 00 00 34 -> "@BDC PS\r\nex:00000034:B400;\x0c"
        if let exStr = sendD4([0x65, 0x78, 0x05, 0x00, 0x01, 0x00, 0x00, 0x00, 0x34]),
           let r = exStr.range(of: "ex:00000034:") {
            let tail = String(exStr[r.upperBound...]).components(separatedBy: ";").first ?? ""
            if tail.count >= 4 {
                let lo = UInt16(tail.prefix(2), radix: 16) ?? 0xB4
                let hi = UInt16(tail.dropFirst(2).prefix(2), radix: 16) ?? 0x00
                let secs = Int(lo | (hi << 8))
                settings.sleepTimerMinutes = max(1, min(60, secs / 60))
            }
        }

        // 3. GetPowerOffDisconnectedSetting: do 01 00 01 -> "do:01;" or "do:;" (unsupported)
        if let doStr = sendD4([0x64, 0x6f, 0x01, 0x00, 0x01]),
           let r = doStr.range(of: "do:") {
            let tail = String(doStr[r.upperBound...]).components(separatedBy: ";").first ?? ""
            if tail.count >= 2, let v = Int(tail.prefix(2), radix: 16) {
                settings.supportsDisconnectedPowerOff = true
                settings.powerOffIfDisconnected = (v != 0)
            }
        }

        return .success(settings)
    }

    // MARK: - Raw Maintenance Command Execution (Direct UT4_IO_Open + UT4_IO_Write + UT4_IO_Flush)

    func loadCommandData(named name: String) -> Data? {
        // Prefer bundled Commands/ inside our standalone app, fall back to Epson UT2215Core bundle
        if let p = Bundle.main.path(forResource: name, ofType: nil, inDirectory: "Commands"),
           let d = try? Data(contentsOf: URL(fileURLWithPath: p)) {
            return d
        }
        let fallback = "/Library/Printers/EPSON/InkjetPrinter2/Utility/UT4/Bundles/UT2215Core.bundle/Contents/Resources/\(name)"
        return try? Data(contentsOf: URL(fileURLWithPath: fallback))
    }

    func sendRawData(_ data: Data, to queue: PrinterQueue) -> Result<Void, NSError> {
        guard isAvailable, let fnIOOpen = fnIOOpen, let fnIOWrite = fnIOWrite, let fnIOFlush = fnIOFlush, let fnIOClose = fnIOClose,
              let target = buildDeviceIDAndXIO(for: queue) else {
            return .failure(NSError(domain: "L18050", code: 1, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy thư viện giao tiếp UtilityCore4."]))
        }

        ioLock.lock()
        defer { ioLock.unlock() }

        var io: UnsafeMutableRawPointer? = nil
        let ro = fnIOOpen(&io, target.devID, target.xioAttr)
        guard ro == 0, io != nil else {
            return .failure(NSError(domain: "L18050", code: Int(ro), userInfo: [NSLocalizedDescriptionKey: "Không kết nối được với máy in (mã \(ro)). Hãy kiểm tra nguồn điện và cáp USB."]))
        }
        defer { fnIOClose(&io) }

        let chunkSize = 65536
        var offset = 0
        let total = data.count
        while offset < total {
            let count = min(chunkSize, total - offset)
            let slice = data.subdata(in: offset..<(offset + count))
            let writeResult: Int16 = slice.withUnsafeBytes { rawBuf in
                guard let base = rawBuf.baseAddress else { return -1 }
                var len = count
                return fnIOWrite(&io, base, &len)
            }
            if writeResult != 0 {
                return .failure(NSError(domain: "L18050", code: Int(writeResult), userInfo: [NSLocalizedDescriptionKey: "Gửi lệnh đến máy in thất bại (mã \(writeResult))."]))
            }
            offset += count
        }

        _ = fnIOFlush(&io)
        return .success(())
    }

    func sendCommandFile(named name: String, to queue: PrinterQueue) -> Result<Void, NSError> {
        guard let data = loadCommandData(named: name) else {
            return .failure(NSError(domain: "L18050", code: 2, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy gói lệnh bảo trì '\(name)'."]))
        }
        return sendRawData(data, to: queue)
    }

    // Write Auto Power Off & Sleep Timer to L18050 NVRAM
    func writePowerSettings(_ settings: EpsonHardwarePowerSettings, to queue: PrinterQueue) -> Result<Void, NSError> {
        // Exact Epson EJL 1284.4 prefix + SettingHeader + SetAutoPowerOffSettingV3 + SetSleepTimerSetting + SettingTail
        var packet = Data([
            0x00, 0x00, 0x00, 0x1b, 0x01,
            0x40, 0x45, 0x4a, 0x4c, 0x20, 0x31, 0x32, 0x38, 0x34, 0x2e, 0x34, 0x0a,
            0x40, 0x45, 0x4a, 0x4c, 0x20, 0x20, 0x20, 0x20, 0x20, 0x0a,
            0x1b, 0x40, 0x1b, 0x40
        ])
        if let hdr = loadCommandData(named: "SettingHeader") {
            packet.append(hdr)
        } else {
            packet.append(Data([0x1b, 0x28, 0x52, 0x08, 0x00, 0x00, 0x52, 0x45, 0x4d, 0x4f, 0x54, 0x45, 0x31, 0x4c, 0x44, 0x00, 0x00]))
        }

        // SetAutoPowerOffSettingV3: OT 04 00 00 01 <lo> <hi>
        let poVal = UInt16(clamping: settings.autoPowerOffMinutes)
        packet.append(Data([0x4f, 0x54, 0x04, 0x00, 0x00, 0x01, UInt8(poVal & 0xFF), UInt8((poVal >> 8) & 0xFF)]))

        // SetSleepTimerSetting: EX 07 00 00 00 00 00 34 <lo> <hi> (seconds = minutes * 60)
        let sleepSec = UInt16(clamping: max(1, min(60, settings.sleepTimerMinutes)) * 60)
        packet.append(Data([0x45, 0x58, 0x07, 0x00, 0x00, 0x00, 0x00, 0x00, 0x34, UInt8(sleepSec & 0xFF), UInt8((sleepSec >> 8) & 0xFF)]))

        if settings.supportsDisconnectedPowerOff {
            packet.append(Data([0x44, 0x4f, 0x02, 0x00, 0x00, settings.powerOffIfDisconnected ? 0x01 : 0x00]))
        }

        if let tail = loadCommandData(named: "SettingTail") {
            packet.append(tail)
        } else {
            packet.append(Data([0x53, 0x56, 0x00, 0x00, 0x1b, 0x00, 0x00, 0x00]))
        }

        return sendRawData(packet, to: queue)
    }

    // Reset Paper Feed Roller Counter via D4 command
    func resetRollerCounter(for queue: PrinterQueue) -> Result<Void, NSError> {
        guard isAvailable, let fnIOOpen = fnIOOpen, let fnIOSendCmd = fnIOSendCmd, let fnIOClose = fnIOClose,
              let target = buildDeviceIDAndXIO(for: queue) else {
            return .failure(NSError(domain: "L18050", code: 1, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy thư viện giao tiếp UtilityCore4."]))
        }

        ioLock.lock()
        defer { ioLock.unlock() }

        var io: UnsafeMutableRawPointer? = nil
        let ro = fnIOOpen(&io, target.devID, target.xioAttr)
        guard ro == 0, io != nil else {
            return .failure(NSError(domain: "L18050", code: Int(ro), userInfo: [NSLocalizedDescriptionKey: "Không mở được kết nối hai chiều với máy in (mã \(ro))."]))
        }
        defer { fnIOClose(&io) }

        let cmd = (loadCommandData(named: "ResetLDRollerAllCounter") ?? Data([0x72, 0x72, 0x02, 0x00, 0x01, 0x00])) as CFData
        var rep = [UInt8](repeating: 0, count: 256)
        var rlen = rep.count
        let rc = fnIOSendCmd(&io, cmd, &rep, &rlen)
        guard rc == 0 else {
            return .failure(NSError(domain: "L18050", code: Int(rc), userInfo: [NSLocalizedDescriptionKey: "Không thể đặt lại bộ đếm trục kéo giấy (mã \(rc))."]))
        }
        return .success(())
    }

    // Send Print Head Alignment DA adjustment sequence (GapSettingHeader + DA commands + GapSettingFooter)
    func sendAlignmentValues(commands: [(paramHex: String, values: [UInt8])], to queue: PrinterQueue) -> Result<Void, NSError> {
        guard let header = loadCommandData(named: "GapSettingHeader"),
              let footer = loadCommandData(named: "GapSettingFooter") else {
            return .failure(NSError(domain: "L18050", code: 2, userInfo: [NSLocalizedDescriptionKey: "Không tìm thấy file GapSettingHeader / GapSettingFooter."]))
        }
        var packet = Data()
        packet.append(header)
        for entry in commands {
            let clean = entry.paramHex.trimmingCharacters(in: .whitespacesAndNewlines)
            var pBytes: [UInt8] = []
            var idx = clean.startIndex
            while idx < clean.endIndex {
                let next = clean.index(idx, offsetBy: 2, limitedBy: clean.endIndex) ?? clean.endIndex
                if let b = UInt8(clean[idx..<next], radix: 16) { pBytes.append(b) }
                idx = next
            }
            // REMOTE1 'DA' command: 'D', 'A', lenLo, lenHi, 0x00, paramBytes..., valueBytes...
            let bodyLen = UInt16(1 + pBytes.count + entry.values.count)
            packet.append(Data([0x44, 0x41, UInt8(bodyLen & 0xFF), UInt8((bodyLen >> 8) & 0xFF), 0x00]))
            packet.append(Data(pBytes))
            packet.append(Data(entry.values))
        }
        packet.append(footer)
        return sendRawData(packet, to: queue)
    }
}
