#!/bin/bash
set -euo pipefail

# Configure default paper size & print settings for Epson L18050 macOS CUPS queue
# Default preset (no args): A3 + Epson Matte (12) + Normal (305) + Rear Feed EPSON Vivid (Standard)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
EPSON_BASE="/Library/Printers/EPSON/InkjetPrinter2"
SYS_PPD_DIR="/Library/Printers/PPDs/Contents/Resources"

QUEUE_NAME=""
PAPER="A3"
MEDIA="12"
QUALITY="Normal"
SLOT="Standard"
SET_SYSTEM_DEFAULT=0

usage() {
    cat <<'EOF'
Cách dùng:
  sudo "./set_default_settings.sh" [tùy chọn]

Mặc định (không truyền tham số):
  Khổ giấy : A3 (297 x 420 mm)
  Loại giấy: 12 (Epson Matte)
  Chất lượng: Normal (720x720dpi / EPIJ_Qual=305)
  Chế độ màu: Standard (Rear Feed - EPSON Vivid)

Tùy chọn:
  --queue <tên_queue>     Tên hàng đợi CUPS (mặc định: tự tìm hàng đợi L18050 chính hãng, bỏ qua PrintFab)
  --paper <PageSize>      A3, A4, EP13x19 (A3+), A3.NMgn, A4.NMgn, Letter, ...
  --media <MediaType>     0 (Plain), 12 (Matte), 13 (Premium Glossy), 15 (Semigloss),
                          92 (Ultra Glossy), 145 (Photo Glossy), 2 (Photo Quality Ink Jet)
  --quality <Quality>     Draft | Normal | High
  --slot <InputSlot>      Standard (Vivid) | Standard_PE (PhotoEnhance) | Standard_Std |
                          Standard_ICC (App ICC) | Borderless | Borderless_PE | Borderless_ICC
  --set-default-printer   Đặt luôn máy in L18050 này làm máy in mặc định của macOS
  -h, --help              Hiển thị hướng dẫn
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --queue) QUEUE_NAME="$2"; shift 2 ;;
        --paper) PAPER="$2"; shift 2 ;;
        --media) MEDIA="$2"; shift 2 ;;
        --quality) QUALITY="$2"; shift 2 ;;
        --slot) SLOT="$2"; shift 2 ;;
        --set-default-printer) SET_SYSTEM_DEFAULT=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "[!] Tham số không hợp lệ: $1"; usage; exit 1 ;;
    esac
done

if [[ $EUID -ne 0 ]]; then
    echo "[!] Vui lòng chạy với sudo:"
    echo "    sudo \"$0\""
    exit 1
fi

