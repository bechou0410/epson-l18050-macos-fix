#!/bin/bash
set -euo pipefail

# ==============================================================================
# CorelDRAW 2026 macOS Fix: WPrnMacPrinter::CreateCopy() PPD Reset Bug
#
# Root cause (verified in CdrPrn.dylib arm64):
#   WPrnMacPrinter::CreateCopy() at 0xa0b70..0xa0b8c properly calls
#   copy->m_ppdManager->DeepCopyFrom(this->m_ppdManager), preserving all user
#   PPD selections (MediaType, cupsPrintQuality, InputSlot, PageSize, etc.).
#   However, at 0xa0bbc..0xa0bfc it then erroneously calls
#   copy->m_ppdManager->SetFilename(copy->m_ppdFileName) + UpdateAllMembersFromPPD(false),
#   which re-parses the PPD file from disk and wipes the DeepCopyFrom state back
#   to disk defaults! (Compare with WPrnPPDPrinter::CreateCopy() at 0x32090,
#   which does NOT call SetFilename after DeepCopyFrom.)
#
# Fix:
#   Patch 1 single ARM64 instruction at file offset 0x0a0bbc:
#     Original: 0xf9406695  (ldr x21, [x20, #0xc8])
#     Patched:  0x14000011  (b   0xa0c00)
#   This skips the redundant SetFilename + UpdateAllMembersFromPPD block while
#   preserving DeepCopyFrom(m_ppdManager), DeepCopyFrom(m_customPage), and all
#   copied WPrnMacPrinter member fields (0xa0c00..0xa0c48).
# ==============================================================================

TARGET="/Library/Corel/CorelDRAW Graphics Suite 2026/Bundles/Common.bundle/Contents/MacOS/CdrPrn.dylib"
BACKUP="${TARGET}.orig_backup"

echo "================================================================"
echo "  CorelDRAW 2026 macOS PPD Reset Bug Fix (CdrPrn.dylib)"
echo "  Fixes: Settings dialog resetting to PPD defaults on 2nd open"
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

if [[ ! -f "$TARGET" ]]; then
    echo "[!] Không tìm thấy file: $TARGET"
    exit 1
fi

# Verify exact instruction fingerprint before patching (safe against version mismatch!)
STATE=$(python3 - "$TARGET" <<'PYEOF'
import sys, struct, hashlib
p = sys.argv[1]
data = open(p, "rb").read()
if len(data) < 0xa0c10:
    print("UNSUPPORTED:file_too_small")
    sys.exit(0)
i_bbc = struct.unpack_from("<I", data, 0x0a0bbc)[0]
i_bc0 = struct.unpack_from("<I", data, 0x0a0bc0)[0]
i_be0 = struct.unpack_from("<I", data, 0x0a0be0)[0]
i_bfc = struct.unpack_from("<I", data, 0x0a0bfc)[0]
i_c00 = struct.unpack_from("<I", data, 0x0a0c00)[0]
sha = hashlib.sha256(data).hexdigest()

if i_bbc == 0x14000011 and i_bc0 == 0xb4000215 and i_c00 == 0x39436268:
    print(f"ALREADY_PATCHED:{sha}")
elif i_bbc == 0xf9406695 and i_bc0 == 0xb4000215 and i_be0 == 0xd63f0100 and i_bfc == 0xd63f0100 and i_c00 == 0x39436268:
    print(f"READY:{sha}")
else:
    print(f"UNSUPPORTED:0x{i_bbc:08x},0x{i_bc0:08x},0x{i_c00:08x}")
PYEOF
)

case "$STATE" in
    ALREADY_PATCHED:*)
        echo "[i] CdrPrn.dylib đã được vá lỗi này rồi (${STATE#ALREADY_PATCHED:})."
        codesign --verify --strict "$TARGET" && echo "[+] Chữ ký ad-hoc hợp lệ."
        exit 0
        ;;
    READY:*)
        echo "[1/4] Xác nhận đúng phiên bản CdrPrn.dylib arm64 (SHA-256: ${STATE#READY:})."
        ;;
    *)
        echo "[!] Phiên bản CdrPrn.dylib không khớp chữ ký mã máy dự kiến ($STATE)."
        echo "    Script tự dừng để đảm bảo an toàn, không sửa đổi gì."
        exit 1
        ;;
esac

# Create untouched original backup once
if [[ ! -f "$BACKUP" ]]; then
    echo "[2/4] Sao lưu bản gốc có chữ ký Corel vào:"
    echo "      $BACKUP"
    cp -p "$TARGET" "$BACKUP"
else
    echo "[2/4] Đã có bản sao lưu gốc tại: $BACKUP (giữ nguyên)."
fi

# Patch into a temporary file in the same directory for atomic replace
TMP_FILE="${TARGET}.patching.$$"
trap 'rm -f "$TMP_FILE"' EXIT
cp -p "$TARGET" "$TMP_FILE"

echo "[3/4] Vá 1 lệnh ARM64 tại 0x0a0bbc (ldr x21, [x20, #0xc8] -> b 0xa0c00)..."
python3 - "$TMP_FILE" <<'PYEOF'
import sys, struct
p = sys.argv[1]
with open(p, "r+b") as f:
    f.seek(0x0a0bbc)
    orig = struct.unpack("<I", f.read(4))[0]
    assert orig == 0xf9406695, f"Unexpected opcode: 0x{orig:08x}"
    f.seek(0x0a0bbc)
    f.write(struct.pack("<I", 0x14000011)) # b 0xa0c00
PYEOF

echo "[4/4] Ký lại ad-hoc (Hardened Runtime) và xác minh..."
codesign --force --sign - --identifier "CdrPrn" --options runtime "$TMP_FILE"
codesign --verify --strict "$TMP_FILE"

# Double-check disassembly (avoid grep -q + pipefail SIGPIPE!)
DISASM_LINE=$(otool -arch arm64 -tV "$TMP_FILE" | awk '/^00000000000a0bbc[[:space:]]/{print}')
if ! echo "$DISASM_LINE" | grep -Eq '^00000000000a0bbc[[:space:]]+b[[:space:]]+0xa0c00([[:space:]]|$)'; then
    echo "[!] Kiểm tra disassembly thất bại! ($DISASM_LINE) Hủy bỏ."
    exit 1
fi
echo "[+] Xác nhận disassembly: $DISASM_LINE"

# Preserve original ownership & permissions (macOS BSD stat) and atomically move into place
ORIG_OWNER=$(stat -f '%u:%g' "$TARGET")
ORIG_MODE=$(stat -f '%Lp' "$TARGET")
chown "$ORIG_OWNER" "$TMP_FILE"
chmod "$ORIG_MODE" "$TMP_FILE"
mv -f "$TMP_FILE" "$TARGET"
xattr -cr "$TARGET" 2>/dev/null || true

echo ""
echo "================================================================"
echo "  HOÀN TẤT VÁ LỖI RESET PPD TRONG CORELDRAW 2026!"
echo "  - Mở lại CorelDRAW 2026 -> Cmd+P -> Settings -> chọn Matte + High -> OK."
echo "  - Mở lại Settings lần 2, 3 (hoặc sau khi bấm Apply/Print):"
echo "    hộp thoại sẽ GIỮ NGUYÊN cấu hình bạn đã chọn, không bị reset!"
echo "  - Để khôi phục CdrPrn.dylib gốc bất kỳ lúc nào:"
echo "    sudo \"$(dirname "$0")/uninstall_corel_ppd_fix.sh\""
echo "================================================================"
