import http.server
import os


class Handler(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        path = self.translate_path(self.path)
        if not os.path.exists(path) and "." not in os.path.basename(self.path):
            self.path = "/index.html"
        return super().do_GET()


http.server.ThreadingHTTPServer(("127.0.0.1", 8192), Handler).serve_forever()
