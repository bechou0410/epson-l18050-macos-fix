#!/bin/bash
set -euo pipefail

# Installer for Standalone Epson L18050 Utility.app v4.0
# Completely replaces Epson Printer Utility 4 as a standalone native macOS utility:
# - Hooks macOS System Settings -> Printers & Scanners -> Utility -> "Open Printer Utility" directly
# - Talks directly to Epson L18050 hardware via UtilityCore4.framework (no UT4 launch needed!)
# - Includes all 8 original maintenance tools + Windows Printing Preferences, Extended Settings & Presets

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
EPSON_BASE="/Library/Printers/EPSON/InkjetPrinter2"
SYS_PPD_DIR="/Library/Printers/PPDs/Contents/Resources"
SRC_APP="$SCRIPT_DIR/app/Epson L18050 Utility.app"
DST_APP="$EPSON_BASE/Utility/Epson L18050 Utility.app"
APPLICATIONS_LINK="/Applications/Epson L18050 Utility.app"

echo "================================================================"
echo "  Cài đặt Epson L18050 Utility v4.0 (Độc lập thay thế app gốc)"
echo "  - Thay thế trực tiếp nút 'Open Printer Utility' trong System Settings"
echo "  - Tạo lối tắt mở nhanh tại /Applications & Spotlight"
echo "  - Tích hợp 100% Status Monitor, Bảo trì đầu phun, Bộ đếm, Nguồn"
echo "    & Thiết lập mặc định kiểu Windows ngay trong 1 ứng dụng duy nhất"
echo "================================================================"

if [[ $EUID -ne 0 ]]; then
    echo "[!] Vui lòng chạy với sudo:"
    echo "    sudo \"$0\""
    exit 1
fi

if [[ ! -d "$SRC_APP" ]]; then
    echo "[!] Không tìm thấy gói ứng dụng tại: $SRC_APP"
    exit 1
fi

# 1. Install upgraded universal filter shims (with PPD default fallback)
echo "[1/4] Cập nhật universal CUPS filter shims (tự đọc cấu hình mặc định PPD)..."
install -o root -g wheel -m 0755 "$SCRIPT_DIR/bin/pdftopdf2_l18050fix" "$EPSON_BASE/Filter/pdftopdf2_l18050fix"
install -o root -g wheel -m 0755 "$SCRIPT_DIR/bin/rastertoescpII_l18050fix" "$EPSON_BASE/Filter/rastertoescpII_l18050fix"
xattr -cr "$EPSON_BASE/Filter/pdftopdf2_l18050fix" "$EPSON_BASE/Filter/rastertoescpII_l18050fix" 2>/dev/null || true

# 2. Install Epson L18050 Utility.app into Epson Utility folder + /Applications symlink
echo "[2/4] Cài đặt Epson L18050 Utility.app..."
mkdir -p "$EPSON_BASE/Utility"
rm -rf "$DST_APP"
ditto "$SRC_APP" "$DST_APP"
chown -R root:admin "$DST_APP"
chmod -R a+rX "$DST_APP"
chmod 0755 "$DST_APP/Contents/MacOS/Epson L18050 Utility" "$DST_APP/Contents/Resources/apply_defaults.sh"
xattr -cr "$DST_APP" 2>/dev/null || true
codesign --verify --deep --strict "$DST_APP"

rm -rf "$APPLICATIONS_LINK"
ln -s "$DST_APP" "$APPLICATIONS_LINK"

cupstestppd -q "$SCRIPT_DIR/ppd/EPSON L18050 Series Fixed.ppd" || { cupstestppd "$SCRIPT_DIR/ppd/EPSON L18050 Series Fixed.ppd"; exit 1; }
echo "[+] cupstestppd (APPrinterUtilityPath -> Epson L18050 Utility.app): PASS"

# 3. Install updated PPDs (wiring *APPrinterUtilityPath to standalone Epson L18050 Utility.app)
echo "[3/4] Cập nhật PPD & thay thế nút Open Printer Utility sang Epson L18050 Utility độc lập..."
install -o root -g admin -m 0644 "$SCRIPT_DIR/ppd/W/EPSON L18050 Series.gz" "$SYS_PPD_DIR/EPSON L18050 Series.gz"
if [[ -d "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/W" ]]; then
    install -o root -g admin -m 0644 "$SCRIPT_DIR/ppd/W/EPSON L18050 Series.gz" \
        "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/W/EPSON L18050 Series.gz"
fi
if [[ -d "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/A" ]]; then
    install -o root -g admin -m 0644 "$SCRIPT_DIR/ppd/A/EPSON L18050 Series.gz" \
        "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/A/EPSON L18050 Series.gz"
fi

UPDATED_QUEUES=()
for ppd_file in /etc/cups/ppd/*.ppd; do
    [[ -f "$ppd_file" ]] || continue
    qname="$(basename "$ppd_file" .ppd)"
    nick=$(grep -m1 '^\*NickName:' "$ppd_file" || true)
    if echo "$nick" | grep -qi "PrintFab"; then
        echo "[i] Giữ nguyên hàng đợi PrintFab: $qname"
        continue
    fi
    if echo "$nick" | grep -qiE "L18050|ET-18100|ET18100"; then
        lpadmin -p "$qname" -P "$SCRIPT_DIR/ppd/EPSON L18050 Series Fixed.ppd"
        echo "[+] Đã cập nhật hàng đợi '$qname' (thay thế hoàn toàn sang Epson L18050 Utility v4.0 độc lập)."
        UPDATED_QUEUES+=("$qname")
    fi
done

# 4. Restart CUPS
echo "[4/4] Khởi động lại dịch vụ CUPS..."
launchctl kickstart -k system/org.cups.cupsd 2>/dev/null || killall -HUP cupsd 2>/dev/null || true
sleep 1

for q in "${UPDATED_QUEUES[@]:-}"; do
    [[ -n "$q" ]] || continue
    echo ""
    echo "=== Mặc định hiện tại của $q ==="
    lpoptions -p "$q" -l | grep -E "^(PageSize|MediaType|cupsPrintQuality|InputSlot|Resolution)/"
done

echo ""
echo "================================================================"
echo "  HOÀN TẤT CÀI ĐẶT EPSON L18050 UTILITY v4.0 (ĐỘC LẬP)!"
echo "  Cách mở:"
echo "  1. System Settings -> Printers & Scanners -> EPSON L18050 Series 2"
echo "     -> Options & Supplies -> Utility -> Open Printer Utility"
echo "  2. Hoặc mở trực tiếp trong Applications / Spotlight: 'Epson L18050 Utility'"
echo "  Mọi chức năng (Status Monitor, Nozzle Check, Head Cleaning, Power Clean,"
echo "  Alignment, Thông tin bộ đếm, Cài đặt nguồn, Thiết lập mặc định Windows)"
echo "  đều chạy ĐỘC LẬP trực tiếp trong ứng dụng này!"
echo "================================================================"
