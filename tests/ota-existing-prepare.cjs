// Isolated Windows fixture: run the real previous transport with public signed
// bytes and a local copy of the already hash-checked browser download.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const [app,pkg]=process.argv.slice(2),dir=path.join(app,'tokenbots-ota');
const ota=require(path.join(app,'ota-client.cjs'));
const feed=fs.readFileSync(path.join(pkg,'ota-seed.json'));
const asset=JSON.parse(fs.readFileSync(path.join(pkg,'browser-asset.json')));
const calls=[];
ota.download(dir,undefined,async url=>{
 calls.push(url);
 if(url==='https://tokenbots.top/static/windows-ota-v1.json')return new Response(feed);
 assert.equal(url,asset.url,'previous client must not predownload the desktop MSIX');
 return new Response(fs.readFileSync(path.join(pkg,'browser-tools.zip')));
}).then(()=>{
 assert.equal(ota.state(dir).state,'ready');
 assert.equal(calls.length,2);
 console.log('Previous shipped updater verified and staged the model update without a desktop download');
}).catch(e=>{console.error(e);process.exitCode=1;});
