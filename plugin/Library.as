array<string> paths, keys;
array<uint> hits;
uint cursor, page;
bool reading, indexed, absolute;
string query, needle;
const uint rows = 12;
bool mapsOnly;

void AddLocalPath(const string &in p) {
    string k=p.ToLower();
    if (((k.StartsWith("replays/") && k.EndsWith(".replay.gbx")) ||
        (k.StartsWith("maps/") && (k.EndsWith(".map.gbx") || k.EndsWith(".challenge.gbx"))))
        && !p.Contains("/../") && !p.Contains(":") && !p.Contains("\\")) {
        paths.InsertLast(p);
        keys.InsertLast(k);
    }
}

bool ScanLocal(const string &in folder) {
    string base=IO::FromUserGameFolder(folder).Replace("\\","/");
    if (!IO::FolderExists(base)) return true;
    if (!base.EndsWith("/")) base+="/";
    auto list=IO::IndexFolder(base,true);
    uint slice=Time::Now;
    for (uint i=0;i<list.Length;i++) {
        string file=list[i].Replace("\\","/");
        if (file.StartsWith(base)) file=file.SubStr(base.Length);
        AddLocalPath(folder+"/"+file);
        if (i%512==511 || Time::Now-slice>=2) {
            yield();
            if (loading || racing || !visible || !UI::IsOverlayShown()) return false;
            slice=Time::Now;
        }
    }
    return true;
}

bool SnapshotReady() {
    string stamp=IO::FromStorageFolder("snapshot.txt");
    if (revision=="" || !IO::FileExists(stamp)) return true;
    IO::File f(stamp, IO::FileMode::Read);
    string token=f.ReadLine().Trim();
    f.Close();
    return token==revision;
}

void ReadIndex() {
    reading = true;
    revision = LiveRevision();
    uint begin = Time::Now;
    try {
        if (!mapsOnly && !SnapshotReady()) {
            IO::File request(IO::FromStorageFolder("request.txt"), IO::FileMode::Write);
            request.Write(revision);
            request.Close();
            while (!SnapshotReady()) {
                sleep(50);
                if (loading || racing || Time::Now-begin>2500) {
                    reading=false;
                    note="Index busy. Reload when ready.";
                    revision="";
                    return;
                }
                revision=LiveRevision();
            }
        }
    } catch {
        reading=false;
        revision="";
        note="Index unavailable. Reload to retry.";
        return;
    }
    paths.Resize(0);
    keys.Resize(0);
    hits.Resize(0);
    page = cursor = 0;
    string file = IO::FromStorageFolder("library.txt");
    try {
        if (mapsOnly || revision=="") {
            indexed=false;
            bool done=ScanLocal("Maps");
            if (done && !mapsOnly) {
                yield();
                done=!loading && !racing && visible && UI::IsOverlayShown() && ScanLocal("Replays");
            }
            reading=false;
            indexed=done;
            note="Select Reload to include new files.";
            DiagnosticLog("PitStop | local scan "+paths.Length+" paths in "+(Time::Now-begin)+" ms");
            return;
        }
        IO::File f(file, IO::FileMode::Read);
        uint slice = Time::Now;
        while (!f.EOF()) {
            string p = f.ReadLine().Trim();
            AddLocalPath(p);
            if (paths.Length % 1024 == 0 || Time::Now - slice >= 2) {
                yield();
                if (loading || racing || !visible || !UI::IsOverlayShown()) {
                    f.Close();
                    reading=indexed=false;
                    return;
                }
                slice = Time::Now;
            }
        }
        f.Close();
        DiagnosticLog("PitStop | indexed paths " + paths.Length + " in " + (Time::Now-begin) + " ms");
        note = "Newest first. Changes appear automatically.";
    } catch {
        note = "Could not read the library. Reload to retry.";
        revision="";
    }
    indexed = true;
    reading = false;
}

void SearchStep() {
    if (!indexed || reading || cursor >= keys.Length) return;
    if (needle=="") { cursor=keys.Length; return; }
    uint end = cursor + 1536;
    while (cursor < keys.Length && cursor < end) {
        if (keys[cursor].Contains(needle)) hits.InsertLast(cursor);
        cursor++;
    }
}

