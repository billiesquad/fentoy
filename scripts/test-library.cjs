// Run with Playwright installed and Chromium available.
// node scripts/test-library.cjs /path/to/extracted/FentoyLibrary.html
const {chromium}=require("playwright"),assert=require("node:assert/strict"),crypto=require("crypto"),fs=require('fs');
const {pathToFileURL}=require("node:url");
(async()=>{
 const browser=await chromium.launch({headless:true});
 try {
 const page=await browser.newPage({viewport:{width:1280,height:840},offline:true, acceptDownloads:true});
 const errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 page.on('console',m=>{if(m.type()==='error') console.error(m.text().slice(0,200))});
 page.setDefaultTimeout(7500);
 await page.goto(pathToFileURL(process.argv[2]).href);
 const make=(name,text)=>({name,mimeType:'application/octet-stream',buffer:Buffer.from(text)});
 const hash=b=>crypto.createHash('sha256').update(b).digest('hex');
 const blob=Buffer.alloc(10*1024*1024+15,77),reference=hash(blob);
 const files=[make('Rescue Live.iso',blob),make('Rescue Live.iso.sha256',reference+'  Rescue Live.iso\r\n'),make('Backup.img',blob),make('Linux.iso','other'),make('Linux.iso.sha256','0'.repeat(64)),make('Setup.wim','more'),make('Setup.wim.sha256','invalid'),make('Test.efi','load')];
 await page.setInputFiles('#files',files);
 await page.click('#batch');
 await page.waitForSelector('#progress',{state:'hidden'});

 assert.equal(await page.locator('.row').count(),5);
 assert.equal(await page.locator('.row .good').count(),1);
 assert.equal(await page.locator('.row .bad').count(),2);
 assert.equal(await page.locator('#detail code').textContent(),reference);
 await page.selectOption('#filter','duplicates');
 assert.equal(await page.locator('.row').count(),2);
 await page.selectOption('#filter','attention');
 assert.equal(await page.locator('.row').count(),2);
 await page.selectOption('#filter','all');
 await page.fill('#query','test.');
 await page.fill('#reference',hash('load').toUpperCase());
 assert.equal(await page.locator('.row .good').count(),1);
 let download=page.waitForEvent('download');
 await page.getByText('Save .sha256').click();
 download=await download;
 assert.equal(download.suggestedFilename(),'Test.efi.sha256');
 assert.equal(fs.readFileSync(await download.path(),'utf8').trim(),hash('load'));
 await page.fill('#query','');
 await page.setViewportSize({width:375,height:812});
 assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));
 await page.click('#clear');
 await page.setInputFiles('#files',[make('copy.iso','abc'),make('copy.iso.sha256','SHA256 (copy.iso) = '+hash('abc'))]);
 await page.click('#batch');
 await page.waitForSelector('#progress',{state:'hidden'});
 assert.equal(await page.locator('.row .good').count(),1);
 await page.setInputFiles('#files',[make('copy.iso','aaa')]);
 assert.equal(await page.locator('.row .good').count(),0);
 await page.click('#clear');
 await page.evaluate(()=>{
 const dt=new DataTransfer();
 dt.items.add(new File([new Uint8Array(80*1024*1024)],'Large.iso'));
 document.dispatchEvent(new DragEvent('drop',{dataTransfer:dt}));
 document.querySelector('#batch').click();
 document.querySelector('#stop').click();
 });
 assert.equal(await page.locator('#progress').isVisible(),false);
 assert.equal(await page.locator('.state').innerText(),'Unchecked');
 await page.click('#clear');
 await page.evaluate(()=>{
 const dt=new DataTransfer();
 for(let i=0;i<225;i++)dt.items.add(new File(['sample'],'File '+i+'.iso'));
 document.dispatchEvent(new DragEvent('drop',{dataTransfer:dt}));
 });
 assert.equal(await page.locator('.row').count(),100);
 await page.click('#next');
 await page.click('#next');
 assert.equal(await page.locator('.row').count(),25);
 await page.fill('#query','File 15.');
 assert.equal(await page.locator('.row').count(),1);
 await page.click('#clear');
 await page.click('#catalog');
 const first=page.locator('#utility article').first();
 const catalog=page.locator('#utility article');
 assert.equal(await catalog.count(),10);
 assert.deepEqual((await catalog.locator('h3').allTextContents()).slice(0,5).map(s=>s.split(' ')[0]),
                  ['Raye','Ubuntu','Debian','Arch','Alpine']);
 assert.equal(await first.locator('button').isDisabled(),true);
 assert.match(await first.locator('.checksum').innerText(),/^fad7530d[0-9a-f]{56}$/);
 assert.equal(await catalog.nth(1).locator('button').isEnabled(),true);
 await first.locator('input').check();
 assert.equal(await first.locator('button').isEnabled(),true);
 await page.click('#dismiss');
 await page.click('#doctor');
 const report={check:'rescue',checks:[{status:'warning',name:'fstab',message:'<b>Never render HTML</b>'}]};
 await page.setInputFiles('#utility input',make('doctor.json',JSON.stringify(report)));
 await page.waitForSelector('.report article');
 assert.equal(await page.locator('.report b').count(),0);
 report.checks[0].name='Windows report';
 await page.setInputFiles('#utility input',make('report.json',Buffer.from('\ufeff'+JSON.stringify(report),'utf16le')));
 await page.waitForFunction(()=>document.querySelector('.report').textContent.includes('Windows report'));
 await page.click('#dismiss');
 await page.click('#health');
 assert.match(await page.locator('#utilityBody').innerText(),/--efi/);
 await page.evaluate(()=>{
   const input=document.querySelector('#utilityBody input[webkitdirectory]');
   const dt=new DataTransfer();
   dt.items.add(new File(['wrong'],'raye-3.0.1-amd64.iso'));
   dt.items.add(new File(['other'],'unknown.iso'));
   input.files=dt.files;
   input.dispatchEvent(new Event('change'));
 });
 await page.waitForFunction(()=>document.querySelector('#notice').textContent.includes('1 without a reference'));
 assert.match(await page.locator('#notice').innerText(),/1 need attention/);
 assert.equal(await page.locator('.row .bad').count(),1);
 assert.deepEqual(errors,[]);
 console.log('Offline image library tests passed.');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exit(1)})
