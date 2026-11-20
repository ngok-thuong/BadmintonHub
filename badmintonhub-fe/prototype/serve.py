"""Dev server for the SmashClub prototype — like `python3 -m http.server` but with caching disabled,
so edits to assets/*.css|js show up on a normal reload.

Usage:  python3 serve.py [port]        (default 5500, binds 0.0.0.0 so a phone on the same Wi-Fi can open it)
"""
import http.server
import socketserver
import sys
from functools import partial
from pathlib import Path


class NoCacheHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Cache-Control", "no-store, must-revalidate")
        self.send_header("Pragma", "no-cache")
        self.send_header("Expires", "0")
        super().end_headers()


def main() -> None:
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 5500
    handler = partial(NoCacheHandler, directory=str(Path(__file__).resolve().parent))
    socketserver.TCPServer.allow_reuse_address = True
    with socketserver.ThreadingTCPServer(("0.0.0.0", port), handler) as httpd:
        print(f"SmashClub prototype → http://localhost:{port}  (no-cache)")
        httpd.serve_forever()


if __name__ == "__main__":
    main()
