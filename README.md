# PC Control (revrag bot)

Real-time voice and screen desktop control agent built with TypeScript, Node.js, and Electron, with support for Gemini Live, OpenAI Realtime, OpenRouter, local Whisper, and an Android companion app.

## Project Structure

- `revrag/src/` — Core agent, Electron desktop UI, model providers, platform capture/input, and voice pipeline
- `revrag/native/` — Native platform helpers
- `revrag/mobile/` — Kotlin Multiplatform Android app
- `revrag/scripts/` — Build, launch, and packaging scripts
- `revrag/test/` — Test suite

## Quick Start

Requirements: Node.js 20+ and npm.

```bash
git clone https://github.com/krishrathi1/Pc--control-.git
cd Pc--control-/revrag
npm install
cp .env.example .env
# Add your API key (GEMINI_API_KEY, OPENAI_API_KEY, or OPENROUTER_API_KEY) to .env
npm run doctor
npm start
```

## Scripts

Run from inside `revrag/`:

| Command | Description |
| --- | --- |
| `npm run build` | Compile TypeScript (`tsconfig.json`) and run postbuild |
| `npm start` | Build and start the Electron desktop app |
| `npm run cli` | Run the CLI |
| `npm run doctor` | Check environment and dependencies |
| `npm test` | Build and run tests |
| `npm run dist:win` | Build Windows NSIS installer (`release/`) |
| `npm run dist:linux` | Build Linux AppImage & tar.gz (`release/`) |
| `npm run dist:mac` | Build macOS dmg & zip (`release/`) |

## License

MIT — see [revrag/LICENSE](./revrag/LICENSE).
