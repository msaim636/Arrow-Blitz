// Run from anywhere using Node 18+. No npm dependencies.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const pack = require('../assets/rapid.json');
const orders = require('./solutions.json');
assert.equal(pack.schema, 1);
assert.equal(pack.pack,'sky-rapid-1');
assert.equal(pack.levels.length,250);
assert.equal(orders.length,250);
const shapes = new Set(), counts = {}, starts = {}, depths = {};
const min = (rows,k)=>Math.min(...rows.map(r=>r[k]));
const max = (rows,k)=>Math.max(...rows.map(r=>r[k]));
const sum = (rows,k)=>rows.reduce((v,r)=>v+r[k],0);
const rows=pack.levels.map(({w,h,mask,arrows,id,name,kind},index)=>{
  assert.equal(index+1,id);
  assert.equal(w*h,mask.length);
  assert(/^[0-4]+$/.test(mask));
  const signature=w+'-'+mask.replace(/[1-4]/g,'1');
  assert(!shapes.has(signature),'repeated outline at '+id);
  shapes.add(signature);
  counts[kind]=(counts[kind]||0)+1;
  assert.equal(arrows.length,16);
  const owner=new Int16Array(w*h).fill(-1);
  let bends=0, longest=0, longestRun=0;
  const rays=arrows.map((a,k)=>{
    assert(a.length>=2&&a.length<=5);
    let run=0,prev=0,turned=false;
    longest=Math.max(longest,a.length);
    a.forEach((p,i)=>{
      assert(Number.isInteger(p)&&p>=0&&p<w*h);
      assert.equal(owner[p],-1);
      assert.notEqual(mask[p],'0');
      owner[p]=k;
      if(!i)return;
      const q=a[i-1],d=p-q;
      assert.equal(Math.abs(p%w-q%w)+Math.abs(Math.floor(p/w)-Math.floor(q/w)),1);
      if(i>1&&d!==prev)turned=true;
      run=d===prev?run+1:1;
      prev=d;
      assert(run<=3);
      longestRun=Math.max(longestRun,run);
    });
    if(turned)bends++;
    let x=a.at(-1)%w, y=Math.floor(a.at(-1)/w);
    const dx=x-a.at(-2)%w,dy=y-Math.floor(a.at(-2)/w),out=[];
    // A gap in the silhouette is transparent. Keep looking to the board edge.
    for(x+=dx,y+=dy;x>=0&&x<w&&y>=0&&y<h;x+=dx,y+=dy)out.push(x+y*w);
    return out;
  });
  for(let k=0;k<mask.length;k++)assert.equal(owner[k]!==-1,mask[k]!=='0');
  const blocks=rays.map(ray=>ray.reduce((v,p)=>owner[p]<0?v:v|(1<<owner[p]),0));
  const free=blocks.filter(x=>x===0).length;
  assert(free>=4&&free<=6,'start '+id);
  let remaining=65535,layers=0;
  while(remaining){
    let removed=0;
    for(let i=0;i<16;i++)if((remaining&(1<<i)) && !(blocks[i]&remaining))removed|=1<<i;
    assert(removed,'cycle '+id);
    remaining^=removed;
    layers++;
  }
  assert(layers>=4&&layers<=7,'layers '+id);
  starts[free]=(starts[free]||0)+1;
  depths[layers]=(depths[layers]||0)+1;
  // Explore the entire state graph, including alternative player choices.
  const seen=new Uint8Array(65536);
  let reachable=0, furthestSingle=0;
  function visit(live,count){
    if(seen[live])return;
    seen[live]=1;reachable++;
    if(!live)return;
    let choices=0;
    for(let i=0;i<16;i++)if((live&(1<<i)) && !(live&blocks[i])){
      choices++;
      visit(live^(1<<i),count-1);
    }
    assert(choices>0,'dead end '+id);
    if(choices===1)furthestSingle=Math.max(furthestSingle,count);
  }
  visit(65535,16);
  assert(seen[0]);
  assert.equal(orders[index].length,16);
  for(const k of orders[index]){
    assert.equal(owner[arrows[k][0]],k);
    assert(rays[k].every(p=>owner[p]===-1));
    arrows[k].forEach(p=>owner[p]=-1);
  }
  assert(owner.every(v=>v===-1));
  return {id,name,kind,w,h,cells:mask.replaceAll('0','').length,arrows:16,
    openingMoves:free,layers,bends,longest,longestRun,reachable,furthestSingle};
});
const report={verified:rows.length,uniqueMasks:shapes.size,counts,arrows:sum(rows,'arrows'),cells:sum(rows,'cells'),
  minCells:min(rows,'cells'),maxCells:max(rows,'cells'),starts,depths,bent:sum(rows,'bends'),
  maxLength:max(rows,'longest'),maxRun:max(rows,'longestRun'),reachableStates:sum(rows,'reachable'),
  maximumArrowsWithOneChoice:max(rows,'furthestSingle'),deadEnds:0};
console.log(report);
if(process.argv.includes('--report')){
  fs.writeFileSync(__dirname+'/summary.json',JSON.stringify(report,null,2)+'\n');
  fs.writeFileSync(__dirname+'/board-report.csv',[Object.keys(rows[0]).join(','),...rows.map(r=>Object.values(r).join(','))].join('\n')+'\n');
}
