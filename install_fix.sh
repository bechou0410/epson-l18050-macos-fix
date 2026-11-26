#!/bin/bash
set -euo pipefail

# Installer for Epson L18050 macOS Driver v13.45 Fix (Color Quality + CorelDRAW Print Settings)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
EPSON_BASE="/Library/Printers/EPSON/InkjetPrinter2"
SYS_PPD_DIR="/Library/Printers/PPDs/Contents/Resources"
BACKUP_DIR="/Library/Printers/EPSON/InkjetPrinter2/_L18050_Fix_Backup_$(date +%Y%m%d_%H%M%S)"
QUEUE_NAME="${1:-EPSON_L18050_Series}"

echo "================================================================"
echo "  Epson L18050 macOS Driver Fix v13.45 Installer"
echo "  Fixes: (1) Color Quality parity with Windows"
echo "         (2) CorelDRAW Paper Type / Quality / Source persistence"
echo "================================================================"

if [[ $EUID -ne 0 ]]; then
    echo "[!] Vui lòng chạy với sudo:"
    echo "    sudo \"$0\" [tên_hàng_đợi_CUPS]"
    exit 1
fi

# 1. Verify Epson official driver is installed
if [[ ! -x "$EPSON_BASE/Filter/rastertoescpII.app/Contents/MacOS/rastertoescpII" ]] || \
   [[ ! -x "$EPSON_BASE/Filter/pdftopdf2.app/Contents/MacOS/pdftopdf2" ]]; then
    echo "[!] Chưa phát hiện driver Epson chính hãng tại $EPSON_BASE."
    echo "    Hãy cài đặt file ET18100_ET14100_L18050_L11050_L8100_L8050_1345AW_41.dmg trước rồi chạy lại script này."
    exit 1
fi

