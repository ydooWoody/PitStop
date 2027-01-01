#if MP4
// Keep only disk metadata across scans. UpdateTree can invalidate file handles.
class AssetFolder {
    dictionary@ baseline;
    uint previousCount;
    bool replacements;

    string Compare(const string &in folder) {
        try {
            string root = IO::FromUserGameFolder(folder).Replace("\\", "/");
            if (!IO::FolderExists(root)) return "folder missing, skipped";
            if (!root.EndsWith("/")) root += "/";
            uint slice = Time::Now;
            auto files = IO::IndexFolder(root, true);
            dictionary@ nextFiles = dictionary();
            uint count = 0, added = 0, changed = 0;
            for (uint i = 0; i < files.Length; i++) {
                if (i % 64 == 63 || Time::Now - slice >= 2) {
                    yield();
                    if (!AssetReady()) return "comparison cancelled";
                    slice = Time::Now;
                }
                string path = files[i].Replace("\\", "/");
                string key = path.ToLower();
                if (!key.EndsWith(".gbx")) continue;
                if (!path.StartsWith(root)) path = root + path;
                if (!IO::FileExists(path)) return "files moved during scan, retry";
                int64 stamp = IO::FileModifiedTime(path);
                uint64 size = IO::FileSize(path);
                if (stamp <= 0 || size == 0) return "incomplete file, retry after copying";
                string signature = "" + stamp + "/" + size;
                string old;
                if (baseline !is null) {
                    if (!baseline.Get(key, old)) added++;
                    else if (old != signature) changed++;
                }
                nextFiles.Set(key, signature);
                count++;
            }

            string result = "" + count + " GBX files on disk";
            if (baseline !is null) {
                uint removed = previousCount + added - count;
                result += " (" + added + " added, " + changed + " modified, " + removed + " removed)";
            }
            if (changed > 0) replacements = true;
            @baseline = nextFiles;
            previousCount = count;
            return result;
        } catch {
            return "scan failed, retry after copying";
        }
    }
}

AssetFolder itemFiles, blockFiles;
string assetReport, assetDetails;
bool assetBusy;
uint assetFrames, assetLast, assetGap;

bool AssetReady() {
    if (refreshStopped) return false;
    auto app = cast<CGameManiaPlanet>(GetApp());
    if (app is null || loading || app.CurrentPlayground !is null) return false;
    auto editor = cast<CGameCtnEditorFree>(app.Editor);
    if (editor is null || editor.Challenge is null) return false;
    auto mode = editor.PluginMapType;
    return mode !is null && mode.IsEditorReadyForRequest && !mode.IsTesting;
}

// Only the engine walks the folders on the normal path. No disk metadata loop.
string RefreshAssetTree(const string &in folder) {
    try {
        uint begin = Time::Now;
        if (!IO::FolderExists(IO::FromUserGameFolder(folder))) return "missing";
        auto tree = Fids::GetUserFolder(folder);
        if (tree is null) return "unavailable";
        Fids::UpdateTree(tree, true);
        return "" + (Time::Now - begin) + " ms";
    } catch { return "scan failed"; }
}

void ProfileAssetGap(uint now) {
    if (assetFrames == 0) return;
    if (now - assetLast > assetGap) assetGap = now - assetLast;
    assetLast = now;
    if (--assetFrames == 0)
        DiagnosticLog("PitStop | asset scan peak update gap (5 updates): " + assetGap + " ms");
}

void CompareAssets() {
    uint begin = Time::Now;
    try {
        if (AssetReady()) {
            string items = itemFiles.Compare("Items");
            if (AssetReady()) {
                string blocks = blockFiles.Compare("Blocks");
                assetDetails = "Disk: Items " + items + " | Blocks " + blocks + " | " + (Time::Now - begin) + " ms";
                DiagnosticLog("PitStop | " + assetDetails);
            }
        }
    } catch { assetDetails = "Disk comparison failed"; }
    assetBusy = false;
}

string savedEditorMap, savedEditorTitle, editorNotice;
uint editRequestedAt, editPrevious, editPeak;
bool editPending;

string LocalEditorPath(const string &in raw) {
    string file = raw.Replace("\\", "/");
    string root = IO::FromUserGameFolder("Maps").Replace("\\", "/");
    if (root == "") return "";
    if (!root.EndsWith("/")) root += "/";
    if (file.ToLower().StartsWith(root.ToLower())) file = "Maps/" + file.SubStr(root.Length);
    else if (!file.ToLower().StartsWith("maps/")) file = "Maps/" + file;
    if (!LocalMapName(file) || file.Contains(" /") || file.Contains("./")) return "";
    return file;
}

