# Learning Paths

Local static web-app manager and Quickshell panel for AI-generated interactive learning roadmaps.

## Storage Layout
Everything is stored under `~/.local/share/learningpaths/`:

```text
~/.local/share/learningpaths/
├── registry.json                  # Registered learning paths & assigned ports
└── paths/
    └── <id>/
        ├── app/                   # Extracted static web app (HTML/CSS/JS)
        ├── manifest.json          # Copied from zip root
        ├── state.json             # App progress blob (via /api/state)
        └── summary.json           # Shell UI summary (via /api/summary)
```

Desktop entries are written to `~/.local/share/applications/learningpath-<id>.desktop`.

## Web App Contract
- `manifest.json` at zip root:
  - Static / SPA: `{ "id": "rust-basics", "name": "Rust Basics", "type": "static", "entry": "index.html", "icon": "icon.svg", "version": 1 }` (extensionless routes automatically fall back to `entry` for client-side routers).
  - Dynamic server: `{ "id": "my-app", "name": "My App", "type": "dynamic", "start": "python3 server.py", "icon": "icon.svg", "version": 1 }` (the server must bind `127.0.0.1:$PORT`; `/api/state` and `/api/summary` are handled by the Learning Paths proxy and all other requests are forwarded to `$PORT`).
- `id` must match `^[a-z0-9-]+$`.
- Relative asset paths, no symlinks or path traversal, <= 100 MB uncompressed.
- Persistence via relative API endpoints on `127.0.0.1:<port>`:
  - `GET /api/state` and `PUT /api/state` (arbitrary JSON <= 1 MB)
  - `GET /api/summary` and `PUT /api/summary` (`{ "percent": 0..100, "completed": N, "total": M, "next": "..." }`)

## Testing from Terminal
```bash
SCRIPT="$HOME/.config/quickshell/ii/scripts/learningpaths.py"

# 1. Import the sample zip
python3 "$SCRIPT" import "$HOME/.config/quickshell/ii/docs/learningpaths/sample-learning-path.zip"

# 2. List registered paths
python3 "$SCRIPT" list

# 3. Start server (use --no-open to test headless) and check status
python3 "$SCRIPT" launch rust-basics --no-open
python3 "$SCRIPT" status

# 4. Test /api/state and /api/summary with curl (replace 8800 with assigned port)
curl -s http://127.0.0.1:8800/api/state
curl -s -X PUT http://127.0.0.1:8800/api/state \
  -H 'Content-Type: application/json' \
  -d '{"completedIds":["step-1"]}'
curl -s -X PUT http://127.0.0.1:8800/api/summary \
  -H 'Content-Type: application/json' \
  -d '{"percent":25,"completed":1,"total":4,"next":"Ownership & Borrowing"}'
curl -s http://127.0.0.1:8800/api/summary

# 5. Stop and remove
python3 "$SCRIPT" stop rust-basics
python3 "$SCRIPT" remove rust-basics
```
