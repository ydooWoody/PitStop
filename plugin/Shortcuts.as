#if MP4
[Setting hidden]
string startTitle="";
[Setting hidden]
string savedServer="";
[Setting hidden]
string savedTitle="";
string checkedTitle;
bool canJoin;
uint checkedAt;

bool Installed(CGameManiaPlanet@ a,const string &in id) {
    // The station list may still be incomplete just after connection.
    if (id=="TMLagoon@nadeo" || id=="TMStadium@nadeo" ||
        id=="TMValley@nadeo" || id=="TMCanyon@nadeo") {
        if (IO::FileExists(IO::FromUserGameFolder("Packs/"+id+".Title.Pack.gbx"))) return true;
    }
    auto api=a.ManiaPlanetScriptAPI;
    string key=id.ToLower();
    for (uint i=0;i<api.TitleIdsInstalled.Length;i++)
        if (api.TitleIdsInstalled[i].ToLower()==key) return true;
    return false;
}

void Shortcuts() {
    auto a=cast<CGameManiaPlanet>(GetApp());
    if (a is null || a.ManiaPlanetScriptAPI is null || a.Editor !is null) return;
    bool menu=ready && hadTitle && !stations && a.LoadedManiaTitle !is null;
    PlanPanel();
    if (savedServer!="" && ((stations && !hadTitle) || (menu && a.LoadedManiaTitle.TitleId==savedTitle))) {
        if (checkedTitle!=savedTitle || Time::Now-checkedAt>3000) {
            checkedTitle=savedTitle;
            checkedAt=Time::Now;
            canJoin=Installed(a,savedTitle);
        }
        if (menu || canJoin) {
            if (UI::Button("Join saved server"))
                a.ManiaPlanetScriptAPI.Dialog_JoinServer(savedServer,"",false,false,savedTitle,false,false);
            UI::SameLine();
            if (UI::Button("Spectate"))
                a.ManiaPlanetScriptAPI.Dialog_JoinServer(savedServer,"",false,true,savedTitle,false,false);
            UI::SameLine();
            UI::Text(savedServer);
        }
    }
    if (UI::TreeNode("Startup and server shortcuts")) {
        UI::Text("After Connect: "+(startTitle=="" ? "Stations" : startTitle));
        if (menu && UI::Button("Start in this title")) startTitle=a.LoadedManiaTitle.TitleId;
        if ((startTitle!="" || pendingTitle!="") && UI::Button("Reset to Stations")) { startTitle=""; target=""; ClearPlan(); CancelDirect(""); }
        if (previousServer!="" && UI::Button("Save last server login")) {
            if (pendingServerMode!=0) ClearPlan();
            savedServer=previousServer;
            savedTitle=previousServerTitle;
        }
        if (savedServer!="") {
            UI::Text(savedServer+"  |  "+savedTitle);
            if (UI::Button("Join next launch")) { pendingTitle=savedTitle; pendingMap=""; pendingServerMode=1; }
            UI::SameLine();
            if (UI::Button("Spectate next launch")) { pendingTitle=savedTitle; pendingMap=""; pendingServerMode=2; }
            UI::TextWrapped("Once after Connect. Hold Shift to skip. Normal server rules and password prompts apply.");
            if (UI::Button("Forget server")) { if (pendingServerMode!=0) ClearPlan(); savedServer=""; savedTitle=""; }
        }
        UI::TreePop();
    }
}
#endif
