FROM odoo:17.0

ARG http_proxy
ARG https_proxy
ARG HTTP_PROXY
ARG HTTPS_PROXY
ARG no_proxy
ARG NO_PROXY

LABEL org.opencontainers.image.title="odoo-app" \
      org.opencontainers.image.description="Custom Odoo 17 image for RKE2 & DevSecOps pipeline" \
      org.opencontainers.image.vendor="DevOps Team"

USER root

# Patch OS-level security vulnerabilities (CVEs) and rtlcss source-map-js (CVE-2026-93749)
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get upgrade -y \
    && rm -rf /var/lib/apt/lists/* \
    && rm -rf /usr/local/lib/node_modules/rtlcss/node_modules/source-map-js \
    && mkdir -p /usr/local/lib/node_modules/rtlcss/node_modules/source-map-js \
    && curl -fsSL https://registry.npmjs.org/source-map-js/-/source-map-js-1.2.2.tgz \
       | tar -xz --strip-components=1 -C /usr/local/lib/node_modules/rtlcss/node_modules/source-map-js

# Copy custom addons and default configuration
COPY --chown=odoo:odoo ./addons /mnt/extra-addons
COPY --chown=odoo:odoo ./config/odoo.conf /etc/odoo/odoo.conf

RUN chmod 755 /mnt/extra-addons && chmod 644 /etc/odoo/odoo.conf

USER odoo

EXPOSE 8069 8072

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD python3 -c "import urllib.request; urllib.request.urlopen('http://localhost:8069/web/health', timeout=3)" || exit 1