# Auto-detect official Epson L18050 queue (never touch PrintFab!)
if [[ -z "$QUEUE_NAME" ]]; then
    for ppd_file in /etc/cups/ppd/*.ppd; do
        [[ -f "$ppd_file" ]] || continue
        nick=$(grep -m1 '^\*NickName:' "$ppd_file" || true)
        if echo "$nick" | grep -qi "PrintFab"; then
            continue
        fi
        if echo "$nick" | grep -qiE "L18050|ET-18100|ET18100"; then
            QUEUE_NAME="$(basename "$ppd_file" .ppd)"
            break
        fi
    done
fi

if [[ -z "$QUEUE_NAME" ]] || [[ ! -f "/etc/cups/ppd/${QUEUE_NAME}.ppd" ]]; then
    echo "[!] Không tìm thấy hàng đợi CUPS chính hãng của Epson L18050."
    echo "    Hãy chỉ định rõ bằng: sudo \"$0\" --queue EPSON_L18050_Series_2"
    exit 1
fi

echo "================================================================"
echo "  Epson L18050 — Đặt Cấu Hình Mặc Định Máy In"
echo "================================================================"
echo "  Hàng đợi CUPS : $QUEUE_NAME"
echo "  Khổ giấy      : $PAPER"
echo "  Loại giấy     : MediaType=$MEDIA"
echo "  Chất lượng    : $QUALITY"
echo "  Chế độ màu    : InputSlot=$SLOT"
echo "================================================================"

# 1. Install upgraded universal shims (with PPD-default fallback support) & Utility app if present
echo "[1/4] Cập nhật universal CUPS filter shims (hỗ trợ tự đọc mặc định PPD)..."
install -o root -g wheel -m 0755 "$SCRIPT_DIR/bin/pdftopdf2_l18050fix" "$EPSON_BASE/Filter/pdftopdf2_l18050fix"
install -o root -g wheel -m 0755 "$SCRIPT_DIR/bin/rastertoescpII_l18050fix" "$EPSON_BASE/Filter/rastertoescpII_l18050fix"
xattr -cr "$EPSON_BASE/Filter/pdftopdf2_l18050fix" "$EPSON_BASE/Filter/rastertoescpII_l18050fix" 2>/dev/null || true
if [[ -d "$SCRIPT_DIR/app/Epson L18050 Utility.app" ]] && [[ ! -d "$EPSON_BASE/Utility/Epson L18050 Utility.app" ]]; then
    mkdir -p "$EPSON_BASE/Utility"
    ditto "$SCRIPT_DIR/app/Epson L18050 Utility.app" "$EPSON_BASE/Utility/Epson L18050 Utility.app"
    chown -R root:admin "$EPSON_BASE/Utility/Epson L18050 Utility.app"
    chmod -R a+rX "$EPSON_BASE/Utility/Epson L18050 Utility.app"
    chmod 0755 "$EPSON_BASE/Utility/Epson L18050 Utility.app/Contents/MacOS/Epson L18050 Utility" \
               "$EPSON_BASE/Utility/Epson L18050 Utility.app/Contents/Resources/apply_defaults.sh"
    xattr -cr "$EPSON_BASE/Utility/Epson L18050 Utility.app" 2>/dev/null || true
    rm -rf "/Applications/Epson L18050 Utility.app"
    ln -s "$EPSON_BASE/Utility/Epson L18050 Utility.app" "/Applications/Epson L18050 Utility.app"
fi

# 2. Generate tailored PPD from Fixed template with exact matching defaults
echo "[2/4] Tạo và kiểm tra PPD với cấu hình mặc định mới..."
TMP_PPD="$(mktemp /tmp/l18050_default_ppd.XXXXXX.ppd)"
TMP_W_GZ="$(mktemp /tmp/l18050_default_W.XXXXXX.gz)"
TMP_A_GZ="$(mktemp /tmp/l18050_default_A.XXXXXX.gz)"
trap 'rm -f "$TMP_PPD" "$TMP_W_GZ" "$TMP_A_GZ"' EXIT

python3 - "$SCRIPT_DIR" "$TMP_PPD" "$TMP_W_GZ" "$TMP_A_GZ" "$PAPER" "$MEDIA" "$QUALITY" "$SLOT" <<'PY'
import gzip, os, re, sys

script_dir, out_ppd, out_w_gz, out_a_gz, paper, media_str, quality, slot = sys.argv[1:9]

# Map PageSize -> EPIJ_Size
epij_size_map = {
    "A3": "0", "A3.NMgn": "0",
    "A4": "1", "A4.NMgn": "1", "A4.ManuCDR": "1",
    "B4": "2", "B5": "3", "Letter": "4", "Letter.NMgn": "4",
    "Legal": "5", "Legal.NMgn": "5", "A6": "6",
    "EP13x19": "10", "EP13x19.NMgn": "10",
    "A5": "23", "Env10": "25", "EnvC6": "26", "EnvDL": "27",
    "EPIndexCard5x8": "28", "EP8x10in": "29", "EP8x10in.NMgn": "29",
    "EPPhotoPaperLRoll": "70", "EPPhotoPaperLRoll.NMgn": "70",
    "EPKG": "74", "EPKG.NMgn": "74",
    "EPPhotoPaper2L": "76", "EPPhotoPaper2L.NMgn": "76",
    "EPHiVision102x180": "97", "EPHiVision102x180.NMgn": "97",
    "EnvC4": "112", "B6": "113",
    "EPPostcard100x148": "115", "EPPostcard100x148.NMgn": "115",
    "EPPhotoCraft": "120", "EP16K195x270mm": "130", "EP8K270x390mm": "131",
    "EP216x330mm": "138", "EPIndianLegal": "151",
}

# MediaSpec table (matches l18050_filter_shim.c)
# id: (profile_spec, is_photo_or_matte, q_draft, res_d, q_normal, res_n, q_high, res_h)
media_table = {
    "0":   ("1", False, "302", "180x180dpi", "303", "360x360dpi", "304", "720x720dpi"),
    "142": ("1", False, "302", "180x180dpi", "303", "360x360dpi", "304", "720x720dpi"),
    "93":  ("1", False, "303", "360x360dpi", "303", "360x360dpi", "304", "720x720dpi"),
    "2":   ("6", True,  "305", "720x720dpi", "305", "720x720dpi", "306", "720x720dpi"),
    "12":  ("7", True,  "305", "720x720dpi", "305", "720x720dpi", "306", "720x720dpi"),
    "92":  ("2", True,  "305", "720x720dpi", "305", "720x720dpi", "306", "720x720dpi"),
    "13":  ("3", True,  "305", "720x720dpi", "305", "720x720dpi", "306", "720x720dpi"),
    "15":  ("4", True,  "305", "720x720dpi", "305", "720x720dpi", "306", "720x720dpi"),
    "145": ("5", True,  "305", "720x720dpi", "305", "720x720dpi", "306", "720x720dpi"),
    "75":  ("1", True,  "305", "720x720dpi", "305", "720x720dpi", "305", "720x720dpi"),
    "26":  ("1", True,  "306", "720x720dpi", "306", "720x720dpi", "306", "720x720dpi"),
    "198": ("1", True,  "302", "720x720dpi", "306", "720x720dpi", "306", "720x720dpi"),
    "199": ("1", True,  "302", "720x720dpi", "306", "720x720dpi", "306", "720x720dpi"),
}

if media_str not in media_table:
    raise SystemExit(f"[!] MediaType không hỗ trợ: {media_str}")
if quality not in ("Draft", "Normal", "High"):
    raise SystemExit(f"[!] Quality phải là Draft, Normal hoặc High (nhận: {quality})")

prof_spec, is_photo, q_d, r_d, q_n, r_n, q_h, r_h = media_table[media_str]
if quality == "Draft":
    epij_qual, res = q_d, r_d
elif quality == "High":
    epij_qual, res = q_h, r_h
else:
    epij_qual, res = q_n, r_n

psrc = "2"
bdls = "0"
slot_low = slot.lower()
if "borderless" in slot_low or ".nmgn" in paper.lower():
    psrc, bdls = "3", "1"
elif "cd" in slot_low or media_str in ("26", "198", "199"):
    psrc, bdls = "25", "0"

epij_cmat = "0"
epij_ccor = "3" if is_photo else "12"
epij_oscolmat = "1"
if "_icc" in slot_low:
    epij_cmat, epij_ccor, epij_oscolmat = "3", "12", "2"
elif "_pe" in slot_low:
    epij_cmat = "1"
elif "_std" in slot_low:
    epij_ccor = "4"

defaults = {
    "PageSize": paper,
    "PageRegion": paper,
    "ImageableArea": paper,
    "PaperDimension": paper,
    "MediaType": media_str,
    "cupsPrintQuality": quality,
    "InputSlot": slot,
    "Resolution": res,
    "EPIJ_Size": epij_size_map.get(paper, "1"),
    "EPIJ_Medi": media_str,
    "EPIJ_Qual": epij_qual,
    "EPIJ_PSrc": psrc,
    "EPIJ_Bdls": bdls,
    "EPIJ_CMat": epij_cmat,
    "EPIJ_CCor": epij_ccor,
    "EPIJ_OSColMat": epij_oscolmat,
    "EPIJProfileSpec": prof_spec,
}

def patch_text(text):
    # Verify chosen PageSize, MediaType, InputSlot exist in PPD
    if f"*PageSize {paper}/" not in text and f"*PageSize {paper}:" not in text:
        raise SystemExit(f"[!] Khổ giấy '{paper}' không tồn tại trong PPD!")
    if f"*MediaType {media_str}/" not in text:
        raise SystemExit(f"[!] MediaType '{media_str}' không tồn tại trong PPD!")
    if f"*InputSlot {slot}/" not in text:
        raise SystemExit(f"[!] InputSlot '{slot}' không tồn tại trong PPD!")
    for key, val in defaults.items():
        pat = re.compile(rf"^(\*Default{re.escape(key)}:\s*).*$", re.MULTILINE)
        text, n = pat.subn(rf"\g<1>{val}", text)
        if n < 1:
            raise SystemExit(f"[!] Không tìm thấy *Default{key} trong PPD!")
    return text

src_plain = os.path.join(script_dir, "ppd/EPSON L18050 Series Fixed.ppd")
with open(src_plain, "rb") as f:
    patched_plain = patch_text(f.read().decode("utf-8"))
with open(out_ppd, "wb") as f:
    f.write(patched_plain.encode("utf-8"))

for src_rel, dst_gz in [("ppd/W/EPSON L18050 Series.gz", out_w_gz), ("ppd/A/EPSON L18050 Series.gz", out_a_gz)]:
    with gzip.open(os.path.join(script_dir, src_rel), "rb") as f:
        patched_gz = patch_text(f.read().decode("utf-8"))
    with gzip.open(dst_gz, "wb", compresslevel=9) as f:
        f.write(patched_gz.encode("utf-8"))

print(f"    -> EPIJ_Size={defaults['EPIJ_Size']} EPIJ_Medi={media_str} EPIJ_Qual={epij_qual} Res={res} EPIJ_PSrc={psrc} EPIJ_Bdls={bdls} EPIJ_CMat={epij_cmat} EPIJ_CCor={epij_ccor} ProfileSpec={prof_spec}")
PY

cupstestppd -q "$TMP_PPD" || { echo "[!] cupstestppd thất bại!"; cupstestppd "$TMP_PPD"; exit 1; }
echo "[+] cupstestppd: PASS"

# 3. Apply PPD to system PPD dir and target CUPS queue
echo "[3/4] Áp dụng cấu hình mặc định cho hàng đợi '$QUEUE_NAME'..."
install -o root -g admin -m 0644 "$TMP_W_GZ" "$SYS_PPD_DIR/EPSON L18050 Series.gz"
if [[ -d "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/W" ]]; then
    install -o root -g admin -m 0644 "$TMP_W_GZ" \
        "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/W/EPSON L18050 Series.gz"
fi
if [[ -d "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/A" ]]; then
    install -o root -g admin -m 0644 "$TMP_A_GZ" \
        "$EPSON_BASE/SupportPrinters/L18050 Series.data/Contents/Resources/A/EPSON L18050 Series.gz"
fi

lpadmin -p "$QUEUE_NAME" -P "$TMP_PPD"

if [[ "$SET_SYSTEM_DEFAULT" -eq 1 ]]; then
    lpadmin -d "$QUEUE_NAME"
    echo "[+] Đã đặt '$QUEUE_NAME' làm máy in mặc định toàn hệ thống."
fi

# 4. Restart CUPS and verify live options
echo "[4/4] Khởi động lại CUPS và xác minh..."
launchctl kickstart -k system/org.cups.cupsd 2>/dev/null || killall -HUP cupsd 2>/dev/null || true
sleep 1

echo ""
echo "=== Cấu hình mặc định hiện tại của $QUEUE_NAME ==="
lpoptions -p "$QUEUE_NAME" -l | grep -E "^(PageSize|MediaType|cupsPrintQuality|InputSlot|Resolution)/"
echo ""
echo "================================================================"
echo "  HOÀN TẤT!"
echo "  - Khởi động lại CorelDRAW (Cmd+Q rồi mở lại) để nhận mặc định mới."
echo "  - Khi chọn máy in '$QUEUE_NAME', khổ giấy và chế độ in sẽ tự sẵn sàng!"
echo "================================================================"
