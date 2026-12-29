// Offline unit checks of the supplied preview's game logic. Run with Node 18+.
// Stubs model UI events only. For layout, open the HTML on a real device.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const html = fs.readFileSync(path.resolve(__dirname, '../../../preview/ArrowBlitz-Sky-300-Play.html'), 'utf8');
const script = html.split('<script>')[1].split('</script>')[0];
const data = require('../assets/levels.json');
const embedded = JSON.parse(script.match(/^const levels=(.+)\.levels;$/m)[1]);
assert.deepEqual(embedded, data);
const fakeContext = new Proxy({}, { get: (obj, k) => obj[k] || (() => {}) });
class NodeStub {
  constructor() {
    this.children = [];
    this.dataset = {};
    this.style = {};
    this.value = '';
    this.open = this.hidden = this.disabled = false;
    this.clientWidth = this.clientHeight = 0;
    this.classes = new Set();
    this.classList = {
      toggle: (s,v) => v ? this.classes.add(s) : this.classes.delete(s),
      add: s => this.classes.add(s),
      remove: s => this.classes.delete(s)
    };
  }
  getContext() { return fakeContext; }
  setAttribute(key, v) { this[key] = v; }
  showModal() { this.open = true; }
  close() { this.open = false; }
  append(c) { if (c.isFragment) this.children.push(...c.children); else this.children.push(c); }
  prepend(c) { this.children.unshift(c); }
  scrollIntoView() {}
  matches(t) { return t === 'button'; }
  querySelectorAll() { return this.children; }
  click() { if (!this.disabled) this.onclick(); }
  querySelector(sel) {
    return this.children.find(c=>sel.includes('hidden') ? !c.hidden : c.classes.has(sel.slice(1)));
  }
}
const elements = new Map();
const get = selector => {
  if (!elements.has(selector)) elements.set(selector, new NodeStub());
  return elements.get(selector);
};
for (const [, band] of html.matchAll(/<button data-band="([^"]*)"/g)) {
  const button = new NodeStub();
  button.dataset.band = band;
  get('#tabs').append(button);
}
const context = vm.createContext({
  document: {
    querySelector: get, createElement: () => new NodeStub(),
    createDocumentFragment: () => Object.assign(new NodeStub(), {isFragment: true}),
  },
  location: {hash:''}, performance: {now:()=>0},
  ResizeObserver: class { observe() {} },
  devicePixelRatio: 2, matchMedia: () => ({matches: true}),
  setTimeout: () => 0, clearTimeout: () => {}, assert
});
vm.runInContext(script, context);
const results = vm.runInContext(`(() => {
  assert.equal(b.id,1);
  board.clientWidth=336; board.clientHeight=460;resize();
  function cell(p) { tap(bx+(p%b.w+.5)*z,by+(Math.floor(p/b.w)+.5)*z); }
  tap(bx-.1*z,by+z);assert.equal(s.lives,3);assert.equal(s.left,4);
  $('#plus').click();assert(zoom>1);
  $('#hint').click();assert.equal(zoom,1);assert(free(hint));assert.equal(s.hints,2);
  $('#hint').click();assert.equal(s.hints,2);
  cell(b.arrows[hint][0]);assert.equal(s.left,3);assert.equal(hint,-1);
  openLevel(3,true);
  const blocked=b.arrows.findIndex((_,k)=>!free(k));
  for(let i=0;i<3;i++)cell(b.arrows[blocked].at(-1));
  assert.equal(s.left,10);assert.equal(s.lives,0);
  assert.equal($('#title').textContent,'Out of lives');$('#ok').click();
  assert.equal(s.lives,3);assert.equal(s.left,10);
  $('#level').click();assert.equal(gallery.children.length,300);
  const shown=()=>gallery.children.filter(el=>!el.hidden);
  [300,7,43,50,50,50,50,30,20].forEach((n,i)=>{
    tabs.onclick({target:tabs.children[i]});assert.equal(shown().length,n);
  });
  tabs.onclick({target:tabs.children[2]});
  q.value='castle';q.oninput();assert.equal(shown().length,1);
  q.onkeydown({key:'Enter'});assert.equal(b.id,50);
  assert.equal($('#mode span').textContent,'Easy+');
  $('#next').click();assert.equal(b.id,51);assert.equal(b.name,'Wolf');
  assert.equal($('#mode span').textContent,'Intermediate');
  $('#prev').click();assert.equal(b.id,50);
  board.clientWidth=board.clientHeight=0;
  let seed=71295,moves=0;
  function randomIndex(n){seed=(1664525*seed+1013904223)>>>0;return seed%n;}
  openLevel(1,true);
  for(let id=1;id<=levels.length;id++){
    assert.equal(b.id,id);
    while(s.left){
      const live=[];
      for(let k=0;k<b.arrows.length;k++)if(free(k))live.push(k);
      assert(live.length>0,'dead end on '+id);
      const before=s.left;
      select(live[randomIndex(live.length)]);
      assert.equal(s.left,before-1);assert.equal(s.lives,3);
      moves++;
    }
    assert(info.open);
    assert.equal($('#ok').textContent,id===300?'Play again':'Next level');
    $('#ok').click();
  }
  assert.equal(b.id,300);
  assert.equal(s.left,b.arrows.length);
  assert.equal($('#next').disabled,true);
  return [levels.length,moves];
})()`, context, {timeout:60000});
assert.equal(results[1],data.levels.reduce((sum,b)=>sum+b.arrows.length,0));
console.log('PASS • Preview logic, picker, bands, hints, lives, retry, 1–300 transitions, end guard.');
console.log('Independent move order cleared', results[0], 'levels in',results[1],'moves.');