// Only retain the relative filename. Never hold a map, fid or editor over a title change.
void RememberEditorMap(CGameManiaPlanet@ app) {
    savedEditorMap = savedEditorTitle = "";
    editorNotice = "Save first. If the file is unavailable, reopen through the game.";
    auto editor = cast<CGameCtnEditorFree>(app.Editor);
    if (editor is null || editor.Challenge is null || app.LoadedManiaTitle is null) return;
    auto info = editor.Challenge.MapInfo;
    if (info is null) return;
    string name = string(info.FileName);
    if (info.Fid !is null && string(info.Fid.FullFileName) != "") name = string(info.Fid.FullFileName);
    string file = LocalEditorPath(name);
    if (file == "" || !IO::FileExists(IO::FromUserGameFolder(file))) return;
    if (TextureEnvironment(app.LoadedManiaTitle.TitleId) == "") return;
    savedEditorMap = file;
    savedEditorTitle = app.LoadedManiaTitle.TitleId;
    editorNotice = "Saved file shortcut: " + file + ". Exit the editor yourself. This does not save changes.";
}

void CheckEditorOpen(CGameManiaPlanet@ app, uint now) {
    if (!editPending) return;
    if (now - editPrevious > editPeak) editPeak = now - editPrevious;
    editPrevious = now;
    if (now - editRequestedAt >= 60000 || joined || app.CurrentPlayground !is null ||
        app.LoadedManiaTitle is null || app.LoadedManiaTitle.TitleId.ToLower() != savedEditorTitle.ToLower() ||
        UI::IsKeyDown(UI::Key::Escape)) {
        editorNotice = "Editor timing stopped. Check the game before retrying.";
    } else {
        if (!AssetReady()) return;
        editorNotice = "Editor ready after request: " + (now - editRequestedAt) + " ms. Peak update gap: " + editPeak + " ms. Check the picker.";
    }
    editPending = false;
    DiagnosticLog("PitStop | " + editorNotice);
}

void AssetPanel(CGameManiaPlanet@ app) {
    if (app is null || loading || app.CurrentPlayground !is null) return;
    if (itemFiles.replacements || blockFiles.replacements)
        UI::TextWrapped("Compare found files changed in place this session. The game can keep old models. Check a new placement. If stale, save your map and restart manually or use a new filename.");
    if (editorNotice != "") {
        UI::TextWrapped(editorNotice);
        if (!editPending && UI::Button("Dismiss##editorNotice")) editorNotice = "";
    }
    if (editPending) return;
    if (app.Editor is null) {
        AssetTripPanel(app);
        return;
    }
    if (!AssetReady()) return;
    if (assetBusy) {
        UI::Text("Comparing asset files...");
        return;
    }
    if (UI::Button("Rescan Items and Blocks") && assetFrames == 0) {
        assetLast = lastTick;
        assetGap = 0;
        assetFrames = 5;
        uint begin = Time::Now;
        string items = RefreshAssetTree("Items");
        string blocks = RefreshAssetTree("Blocks");
        assetReport = "File index: Items " + items + " | Blocks " + blocks + " | total " + (Time::Now - begin) + " ms";
        assetDetails = "";
        if (items == "scan failed" || items == "unavailable" || blocks == "scan failed" || blocks == "unavailable")
            DiagnosticWarning("PitStop | " + assetReport);
        else DiagnosticLog("PitStop | " + assetReport);
    }
    UI::SameLine();
    if (UI::Button("Compare files")) {
        assetBusy = true;
        assetDetails = "";
        startnew(CompareAssets);
    }
    UI::TextWrapped("File index only. For a stale picker, save and exit, then use Refresh editor inventory from the title menu or Stations.");
    if (UI::Button("Remember saved map")) RememberEditorMap(app);
    if (assetReport != "") UI::TextWrapped(assetReport);
    if (assetDetails != "") UI::TextWrapped(assetDetails);
}
// Only start from a menu on explicit request. Never quit a map or answer a dialog.
uint tripPrevious, tripPeak;
string assetHome, assetVia, assetStatus;
const uint AssetOutbound = 1, AssetViaMenu = 2, AssetLeaving = 3, AssetReturning = 4, AssetAtStations = 5, AssetExitHome = 6, AssetHomeCard = 7;
uint assetStage, assetStarted, assetStepAt;

