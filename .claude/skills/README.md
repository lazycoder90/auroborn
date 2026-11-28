# Third-party skills (subset)

Source: https://github.com/gamedev-skills/awesome-gamedev-agent-skills (Apache-2.0), commit `c6ca6c4`, copied 2026-11-28.
License and notice: `AGSK-LICENSE`, `AGSK-NOTICE`. Files are unmodified except that each skill's `agents/` folder
(OpenAI Codex metadata, unused by Claude Code) was left out.

Included: `router`, `roblox-luau`, `roblox-datastores`, `roblox-networking`, `roblox-physics`, `roblox-characters`,
`roblox-ui`, `roblox-studio-workflow`, `roblox-simulator-economy`, `save-systems`, `game-feel`, `game-ui-ux`,
`performance-optimization`.

Treat the content as guidance to verify, not authority: the upstream's own results state Roblox Studio was not run.
Review `roblox-simulator-economy/scripts/*.luau` (Lune; read one local JSON file, no network, no writes) before changing them.
To remove: delete these folders. To update: re-copy from upstream and re-review the diff.
