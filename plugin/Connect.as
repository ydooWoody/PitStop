#if MP4
// Sample only status flags while a profile is connecting. No paths, user
// information or request contents are collected. Never hold network objects.
bool connectDone;
uint connectPoll, profileAt, pendingAt, previousSample, longestPending;

bool RequestPending(CGameManiaPlanet@ a) {
    auto n=a.Network;
    if (n is null || n.MasterServer is null) return false;
    auto ms=n.MasterServer;
    for (uint i=0;i<ms.HttpClientCache.Length && i<32;i++) {
        auto client=ms.HttpClientCache[i];
        if (client is null) continue;
        for (uint j=0;j<client.Requests.Length && j<64;j++) {
            auto r=client.Requests[j];
            if (r !is null && r.Status==CNetHttpResult::EStatus::Request) return true;
        }
    }
    return false;
}

void ConnectUpdate(CGameManiaPlanet@ a,uint now) {
    if (now-started>600000 || racing || loading || a.Editor !is null) { connectDone=true; return; }
    if (hadTitle || stations) {
        connectDone=true;
        if (profileAt!=0 && now-profileAt>2000) {
            DiagnosticLog("PitStop | profile to shell exit "+(now-profileAt)+" ms, longest pending "+longestPending+" ms");
        }
        return;
    }
    if (lastContext!=16 || now-connectPoll<100) return;
    connectPoll=now;
    if (a.CurrentProfile is null) { profileAt=pendingAt=longestPending=0; return; }
    if (profileAt==0) profileAt=now;
    try {
        // A frame freeze or several consecutive requests cannot be attributed
        // to a particular server. Report only continuous observed activity.
        if (now-previousSample>300) pendingAt=0;
        previousSample=now;
        if (!RequestPending(a)) { pendingAt=0; return; }
        if (pendingAt==0) pendingAt=now;
        if (now-pendingAt>longestPending) longestPending=now-pendingAt;
    } catch { connectDone=true; }
}
#endif
