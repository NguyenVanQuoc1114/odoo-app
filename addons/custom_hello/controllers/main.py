from odoo import http
from odoo.http import request


class CustomHelloController(http.Controller):
    """Health and verification endpoint for custom addons."""

    @http.route("/custom/ping", type="http", auth="public", methods=["GET"], csrf=False)
    def ping(self, **kwargs):
        return request.make_json_response(
            {
                "status": "ok",
                "module": "custom_hello",
                "message": "Odoo DevSecOps custom addon is active",
            }
        )
