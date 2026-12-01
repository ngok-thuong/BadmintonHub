import http.server
import os

PORT = int(os.environ.get("E2E_WEB_PORT", "8192"))


class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        path = self.translate_path(self.path)
        if not os.path.exists(path) and "." not in os.path.basename(self.path):
            self.path = "/index.html"
        return super().do_GET()


# E2E_BIND=0.0.0.0 lets phones on the LAN open the build (QA stack); default stays local.
http.server.ThreadingHTTPServer((os.environ.get("E2E_BIND", "127.0.0.1"), PORT), Handler).serve_forever()
