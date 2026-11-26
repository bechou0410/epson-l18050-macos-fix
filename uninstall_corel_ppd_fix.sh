#!/bin/bash
set -euo pipefail

TARGET="/Library/Corel/CorelDRAW Graphics Suite 2026/Bundles/Common.bundle/Contents/MacOS/CdrPrn.dylib"
BACKUP="${TARGET}.orig_backup"

echo "================================================================"
echo "  Khôi phục CdrPrn.dylib gốc của CorelDRAW 2026"
echo "================================================================"

if [[ $EUID -ne 0 ]]; then
    echo "[!] Vui lòng chạy với sudo:"
    echo "    sudo \"$0\""
    exit 1
fi

if pgrep -x "CorelDRW" >/dev/null 2>&1; then
    echo "[!] CorelDRAW 2026 đang chạy. Vui lòng thoát hẳn CorelDRAW (Cmd+Q) trước rồi chạy lại script này."
    exit 1
fi

if [[ ! -f "$BACKUP" ]]; then
    echo "[!] Không tìm thấy file sao lưu gốc: $BACKUP"
    exit 1
fi

cp -p "$BACKUP" "$TARGET"
codesign --verify --strict --verbose=2 "$TARGET"
echo "[+] Đã khôi phục CdrPrn.dylib gốc (có chữ ký gốc của Corel Corporation)."
