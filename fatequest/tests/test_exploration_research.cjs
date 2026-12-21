// Run after python3 tools/lore/exploration.py
const assert = require('node:assert/strict')
const cards = require('../build/exploration/cards.json')
const {newCase, act, phase} = require('../docs/research/exploration/engine.js')
const reload = s => JSON.parse(JSON.stringify(s))
assert.equal(Object.keys(cards).length, 14)
for(const c of Object.values(cards)) {
  for(const lang of ['en','zh']) {
    const t = c[lang]
    for(const key of ['title','question','first','early','revisit','settled','a','b','actionA','actionB','resultA','resultB']){
      assert.match(t[key],lang==='zh'?/[\u4e00-\u9fff]/:/[a-z]/i)
    }
    for(const [one,two] of [['A','B'],['B','A']]) {
      let s = newCase()
      const doAction = k => { s = reload(act(c,Object.freeze(s),k)) }
      doAction(one)
      doAction('settle')
      assert.deepEqual(s,newCase())
      assert.equal(phase(s),'early')
      doAction('a')
      doAction('visit')
      assert.equal(phase(s),'first')
      doAction('visit')
      assert.equal(phase(s),'revisit')
      doAction(one)
      doAction(one)
      assert.deepEqual(s.clues,[one])
      doAction('settle')
      assert.equal(phase(s),'settled')
      const settled = reload(s)
      doAction('settle')
      assert.deepEqual(s,settled)
      doAction('visit')
      doAction('b')
      doAction(two)
      assert.deepEqual(s.clues,[one,two])
      assert.equal(s.guess,'b')
      assert.equal(phase(s),'settled')
    }
  }
}
function run(id,...keys){
  return ['visit',...keys].reduce((s,k)=>reload(act(cards[id],s,k)),newCase())
}
for(const [route,cost] of Object.entries({fast:1,fuju:3,stay:2})){
  const s=run('kiln',route,'fast','visit','A')
  assert.equal(s.route,route)
  assert.equal(s.days,cost)
  assert.deepEqual(s.clues,['A'])
}
for(const id of ['face','letter']){
  assert.equal(run(id,'private','A','visit','B','B').days,1)
  assert.equal(run(id,'name','A','visit','B').days,0)
}
assert.equal(run('gift','B','B').days,1)
assert.equal(run('gift','rewrite','rewrite','B').days,1)
console.log('PASS · 14 cases × 2 languages × 2 orders, reload, revisions, routes, witnesses, delays')
