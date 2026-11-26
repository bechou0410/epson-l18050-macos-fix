#!/bin/bash
set -euo pipefail

# Reproducible Universal (arm64 + x86_64) Build Script
# Compiles CUPS filter shims (src/l18050_filter_shim.c) and standalone Epson L18050 Utility.app (src/*.swift)

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP="$SCRIPT_DIR/app/Epson L18050 Utility.app"
BIN="$APP/Contents/MacOS/Epson L18050 Utility"
RES="$APP/Contents/Resources"
CMD_DIR="$RES/Commands"

TMP_BUILD="$(mktemp -d /tmp/l18050_build.XXXXXX)"
trap 'rm -rf "$TMP_BUILD"' EXIT

echo "================================================================"
echo "  Building Epson L18050 macOS Fix & Standalone Utility v4.0"
echo "================================================================"

# 1. Build universal CUPS filter shims (arm64 + x86_64)
echo "[1/4] Compiling universal CUPS filter shims (arm64 + x86_64)..."
mkdir -p "$SCRIPT_DIR/bin"
clang -O2 -Wall -Wextra -arch arm64 -arch x86_64 \
    -mmacosx-version-min=11.0 \
    -lcups \
    "$SCRIPT_DIR/src/l18050_filter_shim.c" \
    -o "$TMP_BUILD/l18050_filter_shim"

install -m 0755 "$TMP_BUILD/l18050_filter_shim" "$SCRIPT_DIR/bin/pdftopdf2_l18050fix"
install -m 0755 "$TMP_BUILD/l18050_filter_shim" "$SCRIPT_DIR/bin/rastertoescpII_l18050fix"
codesign --force --sign - "$SCRIPT_DIR/bin/pdftopdf2_l18050fix" "$SCRIPT_DIR/bin/rastertoescpII_l18050fix"

# 2. Refresh Epson L18050 assets from installed official driver if present
echo "[2/4] Preparing app bundle resources..."
mkdir -p "$APP/Contents/MacOS" "$RES" "$CMD_DIR"
install -m 0755 "$SCRIPT_DIR/src/apply_defaults.sh" "$RES/apply_defaults.sh"

UT4_RES="/Library/Printers/EPSON/InkjetPrinter2/Utility/UT4/Epson Printer Utility 4.app/Contents/Resources"
CORE_RES="/Library/Printers/EPSON/InkjetPrinter2/Utility/UT4/Bundles/UT2215Core.bundle/Contents/Resources"
PRINTER_ICON="/Library/Printers/EPSON/InkjetPrinter2/PrinterIcon/Printer_C454.pib/Contents/Resources/Printer_C454.icns"

if [[ -d "$UT4_RES" ]]; then
    for ic in epson.png Lamp_Green.icns Lamp_Gray.icns STM.icns Nozzle.icns Cleaning.icns \
              PIFlushing.icns Gap.icns PGCleaning.icns PrinterInfo.icns PrinterSettings.icns \
              LFP1.icns LFP2.icns FWUpdater1.icns UTApp.icns; do
        [[ -f "$UT4_RES/$ic" ]] && cp -f "$UT4_RES/$ic" "$RES/$ic"
    done
    [[ -f "$UT4_RES/UTApp.icns" ]] && cp -f "$UT4_RES/UTApp.icns" "$RES/AppIcon.icns"
fi
if [[ -f "$PRINTER_ICON" ]]; then
    cp -f "$PRINTER_ICON" "$RES/Printer_C454.icns"
fi
if [[ -d "$CORE_RES" ]]; then
    for img in NozzleGoodPattern.png NozzleBadPattern.png G001.png G002.png G003.png MTank12.png; do
        [[ -f "$CORE_RES/$img" ]] && cp -f "$CORE_RES/$img" "$RES/$img"
    done
    for cmd in Nozzle Cleaning PIFlushing PGCleaning Gap1 Gap2 Gap5 GapSettingHeader GapSettingFooter \
               SettingHeader SettingTail GetAutoPowerOffSettingV3 SetAutoPowerOffSettingV3 \
               GetPowerOffDisconnectedSetting SetPowerOffDisconnectedSetting \
               GetSleepTimerSetting SetSleepTimerSetting ResetLDRollerAllCounter; do
        [[ -f "$CORE_RES/$cmd" ]] && cp -f "$CORE_RES/$cmd" "$CMD_DIR/$cmd"
    done
fi

# 3. Compile universal Swift Utility app (arm64 + x86_64)
echo "[3/4] Compiling standalone Epson L18050 Utility.app (arm64 + x86_64)..."
SRCS=(
    "$SCRIPT_DIR/src/EpsonHardwareEngine.swift"
    "$SCRIPT_DIR/src/EpsonUtilityDialogs.swift"
    "$SCRIPT_DIR/src/EpsonL18050Utility.swift"
)
swiftc -O -parse-as-library -target arm64-apple-macos11.0 -framework Cocoa -framework Carbon \
    "${SRCS[@]}" -o "$TMP_BUILD/util_arm64"
swiftc -O -parse-as-library -target x86_64-apple-macos11.0 -framework Cocoa -framework Carbon \
    "${SRCS[@]}" -o "$TMP_BUILD/util_x86_64"
lipo -create "$TMP_BUILD/util_arm64" "$TMP_BUILD/util_x86_64" -output "$BIN"
chmod 0755 "$BIN"

# 4. Ad-hoc sign & verify everything
echo "[4/4] Signing and verifying build artifacts..."
xattr -cr "$APP" "$SCRIPT_DIR/bin" 2>/dev/null || true
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"
plutil -lint "$APP/Contents/Info.plist"
lipo -info "$SCRIPT_DIR/bin/pdftopdf2_l18050fix" "$BIN"
cupstestppd -q "$SCRIPT_DIR/ppd/EPSON L18050 Series Fixed.ppd" && echo "Fixed.ppd: PASS"
cupstestppd -q "$SCRIPT_DIR/ppd/W/EPSON L18050 Series.gz" && echo "W/*.gz: PASS"
cupstestppd -q "$SCRIPT_DIR/ppd/A/EPSON L18050 Series.gz" && echo "A/*.gz: PASS"

echo ""
echo "[+] Build & verification complete!"
