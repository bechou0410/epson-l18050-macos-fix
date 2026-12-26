# Epson L18050 macOS Fix (v13.45) & Standalone Utility v4.0

Bộ bản vá driver **Epson L18050 (macOS InkjetPrinter2 v13.45)** giúp đồng bộ chất lượng màu chuẩn như Windows, sửa triệt để lỗi lưu cấu hình in trong **CorelDRAW 2026 macOS**, kèm ứng dụng **Epson L18050 Utility v4.0** độc lập thay thế hoàn toàn `Epson Printer Utility 4`.

> **English summary**: Non-destructive macOS driver fix for **Epson L18050** (driver v13.45) bringing Windows-parity color output (`EPSON Vivid / LUT05`, `PhotoEnhance`, `EPSON Standard`, `App ICC`), full CUPS PPD default persistence for CorelDRAW 2026 macOS, and a standalone universal (`arm64 + x86_64`) native macOS Utility app with Windows-style Printing Preferences, Extended Settings, Quick Presets, and direct USB/Wi-Fi hardware maintenance (Status Monitor, Nozzle Check, Head Cleaning, Power Cleaning, Print Head Alignment, Paper Guide Cleaning, Counters & Power Settings).

<p align="center">
  <img src="docs/main_dark.png" width="380" alt="Epson L18050 Utility Main Window" />
  <img src="docs/status_monitor.png" width="380" alt="EPSON Status Monitor" />
</p>
<p align="center">
  <img src="docs/printing_prefs.png" width="440" alt="Printing Preferences Sheet" />
</p>

---

## Tính năng chính

### 1. Bản vá Driver Epson L18050 v13.45 (`install_fix.sh`)
- **Màu sắc chuẩn Windows**: Khôi phục bảng ánh xạ giấy, độ phân giải và chế độ màu (`EPSON Vivid`, `PhotoEnhance`, `EPSON Standard`, `App ICC / No Color Adjustment`) trong `PDEData.dat` và PPD.
- **Universal CUPS Filter Shims (`arm64 + x86_64`)**: Chạy song song bên cạnh file binary đã ký của Epson (`pdftopdf2`, `rastertoescpII`), tự động nạp mặc định từ PPD và chuyển tiếp chính xác 7 tùy chọn mở rộng kiểu Windows (`Gamma`, `High Speed 2 chiều`, `Mirror Image`, `Quiet Mode`, `Skip Blank Page`, `Thick Paper`, `Remove White Borders`).
- **Tương thích CorelDRAW & ứng dụng đồ họa macOS**: Không bị bỏ qua loại giấy (`Epson Matte`, `Premium Glossy`…), chất lượng (`Draft / Normal / High`) hay khay giấy khi in.
- **An toàn tuyệt đối**: Tự động sao lưu toàn bộ file gốc của Epson trước khi cài, không đụng tới hàng đợi PrintFab (nếu có), và có script gỡ khôi phục hoàn toàn về nguyên bản.

### 2. Ứng dụng độc lập `Epson L18050 Utility` v4.0 (`install_utility.sh`)
- **Thay thế hoàn toàn `Epson Printer Utility 4`**: Gắn trực tiếp vào nút **Open Printer Utility** trong *System Settings → Printers & Scanners* và có lối tắt trong `/Applications` & Spotlight.
- **Giao diện clone 1:1 app gốc macOS** (hỗ trợ cả **Dark Mode** và **Light Mode**, icon nổi không khung, ảnh 3D máy in L18050 thật).
- **Thiết lập mặc định kiểu Windows** (tự áp dụng mỗi khi mở hộp thoại in):
  - **Thiết lập in mặc định (`⌘1`)**: Khổ giấy (`A3`, `A4`, `A3+`, tràn lề…), Loại giấy, Chất lượng, Chế độ màu / Khay, Gamma (`2.2` / `1.8`).
  - **Tùy chọn mở rộng (`⌘2`)**: In 2 chiều tốc độ cao (*High Speed*), In gương (*Mirror Image* cho in chuyển nhiệt), Chế độ yên tĩnh, Giấy dày & phong bì, Bỏ trang trắng, Xóa viền trắng thừa, Đặt làm máy in mặc định macOS.
  - **Preset cấu hình nhanh (`⌘3`)**: 7 preset dựng sẵn + tự lưu/xóa preset cá nhân.
