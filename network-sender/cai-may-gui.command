#!/bin/bash
# macOS ships Bash 3.2. Use the logged-in user's local CUPS permissions.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
unset CUPS_SERVER
umask 077

stop() { printf 'Dừng. %s\n' "$*" >&2; exit 1; }
device() { lpstat -h localhost -v "$1" | sed 's/^device for [^:]*: //'; }
is_epson() {
    grep -q '^\*NickName: "EPSON L18050 Series"' "$1" &&
        grep -q '^\*FileVersion: "13\.45"' "$1"
}
is_network() {
    [[ "$1" == dnssd://*._ipps._tcp.local./\?uuid=* ||
       "$1" =~ ^ipps://[a-zA-Z0-9.-]+(:[0-9]+)?/printers/[a-zA-Z0-9_-]+$ ]]
}
make_ppd() {
    # Forward PDF unchanged. Rendering and USB maintenance belong to the host.
    sed -e 's/^\*cupsManualCopies: True$/*cupsManualCopies: False/' \
        -e 's|^\*cupsFilter: "application/vnd.cups-raster .*|*cupsFilter2: "application/pdf application/pdf 0 gziptoany"|' \
        -e '/^\*cupsFilter:/d' -e '/^\*cupsPreFilter:/d' -e '/^\*cupsCommands:/d' \
        -e '/^\*APAutoSetupTool:/d' -e '/^\*APPrinterUtilityPath:/d' "$1"
}
is_sender() {
    grep -Fxq '*cupsFilter2: "application/pdf application/pdf 0 gziptoany"' "$1" &&
        [[ $(grep -c '^\*cupsFilter2:' "$1") == 1 ]] &&
        ! grep -Eq '^\*cups(Pre)?Filter:' "$1"
}
resolve_host() {
    local uri=$1 uuid='' attrs
    if [[ "$uri" == dnssd://* ]]; then
        uuid=${uri##*uuid=}
        [[ "$uuid" =~ ^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$ ]] ||
            stop "Mã UUID của máy in không hợp lệ."
        uri=$(ippfind -T 4 _ipps._tcp --remote --txt-uuid "^$uuid$" --print | sort -u) ||
            stop "Không tìm thấy máy Mac đang chia sẻ. Kiểm tra mạng và Chia sẻ máy in."
    fi
    if [[ "$uri" != ipps://* ]] || ! is_network "$uri"; then
        stop "Không xác định được duy nhất một địa chỉ IPPS."
    fi
    attrs=$(ipptool -T 6 -tv "$uri" get-printer-attributes.test) ||
        stop "Máy chia sẻ không trả lời qua IPPS."
    if [[ -n "$uuid" ]] && ! grep -Fiq "printer-uuid (uri) = urn:uuid:$uuid" <<<"$attrs"; then
        stop "Mã máy in trên máy chia sẻ không khớp."
    fi
    grep -Eq 'printer-make-and-model .* = EPSON L18050 Series$' <<<"$attrs" ||
        stop "Đích không phải Epson L18050 Series."
    grep -Eq 'document-format-supported .* (.*[,] *)?application/pdf(,|$)' <<<"$attrs" ||
        stop "Máy chia sẻ không nhận PDF."
    printf '%s\n' "$uri"
}
check_idle() {
    local jobs
    jobs=$(lpstat -h localhost -W not-completed -o "$queue") || stop "Không đọc được hàng đợi."
    [[ -z "$jobs" ]] || stop "Còn lệnh in trong $queue. Kiểm tra Trung tâm in trước khi tiếp tục."
}
apply_config() {
    lpadmin -h localhost -p "$queue" -v "$1" -P "$2" || return 1
    [[ "$(device "$queue")" == "$1" ]] && cmp -s "$2" "$ppd"
}

cleanup() {
    local f
    for f in "$scratch"/{original,sender}.ppd; do
        if [[ -f "$f" ]]; then unlink "$f"; fi
    done
    rmdir "$scratch"
}

main() {
    local mode=${1:-install} queue=${2:-} f uri ppd dest backup answer
    case "$mode" in install|--check|--restore) ;; *) stop "Chọn install, --check hoặc --restore." ;; esac
    [[ $EUID != 0 ]] || stop "Chạy bằng tài khoản quản trị hiện tại, không dùng sudo."
    if [[ -z "$queue" ]]; then
        echo "Hàng đợi Epson L18050 13.45 qua mạng trên máy này"
        local choices=()
        for f in /etc/cups/ppd/*.ppd; do
            if [[ ! -r "$f" ]] || ! is_epson "$f"; then continue; fi
            queue=$(basename "$f" .ppd)
            uri=$(device "$queue") || continue
            is_network "$uri" || continue
            choices+=("$queue")
            printf '  %s  (%s)\n' "$queue" "${uri%%\?*}"
        done
        case ${#choices[@]} in
            0) stop "Chưa có máy in chia sẻ phù hợp. Xem doc-truoc.txt." ;;
            1) queue=${choices[0]} ;;
            *) read -r -p "Nhập đúng tên hàng đợi trong danh sách: " queue ;;
        esac
    fi
    [[ "$queue" =~ ^[a-zA-Z0-9_-]+$ ]] || stop "Tên hàng đợi không hợp lệ."
    ppd="/etc/cups/ppd/$queue.ppd"
    is_epson "$ppd" || stop "Cần cấu hình EPSON L18050 Series 13.45."
    uri=$(device "$queue") || stop "Không đọc được địa chỉ máy in."
    is_network "$uri" || stop "Chỉ hỗ trợ hàng đợi chia sẻ IPPS, không sửa máy USB."
    backup="$HOME/Library/Application Support/L18050-IPPS/$queue"
    if [[ "$mode" == --restore ]]; then
        [[ -f "$backup/original.ppd" && -f "$backup/original-uri" && -f "$backup/target" ]] ||
            stop "Không có bản sao lưu của hàng đợi này."
        [[ "$(cat "$backup/target")" == "$uri" ]] || stop "Đích đã đổi từ lần cài trước."
        dest=$(cat "$backup/original-uri")
        if ! is_network "$dest" || ! is_epson "$backup/original.ppd"; then stop "Bản sao lưu không hợp lệ."; fi
        cupstestppd -q "$backup/original.ppd" || stop "PPD sao lưu không hợp lệ."
        check_idle
        read -r -p "Khôi phục cấu hình trước khi sửa cho $queue? Nhập y để xác nhận: " answer
        [[ "$answer" == y ]] || exit 0
        check_idle
        [[ "$(device "$queue")" == "$uri" ]] || stop "Địa chỉ máy in vừa thay đổi."
        apply_config "$dest" "$backup/original.ppd" || stop "Kiểm tra lại hàng đợi. Đã giữ bản sao tại $backup."
        mv "$backup" "$backup.restored-$(date +%Y%m%d-%H%M%S)"
        echo "Đã khôi phục $queue."
        return
    fi
    dest=$(resolve_host "$uri")
    echo "$queue → $dest"
    [[ -x /usr/libexec/cups/filter/gziptoany ]] || stop "Thiếu bộ lọc gziptoany của macOS."
    if [[ "$uri" == "$dest" ]] && is_sender "$ppd"; then
        echo "Máy gửi đã chuyển PDF qua IPPS. Không cần cài lại."
        return
    fi
    scratch=$(mktemp -d -t l18050-ipps)
    trap cleanup EXIT
    cp "$ppd" "$scratch/original.ppd"
    make_ppd "$scratch/original.ppd" > "$scratch/sender.ppd"
    if ! is_sender "$scratch/sender.ppd" || ! cupstestppd -q "$scratch/sender.ppd"; then
        stop "PPD không tương thích."
    fi
    [[ "$mode" != --check ]] || { echo "Có thể chuyển sang IPPS. Chưa thay đổi cấu hình."; return; }
    check_idle
    [[ ! -e "$backup" ]] || stop "Đã có bản sao lưu ở $backup. Không ghi đè."
    read -r -p "Chỉ đổi hàng đợi $queue sang gửi PDF qua IPPS? Nhập y để xác nhận: " answer
    [[ "$answer" == y ]] || exit 0
    check_idle
    [[ "$(device "$queue")" == "$uri" ]] || stop "Địa chỉ máy in vừa thay đổi."
    cmp -s "$ppd" "$scratch/original.ppd" || stop "Cấu hình vừa thay đổi. Hãy kiểm tra lại."
    mkdir -p "$(dirname "$backup")"
    mkdir "$backup"
    cp "$scratch/original.ppd" "$backup/original.ppd"
    printf '%s\n' "$uri" > "$backup/original-uri"
    printf '%s\n' "$dest" > "$backup/target"
    echo "Đã sao lưu vào $backup"
    if ! apply_config "$dest" "$scratch/sender.ppd"; then
        if [[ "$(device "$queue")" != "$uri" ]] || ! cmp -s "$ppd" "$backup/original.ppd"; then
            apply_config "$uri" "$backup/original.ppd" || stop "Không xác minh được cấu hình. Giữ bản sao tại $backup."
        fi
        mv "$backup" "$backup.failed-$(date +%Y%m%d-%H%M%S)"
        stop "Không xác minh được thay đổi. Đã trả lại cấu hình ban đầu."
    fi
    echo "Đã sửa $queue. Hãy kiểm tra loại giấy và in thử một trang."
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then main "$@"; fi
