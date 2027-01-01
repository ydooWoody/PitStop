// Run the plugin's MP4 menu and transition code against simulated engine frames.
// This checks call ordering and guards, not AngelScript compilation or catalog contents.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const read = file => fs.readFileSync(__dirname + '/plugin/' + file + '.as','utf8');
const src = read('Assets');
const js = [
  read('Direct').match(/bool LocalMapName[^]+?\n}/)[0],
  src.match(/string LocalEditorPath[^]+?\n}/)[0],
  src.match(/void CheckEditorOpen[^]+?\n}/)[0],
  src.slice(src.indexOf('const uint AssetOutbound'),src.lastIndexOf('#endif'))
].join('\n')
.replace(/const uint/g,'const').replace('uint assetStage, assetStarted, assetStepAt;', '')
.replace(/(?:void|bool|string) (\w+)\(([^)]*)\) \{/g, (_,name,args) =>
  'function '+name+'('+args.replace(/const string &in |CGameManiaPlanet@ |uint /g,'')+') {')
.replace(/string\[\] choices = \{(.+)\};/,'let choices = [$1];')
.replace(/\b(auto|string|bool|uint) /g,'let ').replaceAll('!is null','!= null').replaceAll('is null','== null')
.replaceAll('ToLower()', 'toLowerCase()').replaceAll('.StartsWith(','.startsWith(')
.replaceAll('.EndsWith(','.endsWith(').replaceAll('.Contains(','.includes(')
.replaceAll('.Replace(','.replaceAll(').replaceAll('.SubStr(','.slice(').replaceAll('.Length','.length')
.replaceAll('UI::IsKeyDown(UI::Key::Escape)','esc').replaceAll('UI::','ui.').replaceAll('IO::','io.')
.replaceAll('Time::Now','now').replace(/CGameManiaPlanetScriptAPI::EContext::(\w+)/g,'"$1"');
const titles = ['Stadium','Canyon','Valley','Lagoon'].map(x=>'TM'+x+'@nadeo');
function fixture(home) {
  const calls=[], api={CurrentServerLogin:'',EnterTitle:id=>calls.push(id)};
  const app={ManiaPlanetScriptAPI:api, MenuManager:{MenuCustom_CurrentManiaApp:{Menu_Quit:()=>calls.push('leave')}},
    ManiaTitleControlScriptAPI:{IsReady:true, EditMap:file=>calls.push(file)}};
  const noop=()=>{};
  const c=vm.createContext({ready:true,loading:false,browser:false,esc:false,channelPage:false,
    joined:false,waitingForMenu:false,awaitingTrack:false,directTitle:'',assetBusy:false,
    assetStatus:'',assetStage:0,savedEditorMap:'',savedEditorTitle:'',now:0,
    DiagnosticLog:noop,DiagnosticWarning:noop,TextureEnvironment:id=>id.slice(2,-6),
    ui:{SameLine:noop,TextWrapped:noop,Button:name=>name===c.click,TreeNode:()=>true,TreePop:noop},
    io:{FileExists:()=>!c.deleted,FromUserGameFolder:p=>'C:/Local/'+p},wstring:String,AssetReady:()=>c.editorReady});
  vm.runInContext(js,c);
  function step(t,id=home,ctx='MenuCustom'){
    c.now=t;
    app.LoadedManiaTitle=id?{TitleId:id}:null;
    c.stations=api.ActiveContext_MenuStationsDisplayed=ctx==='MenuManiaPlanet';
    api.ActiveContext=ctx;
    c.UpdateAssetTrip(app,t);
  }
  function click(name){c.click=name;c.AssetTripPanel(app)}
  step(0);
  return {app,api,c,calls,step,click};
}
let n=0;
const card='MenuManiaPlanet';
for(const home of titles) for(const via of titles) if(home!==via) {
  const button='Via '+via.slice(2,-6);
  for(const fromMenu of [false,true]) {
    for(const mode of ['auto','manual','escape','timeout','map','third','editor','channel','play','browser','loading','otherContext','joined','awaitingTrack','waitingForMenu']) {
      const {app,api,c,calls,step,click}=fixture(home);
      if(!fromMenu) step(0,home,card);
      click(button);
      if(fromMenu) {
        step(10);step(50,null,'Unknown');step(100,home,card);step(349,home,card);
        assert.deepEqual(calls,['leave']);
        step(350,home,card);
      }
      assert.deepEqual(calls,fromMenu?['leave',via]:[via]);
      calls.length=0;
      step(400,null,'Unknown');step(500,via);
      api.ActiveContext_ClassicDialogDisplayed=true;step(1700,via);
      api.ActiveContext_ClassicDialogDisplayed=false;step(1950,via);assert.deepEqual(calls,[]);
      if(mode==='manual') step(2000,via,card);
      else if(mode==='auto') {
        step(2699,via);assert.deepEqual(calls,[]);
        step(2700,via);assert.deepEqual(calls,['leave']);step(4800,via);assert.deepEqual(calls,['leave']);step(5000,null,'Unknown');
      } else {
        c.esc=mode==='escape';c.channelPage=mode==='channel';c[mode]=true;
        if(mode==='map')api.CurrentMap={};
        if(mode==='editor')app.Editor={};
        if(mode==='play')app.CurrentPlayground={};
        step(mode==='timeout'?120000:3000,mode==='third'?'Other':via,mode==='otherContext'?'Solo':'MenuCustom');
        assert.equal(c.assetStage,0);assert.deepEqual(calls,[]);n++;continue;
      }
      step(5200,via,card);step(5600,via,card);step(6600,via,card);step(6900,null,'Unknown');
      assert.deepEqual(calls,mode==='manual'?[home]:['leave',home]);
      c.ready=false;step(7100);assert.notEqual(c.assetStage,0);
      c.ready=true;step(7500);assert.equal(c.assetStage,0);assert.ok(c.assetStatus.includes(home));n++;
    }
  }
  for(const reason of ['escape','wrongTitle','back','editor','stop']) {
    const {c,calls,step,click,app}=fixture(home);
    click(button);step(50,home,card);
    c.esc=reason==='escape';
    if(reason==='stop')click('Stop automatic return');
    if(reason==='editor')app.Editor={};
    step(600,reason==='wrongTitle'?via:home,reason==='back'?'MenuCustom':card);
    assert.equal(c.assetStage,0);assert.deepEqual(calls,['leave']);n++;
  }
}
console.log(n,'simulated title routes and guard cases passed');
for(const mode of ['success','deleted','dialog','wrongTitle','editor','joined','server','timeout','escape']) {
  const {c,calls,app,api,step,click}=fixture(titles[0]);
  for(const bad of ['../x.Map.Gbx','Maps/../../x.Map.Gbx','C:\\x.Map.Gbx','//net/x.Map.Gbx','x.Item.Gbx',''])
    assert.equal(c.LocalEditorPath(bad),'');
  assert.equal(c.LocalEditorPath('C:/Local/Maps/Foo/x.Map.Gbx'),'Maps/Foo/x.Map.Gbx');
  c.savedEditorMap=c.LocalEditorPath('Maps\\Local\\雪.Map.Gbx');
  c.savedEditorTitle=titles[0];
  c.deleted=mode==='deleted';api.ActiveContext_ClassicDialogDisplayed=mode==='dialog';
  if(mode==='wrongTitle')step(10,titles[1]);
  if(mode==='editor')app.Editor={};
  if(mode==='server')api.CurrentServerLogin='server';
  c.joined=mode==='joined';click('Reopen saved map');
  if(['success','timeout','escape'].includes(mode)){
    assert.deepEqual(calls,['Local\\雪.Map.Gbx']);
    c.CheckEditorOpen(app,200);assert.equal(c.editPending,true);
    c.editorReady=true;c.esc=mode==='escape';
    c.CheckEditorOpen(app,mode==='timeout'?60000:300);
    assert.equal(c.editPending,false);
    assert.equal(c.editorNotice.includes('Editor ready'),mode==='success');
  } else assert.deepEqual(calls,[]);
}
console.log('Saved map path, menu guards, timeout and editor timing passed');

