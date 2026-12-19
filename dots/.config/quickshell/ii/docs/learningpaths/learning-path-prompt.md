Create a complete, working web app for the learning path we discussed in this conversation. Use the full roadmap from our chat as its content (phases, weeks, topics, objectives, exercises, resources, time estimates) and make it as complete and useful as you can for my goal.

The app will be imported into my "Learning Paths" desktop tool, which unpacks it, runs it locally and tracks my progress. It only works if you follow the contract below exactly.

## 1. Deliverable
Just add `manifest.json` directly inside the web app's folder/zip root (no wrapper folder), and package the web app as ONE `.zip` file named `<id>.zip`.
If you cannot create a zip file, output every file in its own code block, each preceded by a line with its exact relative path (for example `File: js/app.js`), so I can save them into a folder myself. Never abbreviate or skip files.

## 2. manifest.json (required, just add this at the web app root)
- "id": lowercase kebab-case, matching ^[a-z0-9-]+$, taken from the topic (for example "rust-basics")
- "name": short human title
- "description": one sentence
- "icon": "icon.svg" (create a simple, tasteful SVG icon file at the zip root)
- "version": 1

Choose the type:

STATIC (default; use this unless I truly need a backend):
{ "id": "...", "name": "...", "description": "...", "type": "static", "entry": "index.html", "icon": "icon.svg", "version": 1 }
- Pure HTML/CSS/JS, or a PRE-BUILT SPA (include the built output; no build step may be required).
- If you use a router, use HASH routing (#/page), because the host only serves files and has no SPA fallback.
- No CDN or external scripts, fonts or images. Everything must be bundled in the zip so it works offline.

DYNAMIC (only if a real backend, database or file uploads are needed):
{ "id": "...", "name": "...", "description": "...", "type": "dynamic", "install": "npm install", "build": "npm run build", "start": "node server.js", "health": "/api/health", "summary": "/api/summary", "icon": "icon.svg", "version": 1, "env": { "DATA_DIR": "{data}" } }
- "install", "build" and "start" are shell commands run in the zip root. Omit "install"/"build" if not needed.
- Avoid native modules where possible (prefer JSON files or a pure-JS or built-in database).
- The server MUST listen on process.env.HOST (127.0.0.1) and process.env.PORT. Never hardcode a port or bind 0.0.0.0.
- Store ALL data (database, uploads, state) under process.env.DATA_DIR, never inside the app folder, so updating the app keeps my progress.
- Run in production mode and serve the built frontend itself.
- GET /api/health returns HTTP 200.
- GET /api/summary returns the summary JSON (see section 3), computed from your stored data.

## 3. Progress API
Summary format (used by my desktop tool to show a progress card):
{ "percent": 0-100, "completed": <number>, "total": <number>, "next": "<title of the next unfinished topic, or 'Completed!'>" }

STATIC apps: the host provides these endpoints. DO NOT implement them. Just call them with RELATIVE URLs (no leading host, no absolute paths):
- GET  /api/state    -> returns the saved JSON, or {} if nothing is saved yet
- PUT  /api/state    -> body: the full progress JSON (checkboxes, notes, timestamps, settings). Keep it under 1 MB, no images or blobs.
- PUT  /api/summary  -> body: the summary JSON above

Required behavior for static apps:
- On load: GET /api/state, then render from it. Show a loading state until it returns.
- On EVERY change (check a box, edit a note, etc.): update state, then save with PUT /api/state (debounce about 400 ms) AND PUT /api/summary with freshly computed values.
- If the API is unreachable (for example the file was opened directly), fall back to localStorage so the app still works. Never crash.
- Wrap all fetch calls in try/catch and show a visible "Saved" or "Save failed" indicator.

## 4. UI (minimum required; anything beyond is up to you)
- Top bar: app name, overall progress bar with percent, and a "Next: <topic>" display that jumps to that topic when clicked.
- Roadmap grouped by phases/modules (collapsible), each topic with a checkbox, short description, objectives, exercises, estimated time and resource links.
- Per-topic notes (autosaved).
- A visible "Saved" indicator showing the last successful save.
- Responsive, readable layout, with a light/dark theme that follows the system.
- Pre-seed the real content from our roadmap. Only include resource links you are confident are real official URLs. Never invent links; if unsure, name the resource without a URL.

## 5. Hard rules
- Relative URLs only. No absolute paths, no symlinks, no "..", no files outside the zip root.
- No external network dependencies at runtime (no CDNs, analytics, web fonts, or third-party APIs).
- No secrets, API keys or .env files. No node_modules in the zip.
- Total zip size under 50 MB.

## 6. Before you answer, verify
1. manifest.json is valid JSON, at the root, with a valid id and a type-matching entry or start.
2. The entry file or server start command works without any extra steps I haven't been told about.
3. Progress persists after a reload (via /api/state or the dynamic app's own storage).
4. The summary is recomputed and saved on every change (static) or served correctly (dynamic).
5. No rule in section 5 is violated.

Then give me: the zip (or the files), and a 3-line summary stating the type chosen, the id, and the main features.
