FROM ubuntu:24.04

ENV OPENRESTY_VERSION=1.31.1.1
ENV NGINX_PATH="/usr/local/openresty/bin:/usr/local/openresty/nginx/sbin"
ENV PATH="$PATH:${NGINX_PATH}"
ENV CONF_FILE="/usr/local/openresty/nginx/conf/nginx.conf"

COPY install-openresty.sh /tmp/install-openresty.sh
COPY config /tmp/config
RUN chmod +x /tmp/install-openresty.sh \
    && /tmp/install-openresty.sh \
    && rm -rf /tmp/install-openresty.sh /tmp/config /var/lib/apt/lists/*

# Thiet lap thu muc lam viec mac dinh khi truy cap vao container
WORKDIR /usr/local/openresty

# Chay OpenResty o foreground trong container
CMD ["openresty", "-g", "daemon off;"]
