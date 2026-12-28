"""Stands in for the Claude API in tests: checks the request, then streams a fixed answer in small pieces."""
import json
import time
from http.server import BaseHTTPRequestHandler, HTTPServer


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["content-length"])))
        assert self.headers["x-api-key"] == "sk-ant-test" and self.headers["anthropic-version"]
        self.send_response(200)
        self.send_header("content-type", "text/event-stream")
        self.end_headers()
        words = f"You said **{body['messages'][-1]['content']}**, and this came back in pieces.".split(" ")
        deltas = [{"type": "content_block_delta", "index": 0, "delta": {"type": "text_delta", "text": w + " "}} for w in words]
        for event in [{"type": "message_start", "message": {}}, *deltas,
                      {"type": "message_delta", "delta": {"stop_reason": "end_turn"}}, {"type": "message_stop"}]:
            self.wfile.write(f"event: {event['type']}\ndata: {json.dumps(event)}\n\n".encode())
            self.wfile.flush()
            time.sleep(0.05)


HTTPServer(("127.0.0.1", 8787), Handler).serve_forever()