// Run AssetFolder.Compare with simulated filesystem metadata.
const compare = src.match(/string Compare[^]+?\n    }/)[0]
  .replace('string Compare(const string &in folder)', 'function compare(folder)')
  .replace('dictionary@ nextFiles = dictionary()', 'let nextFiles = new Map()')
  .replace('nextFiles.Set','nextFiles.set').replace('@baseline','baseline')
  .replace('baseline.Get(key, old)', '(baseline.has(key) && (old = baseline.get(key)))')
  .replaceAll('!is null','!= null').replaceAll('IO::','io.').replaceAll('Time::Now','0')
  .replace(/\b(?:string|uint|uint64|int64|auto) /g,'let ').replaceAll('.Length','.length')
  .replaceAll('.Replace(','.replaceAll(').replaceAll('.ToLower()', '.toLowerCase()')
  .replaceAll('.EndsWith(','.endsWith(').replaceAll('.StartsWith(','.startsWith(');
for(const folder of ['Items','Blocks']){
  const files = {'a.gbx':[1,10],'ignore.txt':[1,10]};
  const io={FromUserGameFolder:()=>'',FolderExists:()=>true,IndexFolder:()=>Object.keys(files),
    FileExists:p=>!!files[p.slice(1)],FileModifiedTime:p=>files[p.slice(1)][0],FileSize:p=>files[p.slice(1)][1]};
  const ctx=vm.createContext({io,baseline:null,previousCount:0,replacements:false});
  vm.runInContext(compare,ctx);
  const scan=()=>ctx.compare(folder);
  assert.equal(scan(),'1 GBX files on disk');
  files['b.gbx']=[1,12];delete files['a.gbx'];
  assert.match(scan(),/1 added, 0 modified, 1 removed/);
  files['b.gbx']=[2,12];files['c.gbx']=[3,0];
  assert.match(scan(),/incomplete/);
  assert.equal(ctx.replacements,false);
  delete files['c.gbx'];
  assert.match(scan(),/0 added, 1 modified, 0 removed/);
  assert.equal(ctx.replacements,true);
  assert.match(scan(),/0 added, 0 modified, 0 removed/);
  assert.equal(ctx.replacements,true);
  files['b.gbx']=[2,13];
  assert.match(scan(),/1 modified/);
}
console.log('Item and block comparison, incomplete scan and persistent warning passed');
