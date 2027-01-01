// Only a local solo map started from this library can be replaced.
string soloTitle, nextTrack, nextTrackLabel;
uint switchStart, lastSwitch, sentAt;
bool waitingForMenu, awaitingTrack, ownedSolo;

bool OwnSolo(CGameManiaPlanet@ a) {
    return ownedSolo && racing && !loading && !joined && lastContext==int(CGameManiaPlanetScriptAPI::EContext::Solo) &&
        a.CurrentPlayground !is null && a.Editor is null && a.LoadedManiaTitle !is null &&
        a.LoadedManiaTitle.TitleId==soloTitle && a.ManiaPlanetScriptAPI.CurrentServerLogin=="";
}

void ClearSwitch(const string &in reason) {
    waitingForMenu=awaitingTrack=ownedSolo=false;
    nextTrack="";
    nextTrackLabel="";
    if (reason!="") note=reason;
}

void SendTrack(CGameManiaPlanet@ a) {
    waitingForMenu=false;
    awaitingTrack=true;
    sentAt=Time::Now;
    string path=nextTrack;
    nextTrack="";
#if TURBO
    a.ManiaTitleFlowScriptAPI.PlayMap(path,"","");
#else
    a.ManiaTitleControlScriptAPI.PlayMap(path,"","");
#endif
}

void ChooseTrack(CGameManiaPlanet@ a,const string &in path,const string &in label) {
    note="Map request blocked. Return to the title menu and close any dialogs.";
    if (waitingForMenu || awaitingTrack || a.Editor !is null || a.LoadedManiaTitle is null ||
        a.ManiaPlanetScriptAPI.ActiveContext_ClassicDialogDisplayed || loading || joined) return;
    bool replacing=OwnSolo(a);
    if (!replacing && (!ready || a.CurrentPlayground !is null || stations)) return;
    if (!IO::FileExists(IO::FromUserGameFolder(label))) { note="Map no longer available."; return; }
    note="Opening local map...";
    soloTitle=a.LoadedManiaTitle.TitleId;
    nextTrack=path;
    nextTrackLabel=label;
    switchStart=Time::Now;
    ownedSolo=false;
    if (replacing) {
        waitingForMenu=true;
        a.BackToMainMenu();
    } else SendTrack(a);
}

void SwitchUpdate(CGameManiaPlanet@ a,uint now) {
    if (!waitingForMenu && !awaitingTrack && !ownedSolo) return;
    if (!hadTitle || stations || joined || a.Editor !is null ||
        a.LoadedManiaTitle.TitleId!=soloTitle || lastContext==int(CGameManiaPlanetScriptAPI::EContext::Multi) ||
        lastContext==int(CGameManiaPlanetScriptAPI::EContext::MultiLoadScreen)) {
        ClearSwitch("");
        return;
    }
    if (ownedSolo) {
        if (!racing || lastContext!=int(CGameManiaPlanetScriptAPI::EContext::Solo)) ClearSwitch("");
        return;
    }
    if (waitingForMenu) {
        if (now-switchStart>8000 || UI::IsKeyDown(UI::Key::Escape)) {
            ClearSwitch("Map switch cancelled.");
            return;
        }
        if (!ready || racing || loading || (lastContext!=int(CGameManiaPlanetScriptAPI::EContext::MenuCustom) && lastContext!=2)) return;
        if (a.ManiaPlanetScriptAPI.ActiveContext_ClassicDialogDisplayed ||
            !IO::FileExists(IO::FromUserGameFolder(nextTrackLabel))) {
            ClearSwitch("Map switch stopped. Check the menu and file.");
            return;
        }
        DiagnosticLog("PitStop | switch menu ready "+(now-switchStart)+" ms");
        SendTrack(a);
    } else if (racing && !loading && lastContext==int(CGameManiaPlanetScriptAPI::EContext::Solo)) {
        note="Local map opened.";
        lastSwitch=now-switchStart;
        awaitingTrack=false;
        ownedSolo=true;
        Timing("local request to playground "+lastSwitch+" ms");
    } else if (now-sentAt>30000) ClearSwitch("Map launch timed out.");
}
