#!/usr/bin/env python3
# Minimal stdio language server. On start it records its own cgroup so a test can read it.
import sys, json, os
here = os.path.dirname(os.path.abspath(__file__))
open(os.path.join(here, "lsp_cgroup.txt"), "w").write(open("/proc/self/cgroup").read())
def read():
    n = 0
    while True:
        line = sys.stdin.buffer.readline()
        if not line: return None
        line = line.decode().strip()
        if line == "": break
        if line.lower().startswith("content-length:"): n = int(line.split(":")[1])
    return json.loads(sys.stdin.buffer.read(n)) if n else None
def send(o):
    b = json.dumps(o).encode(); sys.stdout.buffer.write(b"Content-Length: %d\r\n\r\n" % len(b) + b); sys.stdout.buffer.flush()
while True:
    m = read()
    if m is None: break
    if m.get("method") == "initialize":
        send({"jsonrpc":"2.0","id":m["id"],"result":{"capabilities":{"textDocumentSync":1}}})
    elif m.get("method") == "shutdown":
        send({"jsonrpc":"2.0","id":m["id"],"result":None})
    elif m.get("method") == "exit":
        break
    elif m.get("id") is not None:
        send({"jsonrpc":"2.0","id":m["id"],"result":None})