- **8 công cụ phần cứng & bảo trì chạy độc lập trực tiếp qua USB/Wi-Fi**:
  1. **EPSON Status Monitor (`⌘4`)**: Trạng thái sống tự cập nhật 3s/lần, S/N, bảng 6 màu EcoTank `057`, thanh đo dung lượng trống **Hộp bảo trì mực thải `C9345`**.
  2. **Kiểm tra đầu phun (`Nozzle Check`)**: In mẫu 6 màu + màn hình đối chiếu tốt/tắc.
  3. **Vệ sinh đầu phun (`Head Cleaning`)**: Vệ sinh đầu phun kèm thanh tiến trình theo dõi trạng thái phần cứng thực tế.
  4. **Làm sạch mạnh (`Power Cleaning`)**: Gồm 3 hộp kiểm an toàn bắt buộc trước khi xả mực `Power Ink Flushing`.
  5. **Căn chỉnh đầu phun (`Print Head Alignment`)**: Quy trình chuẩn 3 bước `Gap 1` (`#1–#2`), `Gap 2` (`#1–#9`), `Gap 5` (`#1`) và ghi hiệu chuẩn thẳng vào NVRAM máy in.
  6. **Vệ sinh đường giấy (`Paper Guide Cleaning`)**: Chạy giấy làm sạch trục kéo giấy.
  7. **Thông tin máy in & Bộ đếm (`Printer & Option Info`)**: Đọc tổng số trang đã in, bộ đếm trục kéo giấy, hộp mực thải `C9345` + nút **Reset bộ đếm trục giấy**.
  8. **Cài đặt phần cứng (`Printer Settings`)**: Đọc & ghi trực tiếp hẹn giờ **Tự tắt nguồn (`Auto Power Off`)** và **Chế độ ngủ (`Sleep Timer 1–60 phút`)** xuống máy in.

### 3. Bản vá sửa lỗi Reset hộp thoại PPD trên CorelDRAW 2026 macOS (`install_corel_ppd_fix.sh`)
- Vá chính xác 1 lệnh ARM64 tại `0x0a0bbc` trong `CdrPrn.dylib` (`WPrnMacPrinter::CreateCopy()`) để hộp thoại *Settings* trong CorelDRAW 2026 không bị reset về mặc định PPD khi mở lần thứ 2.
- Tự động kiểm tra vân tay mã máy (chỉ chạy đúng phiên bản tương thích) và sao lưu `CdrPrn.dylib.orig_backup` để khôi phục bất kỳ lúc nào.

---

## Yêu cầu trước khi cài đặt
1. macOS 12 trở lên (hỗ trợ cả **Apple Silicon `arm64`** và **Intel `x86_64`**).
2. Đã cài đặt **driver Epson L18050 chính hãng bản `13.45`** từ trang chủ Epson (`ET18100_ET14100_L18050_L11050_L8100_L8050_1345AW_41.dmg`) và đã thêm máy in **EPSON L18050 Series** trong *System Settings → Printers & Scanners*.

---

## Sửa lỗi “Looking for printer” trên máy Mac gửi lệnh

