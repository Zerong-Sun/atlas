import {readFileSync} from 'node:fs';
import {runInNewContext} from 'node:vm';
import assert from 'node:assert/strict';
const page = readFileSync(new URL('../../docs/steam/feedback.html',import.meta.url),'utf8');
const elements = {};
const document = {getElementById(id){return elements[id]??={};}};
const data = {code:'DEMO',session:'第一次',minutes:'55',story:'测试',second:'独立到达',resume:'没读档',cost:'正合适'};
class FormData { *[Symbol.iterator](){yield* Object.entries(data);} }
runInNewContext(page.split('<script>')[1].split('</script>')[0],{document,FormData});
elements.result = {focus(){}};
const input = value=>elements.save.onchange({target:{files:[{text:async()=>value}]}});
const submit = ()=>{
 elements.report.onsubmit({target:elements.report,preventDefault(){}});
 return JSON.parse(elements.result.value);
};
assert.equal(submit().progress,null);
await input(JSON.stringify({state:{days_elapsed:24,coins:1450,seed:"PRIVATE",character:{name:'PRIVATE'},journey_legs:[{},{}],once_fired:{'ev-voyage-south3-5ad':true,'ev-voyage-south3-4a':true}}}));
const output=submit();
assert.deepEqual(output.progress,{days:24,silver:14.5,legs:2,endings:1});
assert(!JSON.stringify(output).includes('PRIVATE'));
elements.clear.onclick();
assert.equal(submit().progress,null);
await input('not a save');
assert.equal(submit().progress,null);
console.log("Feedback privacy and progress checks passed");
