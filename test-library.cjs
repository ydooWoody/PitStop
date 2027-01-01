// Exercise the actual library indexing and search functions with simulated paths.
// Counts represent bounded search steps, not elapsed game time.
const assert = require('node:assert/strict');
const vm = require('node:vm');
const src = require('node:fs').readFileSync(__dirname+'/plugin/Library.as','utf8');
const js = (src.slice(src.indexOf('void AddLocalPath'),src.indexOf('bool ScanLocal')) +
  src.slice(src.indexOf('uint SearchCount'),src.indexOf('void OpenLocal')))
  .replace(/(?:void|uint) (\w+)\(([^)]*)\) \{/g,(_,name,args)=>
    'function '+name+'('+args.replace(/const string &in |bool |uint /g,'')+') {')
  .replace(/\b(uint|string) /g,'let ').replaceAll('.Length','.length')
  .replaceAll('.Resize(0)','.length=0').replaceAll('.InsertLast(','.push(')
  .replaceAll('.ToLower()', '.toLowerCase()').replaceAll('.Contains(','.includes(')
  .replaceAll('.StartsWith(','.startsWith(').replaceAll('.EndsWith(','.endsWith(');
const c=vm.createContext({verboseConsoleDiagnostics:false,keys:[],paths:[],hits:[],mapRows:[],indexed:true,reading:false});
vm.runInContext(js.replaceAll('Time::Now','0'),c);
function check(maps,query){
  c.needle=query;c.ResetSearch(maps);
  assert.equal(c.page,0);
  assert.equal(c.hits.length,0);
  let steps=0;
  while(c.cursor<c.SearchCount()){
    c.SearchStep();assert.ok(++steps<=20);
  }
  const expected=c.paths.filter(p=>(!maps || /^maps\//i.test(p)) && p.toLowerCase().includes(query));
  const actual=query?c.hits.map(i=>c.paths[i]):Array.from({length:c.SearchCount()},(_,i)=>c.paths[c.SearchRow(i)]);
  assert.deepEqual(actual,expected);
  return steps;
}
check(true,'');
for(const bad of ['Maps/../bad.Map.Gbx','Maps/bad.Replay.Gbx','Replays/bad.Map.Gbx']) c.AddLocalPath(bad);
assert.equal(c.paths.length,0);
for(let i=0;i<15070;i++){
  c.AddLocalPath('Replays/Track'+i+'.Replay.Gbx');
  if(i<2252) c.AddLocalPath('Maps/Track'+i+(i%2?'.Challenge.Gbx':'.Map.Gbx'));
}
assert.equal(c.SearchCount(),2252);
const full=check(false,'track');
c.page=100;
const solo=check(true,'track');
assert.deepEqual([full,solo],[12,2]);
check(true,'');check(true,'track1');check(true,'replay');check(false,'replay');
c.ResetSearch(false);c.SearchStep();check(true,'track4');
c.reading=true;c.ResetSearch(false);c.SearchStep();assert.equal(c.cursor,0);
assert.match(src,/mapRows\.Resize\(0\);\s+ResetSearch\(false\)/);
assert.match(src,/if \(searchMaps != switching\) ResetSearch\(switching\)/);
assert.match(src,/uint i = needle=="" \? SearchRow\(n\) : hits\[n\]/);
console.log('Mixed library 17322 rows, solo 2252 maps. Search steps:',full,'->',solo,'. Filtering and row mapping passed.');

// Simulate the MP4 replay callback and count watcher probes for each path.
const fast = require('node:fs').readFileSync(__dirname+'/plugin/Fast.as','utf8').replaceAll('\r','');
const callback = (fast.match(/string RefreshToken[^]+?\n}/)[0]+'\n'+fast.match(/bool RefreshIntercept[^]+?\n}/)[0])
  .replace(/#if MP4\n([^]+?)#else[^]+?#endif/,'$1')
  .replace('string RefreshToken(uint kind,bool enabled)','function RefreshToken(kind,enabled)')
  .replace('bool RefreshIntercept(CMwStack &in stack, CMwNod@ node)','function RefreshIntercept()')
  .replace('cast<CGameManiaPlanet>(GetApp())','app').replace('catch {','catch (error) { throw error;')
  .replaceAll(' is null',' == null').replaceAll('Time::Now','now')
  .replace(/UI::IsKeyDown\([^)]+\)/g,'shift').replace(/IO::FileExists\(IO::FromStorageFolder\("dirty.flag"\)\)/g,'dirty')
  .replace(/\b(auto|string|uint) /g,'let ');
