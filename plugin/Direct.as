#if MP4
// Only a deliberate selection arms the next launch. Consume it once, before
// sending anything to the game. Never take over a running session on reload.
[Setting hidden]
string pendingMap="";
[Setting hidden]
string pendingTitle="";
[Setting hidden]
int pendingServerMode=0;

string directMap, directTitle, directServer, directNotice;
int directMode;
bool titleOverride, directChecked;
uint directSince,serverMenuAt,serverPollAt;

bool LocalMapName(const string &in path) {
    string key=path.ToLower();
    return key.StartsWith("maps/") && !key.Contains("/../") && !key.Contains("/./") &&
        !key.Contains("//") && !key.Contains(":") && !key.Contains("\\") &&
        !key.Contains("\n") && !key.Contains("\r") &&
        (key.EndsWith(".map.gbx") || key.EndsWith(".challenge.gbx"));
}

void ClearPlan() {
    pendingMap=pendingTitle="";
    pendingServerMode=0;
}

void CancelDirect(const string &in message) {
    directNotice=message;
    directMap=directTitle=directServer="";
    directMode=0;
}

void TakePlan(CGameManiaPlanet@ a,uint now) {
    directChecked=true;
    if (pendingTitle=="" || hadTitle || racing || stations || lastContext!=16 ||
        a.CurrentProfile !is null || a.Editor !is null) return;
    string id=pendingTitle, map=pendingMap;
    int mode=pendingServerMode;
    ClearPlan();
    if ((titleOverride && (target!=id || mode!=0)) || a.StartupManiaTitle!="" || a.CmdLineUrlMptp!="" ||
        UI::IsKeyDown(UI::Key::LeftShift) || UI::IsKeyDown(UI::Key::RightShift)) return;
    if (mode==0) {
        if (!LocalMapName(map) || !IO::FileExists(IO::FromUserGameFolder(map))) {
            directNotice="Next map unavailable. Using normal startup.";
            return;
        }
        directMap=map;
        target=id;
    } else {
        if ((mode!=1 && mode!=2) || savedServer=="" || savedTitle!=id) return;
        directMode=mode;
        directServer=savedServer;
        target=""; // Use the game's normal join dialog straight from Stations.
    }
    directTitle=id;
    directSince=now;
}

void DirectUpdate(CGameManiaPlanet@ a,uint now) {
    if (directTitle=="") return;
    auto api=a.ManiaPlanetScriptAPI;
    if (racing || loading || joined || a.Editor !is null || browser || a.CmdLineUrlMptp!="" ||
        lastContext==13 || lastContext==14 || now-directSince>600000 ||
        UI::IsKeyDown(UI::Key::Escape) || UI::IsKeyDown(UI::Key::LeftShift) ||
        UI::IsKeyDown(UI::Key::RightShift)) {
        CancelDirect("Startup shortcut cancelled.");
        return;
    }
    if (directMode!=0) {
        if (hadTitle || directServer!=savedServer || directTitle!=savedTitle) {
            CancelDirect("Server shortcut cancelled.");
            return;
        }
        if (!stations || lastContext!=1) {
            if (serverMenuAt!=0) CancelDirect("Left Stations. Server shortcut cancelled.");
            return;
        }
        // Stations can appear before the connection and installed list settle.
        // Only wait for readiness. Never retry a join once it is submitted.
        if (serverMenuAt==0) { serverMenuAt=now; serverPollAt=now+100; return; }
        if (now<serverPollAt) return;
        serverPollAt=now+100;
        CNetMasterServerUserInfo@ user=api.MasterServer_MainMSUser;
        // The Stations API can return null throughout a connected session.
        // Use the network's sole user only when there is no ambiguity.
        if (user is null && a.Network !is null && a.Network.MasterServer !is null &&
            a.Network.MasterServer.MasterServerUserInfos.Length==1)
            @user=a.Network.MasterServer.MasterServerUserInfos[0];
        bool online=user !is null && user.ConnectionStatus==CNetMasterServerUserInfo::EMasterServerConnectionStatus::Connected;
        if (!online || api.ActiveContext_ClassicDialogDisplayed || !Installed(a,directTitle)) {
            if (now-serverMenuAt>3000) CancelDirect("Server shortcut skipped. Check Connect and the installed title.");
            return;
        }
        bool spectate=directMode==2;
        string server=directServer, id=directTitle;
        CancelDirect("");
        api.Dialog_JoinServer(server,"",false,spectate,id,false,false);
        return;
    }
    if (!hadTitle) {
        if (target=="") CancelDirect("Map shortcut cancelled.");
        return;
    }
    if (a.LoadedManiaTitle.TitleId!=directTitle) { CancelDirect("Different title opened."); return; }
    if (stations || lastContext!=15 || !ready) return;
    string label=directMap;
    CancelDirect("");
    if (api.ActiveContext_ClassicDialogDisplayed || api.CurrentServerLogin!="" ||
        !IO::FileExists(IO::FromUserGameFolder(label))) {
        directNotice="Map shortcut skipped. Check the menu and file.";
        return;
    }
    DiagnosticLog("PitStop | direct map after "+(now-started)+" ms");
    ChooseTrack(a,label.SubStr(5).Replace("/","\\"),label);
}

void PlanPanel() {
    if (pendingTitle!="") {
        string item=pendingServerMode==0 ? pendingMap :
            (pendingServerMode==2 ? "Spectate " : "Join ")+savedServer;
        UI::TextWrapped("Next launch only  |  "+pendingTitle+"  |  "+item);
        if (UI::Button("Clear next launch")) ClearPlan();
    }
    if (directTitle!="") {
        UI::TextWrapped("Queued for this launch  |  "+directTitle+"  |  Hold Shift to cancel.");
        if (UI::Button("Cancel shortcut")) CancelDirect("Startup shortcut cancelled.");
    }
    if (directNotice!="") UI::TextWrapped(directNotice);
}
#endif
