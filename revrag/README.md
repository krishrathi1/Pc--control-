# revrag bot (revrag)

Real-time voice and screen desktop control agent built with TypeScript, Node.js, and Electron, supporting Gemini Live, OpenAI Realtime, OpenRouter, and local Whisper.

## Quick Start

Requirements: Node.js 20+ and npm.

```bash
npm install
cp .env.example .env
# Add your API key (GEMINI_API_KEY, OPENAI_API_KEY, or OPENROUTER_API_KEY) to .env
npm run doctor
npm start
```

## Scripts

| Command | Description |
| --- | --- |
| `npm run build` | Compile TypeScript and run postbuild |
| `npm start` | Build and start the Electron desktop app |
| `npm run cli` | Run the CLI |
| `npm run doctor` | Check environment and dependencies |
| `npm test` | Build and run tests |
| `npm run dist:win` | Build Windows NSIS installer (`release/`) |
| `npm run dist:linux` | Build Linux AppImage & tar.gz (`release/`) |
| `npm run dist:mac` | Build macOS dmg & zip (`release/`) |

## Mobile (Android)

The `mobile/` directory contains a Kotlin Multiplatform Android app. See [mobile/README.md](./mobile/README.md) for setup and build instructions.

## License

MIT — see [LICENSE](./LICENSE).