void OpenLocal(uint i) {
    auto a = cast<CGameManiaPlanet>(GetApp());
    if (a is null || a.CurrentPlayground !is null || a.Editor !is null) return;
#if TURBO
    auto ctl = a.ManiaTitleFlowScriptAPI;
#else
    auto ctl = a.ManiaTitleControlScriptAPI;
#endif
    if (ctl is null || !ctl.IsReady) return;
    string p = paths[i];
    if (!IO::FileExists(IO::FromUserGameFolder(p))) {
        note = "Missing file. Refresh the index.";
        return;
    }
    bool replay = keys[i].StartsWith("replays/");
    string local = p.SubStr(replay ? 8 : 5).Replace("/", "\\");
    if (absolute) local = IO::FromUserGameFolder(p);
    if (replay) ctl.ViewReplay(local);
    else {
        ChooseTrack(a,local,p);
    }
    note = "Sent to game. Check the active title if it does not open.";
    DiagnosticLog("PitStop | launch requested, replay=" + replay + ", result=" + int(ctl.LatestResult));
}

void Library() {
    bool switching=false;
    if (waitingForMenu || awaitingTrack) {
        UI::Text(waitingForMenu ? "Returning to the title. Esc cancels the next map." : "Opening local map...");
        return;
    }
    switching=indexed && OwnSolo(cast<CGameManiaPlanet>(GetApp()));
    if (lastSwitch!=0) UI::Text("Last local request to playground: "+lastSwitch+" ms");
    if ((racing || loading) && !switching) {
        UI::Text("Return to the menu to search local replays and maps.");
        return;
    }
    if (!switching) FastControls();
    if (reading) {
        UI::Text("Reading index... " + paths.Length);
        return;
    }
    if (!switching && UI::Button(mapsOnly && indexed ? "Reload maps" : "Maps only")) {
        mapsOnly=true;
        BeginRead();
        return;
    }
    if (!switching) UI::SameLine();
    if (!switching && UI::Button(!mapsOnly && indexed ? "Reload library" : "Maps and replays")) {
        mapsOnly=false;
        BeginRead();
        return;
    }
    if (!indexed) return;
    if (!switching) UI::SameLine();
    UI::Text((needle=="" ? paths.Length : hits.Length) + " matches  |  " + cursor + " / " + paths.Length + " searched");
    string next = UI::InputText("Search paths", query);
    if (query != next) {
        query = next;
        needle = query.ToLower();
        page = cursor = 0;
        hits.Resize(0);
    }
    UI::SameLine();
    absolute = UI::Checkbox("Full path", absolute);
    UI::TextWrapped(switching ? "Switch ends this solo run. Choose a map for the current title." :
        ready ? note : "Enter a title and wait for its menu to enable launch.");
    if (page > 0 && UI::Button("Previous")) page--;
    if (page > 0) UI::SameLine();
    UI::Text("Page " + (page+1));
    uint matches=needle=="" ? paths.Length : hits.Length;
    if ((page+1)*rows < matches) {
        UI::SameLine();
        if (UI::Button("Next")) page++;
    }
    for (uint n = page*rows; n < matches && n < (page+1)*rows; n++) {
        uint i = needle=="" ? n : hits[n];
        if (switching && keys[i].StartsWith("maps/")) {
            if (UI::Button("Switch##"+i)) {
                string local=absolute ? IO::FromUserGameFolder(paths[i]) : paths[i].SubStr(5).Replace("/","\\");
                ChooseTrack(cast<CGameManiaPlanet>(GetApp()),local,paths[i]);
                return;
            }
            UI::SameLine();
        }
        if (ready) {
#if MP4
            if (keys[i].StartsWith("replays/")) {
                int selected = basket.Find(paths[i]);
                bool checked = UI::Checkbox("##select"+i,selected>=0);
                if (checked && selected<0) basket.InsertLast(paths[i]);
                if (!checked && selected>=0) basket.RemoveAt(selected);
                UI::SameLine();
            }
#endif
            if (UI::Button((keys[i].StartsWith("maps/") ? "Play##" : "View##") + i)) OpenLocal(i);
            UI::SameLine();
#if MP4
            if (!stations && lastContext==15 && LocalMapName(paths[i])) {
                if (UI::Button("Next launch##"+i)) {
                    pendingMap=paths[i];
                    pendingTitle=cast<CGameManiaPlanet>(GetApp()).LoadedManiaTitle.TitleId;
                    pendingServerMode=0;
                    directNotice="";
                }
                if (UI::IsItemHovered()) UI::SetTooltip("Open once after profile selection on the next normal launch. Use a map compatible with this title.");
                UI::SameLine();
            }
#endif
        }
        string path = paths[i];
        UI::Text(path.Length > 76 ? "..." + path.SubStr(path.Length-73) : path);
        if (UI::IsItemHovered()) UI::SetTooltip(paths[i]);
    }
}
