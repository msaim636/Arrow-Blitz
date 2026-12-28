// Exercise actual frame callbacks from the single-file preview under a manual
// clock. Also compare live contact detection with a separate cell scan.
'use strict';
const vm=require('node:vm'),fs=require('node:fs'),assert=require('node:assert/strict');
const root=__dirname+'/../';
const page=fs.readFileSync(root+'../preview/ArrowBlitz-Motion-Play.html','utf8');
const script=page.split('<script>')[1].split('</script>')[0];
const harness=fs.readFileSync(__dirname+'/preview-test.cjs','utf8');
const stubs=harness.slice(harness.indexOf('const fakeContext'),harness.indexOf('vm.runInContext(script'));
const ctx=new Function('vm','assert','html',stubs+'\nreturn context;')(vm,assert,page);
vm.runInContext(script,ctx);
ctx.require=require;
vm.runInContext(`
let pending=[],now=0,events=[],audioLog=[];
performance.now=()=>now;
matchMedia=()=>({matches:false});
requestAnimationFrame=f=>pending.push(f);
function step(dt){now+=dt;const q=pending;pending=[];q.forEach(f=>f(now))}
function waitEnd(){for(let j=0;j<100 && pending.length;j++)step(10);assert(!locked)}
board.clientWidth=355;board.clientHeight=470;resize();
const ordinaryCue=cue;
cue=key=>{events.push(key);ordinaryCue(key)};
globalThis.AudioContext=class{
  state='running';
  createBuffer(_,length,sr){assert.equal(sr,48000);return {getChannelData:()=>new Float32Array(length)}}
  createBufferSource(){return {connect(){},start(){audioLog.push('play')}}}
  createGain(){return {gain:{},connect(){}}}
};
`,ctx);
ctx.atob=s=>Buffer.from(s,'base64').toString('latin1');
ctx.Buffer=Buffer;
ctx.root=root;
vm.runInContext(`
for(const [id,bytes] of Object.entries(audioFiles)){
 const f=require('fs').readFileSync(root+'assets/sfx/'+id+'.wav');
 assert.equal(f.toString('base64'),bytes);
 assert.equal(f.readUInt32LE(24),48000);
 assert.equal(f.readUInt16LE(22),1);
 assert.equal(f.readUInt32LE(40),f.length-44);
 let peak=0;for(let j=44;j<f.length;j+=2)peak=Math.max(peak,Math.abs(f.readInt16LE(j)));
 assert(peak<30000&&peak>8000);
}
unlockSound();openLevel(1,true);assert(locked);assert.equal(entry,0);
select(0);assert.equal(s.lives,3);step(160);
assert(entry>0&&entry<1);assert(!out || out<0);step(420);assert(!locked);
assert.equal(entry,1);assert.deepEqual(events,['entry']);
select(9);waitEnd();select(3);waitEnd();assert.equal(s.left,8);
let hit=contact(2),move=trip(b,b.arrows[2],hit);
assert.equal(hit.steps,3);assert.equal(hit.owner,1);
const start=now;select(2);select(2);
step(move.at-1);assert(travel>0&&travel<hit.travel);assert(!s.red.has(2));
assert.equal(events.at(-1),'slide');step(1);
assert.equal(travel,hit.travel);assert(s.red.has(2));assert.equal(events.at(-1),'impact');
step(64);assert.equal(travel,hit.travel);assert.equal(s.lives,3);
step(move.back/2);assert(Math.abs(travel-hit.travel/4)<1e-7);
step(move.back/2);assert(!locked);assert.equal(s.lives,2);assert.equal(travel,0);
assert(s.red.has(2));assert.equal(s.left,8);assert.equal(events.filter(e=>e==='impact').length,1);
select(1);waitEnd();assert(free(2)&&s.red.has(2));select(2);waitEnd();assert(!s.red.has(2));
for(const k of [4,7,8,0,6,5]){assert(free(k));select(k);waitEnd()}
assert.equal(s.left,0);assert.equal(events.at(-1),'clear');
assert.equal(events.length,audioLog.length);
const before=audioLog.length;
sound.onclick();openLevel(1,true);waitEnd();select(2);step(40);openLevel(2,true);waitEnd();
assert.equal(audioLog.length,before);assert.equal(s.lives,3);
openLevel(1);assert.equal(s.red.size,0);assert.equal(s.lives,3);assert(!locked);
sound.onclick();assert.equal(audioLog.length,before+1);
matchMedia=()=>({matches:true});
board.clientWidth=board.clientHeight=0;
let samples=0,throughGaps=0;
for(let id=1;id<=levels.length;id++){
 openLevel(id,true);
 for(let k=0;k<b.arrows.length;k++){
  const p=b.arrows[k],x=p.at(-1)%b.w,y=Math.floor(p.at(-1)/b.w);
  const vx=x-p.at(-2)%b.w,vy=y-Math.floor(p.at(-2)/b.w);let first=-1;
  for(let n=1;n<=Math.max(b.w,b.h);n++){
   const qx=x+vx*n,qy=y+vy*n;
   if(qx<0||qx>=b.w||qy<0||qy>=b.h)break;
   if(s.owner[qy*b.w+qx]>=0){first=qy*b.w+qx;break}
  }
  const h=contact(k);
  assert.equal(h?.cell??-1,first);
  if(!h)continue;
  samples++;if(h.steps>1)throughGaps++;
  const m=trip(b,p,h);
  assert(h.travel>0&&h.travel<h.steps);
  assert.equal(bump(h,m,0),0);assert.equal(bump(h,m,m.ms),0);
  assert.equal(bump(h,m,m.at+32),h.travel);
  for(let t=0;t<=m.ms;t+=11){const z=bump(h,m,t);assert(z>=0&&z<=h.travel)}
 }
}
globalThis.report={samples,throughGaps};
`,ctx,{timeout:60000});
console.log('PASS • Entry, adjacent and distant blockers, impact timing, pause, return, persistent red, retry, exit, completion, mute, cancellation and WAV parity.',ctx.report);
