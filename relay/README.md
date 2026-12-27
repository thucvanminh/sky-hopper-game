# Sky Hopper — Lightweight WebSocket Relay

Tiny room-code relay server for 2–4 students playing the Godot 4.3 HTML5 export of **Don't Look Down**.

## Run locally (PC or Termux on same Wi-Fi)
```bash
npm install
npm start
# listens on ws://0.0.0.0:8080
```

## Smoke test
```bash
npm test
```

## Free cloud hosting (for itch.io)
Deploy this `relay/` folder as a Node.js Web Service on **Render** (free tier) or **Fly.io** / **Railway**:
- Build command: `npm install`
- Start command: `npm start`
- Health check path: `/health`

Then open your itch.io game or set the relay URL in the Lobby to `wss://<your-service>.onrender.com` (or append `?relay=wss://<your-service>.onrender.com`).
