#!/usr/bin/env bash
# Builds the public site and serves it on this Mac, to look at before publishing
# (docs/design/release-1.1-final.md, section 26; docs/RELEASING.md, "The website").
#
#   scripts/preview-site.sh [--release] [--no-open] [--port N]
#
#   --release   build as a publishing run does (no --preview), so the policy's draft markers stop
#               it exactly as they would stop a tag's build. Without it the build is
#               `scripts/build-site.py --preview`, which marks its output not for publishing.
#   --no-open   don't open the browser.
#   --port N    serve on port N only. Without it: 8043, or the next free port up to 8052.
#
# Installs the pinned site tools (`npm ci --ignore-scripts` in site/) when site/node_modules is
# missing or older than site/package-lock.json, builds into _site/, and serves that folder on
# 127.0.0.1 only. Return rebuilds; Ctrl-C stops the server. Nothing is added to the pages: they
# are the files the build writes. A missing page is answered with the build's 404.html, as GitHub
# Pages does.
#
# It never publishes: there is no deploy step, no gh or git command that writes, and the server
# listens on the loopback address only. Needs Python 3 and Node (site/.nvmrc).
set -euo pipefail

here="$(cd "$(dirname "$0")/.." && pwd)"
cd "$here"

usage="usage: scripts/preview-site.sh [--release] [--no-open] [--port N]"
release=0
open_browser=1
first_port=8043
last_port=8052
while [[ $# -gt 0 ]]; do
  case "$1" in
    --release) release=1 ;;
    --no-open) open_browser=0 ;;
    --port)
      [[ $# -ge 2 && "$2" =~ ^[0-9]+$ && "$2" -ge 1 && "$2" -le 65535 ]] || { echo "$usage" >&2; exit 2; }
      first_port="$2"; last_port="$2"; shift ;;
    -h|--help) echo "$usage"; exit 0 ;;
    *) echo "$usage" >&2; exit 2 ;;
  esac
  shift
done

if [[ $release -eq 1 ]]; then
  echo "Local preview of the site, built as a publishing run builds it (--release). Nothing here is published."
  build_args=()
else
  echo "Local preview of the site, built with --preview: not for publishing. Nothing here is published."
  build_args=(--preview)
fi

out="$here/_site"
work="$(mktemp -d "${TMPDIR:-/tmp}/preview-site.XXXXXX")"
server_pid=""

stop() {
  if [[ -n "$server_pid" ]]; then
    kill "$server_pid" 2>/dev/null || true
    wait "$server_pid" 2>/dev/null || true
    server_pid=""
  fi
  rm -rf "$work"
}
trap stop EXIT
trap 'echo; echo "Stopped the preview."; exit 0' INT TERM HUP

# The pinned tools: npm ci writes node_modules/.package-lock.json, so a lock file newer than it
# means the tools on disk are not the pinned ones.
if [[ ! -e site/node_modules/.package-lock.json || site/package-lock.json -nt site/node_modules/.package-lock.json ]]; then
  echo "Installing the pinned site tools (npm ci --ignore-scripts in site/)"
  (cd site && npm ci --ignore-scripts)
fi

# Builds into a folder of its own and replaces _site/ only when the build succeeds, so a failed
# rebuild leaves the last good pages being served.
build() {
  rm -rf "$work/build"
  if python3 scripts/build-site.py --out "$work/build" ${build_args[@]+"${build_args[@]}"}; then
    rm -rf "$out"
    mv "$work/build" "$out"
    return 0
  fi
  return 1
}

build || { echo "The build failed; nothing is served." >&2; exit 1; }

# The server: the standard library's file server bound to 127.0.0.1, answering a missing page
# with 404.html. It writes the port it bound to a file once it is listening.
server_code='
import functools, http.server, os, socket, sys

root, first, last, port_file = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]


class Handler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        # A rebuild shows on the next reload.
        self.send_header("Cache-Control", "no-store")
        super().end_headers()

    def send_error(self, code, message=None, explain=None):
        page = os.path.join(root, "404.html")
        if code != 404 or not os.path.isfile(page):
            return super().send_error(code, message, explain)
        with open(page, "rb") as file:
            body = file.read()
        self.send_response(404)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def log_message(self, format, *args):
        pass


def taken(port):
    with socket.socket() as probe:
        probe.settimeout(0.5)
        return probe.connect_ex(("127.0.0.1", port)) == 0


server = None
for port in range(first, last + 1):
    if taken(port):
        continue
    try:
        server = http.server.ThreadingHTTPServer(("127.0.0.1", port), functools.partial(Handler, directory=root))
        break
    except OSError:
        continue
if server is None:
    span = str(first) if first == last else f"{first} to {last}"
    sys.exit(f"No free port on 127.0.0.1 ({span}).")
with open(port_file + ".part", "w") as file:
    file.write(str(server.server_address[1]))
os.replace(port_file + ".part", port_file)
server.serve_forever()
'
python3 -c "$server_code" "$out" "$first_port" "$last_port" "$work/port" </dev/null &
server_pid=$!

for _ in $(seq 1 100); do
  [[ -s "$work/port" ]] && break
  kill -0 "$server_pid" 2>/dev/null || { server_pid=""; exit 1; }
  sleep 0.1
done
[[ -s "$work/port" ]] || { echo "The server didn't start." >&2; exit 1; }
url="http://127.0.0.1:$(cat "$work/port")/"

echo "Serving $out at $url (this Mac only)"
if [[ $open_browser -eq 1 ]]; then
  if command -v open >/dev/null 2>&1; then
    open "$url" || true
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$url" >/dev/null 2>&1 || true
  fi
fi
echo "Press Return to rebuild, Ctrl-C to stop."

while IFS= read -r _; do
  echo "Rebuilding"
  if build; then
    echo "Rebuilt. Reload the page to see it. Press Return to rebuild, Ctrl-C to stop."
  else
    echo "The build failed; still serving the last good build. Press Return to rebuild, Ctrl-C to stop." >&2
  fi
done
# No more input (stdin closed): keep serving until stopped.
wait "$server_pid"
