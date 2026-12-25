#if MP4
// Keep only disk metadata across scans. UpdateTree can invalidate file handles.
class AssetFolder {
    dictionary@ baseline;
    uint previousCount;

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
        print("PitStop | asset scan peak update gap (5 updates): " + assetGap + " ms");
}

void CompareAssets() {
    uint begin = Time::Now;
    try {
        if (AssetReady()) {
            string items = itemFiles.Compare("Items");
            if (AssetReady()) {
                string blocks = blockFiles.Compare("Blocks");
                assetDetails = "Disk: Items " + items + " | Blocks " + blocks + " | " + (Time::Now - begin) + " ms";
                print("PitStop | " + assetDetails);
            }
        }
    } catch { assetDetails = "Disk comparison failed"; }
    assetBusy = false;
}

void AssetPanel(CGameManiaPlanet@ app) {
    if (app is null || loading || app.CurrentPlayground !is null) return;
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
        print("PitStop | " + assetReport);
    }
    UI::SameLine();
    if (UI::Button("Compare files")) {
        assetBusy = true;
        assetDetails = "";
        startnew(CompareAssets);
    }
    UI::TextWrapped("File index only. For a stale picker, save and exit to Stations, then open PitStop > Refresh editor inventory.");
    if (assetReport != "") UI::TextWrapped(assetReport);
    if (assetDetails != "") UI::TextWrapped(assetDetails);
}
// Title changes are opt-in at Stations only. Never quit a map or answer a dialog.
string assetHome, assetVia, assetStatus;
uint assetStage, assetStarted, assetStepAt;

void EndAssetTrip(const string &in message) {
    assetStage = 0;
    assetStatus = message;
    print("PitStop | " + message);
}

void UpdateAssetTrip(CGameManiaPlanet@ app, uint now) {
    if (assetStage == 0) return;
    auto api = app.ManiaPlanetScriptAPI;
    if (app.Editor !is null || app.CurrentPlayground !is null || api.CurrentMap !is null ||
        loading || browser || now - assetStarted > 120000 || UI::IsKeyDown(UI::Key::Escape)) {
        EndAssetTrip("Stopped title refresh. Check the active title.");
        return;
    }
    if (api.ActiveContext_ClassicDialogDisplayed || app.LoadedManiaTitle is null) return;
    string id = app.LoadedManiaTitle.TitleId.ToLower();
    if (id != assetHome.ToLower() && id != assetVia.ToLower()) {
        EndAssetTrip("Stopped refresh after another title was selected.");
        return;
    }
    if (api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::Unknown) return;
    bool atCard = stations && api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::MenuManiaPlanet;
    bool atTitle = !stations && api.ActiveContext == CGameManiaPlanetScriptAPI::EContext::MenuCustom;
    if (!atCard && !atTitle) {
        EndAssetTrip("Stopped title refresh after leaving menus.");
        return;
    }
    if (assetStage == 1 && id == assetVia.ToLower() && atTitle && ready) {
        assetStage = 2;
        assetStepAt = now;
        print("PitStop | asset refresh reached " + id);
    } else if (assetStage == 2 && id == assetVia.ToLower() && atTitle && ready && now - assetStepAt >= 1000) {
        // The title reports ready before its menu finishes initialising.
        assetStage = 4;
        assetStepAt = now;
        api.SetMenuStationsActive(true);
    } else if ((assetStage == 2 || assetStage == 4) && id == assetVia.ToLower() && atCard && now - assetStepAt > 100) {
        assetStage = 3;
        print("PitStop | asset refresh returning to " + assetHome);
        api.EnterTitle(assetHome);
    } else if (assetStage == 3 && id == assetHome.ToLower() && atTitle && ready) {
        EndAssetTrip("Title reloaded in " + (now - assetStarted) + " ms. Check the picker when you reopen your map.");
    }
}

void AssetTripPanel(CGameManiaPlanet@ app) {
    if (assetStage != 0) {
        UI::TextWrapped("Reloading " + assetHome + " via " + assetVia + ". Answer any game prompts.");
        if (assetStage == 4) UI::TextWrapped("If the title menu stays open, click Back to return.");
        if (UI::Button("Stop automatic return")) EndAssetTrip("Automatic return stopped.");
        return;
    }
    if (assetStatus != "") {
        UI::TextWrapped(assetStatus);
        if (UI::Button("Dismiss##asset")) assetStatus = "";
    }
    if (!stations || lastContext != 1 || browser || channelPage || app.LoadedManiaTitle is null ||
        app.ManiaPlanetScriptAPI is null || app.ManiaPlanetScriptAPI.CurrentMap !is null ||
        app.ManiaPlanetScriptAPI.ActiveContext_ClassicDialogDisplayed) return;
    if (!UI::TreeNode("Refresh editor inventory")) return;
    string home = app.LoadedManiaTitle.TitleId;
    string env = TextureEnvironment(home);
    if (env == "") {
        UI::TextWrapped("Requires an official TM2 environment. Current title: " + home);
    } else {
        // Steam can supply an empty TitleIdsInstalled list even with all four stations.
        UI::TextWrapped("Reload " + env + " via another title you own. Two loads. Close F3 for prompts. If needed, click Back in the other title. Choose an installed title:");
        string[] choices = {"Lagoon", "Stadium", "Canyon", "Valley"};
        bool first = true;
        for (uint i = 0; i < choices.Length; i++) {
            if (choices[i] == env) continue;
            if (!first) UI::SameLine();
            first = false;
            if (UI::Button("Via " + choices[i])) {
                assetHome = home;
                assetVia = "TM" + choices[i] + "@nadeo";
                assetStarted = Time::Now;
                assetStatus = "";
                assetStage = 1;
                print("PitStop | asset refresh leaving " + home + " via " + assetVia);
                app.ManiaPlanetScriptAPI.EnterTitle(assetVia);
                break;
            }
        }
    }
    UI::TreePop();
}
#endif