void EndAssetTrip(const string &in message) {
    assetStage = 0;
    assetStatus = message;
    if (message.StartsWith("Returned to ") || message == "Automatic return stopped.")
        DiagnosticLog("PitStop | " + message);
    else DiagnosticWarning("PitStop | " + message);
}

void UpdateAssetTrip(CGameManiaPlanet@ app, uint now) {
    if (assetStage == 0) return;
    auto api = app.ManiaPlanetScriptAPI;
    if (now - tripPrevious > tripPeak) tripPeak = now - tripPrevious;
    tripPrevious = now;
    if (api is null || api.CurrentServerLogin != "" || joined || waitingForMenu || awaitingTrack || directTitle != "" ||
        app.Editor !is null || app.CurrentPlayground !is null || api.CurrentMap !is null ||
        loading || browser || channelPage || UI::IsKeyDown(UI::Key::Escape)) {
        EndAssetTrip("Stopped automatic return. Original title: " + assetHome);
        return;
    }
    if (now - assetStarted >= 120000) {
        EndAssetTrip("Refresh timed out. Check the active title and reopen " + assetHome + " if needed.");
        return;
    }
    if (api.ActiveContext_ClassicDialogDisplayed || app.LoadedManiaTitle is null ||
        api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::Unknown) {
        assetStepAt = now;
        return;
    }
    string id = app.LoadedManiaTitle.TitleId.ToLower();
    bool home = id == assetHome.ToLower();
    if (!home && id != assetVia.ToLower()) {
        EndAssetTrip("Stopped refresh after another title was selected.");
        return;
    }
    bool atCard = stations && api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::MenuManiaPlanet;
    bool atTitle = !stations && api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::MenuCustom;
    if (!atCard && !atTitle) {
        if (api.ActiveContext != CGameManiaPlanetScriptAPI::EContext::MenuManiaPlanet &&
            api.ActiveContext != CGameManiaPlanetScriptAPI::EContext::MenuCustom)
            EndAssetTrip("Stopped title refresh after leaving menus.");
        assetStepAt = now;
        return;
    }
    if (assetStage == AssetExitHome || assetStage == AssetHomeCard) {
        if (!home || (assetStage == AssetHomeCard && !atCard)) {
            EndAssetTrip("Stopped refresh after leaving the expected title or card.");
            return;
        }
        if (!atCard) return;
        if (assetStage == AssetExitHome) {
            assetStage = AssetHomeCard;
            assetStepAt = now;
            return;
        }
        if (now - assetStepAt < 250) return;
        assetStage = AssetOutbound;
        DiagnosticLog("PitStop | original title to Stations " + (now - assetStarted) + " ms");
        api.EnterTitle(assetVia);
        return;
    }
    if (assetStage == AssetReturning) {
        if (home && atTitle && ready)
            EndAssetTrip("Returned to " + assetHome + " in " + (now - assetStarted) + " ms. Peak update gap: " + tripPeak + " ms. Reopen your map to check the picker.");
        return;
    }
    if (home) return;
    // Require the intermediate title to have loaded before accepting a return.
    if (assetStage == AssetOutbound) {
        if (!atTitle || !ready) return;
        assetStage = AssetViaMenu;
        assetStepAt = now;
        DiagnosticLog("PitStop | asset refresh reached " + id + " at " + (now - assetStarted) + " ms");
        return;
    }
    if (atCard) {
        if (assetStage != AssetAtStations) {
            assetStage = AssetAtStations;
            assetStepAt = now;
            return;
        }
        if (now - assetStepAt < 250) return;
        assetStage = AssetReturning;
        DiagnosticLog("PitStop | asset refresh returning to " + assetHome + " at " + (now - assetStarted) + " ms");
        api.EnterTitle(assetHome);
        return;
    }
    if (assetStage != AssetViaMenu) return;
    if (!ready || app.MenuManager is null || app.MenuManager.MenuCustom_CurrentManiaApp is null) {
        assetStepAt = now;
        return;
    }
    if (now - assetStepAt < 1000) return;
    // Leave only the expected temporary title's main menu, once. Never cache the menu across updates.
    assetStage = AssetLeaving;
    assetStepAt = now;
    DiagnosticLog("PitStop | leaving temporary title menu " + id);
    app.MenuManager.MenuCustom_CurrentManiaApp.Menu_Quit();
}

