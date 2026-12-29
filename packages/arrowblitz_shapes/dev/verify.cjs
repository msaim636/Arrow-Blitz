// Node 18+. No dependencies. Recompute every result directly from the shipped data.
// Run with --write only when authoring the package.
'use strict';
const fs=require('node:fs'),assert=require('node:assert/strict'),page=require('../assets/levels.json');
const write=process.argv.includes('--write'), boards=page.levels;
const solutions=write?[]:require('./solutions.json');
const ranges=[[1,2,'Easy'],[3,3,'Easy'],[4,7,'Easy'],[8,50,'Easy+'],[51,100,'Intermediate'],[101,150,'Challenging'],[151,200,'Hard'],[201,250,'Expert'],[251,280,'Master'],[281,300,'Extreme']];
const table=['level,board,type,difficulty,width,height,used_cells,arrows,initial_moves,dependency_layers,right,down,left,up,single_direction_from_start,max_guide_run,longest_arrow,bent_arrows,peak_same_heading_3x3,peak_same_heading_corner_4x4,peak_total_corner_3x3'];
const layouts=new Set(), silhouettes=new Set(),rows=[];
let seed=9356167;
const pick=n=>((seed=Math.imul(seed,1664525)+1013904223>>>0)%n);
assert.equal(page.schema,1);assert.equal(page.pack,'sky-shapes-5');assert.equal(boards.length,300);
if(!write)assert.equal(solutions.length,300);
const sum=(a,k)=>a.reduce((s,x)=>s+x[k],0);
const span=(a,k)=>[Math.min(...a.map(x=>x[k])),Math.max(...a.map(x=>x[k]))];
for(const [index,b] of boards.entries()){
 const {id,name,kind,w,h,mask,arrows:A,guide}=b, N=A.length;
 const ck=(pass,why)=>{if(!pass)throw Error('Level '+id+' • '+why)};
 const band=ranges.find(([a,z])=>id>=a&&id<=z)[2];
 ck(id===index+1 && Number.isInteger(w)&&Number.isInteger(h)&&w>1&&h>1,'metadata');
 ck(mask.length===w*h && /^[0-4]+$/.test(mask),'mask');
 const grid=kind==='Grid';ck(grid===!mask.includes('0'),'wrong grid type');
 if(id<=50)ck(grid===(id<=7),'opening sequence');
 if(id<=7)ck(w+'x'+h===['','3x3','4x4','6x7','8x11','9x12','9x13','10x14'][id],'opening grid size');
 if(id>=8&&id<=50)ck(!grid&&w>=13&&h>=14&&w/h>=.76&&w/h<=1.01,'large shapes');
 const occupied=(x,y)=>+mask[y*w+x]>0;
 for(const x of [0,w-1])ck(Array.from({length:h},(_,y)=>occupied(x,y)).some(Boolean),'blank side');
 for(const y of [0,h-1])ck(Array.from({length:w},(_,x)=>occupied(x,y)).some(Boolean),'blank row');
 if(!grid){const silhouette=w+'x'+h+':'+mask.replace(/[1-4]/g,'1');ck(!silhouettes.has(silhouette),'same silhouette');silhouettes.add(silhouette)}
 const signature=w+'x'+h+':'+A.map(p=>p.join('.')).sort().join('/');
 ck(!layouts.has(signature),'repeated layout');layouts.add(signature);
 let bends=0,filled=0;
 const owner=new Int16Array(w*h).fill(-1), heads=new Int8Array(w*h).fill(-1),vectors=[1,w,-1,-w],dir=[],counts=[0,0,0,0];
 for(const [i,a] of A.entries()){
  ck(a.length>=2&&a.length<=6,'path length');
  for(const [j,c] of a.entries()){
   ck(Number.isInteger(c)&&c>=0&&c<mask.length&&+mask[c]>0&&owner[c]===-1,'path overlap or invalid cell');
   if(j)ck(Math.abs(c%w-a[j-1]%w)+Math.abs(Math.floor(c/w)-Math.floor(a[j-1]/w))===1,'discontinuity');
   filled++;owner[c]=i;
  }
  const d=vectors.indexOf(a.at(-1)-a.at(-2));ck(d>=0,'heading');
  dir.push(d);counts[d]++;heads[a.at(-1)]=d;
  if(a.slice(1).some((x,j)=>x-a[j]!==vectors[d]))bends++;
 }
 ck(filled===(mask.match(/[1-4]/g)||[]).length,'unfilled shape cells');
 ck(Math.min(...counts)>0&&Math.max(...counts)*3<=N,'direction balance');
 // Count every overlapping local square, including internal corners of art.
 function region(x,y,sw,sh) {
   const a=[0,0,0,0];
   for(let v=y;v<y+sh;v++)for(let u=x;u<x+sw;u++){
     const d=heads[v*w+u];if(d>=0)a[d]++;
   }
   return a;
 }
 let local=0,outer=0,tip=0,four=0,line=0;
 if(id<=100){
   for(let y=0;y<=h-4;y++)for(let x=0;x<=w-4;x++){
     four=Math.max(four,...region(x,y,4,4));
     ck(four<=2,'parallel group in a local 4x4');
   }
 }
 if(id<=50){
   for(let y=0;y<h;y++)for(let x=0;x<w;x++){
     if(x+6<=w)line=Math.max(line,...region(x,y,6,1));
     if(y+6<=h)line=Math.max(line,...region(x,y,1,6));
     ck(line<=2,'three matching heads in six cells');
   }
 }
 for(let y=0;y<=h-3;y++)for(let x=0;x<=w-3;x++)local=Math.max(local,...region(x,y,3,3));
 const c=Math.min(3,w>>1,h>>1),a=Math.min(4,w,h);
 for(const i of [0,1])for(const j of [0,1]){
   outer=Math.max(outer,...region(i*(w-a),j*(h-a),a,a));
   tip=Math.max(tip,region(i*(w-c),j*(h-c),c,c).reduce((s,n)=>s+n,0));
 }
 ck(local<=2&&outer<=2&&tip<=2,'crowded or parallel heads');
 const scan=(i,cells)=>{
   const a=A[i],q=a.at(-1),r=a.at(-2),dx=q%w-r%w,dy=Math.floor(q/w)-Math.floor(r/w);
   for(let x=q%w+dx,y=Math.floor(q/w)+dy;x>=0&&x<w&&y>=0&&y<h;x+=dx,y+=dy){
     const at=cells[x+w*y];if(at>=0)return at;
   }
   return -1;
 };
 // Build the complete dependency graph using every occupied cell on the ray.
 const deps=A.map((a,k)=>{
   const list=new Set(),step=vectors[dir[k]],p=a.at(-1);
   for(let j=p+step;j>=0&&j<w*h&&(Math.abs(step)>1||Math.floor(j/w)===Math.floor(p/w));j+=step)
     if(owner[j]!==-1)list.add(owner[j]);
   ck(!list.has(k),'self-block');ck((scan(k,owner)<0)===(list.size===0),'ray disagreement');return [...list];
 });
 const layers=Array(N).fill(0);
 function depth(k){
  ck(layers[k]!==-1,'cycle');if(layers[k]>0)return layers[k];layers[k]=-1;
  return layers[k]=1+Math.max(0,...deps[k].map(depth));
 }
 const height=Math.max(...A.map((_,k)=>depth(k))), opens=layers.filter(x=>x===1).length;
 if(id<=2)ck(N===(id===1?4:6)&&opens===N&&height===1,'tutorial');
 if(id===3)ck(N===10&&opens===6&&height===2,'first blockers');
 if(id>=4&&id<=7)ck(opens===8&&height<=6,'easy grids');
 if(id>=8&&id<=50)ck(opens>=7&&opens<=8&&height<=9,'easy shapes');
 if(id>=51&&id<=100)ck(opens>=4&&opens<=5&&height>=10&&height<=23,'intermediate');
 if(id>100)ck(opens<=5&&height>=18,'late boards');
 // Each direction gets a fresh board. Keep going until no more moves in that direction.
 const only=[0,1,2,3].map(d=>{
  let taken=0,more=true;const cells=owner.slice();
  while(more){
   more=false;
   for(let j=0;j<N;j++)if(dir[j]===d&&cells[A[j][0]]===j&&scan(j,cells)===-1){
    A[j].forEach(p=>cells[p]=-1);taken++;more=true;
   }
  }
  return taken;
 });
 const mono=Math.max(...only);ck(mono<=2,'one-sided start');
 if(write)solutions.push(guide);else assert.deepEqual(guide,solutions[index]);
 ck(guide.length===N&&new Set(guide).size===N,'guide coverage');
 const live=owner.slice();let streak=0,prev=-1,peak=0;
 for(const k of guide){
  ck(Number.isInteger(k)&&k>=0&&k<N&&live[A[k][0]]===k&&scan(k,live)===-1,'illegal guide move');
  A[k].forEach(p=>live[p]=-1);streak=dir[k]===prev?streak+1:1;prev=dir[k];peak=Math.max(peak,streak);
 }
 ck(peak<=2&&live.every(k=>k<0),'guide run or incomplete solution');
 for(let attempt=0;attempt<4;attempt++){
   const cells=owner.slice();let hint=0;
   for(let step=0;step<N;step++){
     const free=[];
     for(let j=0;j<N;j++)if(cells[A[j][0]]===j&&scan(j,cells)===-1)free.push(j);
     ck(free.length>0,'dead end');while(cells[A[guide[hint]][0]]===-1)hint++;
     ck(free.includes(guide[hint]),'invalid hint after a different route');
     const k=free[pick(free.length)];A[k].forEach(p=>cells[p]=-1);
   }
 }
 const maxLength=Math.max(...A.map(a=>a.length));
 rows.push({id,N,local,outer,tip,four,line,opens,depth:height,filled,mono,peak,maxLength,bends,grid:Number(grid),share:Math.max(...counts)/N});
 table.push([id,name,kind,band,w,h,filled,N,opens,height,...counts,mono,peak,maxLength,bends,local,outer,tip].join(','));
}
for(let i=50;i<300;i+=10)assert.equal(sum(rows.slice(i,i+10),'grid'),3);
const report={version:page.pack,uniqueBoards:layouts.size,uniqueSilhouettes:silhouettes.size,rectangles:sum(rows,'grid'),
 arrows:sum(rows,'N'),cells:sum(rows,'filled'),bent:sum(rows,'bends'),maxArrowCells:span(rows,'maxLength')[1],
 first100MaxEqualDirectionInAny4x4:span(rows.slice(0,100),'four')[1],first50MaxEqualDirectionInSixCells:span(rows.slice(0,50),'line')[1],
 maxEqualDirectionInAny3x3:span(rows,'local')[1],maxEqualDirectionInAny4x4Corner:span(rows,'outer')[1],
 maxHeadsIn3x3CornerOrSmaller:span(rows,'tip')[1],
 maxSingleDirectionFromStart:span(rows,'mono')[1],maxConsecutiveSameDirectionInGuide:span(rows,'peak')[1],
 maxDirectionShare:span(rows,'share')[1],guideReplays:300,randomReplays:1200,
 tiers:ranges.map(([a,b,difficulty])=>{
  const t=rows.slice(a-1,b);return {from:a,to:b,difficulty,grid:sum(t,'grid'),shapes:t.length-sum(t,'grid'),arrows:span(t,'N'),openings:span(t,'opens'),layers:span(t,'depth'),avgLayers:+(sum(t,'depth')/t.length).toFixed(2)}
 })};
for(let k=1;k<report.tiers.length;k++)assert(report.tiers[k].avgLayers>report.tiers[k-1].avgLayers);
assert.equal(rows[299].depth,span(rows,'depth')[1]);
const files={'solutions.json':JSON.stringify(solutions),'summary.json':JSON.stringify(report,null,2),'level-report.csv':table.join('\n')};
for(const [file,s] of Object.entries(files)){
 const target=__dirname+'/'+file;
 if(write)fs.writeFileSync(target,s+'\n');else assert.equal(fs.readFileSync(target,'utf8').replaceAll('\r\n','\n').trimEnd(),s);
}
console.log('PASS',report.uniqueBoards,'unique boards,',report.arrows,'arrows,',report.cells,'covered cells, 1,500 replays.');
