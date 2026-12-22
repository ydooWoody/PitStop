#if TURBO
[Setting hidden]
bool turboWarm=false;
[Setting hidden]
string turboLast="";
string turboPending="", turboStatus="Play a solo map and return to the menu to learn its textures. Hold Shift to skip.";
bool turboTried=false;
uint turboMenuAt=0;

string TurboEnv(const string &in collection) {
    string id=collection.ToLower();
    const string[] envs={"Canyon","Valley","Lagoon","Stadium"};
    for (uint i=0;i<envs.Length;i++)
        if (id==envs[i].ToLower() || id==envs[i].ToLower()+"ce") return envs[i];
    return "";
}

bool TurboMenu(CGameManiaPlanet@ a) {
    return turboWarm && ready && hadTitle && lastContext==16 && !racing && !loading &&
        !joined && !browser && !waitingForMenu && !awaitingTrack && a.Editor is null &&
        a.CurrentPlayground is null && a.ManiaPlanetScriptAPI !is null &&
        !a.ManiaPlanetScriptAPI.ActiveContext_ClassicDialogDisplayed &&
        a.ManiaPlanetScriptAPI.CurrentServerLogin=="";
}

void TurboTextures() {
    auto a=cast<CGameManiaPlanet>(GetApp());
    bool learn=turboPending!="";
    string env=TurboEnv(learn ? turboPending : turboLast);
    turboPending="";
    if (a is null || env=="" || !TurboMenu(a)) return;
    try {
        string path=IO::FromStorageFolder("turbo-"+env+".txt");
        string[] names;
        if (!learn) {
            if (!IO::FileExists(path) || IO::FileSize(path)>65536) return;
            IO::File file(path,IO::FileMode::Read);
            while (!file.EOF() && names.Length<256) names.InsertLast(file.ReadLine().Trim());
            file.Close();
            if (names.Length<8) return;
        }
        auto folder=Fids::GetGameFolder("GameData/"+env+"CE/Media/Texture/Image");
        if (folder is null) return;
        uint start=Time::Now, bytes=0, count=0;
        string saved="";
        for (uint i=0;i<folder.Leaves.Length && i<2048;i++) {
            if (!TurboMenu(a) || UI::IsKeyDown(UI::Key::LeftShift) || UI::IsKeyDown(UI::Key::RightShift)) return;
            auto fid=cast<CSystemFidFile>(folder.Leaves[i]);
            if (fid is null) continue;
            string name=string(fid.FileName);
            if (name.Length>180 || !name.ToLower().EndsWith(".dds") || name.Contains("\n") || name.Contains("\r")) continue;
            if (learn) {
                if (fid.Nod is null) continue;
                saved+=name+"\n";
                if (++count>=256) break;
                continue;
            }
            if (Time::Now-start>=5000 || count>=96) break;
            if (fid.Nod !is null || names.Find(name)<0 || fid.ByteSize==0 || fid.ByteSize>536870912-bytes) continue;
            bytes+=fid.ByteSize;
            uint before=Time::Now;
            Fids::Preload(fid);
            count++;
            if (Time::Now-before>=12) break;
            yield();
        }
        if (learn) {
            if (count<8) { turboStatus="Too few resident textures to learn "+env; return; }
            IO::File file(path,IO::FileMode::Write);
            file.Write(saved);
            file.Close();
            turboLast=env;
        }
        turboStatus=env+(learn ? " textures saved: " : " textures requested: ")+count;
        Timing(turboStatus+" MiB="+(bytes/1048576));
    } catch { turboStatus="Texture pass stopped: "+getExceptionInfo(); }
}

void TurboTextureUpdate(CGameManiaPlanet@ a,uint now) {
    if (!turboWarm || loading || joined || a.Editor !is null) {
        turboPending="";
        turboMenuAt=0;
        return;
    }
    if (racing) {
        turboTried=true;
        turboMenuAt=0;
        if (hasMap && turboPending=="" && lastContext==int(CGameManiaPlanetScriptAPI::EContext::Solo))
            turboPending=TurboEnv(a.ManiaPlanetScriptAPI.CurrentMap.CollectionName);
        return;
    }
    if (turboTried && turboPending=="") return;
    if (!TurboMenu(a)) { turboMenuAt=0; return; }
    if (UI::IsKeyDown(UI::Key::LeftShift) || UI::IsKeyDown(UI::Key::RightShift)) {
        turboTried=true;
        turboPending="";
        return;
    }
    if (turboMenuAt==0) turboMenuAt=now;
    if (turboPending=="" && now-turboMenuAt<1700) return;
    turboTried=true;
    startnew(CoroutineFunc(TurboTextures));
}
#endif
