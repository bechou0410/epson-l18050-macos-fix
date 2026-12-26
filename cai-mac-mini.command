#!/bin/bash
# First installation on the USB host only. Keep the original installer intact.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
unset CUPS_SERVER
cd "$(dirname "$0")"
base=/Library/Printers/EPSON/InkjetPrinter2
queue=EPSON_L18050_Series
ppd="/etc/cups/ppd/$queue.ppd"
stop() { echo "Dừng cài đặt. $*" >&2; exit 1; }

echo "Kiểm tra máy Mac cắm USB Epson L18050…"
uri=$(lpstat -h localhost -v "$queue" | sed 's/^device for [^:]*: //') || stop "Chưa tìm thấy EPSON L18050 Series."
case "$uri" in
    usb://EPSON/L18050%20Series|usb://EPSON/L18050%20Series\?*) ;;
    *) stop "Hãy chạy gói này trên máy Mac cắm USB trực tiếp với L18050." ;;
esac
if ! grep -q '^\*NickName: "EPSON L18050 Series"' "$ppd" ||
    ! grep -q '^\*FileVersion: "13\.45"' "$ppd"; then
    stop "Cần hàng đợi Epson L18050 chính hãng phiên bản 13.45."
fi
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$base/Filter/rastertoescpII.app/Contents/Info.plist") || stop "Thiếu driver Epson."
[[ "$version" == 13.45 ]] || stop "Cần driver Epson 13.45."
for file in /etc/cups/ppd/*.ppd; do
    [[ "$file" != "$ppd" ]] || continue
    [[ -r "$file" ]] || stop "Không đọc được cấu hình máy in."
    if grep -Eiq '^\*NickName:.*(L18050|ET-?18100)' "$file"; then
        stop "Có thêm hàng đợi L18050 hoặc ET-18100. Cần kiểm tra trước khi cài."
    fi
done
for item in "$base/.l18050_fix_last_backup" "$base/Filter/"*_l18050fix \
    "$base/Utility/Epson L18050 Utility.app" "/Applications/Epson L18050 Utility.app" \
    /etc/cups/ppd/EPSON_L18050_Fixed.ppd; do
    if [[ -e "$item" || -L "$item" ]]; then
        stop "Đã có bản vá hoặc bản sao lưu. Giữ nguyên để tránh ghi đè."
    fi
done
jobs=$(lpstat -h localhost -W not-completed -o) || stop "Không đọc được hàng đợi in."
[[ -z "$jobs" ]] || stop "Hãy chờ các lệnh in trên máy Mac này hoàn tất."
if [[ -f SHA256SUMS ]]; then
    shasum -a 256 -c SHA256SUMS >/dev/null || stop "Gói bị thiếu hoặc thay đổi. Hãy tải lại."
fi
codesign --verify --deep --strict "app/Epson L18050 Utility.app"
for filter in bin/pdftopdf2_l18050fix bin/rastertoescpII_l18050fix; do
    codesign --verify --strict "$filter"
done
echo "Sẽ sao lưu, cài bản vá 13.45 và Utility 4.0 rồi khởi động lại dịch vụ in."
echo "Nhập mật khẩu quản trị của máy Mac này khi Terminal yêu cầu. Nhấn Control-C để dừng."
sudo /bin/bash ./install_fix.sh "$queue"
if ! grep -q 'rastertoescpII_l18050fix' "$ppd" || ! grep -q 'pdftopdf2_l18050fix' "$ppd"; then
    stop "Chưa xác nhận được bộ lọc mới. Xem hướng dẫn khôi phục trong doc-truoc.txt."
fi
echo "Đã xác nhận hai bộ lọc trên hàng đợi USB. Hãy kiểm tra khổ và loại giấy trước khi in."