[Tải ZIP cho máy gửi](https://github.com/bechou0410/epson-l18050-macos-fix/releases/download/v13.45-4.0-sender.1/epson-l18050-macos-13.45-network-sender.1.zip) và xem [hướng dẫn kiểm tra, cài và khôi phục](network-sender/doc-truoc.txt). Máy gửi cần có hàng đợi Epson L18050 13.45 được chia sẻ qua IPPS. Mở `cai-may-gui.command` trên máy gửi rồi xác nhận đúng đích. Công cụ sao lưu cấu hình, giữ các tùy chọn in và chuyển PDF sang máy Mac cắm USB để xử lý. Bỏ qua các bước cài USB bên dưới nếu bạn chỉ sửa máy gửi.

## Cài lần đầu trên Mac mini cắm USB

Tải [gói USB cho Mac mini](https://github.com/bechou0410/epson-l18050-macos-fix/releases/tag/v13.45-4.0-usb.1), giải nén và mở `cai-mac-mini.command` trên máy cắm USB. Đọc [hướng dẫn cài và khôi phục](doc-truoc.txt) trước khi chạy. Gói dùng driver Epson 13.45 đã có trên máy và kiểm tra hàng đợi `EPSON_L18050_Series` trước khi gọi `install_fix.sh`. Nếu đã cài bằng gói USB, bỏ qua các bước cài bên dưới.

## Hướng dẫn cài đặt nhanh

### Bước 1: Tải gói cài đặt
- Tải file **`Epson_L18050_macOS_Fix_v13.45_v4.0.zip`** tại mục [**Releases**](https://github.com/bechou0410/epson-l18050-macos-fix/releases) và giải nén, **hoặc** clone repo:
  ```bash
  git clone https://github.com/bechou0410/epson-l18050-macos-fix.git
  cd epson-l18050-macos-fix
  ```

### Bước 2: Cài đặt bản vá Driver + Utility độc lập
Mở **Terminal** trong thư mục vừa giải nén và chạy:

```bash
# 1. Cài toàn bộ bản vá màu + PPD + filter shims + Epson L18050 Utility v4.0
sudo ./install_fix.sh

# 2. (Tuỳ chọn) Nếu chỉ cần cập nhật riêng ứng dụng Epson L18050 Utility v4.0
sudo ./install_utility.sh

# 3. (Tuỳ chọn — dành cho người dùng CorelDRAW 2026 macOS) Vá lỗi reset hộp thoại PPD
# Nhớ thoát hẳn CorelDRAW (Cmd+Q) trước khi chạy:
sudo ./install_corel_ppd_fix.sh
```

> Nếu macOS báo gatekeeper khi giải nén từ trình duyệt, chạy thêm 1 lệnh gỡ quarantine:
> `xattr -dr com.apple.quarantine .`

### Bước 3: Thiết lập màu gợi ý trong CorelDRAW 2026 (Tab Color)
- **Khi in bằng chế độ màu của driver (`EPSON Vivid` / `PhotoEnhance`)**:
  - `Color conversions`: `CorelDRAW`
  - `Output colors`: `RGB`
  - `Color profile`: `(Document) sRGB IEC61966-2.1`
  - `Preserve pure black`: **Bỏ tích**
- **Khi in bằng ICC riêng (mực chuyển nhiệt / ICC hãng Epson)**:
  - Trong **Epson L18050 Utility → Thiết lập in mặc định**, chọn **Chế độ màu = `Rear Feed — App ICC (Dùng ICC riêng)`**.
  - Trong CorelDRAW tab *Color*, chọn `Output colors = RGB` và chọn đúng file ICC tương ứng.

---

## Tự biên dịch từ mã nguồn (`build.sh`)
Nếu bạn muốn tự biên dịch lại toàn bộ binary universal (`arm64 + x86_64`) từ thư mục `src/` (cần Xcode Command Line Tools):

```bash
./build.sh
```

---

## Gỡ cài đặt & Khôi phục driver gốc
```bash
# Khôi phục toàn bộ driver Epson v13.45 nguyên bản & gỡ Epson L18050 Utility
sudo ./uninstall_restore.sh

# (Nếu đã chạy bản vá CorelDRAW) Khôi phục CdrPrn.dylib gốc có chữ ký Corel
sudo ./uninstall_corel_ppd_fix.sh
```

---

## Cấu trúc thư mục
```text
├── src/
│   ├── l18050_filter_shim.c         # Universal CUPS filter shim (PPD defaults + extended EPIJ_*)
│   ├── EpsonHardwareEngine.swift    # Giao tiếp trực tiếp USB/Wi-Fi @BDC ST2 & D4
│   ├── EpsonUtilityDialogs.swift    # 8 cửa sổ phần cứng & bảo trì clone 1:1 macOS UT4
│   ├── EpsonL18050Utility.swift     # Cửa sổ chính + 3 Sheet thiết lập kiểu Windows
│   └── apply_defaults.sh            # Script lưu mặc định PPD an toàn
├── ppd/                             # PPD v13.45 đã vá màu + mặc định A3 Matte Normal Vivid
├── pdedata/                         # PDEData.dat đã chỉnh sửa cho EP22C0605W & EP22C0605A
├── bin/                             # Universal filter shims (arm64 + x86_64)
├── app/                             # Gói ứng dụng Epson L18050 Utility.app v4.0
├── build.sh                         # Script biên dịch lại toàn bộ từ mã nguồn
├── install_fix.sh                   # Cài đặt trọn bộ bản vá driver + Utility
├── install_utility.sh               # Cài đặt / cập nhật Epson L18050 Utility
├── set_default_settings.sh          # Đặt nhanh mặc định máy in qua dòng lệnh
├── install_corel_ppd_fix.sh         # Vá lỗi reset PPD trong CorelDRAW 2026 (arm64)
├── uninstall_corel_ppd_fix.sh       # Khôi phục CdrPrn.dylib gốc
└── uninstall_restore.sh             # Gỡ bản vá & khôi phục driver Epson gốc
```

---

## Miễn trừ trách nhiệm
Dự án này là bản vá cộng đồng độc lập dành cho máy in **Epson L18050** trên macOS, không trực thuộc Seiko Epson Corporation hay Corel/Alludo. Mọi nhãn hiệu thuộc quyền sở hữu của chủ sở hữu tương ứng. Sử dụng bản vá ở mức tự chịu trách nhiệm; mọi script cài đặt đều tự động sao lưu file gốc để có thể khôi phục bất kỳ lúc nào.