for(const mode of ['local','watcher','dirty','disabled','forced','expired','changed','empty']){
  let probes=0,checks=0;
  const ctx=vm.createContext({refreshStopped:false,now:700001,verified:false,quick:mode!=='disabled',shift:mode==='forced',dirty:mode==='dirty',
    lastNative:'v1',lastNativeAt:mode==='expired'?0:700000,nativeScope:'stadium|4',nativeHits:0,nativeMisses:0,
    app:{LoadedManiaTitle:{TitleId:'stadium'},ReplayRecordInfos:{Length:mode==='empty'?0:4}},
    LiveRevision:()=>{probes++;return mode==='watcher'?'v1':''},
    localReplays:{Check:()=>{checks++;return mode==='changed'?'v2':'v1'}},DiagnosticLog:()=>{}});
  vm.runInContext(callback,ctx);
  assert.equal(ctx.RefreshIntercept(),!['local','watcher'].includes(mode),mode);
  assert.equal(probes,['disabled','forced'].includes(mode)?0:1,mode);
  assert.equal(checks,['local','changed','expired','empty'].includes(mode)?1:0,mode);
}
console.log('Replay watcher probe counts and native fallback cases passed');
const fs=require('fs');
const read=src.slice(src.indexOf('void ReadIndex'),src.indexOf('uint SearchCount')).replaceAll('\r','')
  .replace('void ReadIndex()', 'function ReadIndex()')
  .replaceAll('Time::Now','clock()').replaceAll('UI::IsOverlayShown()','true')
  .replaceAll('IO::FromStorageFolder','String').replaceAll('.Resize(0)','.length=0')
  .replace(/IO::File (\w+)\([^;]+;/g,'let $1 = openFile();')
  .replace(/\b(bool|uint|string) /g,'let ').replaceAll('yield();','').replaceAll('.Length','.length');
for(const mode of ['maps','mixed','interrupted','failed','snapshot','watcherError']){
  let probes=0, t=0;
  const ctx=vm.createContext({refreshGeneration:0,refreshStopped:false,indexed:true,reading:false,mapsOnly:mode==='maps',paths:[],mapRows:[],keys:[],
    loading:false,racing:false,visible:true,clock:()=>++t,DiagnosticLog:()=>{},ResetSearch:()=>{},
    LiveRevision:()=>{probes++;if(mode==='watcherError')throw Error();return mode==='snapshot'?'v1':''},
    SnapshotReady:()=>true,openFile:()=>({EOF:()=>true,Close:()=>{}}),
    ScanLocal:folder=>{if(folder==='Replays' && mode==='failed')throw Error();return mode!=='interrupted'}});
  vm.runInContext(read,ctx);ctx.ReadIndex();
  assert.equal(ctx.reading,false,mode);
  assert.equal(ctx.indexed,['maps','mixed','snapshot'].includes(mode),mode);
  assert.equal(probes,mode==='maps'?0:1);
  if(ctx.indexed)assert.ok(ctx.searchStarted>1);
  else assert.ok(ctx.note.length>0);
}
console.log('Reload error, cancellation, maps-only watcher skip and search timing passed.');
if(process.argv[2]){
  const path=require('node:path');
  c.paths.length=c.keys.length=c.mapRows.length=0;c.reading=false;
  for(const folder of ['Maps','Replays']){
    const root=path.join(process.argv[2],folder);
    if(!fs.existsSync(root))continue;
    for(const p of fs.readdirSync(root,{recursive:true}))c.AddLocalPath(folder+'/'+p.replaceAll('\\','/'));
  }
  for(const q of ['','bestcp','tnslight613','005']){
    const full=check(false,q),all=q?c.hits.length:c.SearchCount();
    const solo=check(true,q);
    console.log(q||'all',all,'matches',full,'steps',q?c.hits.length:c.SearchCount(),'solo maps',solo,'steps');
  }
}

// Run the shutdown body with a failed first detach and a repeated destroy.
const stop=fast.match(/void StopFast[^]+?\n}/)[0];
for(const mp4 of [true,false]){
  const calls=[],errors=[];
  const ctx=vm.createContext({refreshGeneration:0,hooked:mp4,mapHook:mp4,reading:true,indexed:true,assignedTitle:'',
    localMaps:{pending:true,valid:true},localReplays:{pending:true,valid:true},
    ClearSwitch:()=>{},EndCatalog:()=>calls.push('end'),MapRefresh:'map',RefreshIntercept:'replay',
    DiagnosticWarning:m=>errors.push(m),getExceptionInfo:()=>'detach test',
    reset:(name,proc,fn)=>{
      assert.equal(name,'CGameDataFileManagerScript');
      assert.equal(proc,fn==='map'?'Map_RefreshFromDisk':'Replay_RefreshFromDisk');
      assert.equal(ctx.refreshStopped,true);
      calls.push(fn);if(calls.length===1)throw Error('detach test');
    }});
  vm.runInContext(stop.replace(/#if MP4([^]+?)#endif/,mp4?'$1':'').replace('void ','function ')
    .replaceAll('Dev::ResetInterceptProc','reset').replaceAll('catch {','catch(e) {'),ctx);
  ctx.StopFast();ctx.StopFast();
  assert.deepEqual(calls,mp4?['map','replay','end','map','end']:[]);
  assert.equal(errors.length,mp4?1:0);
  if(mp4)assert.match(errors[0],/map callback cleanup failed: detach test/);
  for(const key of ['reading','indexed','mapHook','hooked'])assert.equal(ctx[key],false);
  if(mp4)for(const disk of [ctx.localMaps,ctx.localReplays])assert.equal(disk.pending,false);
}
assert.equal(fast.match(/if \(refreshStopped\) return true;/g).length,2);
console.log('Shutdown cancellation, independent detach and retry passed');

// Exercise actual lifecycle bodies against a registry that rejects duplicate hooks.
const mainSource=fs.readFileSync(__dirname+'/plugin/Main.as','utf8').replaceAll('\r','');
const enable=mainSource.match(/void OnEnabled[^]+?\n}/)[0];
const attach=fast.match(/void AttachRefreshCallbacks[^]+?\n}/)[0];
for(const mp4 of [true,false]){
  const live=new Set(),warnings=[];
  let attachCount=0,failMap=true;
  const c=vm.createContext({localMaps:{},localReplays:{},hooked:false,mapHook:false,
    refreshStopped:false,refreshGeneration:0,assignedTitle:'',MapRefresh:'map',RefreshIntercept:'replay',
    ClearSwitch:()=>{},EndCatalog:()=>{},DiagnosticLog:()=>{},DiagnosticWarning:m=>warnings.push(m),
    getExceptionInfo:()=>'simulated failure',register:(name,proc,fn)=>{
      attachCount++;if(live.has(fn))throw Error('duplicate');live.add(fn);
    },reset:(name,proc,fn)=>{
      if(fn==='map'&&failMap){failMap=false;throw Error('detach failed')}
      if(!live.delete(fn))throw Error('missing');
    }});
  vm.runInContext([attach,stop,enable].join('\n').replace(/#if MP4([^]+?)#endif/g,mp4?'$1':'')
    .replaceAll('void ','function ').replaceAll('Time::Now','1000').replaceAll('catch {','catch(e) {')
    .replaceAll('Dev::ResetInterceptProc','reset').replaceAll('Dev::InterceptProc','register'),c);
  if(mp4)c.AttachRefreshCallbacks();
  for(let i=0;i<100;i++){
    c.StopFast();assert.equal(c.refreshStopped,true);
    c.OnEnabled();c.OnEnabled();
    assert.equal(c.refreshStopped,false);
    assert.equal(live.size,mp4?2:0);
    assert.equal(c.refreshGeneration,i+1);
  }
  c.StopFast();assert.equal(live.size,0);
  assert.equal(attachCount,mp4?201:0);
  assert.equal(warnings.length,mp4?1:0);
}
console.log('100 disable/enable cycles on each simulated target, duplicate enable and failed detach passed');
