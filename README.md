# OpenResty Core trên Ubuntu

Dự án này cài đặt bản core **OpenResty** (biên dịch từ mã nguồn kèm **quictls / OpenSSL 3.1.7+quic** hỗ trợ HTTP/2 & HTTP/3) trên Ubuntu, cùng bộ cấu hình định dạng log JSON và tách thời gian ISO8601.

*(Các thành phần mở rộng như Prometheus/Grafana metrics, WAF, Rate Limit đã được tách sang dự án riêng).*

## Thành phần và cổng mặc định

| Thành phần | Địa chỉ | Ghi chú |
| --- | --- | --- |
| OpenResty (Host) | `http://localhost` | HTTP mặc định trên cổng `80` |
| OpenResty (Docker) | `http://localhost:8080` | Publish cổng `8080` trên máy host nối vào cổng `80` container |

Với cài đặt trực tiếp trên host, nội dung mặc định nằm tại `/usr/local/openresty/nginx/html/`.

## Cài OpenResty trực tiếp trên Ubuntu host

Yêu cầu Ubuntu, quyền `sudo`/root và kết nối mạng để tải mã nguồn OpenResty cùng `quictls`. Chạy từ thư mục dự án:

```bash
sudo ./install-openresty.sh
```

Tạo systemd service và khởi động OpenResty:

```bash
sudo ./install_openresty_service.sh
```

Kiểm tra trạng thái, cấu hình và truy cập:

```bash
sudo systemctl status openresty
sudo /usr/local/openresty/bin/openresty -t
curl -I http://127.0.0.1/
```

Sau khi thêm hoặc chỉnh sửa vhost trong `/usr/local/openresty/nginx/conf/sites-available/` (và tạo symlink sang `sites-enabled/`), kiểm tra cú pháp rồi reload:

```bash
sudo /usr/local/openresty/bin/openresty -t
sudo systemctl reload openresty
```

## Cấu trúc cấu hình sau khi cài đặt

- `/usr/local/openresty/nginx/conf/includes/log/json_log_format.conf` (nguồn từ `config/log/json_log_format.conf`): định dạng `log_format main escape=json`, được symlink tự động vào `conf.d/json_log_format.conf`.
- `/usr/local/openresty/nginx/conf/includes/log/time_iso8601.conf` (nguồn từ `config/log/time_iso8601.conf`): tách các biến `$log_date`, `$log_time`, `$log_timezone` từ `$time_iso8601`, được symlink tự động vào `conf.d/time_iso8601.conf`.
- `/usr/local/openresty/nginx/conf/conf.d/`: chứa các cấu hình mức `http` nạp tự động (`*.conf`).
- `/usr/local/openresty/nginx/conf/sites-available/` & `sites-enabled/`: chứa cấu hình virtual host.
- `ssl/`: script sinh chứng chỉ tự ký phục vụ môi trường thử nghiệm nội bộ.

## Chạy OpenResty bằng Docker (tùy chọn)

Khởi chạy container OpenResty:

```bash
docker compose up -d --build
```

Hoặc gọi trực tiếp file compose riêng:

```bash
docker compose -f docker-compose-openresty.yml up -d --build
```

Mở `http://localhost:8080` để kiểm tra.

## Gỡ cài đặt bản host

Mặc định, script gỡ cài đặt sẽ giữ lại các vhost trong `sites-available` và `sites-enabled`, đồng thời chuyển `conf.d` thành `conf.d.old` và `includes` thành `includes.old` trong `/usr/local/openresty/nginx/conf/`:

```bash
sudo ./uninstall.sh
```

Nếu muốn xóa sạch toàn bộ thư mục `/usr/local/openresty` bao gồm tất cả các file cấu hình, truyền thêm cờ `--clean`:

```bash
sudo ./uninstall.sh --clean
```

`install-openresty.sh` hiện tải source với `--no-check-certificate` theo cấu hình được giữ lại trong dự án.