INSTALLED_VER=$(defaults read "$EPSON_BASE/Filter/rastertoescpII.app/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null || echo "unknown")
echo "[i] Phát hiện Epson InkjetPrinter2 phiên bản: $INSTALLED_VER"
if [[ "$INSTALLED_VER" != "13.45" ]]; then
    echo "[!] Khuyến nghị cài đặt bản v13.45 từ file .dmg trước để đồng bộ đầy đủ module (hiện đang là $INSTALLED_VER)."
    echo "    Tiếp tục áp dụng bản vá..."
fi

# 2. Backup original files
echo "[1/5] Sao lưu file gốc vào $BACKUP_DIR ..."
mkdir -p "$BACKUP_DIR/PPD_W" "$BACKUP_DIR/PPD_A" "$BACKUP_DIR/SYS_PPD" "$BACKUP_DIR/Machine_W" "$BACKUP_DIR/Machine_A" "$BACKUP_DIR/CUPS_PPD"

[[ -f "$SYS_PPD_DIR/EPSON L18050 Series.gz" ]] && cp -p "$SYS_PPD_DIR/EPSON L18050 Series.gz" "$BACKUP_DIR/SYS_PPD/"
[[ -f "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/W/EPSON L18050 Series.gz" ]] && \
    cp -p "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/W/EPSON L18050 Series.gz" "$BACKUP_DIR/PPD_W/"
[[ -f "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/A/EPSON L18050 Series.gz" ]] && \
    cp -p "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/A/EPSON L18050 Series.gz" "$BACKUP_DIR/PPD_A/"
[[ -f "$EPSON_BASE/Machine/EP22C0605W.data/Contents/Resources/PDEData.dat" ]] && \
    cp -p "$EPSON_BASE/Machine/EP22C0605W.data/Contents/Resources/PDEData.dat" "$BACKUP_DIR/Machine_W/"
[[ -f "$EPSON_BASE/Machine/EP22C0605A.data/Contents/Resources/PDEData.dat" ]] && \
    cp -p "$EPSON_BASE/Machine/EP22C0605A.data/Contents/Resources/PDEData.dat" "$BACKUP_DIR/Machine_A/"
[[ -f "/etc/cups/ppd/${QUEUE_NAME}.ppd" ]] && cp -p "/etc/cups/ppd/${QUEUE_NAME}.ppd" "$BACKUP_DIR/CUPS_PPD/"
echo "$BACKUP_DIR" > "$EPSON_BASE/.l18050_fix_last_backup"

# 3. Install universal CUPS filter shims (non-destructive, alongside Epson signed binaries)
echo "[2/5] Cài đặt universal CUPS filter shims (arm64 + x86_64) & Epson L18050 Utility.app ..."
install -o root -g wheel -m 0755 "$SCRIPT_DIR/bin/pdftopdf2_l18050fix" "$EPSON_BASE/Filter/pdftopdf2_l18050fix"
install -o root -g wheel -m 0755 "$SCRIPT_DIR/bin/rastertoescpII_l18050fix" "$EPSON_BASE/Filter/rastertoescpII_l18050fix"
xattr -cr "$EPSON_BASE/Filter/pdftopdf2_l18050fix" "$EPSON_BASE/Filter/rastertoescpII_l18050fix" 2>/dev/null || true
if [[ -d "$SCRIPT_DIR/app/Epson L18050 Utility.app" ]]; then
    mkdir -p "$EPSON_BASE/Utility"
    rm -rf "$EPSON_BASE/Utility/Epson L18050 Utility.app"
    ditto "$SCRIPT_DIR/app/Epson L18050 Utility.app" "$EPSON_BASE/Utility/Epson L18050 Utility.app"
    chown -R root:admin "$EPSON_BASE/Utility/Epson L18050 Utility.app"
    chmod -R a+rX "$EPSON_BASE/Utility/Epson L18050 Utility.app"
    chmod 0755 "$EPSON_BASE/Utility/Epson L18050 Utility.app/Contents/MacOS/Epson L18050 Utility" \
               "$EPSON_BASE/Utility/Epson L18050 Utility.app/Contents/Resources/apply_defaults.sh"
    xattr -cr "$EPSON_BASE/Utility/Epson L18050 Utility.app" 2>/dev/null || true
    rm -rf "/Applications/Epson L18050 Utility.app"
    ln -s "$EPSON_BASE/Utility/Epson L18050 Utility.app" "/Applications/Epson L18050 Utility.app"
fi

# 4. Install patched PPDs and PDEData.dat
echo "[3/5] Cài đặt PPD và PDEData.dat đã vá lỗi màu & CorelDRAW ..."
install -o root -g admin -m 0644 "$SCRIPT_DIR/ppd/W/EPSON L18050 Series.gz" "$SYS_PPD_DIR/EPSON L18050 Series.gz"
if [[ -d "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/W" ]]; then
    install -o root -g admin -m 0644 "$SCRIPT_DIR/ppd/W/EPSON L18050 Series.gz" \
        "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/W/EPSON L18050 Series.gz"
fi
if [[ -d "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/A" ]]; then
    install -o root -g admin -m 0644 "$SCRIPT_DIR/ppd/A/EPSON L18050 Series.gz" \
        "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/A/EPSON L18050 Series.gz"
fi
if [[ -d "$EPSON_BASE/Machine/EP22C0605W.data/Contents/Resources" ]]; then
    install -o root -g admin -m 0644 "$SCRIPT_DIR/pdedata/EP22C0605W/PDEData.dat" \
        "$EPSON_BASE/Machine/EP22C0605W.data/Contents/Resources/PDEData.dat"
fi
if [[ -d "$EPSON_BASE/Machine/EP22C0605A.data/Contents/Resources" ]]; then
    install -o root -g admin -m 0644 "$SCRIPT_DIR/pdedata/EP22C0605A/PDEData.dat" \
        "$EPSON_BASE/Machine/EP22C0605A.data/Contents/Resources/PDEData.dat"
fi

# 5. Update ALL existing official Epson L18050 CUPS queues (without touching PrintFab!)
echo "[4/5] Kiểm tra và cập nhật các hàng đợi máy in CUPS..."
UPDATED_ANY=0
for ppd_file in /etc/cups/ppd/*.ppd; do
    [[ -f "$ppd_file" ]] || continue
    qname="$(basename "$ppd_file" .ppd)"
    nick=$(grep -m1 '^\*NickName:' "$ppd_file" || true)
    if echo "$nick" | grep -qi "PrintFab"; then
        echo "[i] Giữ nguyên hàng đợi PrintFab: $qname ($nick)"
        continue
    fi
    if echo "$nick" | grep -qiE "L18050|ET-18100|ET18100"; then
        cp -p "$ppd_file" "$BACKUP_DIR/CUPS_PPD/" 2>/dev/null || true
        lpadmin -p "$qname" -P "$SCRIPT_DIR/ppd/EPSON L18050 Series Fixed.ppd"
        echo "[+] Đã cập nhật PPD V2 đã vá cho hàng đợi '$qname'."
        UPDATED_ANY=1
    fi
done

if [[ "$UPDATED_ANY" -eq 0 ]]; then
    DEV_URI=$(lpstat -v "$QUEUE_NAME" 2>/dev/null | sed -n 's/^device for [^:]*: //p' || true)
    if [[ -n "$DEV_URI" ]]; then
        lpadmin -p "EPSON_L18050_Fixed" -E -v "$DEV_URI" -P "$SCRIPT_DIR/ppd/EPSON L18050 Series Fixed.ppd" \
            -D "EPSON L18050 Series (Fixed Color + CorelDRAW)"
        echo "[+] Đã tạo hàng đợi mới: EPSON_L18050_Fixed -> $DEV_URI"
    else
        echo "[i] Chưa tìm thấy hàng đợi L18050 chính hãng. Hãy thêm máy in trong System Settings -> Printers & Scanners và chọn 'EPSON L18050 Series'."
    fi
fi

echo "[5/5] Khởi động lại dịch vụ CUPS..."
launchctl kickstart -k system/org.cups.cupsd 2>/dev/null || killall -HUP cupsd 2>/dev/null || true

echo ""
echo "================================================================"
echo "  HOÀN TẤT CÀI ĐẶT BẢN VÁ!"
echo "  - Trong CorelDRAW: mở Print -> Preferences/Properties ->"
echo "    chọn MediaType (Epson Matte, Premium Glossy...), Print Quality"
echo "    (Draft / Normal / High), Paper Source (Standard / Borderless)."
echo "  - Để gỡ cài đặt và khôi phục bản gốc: sudo \"$SCRIPT_DIR/uninstall_restore.sh\""
echo "================================================================"
