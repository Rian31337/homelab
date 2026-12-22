"""Tiny trigger proxy for the 'ghostfolio-xtb-import' Jenkins job.

Runs on the same host as Jenkins (10.10.10.97), holds the Jenkins
credentials server-side, and exposes a plain GET endpoint that anyone
on the LAN (via Homepage bookmark / Caddy) can hit to start the job -
without needing to log into Jenkins or expose its credentials to the
browser.
"""
import base64
import http.cookiejar
import http.server
import json
import os
import urllib.error
import urllib.request

JENKINS_URL = os.environ.get("JENKINS_URL", "http://jenkins:8080")
JENKINS_USER = os.environ["JENKINS_USER"]
JENKINS_PASS = os.environ["JENKINS_PASS"]
JOB_NAME = os.environ.get("JOB_NAME", "ghostfolio-xtb-import")

# Jenkins' crumb is bound to the session cookie handed out when the crumb was
# issued, so the follow-up build POST must reuse that same cookie or Jenkins
# rejects it with "No valid crumb was included in the request" even though
# the header is present and correct.
_opener = urllib.request.build_opener(
    urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar())
)


def basic_auth_header():
    token = base64.b64encode(f"{JENKINS_USER}:{JENKINS_PASS}".encode()).decode()
    return f"Basic {token}"


def get_crumb():
    req = urllib.request.Request(
        f"{JENKINS_URL}/crumbIssuer/api/json",
        headers={"Authorization": basic_auth_header()},
    )
    with _opener.open(req, timeout=10) as resp:
        data = json.load(resp)
        return data["crumbRequestField"], data["crumb"]


def trigger_build():
    field, crumb = get_crumb()
    req = urllib.request.Request(
        f"{JENKINS_URL}/job/{JOB_NAME}/build",
        method="POST",
        headers={"Authorization": basic_auth_header(), field: crumb},
    )
    with _opener.open(req, timeout=10) as resp:
        return resp.status


PAGE_OK = """<html><head><meta charset="utf-8"><title>Import XTB</title></head>
<body style="font-family: sans-serif; text-align:center; margin-top: 20vh; background:#111; color:#eee;">
<h1>Import XTB uruchomiony</h1>
<p>Sprawdz postep w Jenkinsie: <a href="https://jenkins.example.com/job/ghostfolio-xtb-import/" style="color:#6cf;">ghostfolio-xtb-import</a></p>
</body></html>"""

PAGE_ERROR = """<html><head><meta charset="utf-8"><title>Blad</title></head>
<body style="font-family: sans-serif; text-align:center; margin-top: 20vh; background:#111; color:#eee;">
<h1>Blad uruchamiania importu</h1>
<pre style="white-space:pre-wrap; max-width:600px; margin:0 auto; text-align:left;">{error}</pre>
</body></html>"""


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/healthz":
            self.send_response(200)
            self.end_headers()
            self.wfile.write(b"ok")
            return
        try:
            trigger_build()
            body = PAGE_OK
            status = 200
        except Exception as e:
            body = PAGE_ERROR.format(error=str(e))
            status = 500
        self.send_response(status)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.end_headers()
        self.wfile.write(body.encode())

    def log_message(self, format, *args):
        pass


if __name__ == "__main__":
    server = http.server.HTTPServer(("0.0.0.0", 8082), Handler)
    server.serve_forever()
