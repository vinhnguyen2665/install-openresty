#!/usr/bin/env bash
set -e

# Yeu cau quyen root
if [ "$EUID" -ne 0 ]; then
    echo "Vui long chay script voi quyen sudo hoac root!" >&2
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "SCRIPT_DIR: $SCRIPT_DIR"

# Khai bao phien ban (cho phep ghi de qua bien moi truong)
export OPENRESTY_VERSION="${OPENRESTY_VERSION:-1.31.1.1}"
export NGINX_PATH="/usr/local/openresty/bin:/usr/local/openresty/nginx/sbin"
export CONF_FILE="${CONF_FILE:-/usr/local/openresty/nginx/conf/nginx.conf}"
QUICTLS_SRC="/usr/local/src/quictls"

echo "==> NGINX_PATH: $NGINX_PATH"
echo "==> Bat dau cai dat OpenResty phien ban ${OPENRESTY_VERSION}..."

# Buoc 1: Cai dat cac goi phu thuoc
echo "==> Cai dat cac goi phu thuoc..."
UBUNTU_VERSION=""
if [ -f /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    UBUNTU_VERSION="${VERSION_ID%%.*}"
fi

EXTRA_CONFIGURE_FLAGS=""
if [ -n "$UBUNTU_VERSION" ] && [ "$UBUNTU_VERSION" -lt 26 ] 2>/dev/null; then
    PCRE_PKG="libpcre3-dev"
else
    PCRE_PKG="libpcre2-dev"
fi

apt-get update
apt-get install -y --no-install-recommends \
    build-essential \
    "$PCRE_PKG" \
    libssl-dev \
    zlib1g-dev \
    perl \
    make \
    curl \
    wget \
    iputils-ping \
    nano \
    net-tools \
    ca-certificates \
    git

# Buoc 2: Tai quictls va ma nguon OpenResty, bien dich va cai dat
echo "==> Tai quictls (openssl-3.1.7+quic)..."
mkdir -p /usr/local/src
rm -rf "$QUICTLS_SRC"
git clone --depth 1 -b openssl-3.1.7+quic https://github.com/vinhnguyen2665/quictls_openssl.git "$QUICTLS_SRC"

echo "==> Tai va bien dich ma nguon OpenResty..."
cd /usr/local/src
rm -rf "openresty-${OPENRESTY_VERSION}" "openresty-${OPENRESTY_VERSION}.tar.gz"
wget -O "openresty-${OPENRESTY_VERSION}.tar.gz" \
    "https://openresty.org/download/openresty-${OPENRESTY_VERSION}.tar.gz" \
    --no-check-certificate
tar -xzvf "openresty-${OPENRESTY_VERSION}.tar.gz"
cd "openresty-${OPENRESTY_VERSION}"

# Tan dung so core CPU hien co de build nhanh hon
CPU_CORES=$(nproc)

# Cac module core: SSL, HTTP/2, HTTP/3 (quictls), Stream, RealIP, Sub, Auth Request, Stub Status
# shellcheck disable=SC2086
./configure \
    --prefix=/usr/local/openresty \
    --with-pcre-jit \
    --with-ipv6 \
    --with-http_ssl_module \
    --with-http_stub_status_module \
    --with-stream \
    --with-stream_ssl_module \
    --with-stream_ssl_preread_module \
    --with-cc-opt="-O2" \
    --with-http_v2_module \
    --with-http_realip_module \
    --with-http_gzip_static_module \
    --with-http_sub_module \
    --with-http_v3_module \
    --with-http_auth_request_module \
    --with-threads \
    --with-file-aio \
    --with-openssl="$QUICTLS_SRC" \
    $EXTRA_CONFIGURE_FLAGS \
    -j"$CPU_CORES"

make -j"$CPU_CORES"
make install

# Don dep source code va cache
cd /usr/local/src
rm -rf "openresty-${OPENRESTY_VERSION}"* "$QUICTLS_SRC"
apt-get clean

# Buoc 3: Cau hinh bien moi truong PATH
echo "==> Cau hinh bien moi truong PATH..."
if ! grep -q "/usr/local/openresty" /etc/profile; then
    echo "export PATH=\$PATH:${NGINX_PATH}" >> /etc/profile
fi
export PATH="$PATH:${NGINX_PATH}"

# Buoc 4: Cau hinh file nginx.conf
if [ -f "$CONF_FILE" ]; then
    echo "==> Cap nhat cau hinh nginx.conf..."

    # Tu dong nhan dien so luong CPU (tranh comment lap lai khi chay script nhieu lan)
    if ! grep -Eq '^[[:space:]]*worker_processes[[:space:]]+auto;' "$CONF_FILE"; then
        sed -i -E 's/^([[:space:]]*)(worker_processes[[:space:]]+[^;]+;)/# \1\2\n\1worker_processes  auto;/' "$CONF_FILE"
    fi

    # Tao san cac thu muc cau hinh
    mkdir -p /usr/local/openresty/nginx/conf/conf.d \
             /usr/local/openresty/nginx/conf/sites-enabled \
             /usr/local/openresty/nginx/conf/sites-available \
             /usr/local/openresty/nginx/conf/includes/log

    # Copy 2 file cau hinh log tu config/log/ vao includes/log/ va tao symlink sang conf.d/
    if [ -d "${SCRIPT_DIR}/config/log" ]; then
        cp -a "${SCRIPT_DIR}/config/log/." /usr/local/openresty/nginx/conf/includes/log/
    else
        echo "Loi: Khong tim thay thu muc ${SCRIPT_DIR}/config/log" >&2
        exit 1
    fi

    for log_file in json_log_format.conf time_iso8601.conf; do
        if [ ! -f "/usr/local/openresty/nginx/conf/includes/log/${log_file}" ]; then
            echo "Loi: Thieu file /usr/local/openresty/nginx/conf/includes/log/${log_file}" >&2
            exit 1
        fi
        ln -sfn "/usr/local/openresty/nginx/conf/includes/log/${log_file}" \
            "/usr/local/openresty/nginx/conf/conf.d/${log_file}"
    done

    # Copy file default.conf tu repo vao conf.d/ (co xac nhan ghi de neu da ton tai)
    DEFAULT_CONF_DEST="/usr/local/openresty/nginx/conf/conf.d/default.conf"
    COPIED_DEFAULT_CONF=false
    if [ ! -f "${SCRIPT_DIR}/default.conf" ]; then
        echo "Loi: Khong tim thay file ${SCRIPT_DIR}/default.conf" >&2
        exit 1
    fi

    if [ -f "$DEFAULT_CONF_DEST" ]; then
        read -r -p "File ${DEFAULT_CONF_DEST} already exists. Do you want to overwrite it with the new default.conf from the repo? [y/N]: " confirm_overwrite
        case "$confirm_overwrite" in
            [yY]|[yY][eE][sS])
                cp -a "$DEFAULT_CONF_DEST" "${DEFAULT_CONF_DEST}.old"
                cp -a "${SCRIPT_DIR}/default.conf" "$DEFAULT_CONF_DEST"
                COPIED_DEFAULT_CONF=true
                echo "==> Backed up existing default.conf to ${DEFAULT_CONF_DEST}.old and copied new default.conf."
                ;;
            *)
                echo "==> Keeping existing ${DEFAULT_CONF_DEST}. Continuing..."
                ;;
        esac
    else
        cp -a "${SCRIPT_DIR}/default.conf" "$DEFAULT_CONF_DEST"
        COPIED_DEFAULT_CONF=true
        echo "==> Copied ${SCRIPT_DIR}/default.conf to ${DEFAULT_CONF_DEST}."
    fi

    # Chen directive include truoc dau } dong khoi http cuoi cung (an toan ke ca khi cuoi file co dong trong)
    if ! grep -Fq 'include /usr/local/openresty/nginx/conf/conf.d/*.conf;' "$CONF_FILE"; then
        awk '
        { lines[NR] = $0 }
        /^[[:space:]]*\}[[:space:]]*$/ { last_brace = NR }
        END {
            if (!last_brace) {
                exit 1
            }
            for (i = 1; i <= NR; i++) {
                if (i == last_brace) {
                    print "    gzip  on;"
                    print "    include /usr/local/openresty/nginx/conf/conf.d/*.conf;"
                    print "    include /usr/local/openresty/nginx/conf/sites-enabled/*;"
                }
                print lines[i]
            }
        }
        ' "$CONF_FILE" > "${CONF_FILE}.tmp" && mv "${CONF_FILE}.tmp" "$CONF_FILE"
    fi
else
    echo "Loi: Khong tim thay file $CONF_FILE" >&2
    exit 1
fi

echo "==> Kiem tra cu phap Nginx:"
/usr/local/openresty/nginx/sbin/nginx -t

echo "==> Cai dat thanh cong OpenResty!"

if [ "${COPIED_DEFAULT_CONF:-false}" = true ]; then
    echo "NOTE: default.conf was copied from the repo. Please update the 'alias' path in /usr/local/openresty/nginx/conf/conf.d/default.conf to match your error_page directory."
fi
