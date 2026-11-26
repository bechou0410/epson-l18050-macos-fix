#!/bin/bash
set -euo pipefail

EPSON_BASE="/Library/Printers/EPSON/InkjetPrinter2"
SYS_PPD_DIR="/Library/Printers/PPDs/Contents/Resources"

if [[ $EUID -ne 0 ]]; then
    echo "[!] Vui lòng chạy với sudo: sudo \"$0\""
    exit 1
fi

if [[ ! -f "$EPSON_BASE/.l18050_fix_last_backup" ]]; then
    echo "[!] Không tìm thấy bản sao lưu tự động. Gỡ các file shim..."
    rm -f "$EPSON_BASE/Filter/pdftopdf2_l18050fix" "$EPSON_BASE/Filter/rastertoescpII_l18050fix"
    exit 0
fi

BACKUP_DIR="$(cat "$EPSON_BASE/.l18050_fix_last_backup")"
echo "[i] Khôi phục từ bản sao lưu: $BACKUP_DIR"

[[ -f "$BACKUP_DIR/SYS_PPD/EPSON L18050 Series.gz" ]] && \
    cp -p "$BACKUP_DIR/SYS_PPD/EPSON L18050 Series.gz" "$SYS_PPD_DIR/EPSON L18050 Series.gz"
[[ -f "$BACKUP_DIR/PPD_W/EPSON L18050 Series.gz" ]] && \
    cp -p "$BACKUP_DIR/PPD_W/EPSON L18050 Series.gz" "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/W/EPSON L18050 Series.gz"
[[ -f "$BACKUP_DIR/PPD_A/EPSON L18050 Series.gz" ]] && \
    cp -p "$BACKUP_DIR/PPD_A/EPSON L18050 Series.gz" "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/A/EPSON L18050 Series.gz"
[[ -f "$BACKUP_DIR/Machine_W/PDEData.dat" ]] && \
    cp -p "$BACKUP_DIR/Machine_W/PDEData.dat" "$EPSON_BASE/Machine/EP22C0605W.data/Contents/Resources/PDEData.dat"
[[ -f "$BACKUP_DIR/Machine_A/PDEData.dat" ]] && \
    cp -p "$BACKUP_DIR/Machine_A/PDEData.dat" "$EPSON_BASE/Machine/EP22C0605A.data/Contents/Resources/PDEData.dat"

rm -f "$EPSON_BASE/Filter/pdftopdf2_l18050fix" "$EPSON_BASE/Filter/rastertoescpII_l18050fix"
rm -rf "$EPSON_BASE/Utility/Epson L18050 Utility.app" "/Applications/Epson L18050 Utility.app"
rm -f "$EPSON_BASE/.l18050_fix_last_backup"

if lpstat -p EPSON_L18050_Fixed >/dev/null 2>&1; then
    lpadmin -x EPSON_L18050_Fixed
    echo "[i] Đã xóa hàng đợi EPSON_L18050_Fixed."
fi

for f in "$BACKUP_DIR/CUPS_PPD/"*.ppd; do
    if [[ -f "$f" ]]; then
        q="$(basename "$f" .ppd)"
        lpadmin -p "$q" -P "$f" 2>/dev/null || true
        echo "[i] Đã khôi phục PPD cho hàng đợi $q."
    fi
done

launchctl kickstart -k system/org.cups.cupsd 2>/dev/null || killall -HUP cupsd 2>/dev/null || true
echo "[+] Đã khôi phục hoàn toàn driver Epson gốc."
