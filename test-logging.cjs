const fs = require('node:fs');
const assert = require('node:assert/strict');
const files = fs.readdirSync(__dirname + '/plugin').filter(n => n.endsWith('.as'));
const read = fn => fs.readFileSync(__dirname + '/plugin/' + fn, 'utf8').replaceAll('\r','');
const diagnostics = read('Diagnostics.as');
assert.match(diagnostics, /bool verboseConsoleDiagnostics\s*=\s*false;/);
assert.match(diagnostics, /name="Verbose console diagnostics"/);

// Every console write must be routed through one of the two gated helpers or
// the always-on warning helper. Prevent future accidental unguarded traces.
const raw = [];
for (const file of files) {
  for (const match of read(file).matchAll(/\b(print|warn|error|trace)\s*\(/g)) raw.push(file + ':' + match[1]);
}
assert.deepEqual(raw.sort(), ['Clock.as:print','Clock.as:print','Diagnostics.as:print','Diagnostics.as:warn'].sort());
for (const [file, pattern] of [
  ['Fast.as', /DiagnosticWarning\("PitStop \| callback unavailable:/],
  ['Fast.as', /DiagnosticWarning\("PitStop \| map callback unavailable:/],
  ['Startup.as', /DiagnosticWarning\("PitStop \| startup title unavailable"/],
  ['Textures.as', /DiagnosticWarning\("PitStop \| texture folder unavailable"/],
  ['Textures.as', /DiagnosticWarning\("PitStop \| texture preload stopped:/],
  ['Textures.as', /DiagnosticWarning\("PitStop \| texture profile unavailable"/],
  ['Assets.as', /else DiagnosticWarning\("PitStop \| " \+ message\)/],
  ['Assets.as', /items == "scan failed"[\s\S]*?DiagnosticWarning\("PitStop \| " \+ assetReport\)/],
]) assert.match(read(file), pattern, file);
assert.match(read('Assets.as'), /assetStatus = message;[\s\S]*?DiagnosticWarning/);
assert.match(read('Assets.as'), /if \(assetStatus != ""\) \{\s*UI::TextWrapped\(assetStatus\)/);
assert.match(read('Assets.as'), /if \(assetReport != ""\) UI::TextWrapped\(assetReport\);/);

function selectGame(txt, game) {
  const stack = []; let active = true;
  return txt.split('\n').filter(line => {
    const hit = line.match(/^#if (MP4|TURBO)$/);
    if (hit) { stack.push([active, hit[1] === game]); active = active && hit[1] === game; return false; }
    if (line === '#else') { active = stack.at(-1)[0] && !stack.at(-1)[1]; return false; }
    if (line === '#endif') { active = stack.pop()[0]; return false; }
    return active;
  }).join('\n');
}
const frames = read('Frames.as');
const longs = read('LongLoads.as');
const frameReset = frames.slice(frames.indexOf('void FrameReset'), frames.indexOf('void FrameContext'));
const frameSample = frames.slice(frames.indexOf('void FrameSample'), frames.indexOf('void FramePanel'));
const longEvent = longs.slice(longs.indexOf('void LongEvent'), longs.indexOf('#if MP4'));
const clock = read('Clock.as');
const basic = diagnostics.slice(diagnostics.indexOf('void DiagnosticLog'));
for (const game of ['MP4','TURBO']) {
  const source = selectGame(clock,game);
  const timing = source.slice(source.indexOf('void Timing'));
  let js = (basic + timing + frameReset + frameSample + longEvent)
    .replace(/void (\w+)\(([^)]*)\)/g,(_m,n,a)=>'function '+n+'('+a.replace(/const string &in |\buint\s+/g,'')+')')
    .replace(/\b(uint|string) (\w+)\s*=/g,'let $2 =')
    .replaceAll('uint(Time::Now)','Time.Now')
    .replaceAll('Time::FormatString','Time.FormatString')
    .replaceAll('.Length','.length').replaceAll('.InsertLast(','.push(')
    .replaceAll('.RemoveAt(0)','.shift()');
  let verboseConsoleDiagnostics = false;
  const consoleLines=[], warnings=[];
  const print = v => consoleLines.push(v), warn = v => warnings.push(v);
  const Time={Now:5000,FormatString:()=> '12:00:00'};
  let anchorSecond=101,anchorTick=5000;
  let frameStart=1,frameCount=0,frameMode=0,framePeak=0,framePeakAt=0,lateCount=0,frameLog=0,lastFrameMode=0;
  let frameSummary=['','',''],slowRows=[],slowCount=0;
  eval(js + `
    // Replay 1,000 successive two-second race pacing windows with >=50ms
    // peaks, which formerly logged each window. Keep measuring while quiet.
    for(let i=0;i<1000;i++){
      FrameSample(frameStart+50,50);
      FrameSample(frameStart+2000,100);
    }
    assert.equal(consoleLines.length,0);
    assert(frameSummary[0].includes("Race"));
    assert(frameSummary[0].includes("100 ms"));
    assert(frameLog>0);
    for(let i=0;i<31;i++)Timing("callback gap "+(300+i)+" ms in Race");
    for(let i=0;i<40;i++)DiagnosticLog("PitStop | native disk refresh, records="+i);
    for(let i=0;i<12;i++)LongEvent("Load",3000+i,300);
    assert.equal(consoleLines.length,0);
    assert.equal(slowCount,12); assert.equal(slowRows.length,10);
    DiagnosticWarning("PitStop | callback unavailable");
    DiagnosticWarning("PitStop | Refresh timed out");
    assert.equal(warnings.length,2);
    // Toggle immediately: same frame telemetry and profiler message grammar
    // remains available, including Turbo's timestamp alignment.
    verboseConsoleDiagnostics=true;
    FrameSample(frameStart+50,50);
    FrameSample(frameStart+2000,100);
    Timing("callback gap 777 ms in Race");
    DiagnosticLog("PitStop | native disk refresh, records=23");
    LongEvent("Load",3200,401);
    assert.equal(consoleLines.length,4);
    assert(consoleLines[0].includes("PitStop | frames Race span="));
    assert(consoleLines[1].endsWith("PitStop | callback gap 777 ms in Race"));
    assert.equal(consoleLines[2],"PitStop | native disk refresh, records=23");
    assert(consoleLines[3].includes("PitStop | long Load"));
    if(game==="TURBO")assert(consoleLines[0].startsWith("[12:00:00.000]"));
    DiagnosticWarning("PitStop | texture profile unavailable");
    assert.equal(warnings.length,3);
    verboseConsoleDiagnostics=false;
    Timing("callback gap 888 ms in Race"); DiagnosticLog("PitStop | context");
    assert.equal(consoleLines.length,4);
  `);
  console.log(game + ': 1000 noisy frame windows + 31 callback gaps + 40 refresh traces + 12 long events silent; dashboard values intact; debug toggle and warnings pass');
}
console.log('All console policy assertions passed');
