FROM odoo:17.0

LABEL org.opencontainers.image.title="odoo-app" \
      org.opencontainers.image.description="Custom Odoo 17 image for RKE2 & DevSecOps pipeline" \
      org.opencontainers.image.vendor="DevOps Team"

USER root

# Copy custom addons and default configuration
COPY --chown=odoo:odoo ./addons /mnt/extra-addons
COPY --chown=odoo:odoo ./config/odoo.conf /etc/odoo/odoo.conf

RUN chmod 755 /mnt/extra-addons && chmod 644 /etc/odoo/odoo.conf

USER odoo

EXPOSE 8069 8072

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD python3 -c "import urllib.request; urllib.request.urlopen('http://localhost:8069/web/health', timeout=3)" || exit 1
