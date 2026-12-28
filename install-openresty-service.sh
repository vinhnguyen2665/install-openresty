#!/usr/bin/env bash
set -e

# Yêu cầu quyền root
if [ "$EUID" -ne 0 ]; then
    echo "Vui lòng chạy script với quyền sudo hoặc root!" >&2
    exit 1
fi

# Đường dẫn mặc định của OpenResty (hãy sửa lại nếu bạn cài ở thư mục khác)
OPENRESTY_PATH="${OPENRESTY_PATH:-/usr/local/openresty}"
SERVICE_FILE="/etc/systemd/system/openresty.service"

if [ ! -x "${OPENRESTY_PATH}/nginx/sbin/nginx" ]; then
    echo "Lỗi: Không tìm thấy ${OPENRESTY_PATH}/nginx/sbin/nginx. Vui lòng chạy install-openresty.sh trước!" >&2
    exit 1
fi

echo "=== Đang khởi tạo file service systemd cho OpenResty ==="

cat << EOF > "$SERVICE_FILE"
[Unit]
Description=The OpenResty Application Server
After=syslog.target network-online.target remote-fs.target nss-lookup.target
Wants=network-online.target

[Service]
Type=forking
PIDFile=${OPENRESTY_PATH}/nginx/logs/nginx.pid
ExecStartPre=${OPENRESTY_PATH}/nginx/sbin/nginx -t
ExecStart=${OPENRESTY_PATH}/nginx/sbin/nginx
ExecReload=${OPENRESTY_PATH}/nginx/sbin/nginx -s reload
ExecStop=${OPENRESTY_PATH}/nginx/sbin/nginx -s quit
PrivateTmp=true

[Install]
WantedBy=multi-user.target
EOF

echo "=== Đang nạp lại cấu hình systemd ==="
systemctl daemon-reload

echo "=== Kích hoạt OpenResty khởi động cùng hệ thống ==="
systemctl enable openresty

echo "=== Khởi chạy dịch vụ OpenResty ==="
systemctl start openresty

echo "=== Kiểm tra trạng thái service ==="
systemctl status openresty --no-pager
