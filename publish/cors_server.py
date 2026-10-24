from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import os
os.chdir(r"C:\Users\786\community\publish")
class H(SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, HEAD, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "*")
        super().end_headers()
    def do_OPTIONS(self):
        self.send_response(204)
        self.end_headers()
ThreadingHTTPServer(("127.0.0.1", 8765), H).serve_forever()
