# Idle Groundworks Tycoon

A portrait construction idle game by BreakGod Studios. Start with a shovel at 18 Bramble Lane and build up a crew, a fleet and a company headquarters. Work by tapping or holding the site, then let the crew earn pounds and move the job forward automatically.

## Run locally

Use **Godot 4.3 stable** with the Compatibility renderer. Open `project.godot` in Godot and press **F6** from `main.tscn` or **F5** from anywhere. Desktop mouse and mobile touch use the same game controls.

On Linux x86-64, the repository installer downloads the official editor and single-threaded web templates, verifies their SHA-512 digests and writes a local launcher. It requires Bash, curl, unzip and GNU coreutils.

```sh
bash tools/setup-godot.sh
.runtime/godot-4.3/godot --editor
```

On other platforms, install [Godot 4.3 stable and matching export templates](https://godotengine.org/download/archive/4.3-stable/) and substitute your Godot executable in the commands below. Browser saves use IndexedDB and are stored per browser profile and origin. Use a regular tab in an up-to-date browser with WebGL 2 and local site storage enabled. The native editor build uses Godot's per-user data folder.

## Beta 0.1 playtest

Use a regular portrait browser tab on a phone. Keep the same device, browser and site address for the whole test. Clearing site data also removes the local backup. There is no cloud sync. Keep only one tab open per device.

1. **First shift** — Tap the site to earn £1 per tap, then hold it. Buy a sharp shovel for £23, hire Alfie for £135 and check that the balance grows when you stop tapping.
2. **Come back** — With Alfie working, put the phone to sleep for at least a minute. Check the return summary, close it and refresh. You should keep the earnings without receiving the same shift twice.
3. **Try a later site** — Use Settings → Practise a contract. Try Mill Lane Car Park. Tap the event that appears, change camera, then use Finish stage to reach Zone 3. Purchase a road roller in Machinery. Try a staff hire and a cash reserve under Company. Leave with Practice · Exit. The campaign should only have earned its normal offline pay.
4. **Send feedback** — Settings → Report a bug shows the version, contract and stage. Send a screenshot to Sam with the device, browser, taps and expected result, or open the public GitHub issue form. Check for personal details before submitting. Include whether this happened in practice or the campaign.

The beta covers 30 houses and six car park zones. Practice starts with a separate funded company. Its stage skip and purchases cannot be used in the campaign. Offline work and ad rewards do not run in practice. The remaining contracts in the catalogue are future content.

## Play the campaign

- Follow the new-save tutorial and buy a sharp shovel and your first apprentice. Tap a house or its number to zoom in. Select Estate to see all six properties again, or Active job to return to the crew. The same controls work for parking zones. Tap or hold on the road or in the working crew’s close-up to earn money. The separate Upgrades tab groups tools, staff, job improvements and equipment, with level and affordability indicators and ×1, ×10, ×100 and MAX buy options.
- Open the Bramble Lane, Rowan Close, Foxglove Road, Hawthorn Mews and Larch Avenue briefs in Contracts to plan each garden, driveway, drain, patio and extension. Follow the orange pipes as they go in, then look for covered chambers after restoration. On patio jobs, edging, aggregate and slabs appear in sections. On extension jobs, the footings, blockwork and floor slab come first, followed by walls and roofing. Each signed-off house earns a small cash bonus and leaves a milestone in the briefs.
- Complete Garden Clearance, Driveway, Garden Drainage, Patio and House Extension. Each estate has six houses. Finish that contract’s full stage list at each house in order, then confirm the next contract to move the company. Then open Chapter 2 with Mill Lane Car Park, a commercial site with six work zones. Excavate, lay aggregate, compact, surface, and paint each zone. The first painted bay is a company milestone. The road roller unlocks in Zone 3. Contracts also lists the 24 future jobs.
- Buy and upgrade machinery from the company fleet. Qualified employees are assigned automatically when available. The Company menu tracks milestones, each worth 1% additional work output from Patio onward.
- Develop six headquarters tiers from the garden shed through the site cabin, office, construction yard, machinery depot and corporate HQ. Company has separate HQ, Upgrades, Staff, Stats and Goals screens. Name your business and select a company colour for signage, plant markings and company vehicles.
- Hire and upgrade office staff. The accountant comes with the small office; recruitment, plant and site automation expand with later HQ tiers. Automatic purchasing spends only the selected share of new earnings and never crosses the configured cash reserve. Choose purchase categories or switch it off entirely. Automation runs only while the game is open.
- Permanent investments are grouped into Workforce, Machinery, Finance, Automation and Offline progression. New investments have headquarters prerequisites; all original prices and per-tap/hold earnings remain unchanged.
- Workers accrue offline progress at reduced efficiency, up to eight hours by default. Night shift upgrades raise the limit to 24 hours. Offline work ends at contract sign-off.
- Find Alfie, fix a broken digger, rally the crew at tea break, grab the last biscuit, retrieve a cone or find the van key. Settings include music and effects levels, reduced motion, tutorial restart and confirmed save reset. There are no ad buttons or paid purchases in this beta.

## Company upgrade and save details

The five headquarters expansion prices are £950, £6,800, £55,000, £240,000 and £1,200,000. Each tier adds 10% work output. Staff and upgrade costs and caps are configurable in data/upgrades.json; the final three tiers are intentionally long-term goals. Office staff bonuses are modest and additive. Goals award the existing 1% work bonus from Patio onward. Fleet units count each purchased machine level, consistent with the production model.

Save schema 5 adds lifetime earnings (all credited payments), hire count, physical quantities, work units, active play time, offline earnings, identity and automation controls. Versions 1–4 are migrated without resetting balances or progression. Unknown historical statistics are explicitly marked partial; known lifetime contract revenue and current hires are retained. Offline earnings include stage and contract bonuses. Every successful save attempts to update a second local copy. Damaged primary saves can recover from the mirror. Incompatible saves are protected until a confirmed reset.

## Progress and sign-off

The plot changes in sections as the crew works. Each tap on the worksite earns £1 and advances the job. Holding starts with a £1 tap, then repeats work at the usual hold rate and payout. Each manual action adds a share of crew productivity. Sign-off records construction pay including bonuses, workers present and machinery bought during the job. Old saves keep their balances, purchases and progress. Legacy single-house contracts resume at the saved stage and work percentage on House 1. Earlier contract sign-offs still count. New saves remember the active house as well as the stage and workload.

Tune production, cash rates, prices, workload, bonuses, offline efficiency and event rewards in `data/balance.json`. Hold-repeat, worker and machinery earnings are 15% higher than the previous balance, including worker and machinery earnings while offline. The contract and upgrade catalogues supply base workloads and prices. Capped overnight improvements stop accepting purchases when no further benefit is available.

The repeatable headless run measures sustained hold income, excluding individual tap rewards. It holds through the first stage, then alternates between manual work and automation. It buys a fixed sequence of upgrades as funds allow, with no events or ad rewards. In that run the first shovel upgrade arrives at 1:40, the apprentice at 6:33, the first stage at 13:57 and the first equipment purchase (wheelbarrow) at 41:54. With the six-house scope, simulated sign-off takes about 6h 02m for Garden Clearance, 13h 01m for Driveway, 37h 02m for Garden Drainage, 80h 15m for Patio 157h 56m for House Extension and 67h 54m for Car Park, measured from the start of each estate. In the same run, the first driveway signs off after 1h 34m and the first drainage property after 3h 54m. The first patio signs off after 8h 28m and the first extension after 17h 03m. Trial Bay signs off after about 43 minutes. These are simulation times with a fixed purchase order and periodic manual work. Active play, different upgrades and offline efficiency change actual pace.

## Test and export

```sh
.runtime/godot-4.3/godot --headless --editor --import --quit
.runtime/godot-4.3/godot --headless --quit-after 20
for suite in tests/*_test.gd; do .runtime/godot-4.3/godot --headless --script "$suite" || exit 1; done
mkdir -p build/web
.runtime/godot-4.3/godot --headless --export-release Web build/web/index.html
python3 -m http.server 4173 --directory build/web
```

Open `http://localhost:4173/` using an up-to-date WebGL 2 browser. The headless suite covers the campaign, economy, accountant, events, saves, offline settlement, all headquarters tiers, office purchases, cash reserve, company settings and statistics, and the main scene's input path. Serve the export over HTTP so the browser can load the game files. Single-threaded web export supports static hosting without cross-origin isolation headers.

## GitHub Pages

1. In the GitHub repository, set **Settings → Pages → Build and deployment → Source** to **GitHub Actions**.
2. The workflow runs the game tests and checks the mobile export in Chromium and WebKit under a Pages-style subpath before uploading the web artifact. A push to `main` after merge automatically deploys through the `github-pages` environment. If a previous deployment failed before Pages was enabled, rerun it or use **Run workflow** from `main`.
3. Check the Actions deployment result and open the published site. The expected URL is [sambreakgod.github.io/idle-groundwork-tycoon](https://sambreakgod.github.io/idle-groundwork-tycoon/).

Android export requires the matching full templates, Android SDK and signing configuration. iOS export requires the matching templates, macOS, Xcode and an Apple team. Export presets supply the bundle identifiers and the project specifies portrait orientation.

## Extend the game

- `data/contracts.json` holds the complete campaign list and playable stage definitions. A stage specifies its name, starting and resulting terrain, work, payout, activity and display quantity. Machinery and specialists list their strongest activities in `data/upgrades.json`. Extend the cached terrain in `scripts/plot.gd` and animated actors in `scripts/site_view.gd`.
- `data/upgrades.json` and `data/events.json` define costs, growth, unlocks and event timing. Economy, production, contracts, offline progress, persistence, events, audio and presentation live in separate GDScript modules.
- The current artwork combines illustrated sprites, AI-generated house, meadow and interface artwork and procedural vector art, with synthesised sound effects and music. Contractor and stage variety, animation depth and the difficulty curve are the next areas to tune with player feedback.
- The browser checks use desktop engines with mobile viewport and input emulation. Check real iPhone Safari and Android Chrome before release. Linux WebKit can report a known Godot framebuffer blit error. The smoke test checks that the site renders and stays playable while continuing to fail on other browser errors. Native packages require separate device and signing validation. The browser build uses local storage through Godot, so clearing site data removes the save. Ads are simulated.
