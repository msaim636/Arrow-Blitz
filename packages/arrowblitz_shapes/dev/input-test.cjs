// Pointer logic and canvas coordinates in a simulated DOM. Use a phone for feel and frame times.
const vm=require('node:vm'),fs=require('node:fs'),assert=require('node:assert/strict');
const page=fs.readFileSync(__dirname+'/../../../preview/ArrowBlitz-Sky-300-Play.html','utf8');
const script=page.split('<script>')[1].split('</script>')[0];
const harness=fs.readFileSync(__dirname+'/preview-test.cjs','utf8');
const stubs=harness.slice(harness.indexOf('const fakeContext'),harness.indexOf('vm.runInContext(script'));
const ctx=new Function('vm','assert','html',stubs+'\nreturn context;')(vm,assert,page);
vm.runInContext(script,ctx);
vm.runInContext(`
const dims=[[282,354],[328,454],[365,521],[384,282]];
board.setPointerCapture=()=>{};
board.getBoundingClientRect=()=>({left:13,top:142});
function touch(p,type='pointerup',delta=0){
  const e={pointerType:'touch',pointerId:1,clientX:13+bx+(p%b.w+.5)*z,clientY:142+by+((p/b.w|0)+.5)*z};
  board.onpointerdown(e);
  if(delta)board.onpointermove({...e,clientX:e.clientX+delta});
  board['on'+type]({...e,type,clientX:e.clientX+delta});
}
let steps=0;
for(let id=1;id<=300;id++){
 [board.clientWidth,board.clientHeight]=dims[id%4];
 openLevel(id,true);
 const k=b.guide[0],p=b.arrows[k][0];
 assert(bx>=0&&by>=0&&bx+z*b.w<=w+.0001&&by+z*b.h<=h+.0001);
 touch(p,'pointercancel');touch(p,'pointerup',22);
 assert.equal(s.left,b.arrows.length);assert.equal(s.lives,3);
 if(b.mask.includes('0'))touch(b.mask.indexOf('0'));
 assert.equal(s.left,b.arrows.length);
 $('#hint').click();assert.equal(hint,k);
 touch(p);assert.equal(s.left,b.arrows.length-1);
 const next=b.guide[1],end=b.arrows[next].at(-1);
 scaleAt(2.25,bx+(end%b.w+.5)*z,by+((end/b.w|0)+.5)*z);
 assert(zoom>1);touch(end);
 assert.equal(s.left,b.arrows.length-2);assert.equal(s.lives,3);steps+=2;
}
globalThis.verified=steps;
`,ctx,{timeout:60000});
console.log('PASS',ctx.verified,'simulated taps across 300 layouts, including zoom, cancelled gestures, drags, hints and masked gaps.');