void AssetTripPanel(CGameManiaPlanet@ app) {
    if (assetStage != 0) {
        UI::TextWrapped("Reloading " + assetHome + " via " + assetVia + ". Answer any game prompts.");
        if ((assetStage == AssetLeaving || assetStage == AssetExitHome) && Time::Now - assetStepAt > 5000) UI::TextWrapped("If the title menu stays open, click Back to return.");
        if (UI::Button("Stop automatic return")) EndAssetTrip("Automatic return stopped.");
        return;
    }
    if (assetStatus != "") {
        UI::TextWrapped(assetStatus);
        if (UI::Button("Dismiss##asset")) assetStatus = "";
    }
    if (joined || waitingForMenu || awaitingTrack || directTitle != "" || assetBusy ||
        browser || channelPage || loading || app.Editor !is null ||
        app.CurrentPlayground !is null || app.LoadedManiaTitle is null ||
        app.ManiaPlanetScriptAPI is null || app.ManiaPlanetScriptAPI.CurrentMap !is null ||
        app.ManiaPlanetScriptAPI.ActiveContext_ClassicDialogDisplayed) return;
    auto api = app.ManiaPlanetScriptAPI;
    if (api.CurrentServerLogin != "" || api.ActiveContext_ManialinkBrowserDisplayed || UI::IsKeyDown(UI::Key::Escape)) return;
    bool card = stations && api.ActiveContext_MenuStationsDisplayed && api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::MenuManiaPlanet;
    bool menu = !stations && ready && !api.ActiveContext_MenuStationsDisplayed &&
        api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::MenuCustom &&
        app.ManiaTitleControlScriptAPI !is null && app.ManiaTitleControlScriptAPI.IsReady &&
        app.MenuManager !is null && app.MenuManager.MenuCustom_CurrentManiaApp !is null;
    if (!card && !menu) return;
    string home = app.LoadedManiaTitle.TitleId;
    if (menu && savedEditorMap != "" && savedEditorTitle.ToLower() == home.ToLower()) {
        UI::TextWrapped(savedEditorMap);
        if (UI::Button("Reopen saved map")) {
            if (!LocalMapName(savedEditorMap) || !IO::FileExists(IO::FromUserGameFolder(savedEditorMap))) {
                editorNotice = "Saved map missing. Open it through the game.";
                savedEditorMap = "";
                return;
            }
            editPending = true;
            editRequestedAt = editPrevious = Time::Now;
            editPeak = 0;
            editorNotice = "Requested editor. Escape stops timing.";
            app.ManiaTitleControlScriptAPI.EditMap(wstring(savedEditorMap.SubStr(5).Replace("/", "\\")), "", "");
            return;
        }
        UI::SameLine();
        if (UI::Button("Forget map")) savedEditorMap = editorNotice = "";
    }
    if (!UI::TreeNode("Refresh editor inventory")) return;
    string env = TextureEnvironment(home);
    if (env == "") {
        UI::TextWrapped("Requires an official TM2 environment. Current title: " + home);
    } else {
        UI::TextWrapped("For new or removed files. Same-name edits can stay cached. Save first and restart manually if a model stays stale.");
        // Steam can supply an empty TitleIdsInstalled list even with all four stations.
        UI::TextWrapped("Reload " + env + " via another title you own. PitStop will return automatically. Close F3 for game prompts. Choose an installed title:");
        string[] choices = {"Lagoon", "Stadium", "Canyon", "Valley"};
        bool first = true;
        for (uint i = 0; i < choices.Length; i++) {
            if (choices[i] == env) continue;
            if (!first) UI::SameLine();
            first = false;
            if (UI::Button("Via " + choices[i])) {
                assetHome = home;
                assetVia = "TM" + choices[i] + "@nadeo";
                assetStarted = tripPrevious = assetStepAt = Time::Now;
                tripPeak = 0;
                assetStatus = "";
                assetStage = card ? AssetOutbound : AssetExitHome;
                DiagnosticLog("PitStop | asset refresh leaving " + home + " via " + assetVia);
                if (card) api.EnterTitle(assetVia);
                else app.MenuManager.MenuCustom_CurrentManiaApp.Menu_Quit();
                break;
            }
        }
    }
    UI::TreePop();
}
#endif
