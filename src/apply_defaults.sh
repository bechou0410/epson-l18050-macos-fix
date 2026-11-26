#!/bin/bash
set -euo pipefail

# Self-contained helper bundled inside Epson L18050 Utility.app/Contents/Resources/
# Updates live CUPS PPD + system Epson PPDs for the chosen queue and restarts cupsd.

QUEUE_NAME=""
PAPER=""
MEDIA=""
QUALITY=""
SLOT=""
SET_SYS_DEFAULT="0"
GAMMA=""
BIDI=""
MIRROR=""
QUIET=""
SKIP_BLANK=""
THICK_PAPER=""
RM_MARGIN=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --queue) QUEUE_NAME="$2"; shift 2 ;;
        --paper) PAPER="$2"; shift 2 ;;
        --media) MEDIA="$2"; shift 2 ;;
        --quality) QUALITY="$2"; shift 2 ;;
        --slot) SLOT="$2"; shift 2 ;;
        --set-default) SET_SYS_DEFAULT="$2"; shift 2 ;;
        --gamma) GAMMA="$2"; shift 2 ;;
        --bidi) BIDI="$2"; shift 2 ;;
        --mirror) MIRROR="$2"; shift 2 ;;
        --quiet) QUIET="$2"; shift 2 ;;
        --skip-blank) SKIP_BLANK="$2"; shift 2 ;;
        --thick-paper) THICK_PAPER="$2"; shift 2 ;;
        --rm-margin) RM_MARGIN="$2"; shift 2 ;;
        *) echo "Unknown arg: $1" >&2; exit 1 ;;
    esac
done

if [[ -z "$QUEUE_NAME" ]]; then
    echo "Missing --queue" >&2
    exit 1
fi

LIVE_PPD="/etc/cups/ppd/${QUEUE_NAME}.ppd"
if [[ ! -f "$LIVE_PPD" ]]; then
    echo "Queue PPD not found: $LIVE_PPD" >&2
    exit 1
fi

EPSON_BASE="/Library/Printers/EPSON/InkjetPrinter2"
SYS_PPD_DIR="/Library/Printers/PPDs/Contents/Resources"
TMP_PPD="$(mktemp /tmp/l18050_util_ppd.XXXXXX.ppd)"
trap 'rm -f "$TMP_PPD"' EXIT

python3 - "$LIVE_PPD" "$TMP_PPD" "$PAPER" "$MEDIA" "$QUALITY" "$SLOT" \
          "$GAMMA" "$BIDI" "$MIRROR" "$QUIET" "$SKIP_BLANK" "$THICK_PAPER" "$RM_MARGIN" \
          "$SYS_PPD_DIR" "$EPSON_BASE" <<'PY'
import gzip, os, re, sys

(live_ppd, out_ppd, paper, media_str, quality, slot,
 gamma, bidi, mirror, quiet, skip_blank, thick_paper, rm_margin,
 sys_ppd_dir, epson_base) = sys.argv[1:16]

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

defaults = {}

if paper and media_str and quality and slot:
    if media_str not in media_table:
        raise SystemExit(f"Unsupported MediaType: {media_str}")
    if quality not in ("Draft", "Normal", "High"):
        raise SystemExit(f"Unsupported Quality: {quality}")
    prof_spec, is_photo, q_d, r_d, q_n, r_n, q_h, r_h = media_table[media_str]
    if quality == "Draft":
        epij_qual, res = q_d, r_d
    elif quality == "High":
        epij_qual, res = q_h, r_h
    else:
        epij_qual, res = q_n, r_n

    psrc, bdls = "2", "0"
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

    defaults.update({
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
    })

for key, val in [
    ("EPIJ_Gamm", gamma),
    ("EPIJ_OPT_Bi_D", bidi),
    ("EPIJ_Hori", mirror),
    ("EPIJ_Silt", quiet),
    ("EPIJ_BSSv", skip_blank),
    ("EPIJ_PGEx", thick_paper),
    ("EPIJ_RmMg", rm_margin),
]:
    if val in ("0", "1"):
        defaults[key] = val

def patch_text(text):
    if paper and (f"*PageSize {paper}/" not in text and f"*PageSize {paper}:" not in text):
        raise SystemExit(f"PageSize not found in PPD: {paper}")
    if media_str and f"*MediaType {media_str}/" not in text:
        raise SystemExit(f"MediaType not found in PPD: {media_str}")
    if slot and f"*InputSlot {slot}/" not in text:
        raise SystemExit(f"InputSlot not found in PPD: {slot}")
    # Keep *APPrinterUtilityPath wired directly to our standalone Epson L18050 Utility.app
    text = re.sub(
        r'^\*APPrinterUtilityPath:.*$',
        '*APPrinterUtilityPath: "/Library/Printers/EPSON/InkjetPrinter2/Utility/Epson L18050 Utility.app"',
        text,
        flags=re.MULTILINE,
    )
    for key, val in defaults.items():
        pat = re.compile(rf"^(\*Default{re.escape(key)}:\s*).*$", re.MULTILINE)
        text, _ = pat.subn(rf"\g<1>{val}", text)
    return text

with open(live_ppd, "rb") as f:
    patched = patch_text(f.read().decode("utf-8", "replace"))
with open(out_ppd, "wb") as f:
    f.write(patched.encode("utf-8"))

gz_targets = [
    os.path.join(sys_ppd_dir, "EPSON L18050 Series.gz"),
    os.path.join(epson_base, "SupportPrinters/L18050 Series.data/Contents/Resources/W/EPSON L18050 Series.gz"),
    os.path.join(epson_base, "SupportPrinters/L18050 Series.data/Contents/Resources/A/EPSON L18050 Series.gz"),
]
for gz in gz_targets:
    if os.path.isfile(gz):
        try:
            with gzip.open(gz, "rb") as f:
                raw = f.read().decode("utf-8", "replace")
            if "*MediaType 12/" in raw:
                p_raw = patch_text(raw)
                tmp_gz = gz + ".tmp"
                with gzip.open(tmp_gz, "wb", compresslevel=9) as f:
                    f.write(p_raw.encode("utf-8"))
                os.replace(tmp_gz, gz)
        except Exception:
            pass
PY

cupstestppd -q "$TMP_PPD" || { cupstestppd "$TMP_PPD" >&2; exit 1; }
lpadmin -p "$QUEUE_NAME" -P "$TMP_PPD"

if [[ "$SET_SYS_DEFAULT" == "1" ]]; then
    lpadmin -d "$QUEUE_NAME"
fi

launchctl kickstart -k system/org.cups.cupsd 2>/dev/null || killall -HUP cupsd 2>/dev/null || true
echo "OK"
