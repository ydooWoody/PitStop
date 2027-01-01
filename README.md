# PitStop v1.1.3

PitStop is one Openplanet plugin for **TrackMania² (ManiaPlanet)** and **Trackmania Turbo**. Version 1.1.1 returns you to your original TM2 title automatically when you [refresh the editor inventory](#refresh-editor-inventory-in-tm2-experimental). ManiaPlanet stays open. The shortcut runs entirely in PitStop.op.

**Quiet console by default (1.1.2):** PitStop still updates its frame pacing, load timings, counters and progress panels. Routine messages no longer fill the console. To capture detailed timings for profiling, enable **Openplanet Settings > PitStop > Diagnostics > Verbose console diagnostics** before the run. Warnings remain visible regardless of this setting.

## Quick install

1. Close the game. Copy **PitStop.op** to the matching folder below. Keep the filename unchanged and replace the previous copy.
2. Launch normally and open **F3 → Plugins → PitStop**. The plugin works without any launch scripts.
3. For read-ahead and live indexing, extract the full ZIP and launch with **Start TM2.cmd** or **Start Turbo.cmd**. Keep the helper files together.

| Game | Openplanet plugin folder | Optional helper |
| --- | --- | --- |
| TM2 | `%USERPROFILE%\Openplanet4\Plugins` | Steam or standalone ManiaPlanet |
| Turbo | `%USERPROFILE%\OpenplanetTurbo\Plugins` | Ubisoft or Steam |

**Use your usual installation.** Open **Start TM2.cmd**. The helper checks Windows registrations and Steam libraries and prefers a single installation with Openplanet.dll. If several qualify, type the number beside the one you normally launch. If yours is missing, choose 0 and browse to ManiaPlanet.exe. Use **Choose TM2.cmd** to change the selection at any time. Turbo has its own **Choose Turbo.cmd**. Explicit choices are saved in each game's PluginStorage\PitStop\installation.txt. If the folder disappears, the helper checks again.

**The entry point and destination are separate.** For example, select your Steam Stadium installation once and use **Start Lagoon.cmd** to request an available Lagoon title pack. There is no need to install all four Steam games. The title shortcuts require the requested pack in your ManiaPlanet Packs folder. Install Openplanet for the copy of the game you actually use. The helper does not install it or grant access to other titles.

**Upgrading from an older helper** — extract the complete ZIP to a new folder and use the new launchers. Replacing just the .op leaves old helper scripts unchanged.

**What to expect.** TM2 can reuse unchanged editor catalogs. Hold Shift during Refresh for a full scan. Turbo keeps native refresh and its experimental texture option is off by default. Graphics changes require a button press. Timings depend on the game, disk cache and server. A consistent cold-start or multiplayer speedup has not been established.

## Start here

**Turbo startup** — Start Turbo.cmd reads parts of the base title, update and two core archives while Ubisoft starts. This optional pass has a 192 MiB cap, a 1.8 second scheduling budget and requires 3 GiB of available RAM. Cached test reads completed successfully. Cold-start savings have not been measured.

**Turbo textures (experimental, off by default)** — In F3 → Plugins → PitStop, enable preloading, play a local solo map and return to the menu. PitStop saves names of resident DDS files for a recognized environment. On a later launch it can request up to 96 missing textures (512 MiB total) from that environment, one per menu frame. Hold Shift in the menu to skip. This can consume memory and disk bandwidth. Neither a replay speedup nor an end-to-end Turbo map switch has been verified.

**Turbo profiling** — Use Profile Turbo.cmd for startup or Profile running Turbo.cmd during play. Results go to OpenplanetTurbo/PluginStorage/PitStop. The profiler follows the game through Ubisoft launcher handoff. Browser CPU timing is approximate. A gap ending within 1.2 seconds of a confirmed process exit is tagged NearExit so a quit prompt is easier to distinguish from a stall.

**Measured on Lagoon A01 after switching from Canyon** — With 6.5 seconds in the Lagoon menu on each warm run, the time from requesting the map to entering play was 2.181 s with preloading, 3.471 s without it and 2.169 s with it again. The game read 115, 347 and 99 MiB respectively after the request. Preloading moves work into the menu. These times exclude navigating Stations, title startup and menu time. The test used a local map and does not predict cold startup or multiplayer performance.

**TM2 title switches** — Preloading now starts again when you switch titles, including returning to an earlier title. On community titles, PitStop uses a recognized base title or the last supported environment you played there. It remembers up to 24 title IDs and environment names locally when you return to the title menu after solo play. Mixed titles may load a different environment next time. The existing Shift override skips a visit.

**Investigate browser stutters** — With F3 open, use **Plugins → PitStop → Frame pacing and ManiaLink** to compare the last two-second window of race updates, visible ManiaLink and a hidden active page. Each row shows update rate, gaps over 16 ms and the longest gap. Loading screens are excluded. Ctrl+F7 brings up the game's own profiler. PitStop only closes a page on a button press. This can discard unsaved input.

For desktop browser activity, run **Profile running TM2.cmd** during play for a 15-minute capture or **Profile TM2.cmd** at startup for eight minutes. After capture, see **frames-*.csv** under **Openplanet4/PluginStorage/PitStop**. Samples cover state changes, gaps of 50 ms or more and periodic baselines. **PeakMs** is the worst game update gap. **PeakBrowserCpuMs** and **PeakWebViewCpuMs** are aggregate CPU time around it, in a window of **PeakWindowMs**. Several cores can contribute at once. These are approximate overlaps, with CPU totals sampled about four times per second. Neither GPU contention nor causation can be inferred. The helper checks common browser process names and reports Edge WebView2 separately. No addresses, page contents or tab titles are collected. Normal launchers skip browser profiling.

**Go straight to a local TM2 map once** — Open PitStop in the correct title menu, choose **Maps only**, search and press **Next launch** beside the desired map. On your next normal start, choose your profile as usual. PitStop requests the map as soon as the title is ready. This skips browsing and does not wait for texture preloading. On Lagoon A10 the immediate request took 5.80 seconds in two connected tests. Starting from an already warm menu can give a shorter load screen.

**Go straight to a regular server once** — After visiting the server, return to the menu and use **Startup and server shortcuts → Save last server login**. Choose **Join next launch** or **Spectate next launch**. Start normally and use Connect. PitStop requests the normal join dialog from Stations. It stores no server password. Only choose a server you want to revisit.

Both options are off by default, share a single slot and leave your preferred startup title unchanged. Use **Clear next launch** to remove a selection. Hold Shift before profile selection to skip it. A conflicting title-specific launcher or an existing game startup destination takes precedence. Missing files, conflicting game activity, blocked menus or offline server requests can cancel the shortcut. Openplanet stores these settings locally. Close normally so it can save changes.

**Cold-start helper** — Launch with **Start TM2.cmd** or a title launcher for optional disk read-ahead. They now share up to 20 workers among replay, map and cache headers. The Turbo launcher uses six. If your disk struggles under parallel reads, lower the worker count using `powershell -NoProfile -ExecutionPolicy Bypass -File .\Start.ps1 -Game TM2 -ReadAhead -Workers 6`. The plugin by itself cannot start reads before Openplanet loads.

The old queue read all 15,101 replays before starting maps. On the same 24,013 local files with a simulated 45 ms stall every tenth read, the old 10-worker passes took 13.74 seconds and the mixed 20-worker queue took 7.05 seconds. The first map read started after 2 ms instead of 8.47 seconds. Actual cold-launch improvement remains unverified. The helper overlaps game startup, so these times cannot be subtracted from the game's loading time.

The delays panel reports stretches over two seconds when the game showed pending master server requests during startup. Consecutive requests can appear as one stretch. These observations do not establish which service caused the wait. The plugin samples status flags only and leaves account and network settings alone.

**TM2 first-map loading** — Enabled by default in the single .op. PitStop asks the game to load textures while you browse a supported title menu. You can play immediately. It starts submitting requests after 1.7 seconds in that menu, once per frame. Launching early leaves less time for the game to finish. There is no extra countdown or background race.

Lagoon includes a list of 120 texture names observed on A10. For Canyon, Valley and Stadium, PitStop learns names that remain loaded after a map when you return to the title menu. It uses that list on a later visit, when available. The files live under Openplanet4/PluginStorage/PitStop/textures-ENV.txt. They contain no game assets. Delete a list with the game closed to relearn it.

PitStop attempts one environment per title visit. It stops submitting requests if you leave the menu, launch a map, hold Shift or turn off **Preload first-map textures in the title menu**. Requests already given to the engine can continue. Each pass is limited to 144 files, 1,152 MiB of declared file sizes and six seconds of scheduling. A request that takes at least 12 ms stops further submissions. These limits do not cap actual RAM or VRAM use. Disable preloading if memory pressure or extra disk activity causes stutters. Graphics quality is unchanged.

**Switch local maps in TM2 and Turbo** — in a title, open **F3 → Plugins → PitStop → Maps only** and press **Play**. During that solo run you can reopen PitStop, search and press **Switch**. If you started from **Maps and replays**, the switch list searches only maps and skips replay rows. Returning to the menu restores the full library and keeps your search text. This ends the current run, returns to the title and requests the next map when the menu is ready. Choose a compatible map for the active title. The game may reject incompatible maps. Use the normal menu if you need to save a replay before leaving.

Switch is available only for local solo runs launched through PitStop. Multiplayer, campaigns launched from the game, and editors retain their existing controls. PitStop does not launch a warmup race in the background.

**Single-file install** — copy PitStop.op into the Plugins folder under Openplanet4 or OpenplanetTurbo, then launch normally. Open **F3 → Plugins → PitStop**. Choose **Maps only** to skip the replay folder entirely, or **Maps and replays** to search both. Reload to pick up changes. These standalone scans list file paths on demand and process the results across frames. Folder enumeration can still cause a pause. The standalone build needs no helper, installer or external service.

In TM2, open **F3 → Plugins → PitStop → Startup and server shortcuts → Start in this title** in the title menu. For installed Lagoon, Canyon, Stadium and Valley packs, PitStop now asks the game to enter the title directly after profile selection. Back still leads to Stations. Custom titles use the Stations shortcut. A title-specific launcher overrides the saved choice. PitStop leaves an existing game startup title or protocol link alone. Hold Shift before connecting to cancel a pending startup request for one launch, or choose **Reset to Stations** to clear the saved choice. The default remains Stations.

After visiting a regular server, you can save its login locally and use **Join saved server** or **Spectate**. No passwords are stored. These shortcuts use the normal game connection and loading screens.

**Optional helper** — use the launchers for reads before Openplanet starts, live file watching and fast validation of unchanged lists.

Use **Start TM2.cmd** for normal startup. **Start Lagoon.cmd**, **Start Canyon.cmd**, **Start Stadium.cmd** and **Start Valley.cmd** request a specific title after connecting. **Start Turbo.cmd** launches Turbo. Keep all scripts and C# files together.

Each launcher runs a session-only watcher alongside the game. It builds a newest-first list of local replay and map paths, then listens for changes. It exits shortly after the game closes. No packs, saves, maps or replays are relocated.

## Refresh editor inventory in TM2 (experimental)

**TM2 saved map shortcut (1.1.3).** After saving, choose **Remember saved map** in PitStop and check the displayed path. Exit the editor yourself. From the original title menu, expand **Refresh editor inventory** and choose another installed title. PitStop requests Back once and waits for the original Stations card before starting the same round trip. If needed, go to Stations manually. After returning, check the path and choose **Reopen saved map** to request the on-disk version in the native editor. The shortcut lasts only for this session. If the file is unavailable or the game declines the request, open it through the normal menus. PitStop never saves, closes or overwrites a map. Leaving ends the undo session.

The title timer includes prompts. The separate editor timer starts on **Reopen saved map** and ends at the first editor-ready signal. Neither timer proves the picker is ready or that a changed model loaded. Check the item visually. **Same-name changes can stay cached.** In a Stadium test a curve overwritten with checkpoint data still appeared under curves. A fresh filename with the same checkpoint data appeared under checkpoints and could be placed, undone and redone. A newly added item was selectable and a removed item disappeared from its previous slot. Existing placements, embedded assets and same-name item model replacement are unverified. A file rescan followed by a 1.48 s same-title reopen missed the new item.

**Local comparison on one disposable Stadium map via Lagoon.** The released 1.1.2 Stations route took about 26 s to return to Stadium and 77 s from Via Lagoon to a visible item. The candidate took about 24 s from the Editors menu to Stadium, 2.47 s from Reopen to editor ready (2.07 s peak update gap), and 41 s from Via Lagoon to a visible item. Both included the optional Stadium update prompt, answered with **Update Later**. The end-to-end times include remote operation. The first run also included editor help and a detour through macroblock mode. This single warm comparison primarily demonstrates fewer menu steps. It does not establish an engine speedup. Both routes ran in one ManiaPlanet process without a PitStop launcher.

Run `node test-assets.cjs` for simulated menu, cancellation and path checks. The following instructions describe the released Stations route.

Finish copying all your items before starting. One refresh covers the batch and requires two title loads. If the picker is missing a new item, **save the map and exit the editor yourself**. Return to the Stations screen with your original title still loaded. PitStop never closes or saves a map. Leaving the editor ends the undo session.

1. Open **F3 → Plugins → PitStop → Refresh editor inventory**. Check the displayed title and choose **Via** for another official TM2 environment you have installed.
2. Close F3 to see any game prompts. PitStop leaves the temporary title menu automatically and requests your original title by ID at Stations. If the temporary menu stays open and PitStop suggests **Back**, click it once. **Escape** cancels automatic return. Use **Stop automatic return** to cancel pending navigation. This does not interrupt a title load already in progress.
3. Reopen your saved map and check the picker. Completion reports the title menu being ready. PitStop cannot verify each model or replace placed or embedded items. If the two-minute window expires, return to the original title manually.

**While mapping**, PitStop also offers **Rescan Items and Blocks**. This requests a [file tree rescan](https://openplanet.dev/docs/api/Fids/UpdateTree) without touching the map. It did not rebuild the Stadium picker in testing. Skip this step if you are using the Stations shortcut. **Compare files** separately counts GBX additions, modifications and removals since the last successful comparison per folder. Run it once before replacing files and again afterward. A detected change at an existing path keeps a warning visible for the rest of the plugin session. This checks disk metadata only. Try a new placement before relying on a replacement. If it still looks old, use a new filename and refresh again, or save and restart manually. Existing placements are left alone. Compare yields during metadata checks, but initial enumeration and the native rescan are synchronous. Matching sizes and timestamps can hide edits. No Windows helper is needed. Turbo is unchanged.

**Automatic return in 1.1.1.** Stadium via Lagoon took 23.904 seconds, Lagoon via Canyon took 26.915 seconds and Stadium via Valley took 32.488 seconds to return to the original title menu. Neither Back nor manual title selection was needed. Stadium prompted for an optional update on both returns. We chose **Update Later**. On the Valley route a new custom item appeared in the Stadium picker after reopening a disposable map copy, 57.2 seconds after clicking refresh. We selected it at 61.1 seconds. These times include remote menu navigation. That run did not cover custom blocks or same-name model replacement.

**Earlier 1.1.0 Stadium test on Openplanet 1.29.20.** With two 998-byte test items and no custom blocks, the warm scan, one timestamp change and a burst of 20 identical rewrites each registered 0 ms at millisecond resolution. Peak gaps over five updates were 17, 18 and 17 ms respectively. Selection, placement and undo/redo were usable. The external copy stayed absent after reopening the editor alone. After switching via Lagoon, the copy could be selected and placed. A separate rename appeared and both removed entries disappeared after further title switches. One round trip took 34.04 seconds including prompts and a manual Back click, with a peak title-load update gap of 573 ms. The map was reopened separately. These timings do not measure large libraries, custom blocks or same-name model replacement.

**Earlier 1.1.0 shortcut to picker on a blank Stadium map.** In a separate run via Lagoon with one added item, PitStop logged 75.24 seconds to the Stadium menu. The item was visible at 112.42 seconds and selected by name at 116.67 seconds from clicking **Via Lagoon**. These wall times include a long wait at the first update prompt, a manual Back click and remote navigation through the Advanced map menus. The largest logged callback gaps were 2,964 ms during the title switch and 807 ms during map loading. The game process stayed open. That run did not cover custom blocks or same-name replacement.

### What the MP4 editor can refresh

**Tested in Stadium.** Saving a fresh decoration in the native item editor added it to the picker. Copying that same GBX under a second name while mapping did not. After `Fids::UpdateTree` on Items and Blocks, the disk comparison saw both files. The picker still showed one after switching tabs, entering and leaving the item editor and opening another blank map. A temporary `CGameEditorItem::FileOpen()` button on a fresh decoration did not bring up a file chooser in the embedded editor. The button was removed. Switching to Lagoon and back made the second file available for placement. The later rename worked without a prior PitStop disk scan. This is an observed title lifecycle, not a guarantee for other builds.

**Tracing the native save in Stadium.** On another disposable map, a temporary probe sampled the sum of `GlobalCatalog.Chapters[].Articles.Length`, the editor's `ObjectIconsRoot.ChildNodes` and the Items file tree every 100 ms. After copying one 998-byte decoration into an empty Items folder, these calls ran in sequence. Peak gaps cover roughly one second per phase and include other editor work.

| Call | Elapsed (ms) | Peak update gap (ms) | Result |
| --- | ---: | ---: | --- |
| `Fids::UpdateTree` on Items | 0 | 18 | One file, 1,201 articles, four picker entries |
| `PreloadAllItems()` | 0 | 22 | No change |
| `Fids::Preload` on the copied file | 3 | 18 | Valid item model, null `ArticlePtr`, no new entry |

The native Save dialog listed the external file. Saving a second, byte-identical decoration under a different name raised the article count to 1,202 while still in the item editor. On return, the picker contained only the newly saved decoration and the original four cars. The external item never became selectable, so there is no time to picker readiness for it. The article count stayed at 1,202 after leaving the map. With both files present and two native instances placed, PitStop's normal rescan took 1 ms with a 17 ms peak over five updates. Undo and redo removed and restored the second placement while preserving the first.

**Standalone item editor experiment (Stadium only).** A temporary title-menu command called `OpenEditor2(EEditorType::ItemEditor)` with no map open. The standalone Open dialog loaded an externally copied 998-byte decoration. Opening it left the catalog at 1,202 articles. Saving to the same name and confirming Overwrite added its filename to the catalog (1,203 articles). The editor model's `ArticlePtr` was null in both samples. Selecting a second copy in Save As and canceling at Overwrite left the count at 1,203. On the next blank map without a title switch, only the confirmed copy appeared alongside the four cars. Selection, placement, undo and redo worked.

The editor context changed 28 ms after the command. The peak update gap from the loaded model sample through registration was 19 ms. A separate blank map load took 428 ms, with the picker tree observed 4 ms after load completion. These exclude any claim of end-to-end speed because the dialogs and map navigation were manual. The test file retained its SHA-256 and last-write time, but an overwrite can reserialize other assets. The standalone editor also triggered a null-map exception in the bundled Discord plugin. The probe was removed and Discord recovered after reload. PitStop does not automate this workflow.

`EditAsset("ItemEditor", "", "Items\\PitStopStandalone2512.Item.Gbx")` produced no visible editor or catalog change in this test. No registration-only callback was found. A separate picker would still need a placement API. MP4 exposes `PlaceBlock` and `PlaceMacroblock` for their respective model types, but no placement method taking a `CGameItemModel`. `CurrentItemModel` is read-only and `SelectArticle` requires an article node. A preloaded model by itself is insufficient.

**API limits.** Checked the local Openplanet 1.29.20 MP4 class dump and public reference. The probe was removed. PitStop does not preload or purge custom models.

- [Fids](https://openplanet.dev/docs/api/Fids) documents a disk rescan and node preloading. Neither promises to register a new picker entry.
- [CGameEditorGenericInventory](https://mp4.openplanet.dev/Game/CGameEditorGenericInventory) exposes navigation and selection. The catalog and chapter expose read-only lists of chapters and articles. No rebuild or register-by-path operation was found.
- [CGameCtnArticle](https://mp4.openplanet.dev/Game/CGameCtnArticle) exposes `Purge()` and `Preload()` on an existing article. A missing article cannot be targeted this way. No contract was found for live references held by the cursor, placed objects or undo history, so PitStop leaves those articles alone.
- [CGameEditorPluginMap](https://mp4.openplanet.dev/Game/CGameEditorPluginMap) exposes `PreloadAllItems()` and `PreloadAllBlocks()`. The item call was tested above. The block call was not tested. Neither accepts a path or documents discovery of new files. Loading all models would also put unrelated work on the refresh path.
- The installed `CGameDataFileManagerScript` has map and replay refresh calls and media listing calls. It has no `Media_RefreshFromDisk`, item or block refresh call. `ReloadPlugins()` targets scripts, and the save dialog's refresh belongs to the file browser.

**Standalone refresh requirements.** Static inspection of ManiaPlanet 2019.11.19.1850 and Openplanet MP4 1.29.20 found separate engine paths for catalog registration and rebuilding one inventory category. The item category reuses the editor's filtering and icon-loading code. The reflected `DeleteArticle_OnYes` action exits without a pending deletion. With one pending, it consumes the deletion state before the rebuild. Neither removal option provides a refresh-only mode. No deletion action was invoked. Switching to Objects selects a tool and `ReloadPlugins()` reloads editor scripts. PitStop's `Dev::InterceptProc` hooks intercept named map and replay procedures. The internal registration and category rebuild routines have no corresponding script binding in this build.

For a single `PitStop.op` to refresh an open map safely, Openplanet would need to expose an editor operation that accepts changed asset paths, updates the active catalog without saving files, then rebuilds affected categories once per batch. The engine must preserve or safely defer changes to models used by the cursor, placements or undo history. Per-path results and a picker-ready signal would let PitStop report failures and measure usable refresh time. No helper or second plugin is required by the existing scan or Stations shortcut.

## Replay Editor and map browser in TM2

Standalone TM2 can reuse the game's replay catalog on the first editor refresh. PitStop lists filenames once when the initial catalog appears, then checks for a new first record at the title menu. It collects sizes and modification times in small batches and compares the list on Refresh. A changed list, incomplete check, missing catalog replacement or old baseline allows the game to rescan. A replacement with identical size and timestamp can escape detection. Shift forces a full scan. Large folders can still pause while names or metadata are checked. Turbo keeps its native refresh behavior.

With the optional watcher, use the usual circular Refresh button. PitStop reuses the catalog when the watcher is live, the title and record count match, and no relevant changes have been reported. The first replay refresh can reuse the startup catalog if the watcher was ready before connection. Maps require an initial disk refresh. Hold **Shift** during Refresh to force a full scan, or turn off **Reuse unchanged replay list** or **Reuse unchanged map list**. Turbo keeps its native refresh behavior.

The watcher checks paths, sizes and modification times every four minutes in a lower-priority process. A recent complete check allows reuse past ten minutes. Incomplete checks retain the ten-minute limit. Changes to maps and replays invalidate their respective lists separately. A stale watcher, pending changes or lost events can trigger a full scan, which can still stall the game. Notifications are asynchronous. Use Shift if anything is missing.

## Local library and graphics

Search any part of a path in the appropriate title. **View** opens the native replay dialog and **Play** launches a map. TM2 also has replay checkboxes for **Edit selected**. Keep **Full path** off unless a title rejects relative paths. With a watcher the combined library follows changes automatically. **Maps only** always scans directly and updates on demand.

**Reduce effects** is optional. It turns off flares and tessellation. TM2 also reduces reflections and disables motion blur, bloom and real-time supersampling. Use **Restore graphics** before leaving if you try it. PitStop attempts restoration on disable and unload, which a crash can prevent. Closing ManiaLink is manual. No clock or simulation changes.

## Background work

After startup the watcher updates its in-memory list on saves. It exports the full list on demand or at normal shutdown. If the helper is interrupted, the next normal launch can scan the files directly. Closing the overlay pauses search and cancels in-progress index reads. During play, PitStop checks menu and loading state at roughly 25 ms intervals while tracking frame gaps every update. Short transitions can be missed.

In a synthetic 15,000-replay library, 20 individual additions took 313 ms of cumulative helper processing in 0.4 and 9 ms in 0.5 plus 26 ms for one export. The exported lists matched byte for byte. These figures exclude notification delays and do not measure game frame times.

## Title selection and online play

At Stations, open PitStop and expand **All installed titles** to filter installed title IDs. In a title menu, **Rejoin last server** uses the normal join dialog for a regular server remembered in this session. It stores no password. It requests player mode, including after a spectating session. Use the regular browser for spectator mode. Channel joins use the native channel screen. Reading local downloads cannot speed up a remote server or fetch missing content.

## Startup and map loading

On this PC, the first local Lagoon A10 request went from 3,827 ms to 2,441 ms in two matched offline runs. The longest update gap during that request went from 3,132 ms to 1,739 ms. The game read about 422 MiB versus 142 MiB during the request. The preloaded run used about 400 MiB more working memory in the menu. Both sessions spent about 7.5 seconds there before the map request and used the same launcher, watcher and profiler. These are single runs with a warm Windows cache. Preloading shifts reads into the menu. It will help less if you immediately start a map.

An earlier test began only 150 ms into the menu and still took 3,742 ms to reach the map. That timing was discarded. In a separate Steam launch through Connect with the watcher, read-ahead and profiler off, Lagoon A10 took 2,838 ms with a 2,154 ms longest gap. The 1.6-second title-entry pause occurs before the new feature starts. No reduction in connection latency, cold startup or multiplayer join time has been established.

Canyon A10 through Connect took 2,240 ms on the learning run and 1,658 ms with 133 texture names on the next launch. The longest gap fell from 1,860 ms to 1,286 ms. These were local races after connecting, with the same launcher and menu interval. Cache state may have contributed. Valley and Stadium use the same learning code and have no measured result yet.

On this PC, connected Lagoon startup took 8.45 seconds from the first populated replay catalog to the title menu via Stations. Direct entry took 6.90 and 6.83 seconds with the helper and 7.08 seconds with the plugin alone. These were warm launches and exclude everything before the first catalog, including the variable connection wait. Back returned to Stations. Other official titles have not been timed with this route.

For 15,070 replay records, the standalone first editor refresh measured 624 ms after validation finished, compared with a previous full refresh of 1,633 ms. Startup filename enumeration added 57 ms and metadata collection took about nine seconds spread across menu frames. Refresh before that completes still runs the normal scan. A cached refresh with the watcher took 9 ms.

The title-entry freeze persisted. A separate offline experiment preloaded all 121 Lagoon catalog entries observed on A10. The first-map pause measured 3,171 ms versus 3,096 ms without preloading. The release omits that experiment. These small samples do not establish a cold-start, first-map or multiplayer speedup.

The launchers overlap the game with small reads of the local file index, pack headers, ZIP directories, GPU cache, replay and map headers. Direct title launchers also read up to 80 MiB of the chosen official title pack. TM2 reads up to 96 MiB of cached online assets, prioritizing recent maps and downloads. Recent ZIPs are read from the end to include their directory. The extra asset pass requires 3 GiB of free physical memory. The helper stops scheduling reads after 15 seconds. Slow reads and enumeration can overrun that budget. Heavy read-ahead can compete with the game for disk bandwidth.

To run just the watcher, use powershell -NoProfile -ExecutionPolicy Bypass -File .\Start.ps1 -Game TM2 from this folder. To additionally warm the large environment archives, use -Game TM2 -Title Lagoon -ReadAhead -DeepRead. This experimental pass reads up to 448 MiB and did not improve the observed B01 time. It is off by default.

## Long waits

Open **F3 → Plugins → PitStop → Delays of two seconds or more**. The last ten events include load screens and pauses between game updates. Station switch to title menu spans unloading the old title through reaching the next title menu, including the shorter title initialization interval. The Switch title buttons also work from a station card while a title is still mounted. TM2 also measures title initialization from the loaded title appearing to a recognized menu or play context, plus time in the multiplayer context before a map starts loading. Some joins never expose that intermediate state. These timings exclude work before Openplanet starts. They cannot distinguish a network wait from other work by themselves. Individual pauses can be included within longer transitions, so do not sum the rows.

## Profiling a slow start

Use **Profile TM2.cmd** instead of Start TM2 for one session. It samples process CPU, working set and I/O counters for up to eight minutes, with 50 ms between requests. It writes sample and stall CSVs to Openplanet4\PluginStorage\PitStop. The stall report matches callback gaps of at least one second to the nearest samples. Use Report.ps1 -MinimumMs 300 for the shorter gaps. For a direct title add -ProfileLoads to the Start.ps1 command. The normal launchers skip process profiling. The watcher keeps selected PitStop events in timings.log after exit. launch.log records helper durations. No network traffic or process memory contents are captured.

The profiler also saves a loads CSV. Run `Report.ps1 -IncludeLoads -MinimumMs 0` to recreate it from the latest matching log and sample. Use `-Log` and `-Sample` for a specific run. Match by session because timestamps in the raw log contain only the time of day. Each row's GapMs measures the event named by Kind and Phase. Requests, loading screens, refreshes, transitions and gaps can overlap. Events shorter than the sampling interval may be absent. OldestCpuMs and OldestUserMs follow one thread chosen at startup. The difference approximates kernel CPU time. The oldest thread may differ from the game’s main thread. Blank fields indicate unavailable measurements.

The Startup row measures from the end of the first Shell gap of at least one second to Stations or direct title entry. It excludes time spent choosing a profile before that gap. ToFirstMiBMs measures how long it took for process reads to grow by 1 MiB. FirstMiBToStationsMs or FirstMiBToTitleMs measures the rest. This heuristic can pick up an unrelated pause. In ten connected runs via Stations these intervals ranged from 4.72 to 25.31 seconds and 3.06 to 3.71 seconds respectively. Two offline runs had no qualifying Shell gap. The separate shell catalog to title menu row can include time spent browsing Stations on manual launches.

Mean4KiBMs and Mean16KiBMs total the sample intervals with at least 100 reads averaging within 1% of 4 KiB or 5% of 16 KiB, respectively. FiveOps4KiBReads counts reads in the first group when other I/O operations per read also averaged 4.9 to 5.1. The process counters include cached I/O and work by all game threads. They cannot identify file paths, physical disk usage or the reason a thread waited.

In a standalone Lagoon run the full editor replay refresh took 1,633 ms including 1,060 ms with 14,852 reads in the FiveOps4KiBReads group. Two earlier title loads had the same count over 1,059 and 1,061 ms. That suggests a replay scan during title entry. The editor refresh hook did not fire at title entry. The first A10 map freeze was different. It took 3,131 ms with direct Play and 3,393 ms through offline Solo, with the oldest thread mostly using user-mode CPU in both. A repeat direct request took 925 ms end to end. A deliberate delay has not been established.

After 15 hours idle, the helper read 15,101 replay headers in 8.54 seconds. A repeat took 0.16 seconds. Lagoon reached its menu about 38 seconds after Connect on the overnight run. B01 took 5.13 seconds versus 5.11 seconds in the earlier warm run. The live NASCAR Planet channel took about 12.4 seconds from Play to gameplay. A regular Stadium server took about 4.6 seconds from Spectate to gameplay with the title already open. The final online load screens lasted about one second each. These single observations cover different conditions and are not controlled comparisons.

The previous build measured a full replay refresh at 1,624 ms and cached refreshes at 10 and 11 ms. Map refreshes measured 185 and 5 ms. These times run from the refresh callback to the next update. Both games loaded 0.5.0. With 15,070 replay records, Lagoon's first cached editor refresh measured 10 ms. The title-entry stall still measured 1,684 ms. This was a warm launch. Cold startup gains remain unverified. Direct Lagoon and Stadium entry were tested. The new server rejoin button, custom title picker and multi-replay editing have not been tested end to end. Openplanet logged retained callback references at TM2 shutdown. Restart the game after updating the plugin.

In 0.6 standalone TM2 the maps-only browser listed 2,252 paths in 38 ms. Native map refresh took 217 ms for the initial scan including 26 ms of name enumeration, then 95 ms for an unchanged repeat. These are menu timings. Actual map loading and online wait times remain unproven. Saved server and preferred title settings are opt-in and have not been tested end to end.

## Install or remove

With both games closed, copy PitStop.op into the Plugins directory under Openplanet4 and OpenplanetTurbo in your user folder. To rebuild and install from source, run powershell -NoProfile -ExecutionPolicy Bypass -File .\Build.ps1 -Install from this directory. Run Test.ps1 in a fresh PowerShell process for fixture and package checks. To uninstall, close the games and remove PitStop.op from each Plugins folder. Optional generated indexes and logs are under each PluginStorage\PitStop folder. No service or scheduled task is installed.
