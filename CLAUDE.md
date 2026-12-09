# Auroborn (working name) — Roblox cultivation game

A Roblox game for 8-player servers (7 players + 1 admin "Elder"). Players cultivate through 8 tiers x 10 levels,
fed by two Qi sources: a herb garden and stealing beast eggs from guardians. Each tier has its own aura visuals.
A weekly "Cultivation King" is crowned with a statue in the hub. Robux buys time and style, never tiers.

The approved milestone plan, pacing targets, and decisions live in the repo at `docs/plan/rencana-induk.md`
(original idea summary: `docs/plan/ide-asli.md`). Read it before starting a milestone. Its status table is historical;
the status block at the top of the file gives the state up to M14, and the status text below is current.
Status at the time of writing: M0-M11 code/tools done (M11 = balance simulation + applied tuning Set A, 8-player load test, aura LOD, telemetry, release checklist; everything that needs a published place, real devices, real Robux or user-made assets is listed in `docs/release-checklist.md`); M12 in progress: pacing loopholes closed (rolling offline credit, meditation decay, beast Qi cap), bigger mission Qi, Secret Realm framework + first realm and Season Pass (free+premium, 30 tiers) coded and Studio-tested solo; M12 audited and fixed. M13 (limited-release readiness): responsive UI scale, status hints, mission simulation (mission Qi shortens tiers 7-8 noticeably; 5-seed simulation numbers are noisy, use SEEDS=20), mission Qi now based on level cost at pick time. M13 audited and fixed. M14 (resilience): 2-player Studio tests (harness in tools/studio), cross-system exploit audit and fixes (egg teleport guard, debug entitlement commands Studio-only, profile core-field sanitize). King monthly score counts only activity Qi (meditation, beast, pill, raw herb). M15 (world + gameplay depth, plan at `~/.claude/plans/matangkan-untuk-perancangan-game-atomic-rivest.md`): "Lembah Sekte" map from `Data/WorldLayout` + `WorldMath` (Terrain ground, ring river, 4 nest groves with winding paths, north mountain with Peak pavilion, Realm hollow with invisible barrier, seeded decor), guardian awake/doze cycle, group meditation resonance, Peak multiplier (tier 8, x1.5), sword flight (tier 6, `SetFlying`), beast companion (`SetCompanion`), 3-stage plant visuals, unified Toast + Escape, juice/sound slots/tutorial markers; coded and Lune-tested; owner reviewed M15 in Studio (6 notes). M16 (review follow-up, plan in the same file): plot shows time to harvest, flat grass floor (`Terrain.Decoration` off), hotbar 1-9,0 of bag items (`HotbarMath`), breakthrough triggered from the Breakthrough Pill slot with a server-anchored levitation scene, `UiKit.Theme` design system + right menu column (Lune test scans UI modules for literal colors), jointed primitive beast rigs shared by guardian and companion (`BeastRig`, `BeastRigMath`, client `BeastAnimator`), `Data/Props` for kiosk/stand/furnace/altar/King placeholder; M16.7 = single-player Studio MCP test (world build, plot timer, hotbar keys, levitation + restore, rigs, companion, props proven; `Terrain.Decoration` must be set via Rojo `$properties`, a Script cannot write it; remaining unproven items in `docs/design/m16-review-followup.md`: 2+ players, touch, phone). M3-M10 verified in Studio single player; M8 products only via simulated purchases; Elder admin gate and the King cross-server DataStore only proven in Studio/memory. M18 (merge of the late-pushed `origin/m15-lokal`, branch `m18-gabung-m15-lokal`; rule: main wins, only additive features taken): Secret Realm 2 (Ember Caldera) + Season 2, Agility training track (`Training`), collection album (`Album`), senior blessing (`Blessing`), restyled to `UiKit.Theme` + menu column; Lune/typecheck/selene/stylua/rojo green, Studio and 2-player NOT yet tested, see `docs/design/m18-gabung-m15-lokal.md`. M19 (branch `m19-ui-kelengkapan`, UI/UX completeness; `docs/design/m19-ui-kelengkapan.md`): Settings panel + `Prefs`, redeem codes (list in `src/server/CodesList.luau`), loading screen, gamepad focus, short-screen menu fit; gates green, audited, Studio solo + 2-player harness (11/11) passed; touch/gamepad/phone NOT tested. M20 (branch `m20-celah-gameplay`, `docs/design/m20-celah-gameplay.md`): sword-shape cosmetic kind, Secret Realm 3 + Season 3 data, Spirit Vein anti-AFK rotation, season Stone simulation (`tools/simulate_season.luau`: no-breakthrough player does NOT finish the pass in 28 days; point numbers unchanged, owner decision), sound slots crown/ambient/music; gates green + audited, 2-player Studio harness 14/14 (Vein rotation only unit-tested). M21 (branch `m21-hub-petak`, `docs/design/m21-hub-petak.md`): hub r70 + event space, tori 2.2x, single garden bed per island (`WorldMath.plotGrid`), pilgrim road + 4 shrines. M22 (branch `m22-upgrade-stasiun`, `docs/design/m22-upgrade-stasiun.md`): station upgrades for garden/furnace/altar with Spirit Stones (`Data/Upgrades`, `UpgradeMath`, `StationUpgrade`, profile v2 + migration, furnace batch brew); owner chose the plan garden table although sim (20 seeds) shows Immortal 70.2 days vs 91.8 without upgrades; gates green and audited, Studio/2-player/real DataStore NOT tested. M23-M29 (plan `~/.claude/plans/saya-ingin-ini-menjadi-joyful-rossum.md`, owner-approved 2026-12-08: shaped aura per tier, weekly King, UI 2.0, map M21 + landmarks, store, social): M23 (branch `m23-pondasi-tampilan`) = permanent dusk lighting (`Data/WorldTheme`), LeafyGrass ground (only Terrain Grass grows blades), fewer flowers, texture/icon generator + `Data/Assets` slots (49 PNGs); gates green + audited; Studio NOT tested (dusk readability, LeafyGrass look, bloom on Neon, breakthrough darkening on the darker base are unproven). M24a (branch `m24-ui-2`): HUD layout numbers shared in `UiScaleMath.Hud` (cultivation card with tier medallion top-centre, currency chip beside it, tracker/toast/banner stacked below, action row Harvest/Meditate/Fly above the hotbar), two-column icon menu grid, UI scales up to 1.4 only when the tallest panel still fits, new `UiKit` parts (`icon`, `progressBar`, `setBadge`, `actionButton`, `confirm`, `pop`, `Space`, `keyHint`); gates green + audited (a nesting bug that would have killed the client at require was caught by the audit and now has a test); Studio NOT tested (AutomaticSize action buttons, grid menu, CoreGui chat/player-list overlap, touch sizes unproven). Studio pass 2026-12-08 (solo, desktop 1613x793): all 49 PNGs uploaded and ids filled in `Data/Assets`; dusk retuned in Studio (clock 17.5, pink haze, bloom threshold 1.15); ground back to Terrain **Grass** (LeafyGrass shows brown leaf litter) so the place MUST keep `Terrain.Decoration = false` (Rojo live sync does not write it; set once in Studio, a console warning fires otherwise); event banner now sits above the toast queue; HUD card, chip, action row, icon menu seen working; touch/phone/2-player still unproven. M26a (same branch, shaped aura per tier): `Data/Auras` layer kinds `ring` (textured spinning disc via SurfaceGui), `ribbon`, `fan`, `ghost` (translucent Neon clone of the player's own avatar that mimics its joints; AnimationConstraint joints are rebuilt as Motor6D), `beast` (spirit of the companion species via `BeastRig`), `footstep`, plus `minLevel` (form assembles per level) and `lite` (silhouette at lite LOD); forms: Breath, Qi Vortex, Bagua Formation, Core Sun, Twin Soul, Beast Spirit, Calamity Sword Wheel, Grand Dharma (~40 studs); ground height measured per avatar and rebuilt when HipHeight changes (meditation); gates green, audited and fixed; Studio solo at level 10 for tiers 2-8 seen; NOT tested: levels 1/5, lotus footsteps, other players' view (LOD), 2 players, phone, death, own-camera view with the giant behind; instance estimate ~80-110 per tier-8 player may push 8 tier-8 players past the 3,000 cap in `docs/budgets.md` (unmeasured, owner decision pending). Still to do in M26: level-up world effect, meditation Domain, resonance beams, Peak effect, Mirror Pavilion. M24b still to do: Season track, store cards + prices, hatch reveal, tabs, badges wired to panels, wider literal-colour test. M27a (same branch): King period is now the ISO week in UTC (`KingMath`: keys `YYYY_Wnn`, Monday 00:00 reset; old monthly keys `YYYY_MM` still get a label in the history; profile fields keep the names `monthKey`/`qiGainedMonth`); tests use calendar dates checked against Python `isocalendar`; an unfinalized monthly period at deploy time is never crowned (game unreleased). NOT done yet: coronation ceremony, Mandate aura, leaderstats, Studio/DataStore proof. Merge 2026-12-09: `origin/m22-upgrade-stasiun` (M21 + M22) merged into `m24-ui-2`; conflicts resolved keeping both sides (flower zone = M23 count 36 / spacing 4 at the M21 radius 118-140); gates green, Studio NOT re-tested after the merge (M21/M22 UI on top of the M24a HUD, aura on the M21 world). Open defect from the M21 Studio pass: Terrain surface sits 1.5-2 studs above gameplay Parts (beds, hub floor, shrine bases buried), owner decision pending. HUD review 2026-12-09 (owner: screen centre only for notifications): status card, Stone chip, tutorial tracker and event banner moved to a left column starting at 0.32 of the screen height (`UiScaleMath.leftY`), action buttons are a vertical stack bottom-right (on touch shifted left of the jump button and raised above the hotbar), toast stays top-centre; the M24a description above (top-centre card, action row above the hotbar) is superseded. Tutorial world marker is now a flat dashed white chevron Beam on the ground (texture slot `chevron`, uploaded) with a thin outline on the plot. Gates green, audited, Studio solo desktop seen; NOT tested: touch/phone (jump button and thumbstick clearance are estimates), open chat window height, Fly button in the stack, short desktop windows (menu grid can touch the action stack below ~535 design units of height), 2 players. Shared island 2026-12-09 (branch `pulau-gabungan`, `docs/design/pulau-gabungan.md`): the 8 ring islands and their bridges are gone; ONE shared island lies south of the hub (+Z, below the hub on the playground map) at deck Y -12 in a Terrain lake, holding 8 player yards (`Island_N` models, local contents unchanged, grid from `WorldLayout.islands.columnsX/rowsZ`, facing the centre street) and reached from the hub only by the Grand Stair (`WorldLayout.grandStair`, `WorldMath.stairSteps`, `Props.Paifang/StoneLion/IncenseBurner`); event stage moved to the east of the hub, 5 event lots, `ground.depth` 24. Earlier mentions of 8 islands/bridges/torii per bridge in this file are superseded. Gates green, audited and fixed (retaining wall + invisible barrier where the stair crosses the embankment), Studio solo desktop seen (spawn in yard 1, walk yard <-> hub via the stair, lake ramp, embankment and lake barriers from 6 points); NOT tested: 2+ players, touch/phone, garden/furnace/altar/egg delivery re-run at the new positions. An invisible barrier (`WorldMath.lakeBarriers`, 12 studs high) rings the lake so the mainland cannot jump in; sword flight passes over it. Open owner decisions: yards are 8-16 studs apart so Blessing (30) and breakthrough-bonus (40) radii reach between yards; egg runs are longer (nests north-west, yards south), pacing numbers unchanged. Chinese architecture 2026-12-09 (branch `gaya-tiongkok`, `docs/design/gaya-tiongkok.md`): every roof is a tiled `chineseRoof` with upturned eaves (`Data/Props`), the north torii is now a pailou (`Props.gate`; data key `torii` kept), pavilions/lanterns come from `Props.pavilion`/`Props.lantern`, shrines are roofed, the Realm gate has a stone frame, and the north bridge is an arched stone bridge (`WorldMath.bridgeArc`, rise 4, solid 3-stud balustrade that players can still jump over, 2 piers). Gates green, Studio solo desktop seen (2,368 instances in `Workspace.World`, bridge crossed both ways, balustrade holds a pushed character); NOT tested: 2+ players, touch/phone, prompts re-pressed, 8 players + aura against the 3,000 cap, a guardian chasing onto the arched deck. Deferred: sounds and Blender models replacing the primitives (first two stud-style models exist in `assets/blender/models/`).

## Technology Stack

- **Engine**: Roblox, **Luau** with `--!strict`. Synced into Studio with **Rojo 7.7.1**, served on port **34900**
  (`rojo serve`) into an empty Baseplate. Never connect it to a place that belongs to another project.
- **Tools** (Rokit, `rokit.toml`): Rojo, StyLua, Selene, Lune, luau-lsp. Wally is not installed yet.
- **Version control**: Git, trunk on `main`, `origin` = `git@github.com:lazycoder90/auroborn.git`.
- **Assets**: all made in-house. Models are stud-style Blender builds written as Python scripts in
  `assets/blender/models/<name>.py` (studkit from the `roblox-skills` plugin; Blender 5.3 on Windows runs headless from
  WSL via `tools/blender-run.sh` of the plugin; outputs in `assets/blender/out/`, gitignored, rebuilt on demand). Palette
  and style rules: `docs/art/style.md`; triangle/part budgets: `docs/budgets.md`. Particle textures and UI icons are
  generated by `tools/textures/gen.py` (Python stdlib only) into `assets/textures/` (committed; white on transparent,
  tinted in game) and referenced through the slots in `src/shared/Data/Assets.luau`; a slot with an empty `id` falls back
  to a Roblox built-in texture (icons fall back to text). Uploading them to Roblox needs the owner's approval per batch.

## Layout

- `src/server` -> ServerScriptService.Server, `src/client` -> StarterPlayerScripts.Client,
  `src/shared` -> ReplicatedStorage.Shared.
- Tunable game data lives in `src/shared/Data/` as Luau tables, never inline in logic.
- Pure logic (no Roblox services) goes in modules that `tools/test/run.luau` can load, with tests. Keep remote handlers
  thin: all data mutation (buy, plant, harvest, sell) lives in `src/shared/` pure functions (`ShopMath.purchase`,
  `GardenActions`) so the economy is testable without Studio. A test that cannot fail proves nothing: mutate the code
  under test once and confirm the test goes red.
- `tools/test/` holds the Lune tests, `tools/typecheck.sh` the full type check.

## Verification (run all before calling work done)

```sh
stylua --check src tools        # format
selene src                      # lint
./tools/typecheck.sh            # full Luau type check against the Roblox API (luau-lsp)
lune run tools/test/run.luau    # pure-logic tests: tier pacing, data integrity, cultivation rules
rojo build -o /tmp/x.rbxl       # project builds
```

Then have an independent reviewer (a fresh subagent given only the code location and the scope, not your conclusions)
audit the milestone, and verify its findings before fixing them. These checks do **not** cover visuals or real DataStore
behaviour: say so plainly, and ask the user to check in Studio ("Test > Local Server", 2+ players) or use the Studio MCP
server if connected. Never claim something works that you only type-checked.

## Project Rules

- The **server is authoritative**. Every RemoteEvent/Function is declared in `src/shared/Remotes.luau`; every handler
  validates type, range, state, and rate. Never trust the client.
- Qi is granted **only** through `Cultivation.grantQi`. Player data changes only through `PlayerData.get(player)` on the
  server. `BindableEvent` copies tables: never pass player data through one.
- Robux products live in `src/shared/Data/Products.luau` with `robloxId = 0` until created in the Creator Dashboard.
  A cultivation tier is never sold. Paid random outcomes must show their odds and respect `PolicyService`.
- **Anything a player must not read** (admin UserIds, keys, internal limits) goes in `src/server/ServerConfig.luau`,
  never in `src/shared/` (ReplicatedStorage is readable by every client). A Lune test fails if `AdminUserIds` appears in
  `src/shared`. The admin check lives on the server (`DebugCommands`); in Studio everyone is allowed, so the admin gate
  is only proven once the place runs on a real server.
- Pacing targets (days to finish each tier) are fixed in `src/shared/Data/Realms.luau` and guarded by tests; change them
  only with the user's approval.
- Visuals are data-driven (`Data/Auras.luau`): art is replaced, code is not.

## Skills

Third-party skills for Roblox are in `.claude/skills/` (subset of
https://github.com/gamedev-skills/awesome-gamedev-agent-skills, Apache-2.0; provenance in `.claude/skills/README.md`).
Use `roblox-luau` for code patterns, `roblox-datastores` / `roblox-networking` for persistence and remotes,
`roblox-simulator-economy` for pacing math, `roblox-ui`, `roblox-characters`, `roblox-physics`, and
`roblox-studio-workflow` for evidence of Studio behaviour. Treat their content as guidance to verify against this
project and the official docs, not as authority: upstream states it did not run Roblox Studio.

Own workflow and stud-modelling skills come from the plugin `roblox-skills@roblox-skills`
(https://github.com/lazycoder90/roblox-skills, declared in `.claude/settings.json`, **pinned to tag `v0.1.2`**):
`game-prompt`, `concept-art`, `asset-budgets`, `secrets`, `milestone-loop`, `publish-safety`, `make-skill`,
`blender-setup`, `stud-style`, `stud-modeling`, `blocky-creature`, `roblox-export`, `showcase` (unimplemented). Its
`.mcp.json` declares a Blender MCP server (ahujasid/blender-mcp 1.2, pinned commit, run via `uvx`); the server only
works once the owner installs the vendored addon in Blender and presses Connect, and the addon's online features stay
off. Design sources read by those skills: `docs/game-prompt.md`, `docs/art/style.md`, `docs/budgets.md`. Updating the
plugin = read the diff between tags in the roblox-skills repo, then change `ref`.

## Caveman (terse-voice plugin)

Plugin `caveman@caveman` v4.2.0 from https://github.com/JuliusBrussee/caveman (Apache-2.0), declared at **project scope**
in `.claude/settings.json` and **pinned to tag `v4.2.0`**. It adds 4 hooks (SessionStart, SubagentStart, UserPromptSubmit,
SessionEnd) that make replies terse. Hooks were read before install: Node built-ins only, no network; the installed copy
is byte-identical to the tag. Takes effect after Claude Code restarts in this folder.

- It compresses style, not language: replies stay Indonesian, and an explicit language instruction wins.
- Switch with `/caveman lite|full|ultra`, `/caveman status`, or say "stop caveman" / "normal mode".
- Terse is not incomplete. Verification and audit reports must still state every number, limit, and what was NOT tested;
  never drop a negation to save tokens (the plugin's own rule: clarity beats compression).
- **Never run `/caveman-compress` on `CLAUDE.md`, the plan, or code.** It overwrites the file and sends its text to the
  model provider.
- Deliberately NOT installed: the Caveman CLI, proxy, MCP shrink, and telemetry. The full installer can set
  `ANTHROPIC_BASE_URL` in `~/.claude/settings.json`, routing all Claude Code traffic through a local proxy.
- Updating: read the diff between the pinned tag and the new tag, then change `ref` in `.claude/settings.json`.
- Side effects outside the repo on first real session: state files `~/.claude/.caveman-*` and
  `~/.claude/hooks/caveman-statusline.sh` (a statusline helper; it is only offered, never enabled automatically).
- Remove: `claude plugin uninstall caveman@caveman --scope project`, then delete the `extraKnownMarketplaces` entry.

## Collaboration

- Approval of a milestone plan covers the code it lists in `src/` and `tools/`. Anything outside the plan, and any change
  of design, needs a question first. Show a short draft before writing design documents.
- **Commit** once per finished milestone. **Never push unless the user says so.**
- Third-party code, scripts, and installers are read before they are run; no `sudo` or system-wide permission changes
  without the user's explicit approval.
- A skipped or dismissed question is not an answer: act on nothing and ask again in plain text.
- The user writes in Indonesian; reply in Indonesian. Code comments in this repo are Indonesian; identifiers are English.
