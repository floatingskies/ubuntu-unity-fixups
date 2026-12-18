#!/usr/bin/env python3
"""Smoke test for the libsoup3 API calls used by unity-lens-photos."""

import json
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer

import gi

gi.require_version("Soup", "3.0")
from gi.repository import Gio, GLib, Soup


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        body = json.dumps({"photos": {"photo": [{"id": "1"}]}}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def fetch(url, cancel=False):
    loop = GLib.MainLoop()
    out = {}
    session = Soup.Session()
    msg = Soup.Message.new("GET", url)
    cancellable = Gio.Cancellable()
    if cancel:
        cancellable.cancel()

    def done(sess, result, data):
        idx, m = data
        try:
            body = sess.send_and_read_finish(result)
        except GLib.Error as error:
            out["error"] = str(error)
            body = None
        else:
            out["body"] = json.loads(body.get_data())
        if not cancel:
            out["status"] = int(m.get_status())
            out["reason"] = m.get_reason_phrase()
        loop.quit()

    session.send_and_read_async(
        msg, GLib.PRIORITY_DEFAULT, cancellable, done, (0, msg)
    )
    GLib.timeout_add_seconds(5, loop.quit)
    loop.run()
    return out


def main():
    server = HTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        url = "http://127.0.0.1:%d/photos" % server.server_port
        result = fetch(url)
        assert result.get("status") == 200, result
        assert result.get("reason") == "OK", result
        assert result.get("body")["photos"]["photo"][0]["id"] == "1", result
        cancelled = fetch(url, cancel=True)
        assert "body" not in cancelled, cancelled
        assert "error" in cancelled, cancelled
        print("libsoup3 smoke test passed")
    finally:
        server.shutdown()


if __name__ == "__main__":
    main()
