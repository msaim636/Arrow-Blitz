// Independent offline checker. Run with Node 18+ from any directory.
const fs=require('node:fs'),assert=require('node:assert/strict');
const {levels}=require('../assets/levels.json'),solutions=require('./solutions.json');
const masks=new Set(),names=new Set(),records=[],lengths={};
function validate(b){
 const {id,w,h,mask,arrows,name,kind}=b;
 const cells=new Int32Array(w*h).fill(-1);
 assert.equal(mask.length,w*h);
 assert(/^[0-4]+$/.test(mask));
 assert(!names.has(name));names.add(name);
 const signature=w+'-'+mask.replace(/[1234]/g,'1');
 assert(!masks.has(signature));masks.add(signature);
 const xy=p=>[p%w,Math.floor(p/w)];
 const edge=(a,b)=>{let [x,y]=xy(a),[u,v]=xy(b);return Math.abs(u-x)+Math.abs(v-y)};
 let bends=0,multi=0,longest=0,maxStraight=0;
 const rays=arrows.map((piece,k)=>{
   assert(piece.length>=2&&piece.length<=7);
   longest=Math.max(longest,piece.length);
   lengths[piece.length]=(lengths[piece.length]||0)+1;
   let turns=0,run=0,prev=0;
   piece.forEach((p,i)=>{
    assert(Number.isInteger(p)&&p>=0&&p<cells.length);
    assert.equal(cells[p],-1);assert.notEqual(mask[p],'0');cells[p]=k;
    if(i>0){
     assert.equal(edge(piece[i-1],p),1);
     const d=p-piece[i-1];
     if(i>=2&&d!==prev)turns++;
     run=d===prev?run+1:1;
     maxStraight=Math.max(maxStraight,run);
     prev=d;
     assert(run<=3);
     for(let j=0;j<i-1;j++)assert(edge(p,piece[j])!==1);
    }
   });
   bends+=turns>=1;multi+=turns>=2;
   let [x,y]=xy(piece.at(-1)),[u,v]=xy(piece.at(-2));
   const dx=x-u,dy=y-v,r=[];
   for(x+=dx,y+=dy;x>=0&&x<w&&y>=0&&y<h;x+=dx,y+=dy)r.push(x+y*w);
   return r;
 });
 for(let i=0;i<mask.length;i++)assert.equal(cells[i]!==-1,mask[i]!=='0');
 const deps=rays.map((r,k)=>{let d=[...new Set(r.map(p=>cells[p]).filter(i=>i!==-1))];assert(!d.includes(k));return d;});
 const legal=deps.filter(x=>x.length===0).length;
 assert(legal>=1&&legal<=2,'opening count on '+id);
 let left=new Set(arrows.map((a,i)=>i)),layers=0;
 while(left.size){
   let options=[...left].filter(a=>deps[a].every(i=>!left.has(i)));
   assert(options.length,'cycle on board '+id);layers++;
   for(const k of options)left.delete(k);
 }
 let moves=0;
 for(const a of solutions[id-1]){
  assert(arrows[a]&&cells[arrows[a][0]]===a);
  assert(rays[a].every(p=>cells[p]===-1),'blocked solution');
  for(const i of arrows[a])cells[i]=-1;moves++;
 }
 assert(cells.every(c=>c===-1));assert.equal(moves,arrows.length);
 const area=mask.replace(/0/g,'').length;
 return {id,name,kind,width:w,height:h,cells:area,arrows:moves,coveredPercent:100,openingMoves:legal,dependencyLayers:layers,bent:bends,twoOrMoreTurns:multi,maxLength:longest,maxStraightSteps:maxStraight};
}
assert.equal(levels.length,250);assert.equal(solutions.length,250);
levels.forEach((b,k)=>{assert.equal(b.id,k+1);records.push(validate(b))});
const sum=(k,a=records)=>a.reduce((s,b)=>s+b[k],0);
const mean=(a,k)=>+(sum(k,a)/a.length).toFixed(2);
const min=k=>Math.min(...records.map(a=>a[k])),max=k=>Math.max(...records.map(a=>a[k]));
const summary={verified:records.length,distinctMasks:masks.size,openings1:records.filter(v=>v.openingMoves===1).length,openings2:records.filter(v=>v.openingMoves===2).length,minLayers:min('dependencyLayers'),peakLayers:max('dependencyLayers'),arrows:sum('arrows'),cells:sum('cells'),minArrows:min('arrows'),maxArrows:max('arrows'),longest:max('maxLength'),bent:sum('bent'),percentBends:+(sum('bent')/sum('arrows')*100).toFixed(2),doubles:sum('twoOrMoreTurns'),lengths};
console.log(summary);
for(let i=0;i<250;i+=50){const batch=records.slice(i,i+50);console.log(i+1,i+50,mean(batch,'arrows'),mean(batch,'dependencyLayers'))}
if(process.argv.includes('--report')){
 fs.writeFileSync(__dirname+'/level-report.csv',[Object.keys(records[0]).join(','),...records.map(v=>Object.values(v).join(','))].join('\n')+'\n');
 fs.writeFileSync(__dirname+'/summary.json',JSON.stringify(summary,null,2)+'\n');
}
