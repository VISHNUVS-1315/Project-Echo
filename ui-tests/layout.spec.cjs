const {test,expect}=require('@playwright/test');
const records=[{id:'r1',title:'Battery review '+ 'long-document-name-'.repeat(10),content:'Lithium battery budget is 3500. '+ 'unbroken'.repeat(200),source_type:'pdf',project:'Vehicle project with a long name',date_added:'2026-12-06',date_recorded:'2026-12-06'}];
async function mockApi(page,{empty=false,slow=false}={}){
 await page.route('https://recall-backend-gkfo.onrender.com/**',async route=>{
  const path=new URL(route.request().url()).pathname;
  if(slow)await new Promise(r=>setTimeout(r,2500));
  let data=path==='/questions/'?{answer:'Battery budget is 3500 rupees.',references:[],search_only:true}:path==='/health'?{status:'healthy',records_count:empty?0:1}:path==='/records/'?(empty?[]:records):path.startsWith('/records/')?records[0]:path==='/projects/'?(empty?[]:[{name:records[0].project,record_count:1}]):path==='/timeline/'?(empty?[]:[{id:'t1',record_id:'r1',title:records[0].title,date:'2026-12-06',type:'decision',content:records[0].content,project:records[0].project}]):{};
  await route.fulfill({json:data});
 });
}
async function fits(page){expect(await page.evaluate(()=>document.documentElement.scrollWidth<=document.documentElement.clientWidth+1)).toBe(true);for(const body of await page.locator('dialog[open] .dbody').all()){expect(await body.evaluate(e=>e.scrollWidth<=e.clientWidth+1)).toBe(true)}}
async function navigate(page,name){await page.locator(`[data-page="${name}"]:visible`).first().click();await fits(page)}
for(const width of [360,390,768,1024,1440]){
 test(`All pages and dialogs fit at ${width}px`,async({page})=>{
  await page.setViewportSize({width,height:850});await mockApi(page);await page.goto('/');
  await expect(page.locator('#homeForm')).toBeVisible();
  await page.getByRole('button',{name:'What is Recall?',exact:true}).click();await expect(page.locator('#aboutDialog')).toBeVisible();await fits(page);await expect(page.locator('#aboutDialog')).toContainText('Team handovers');await page.locator('[data-action="about-library"]').click();await expect(page.locator('#aboutDialog')).not.toBeVisible();await expect(page.locator('#page')).toContainText('All Documents');await navigate(page,'home');
  await expect(page.locator('#page')).toContainText('Preserved records');await fits(page);
  await page.locator('[data-action="attach"]').click();await expect(page.locator('#addDialog')).toBeVisible();
  for(const mode of ['note','file']){await page.locator(`[data-mode="${mode}"]`).click();const box=await page.locator('#addDialog').boundingBox();expect(box.x).toBeGreaterThanOrEqual(0);expect(box.y).toBeGreaterThanOrEqual(0);expect(box.x+box.width).toBeLessThanOrEqual(width);expect(box.y+box.height).toBeLessThanOrEqual(851);await expect(page.locator('#saveRecord')).toBeInViewport();await fits(page)}
  await page.locator('[data-action="close-add"]').last().click();
  await navigate(page,'library');await expect(page.locator('#page .row').first()).toBeVisible();await page.locator('[data-action="view"]').first().click();await expect(page.locator('#sourceDialog')).toBeVisible();await fits(page);await page.locator('[data-action="close-source"]').last().click();
  await navigate(page,'ask');await expect(page.locator('#askQ')).toBeInViewport();const composer=await page.locator('.chatbox').boundingBox();if(width<=680){const nav=await page.locator('.mobile-nav').boundingBox();expect(composer.y+composer.height).toBeLessThanOrEqual(nav.y+1)}
  await navigate(page,'memory');await expect(page.locator('.timelineitem')).toBeVisible();await page.locator('[data-action="add-memory"]').click();await expect(page.locator('#memoryDialog .dfoot')).toBeInViewport();await fits(page);await page.locator('[data-action="close-memory"]').last().click();
  await navigate(page,'settings');await expect(page.locator('#page')).not.toContainText('Backend Base URL');await expect(page.locator('#page')).not.toContainText('Import Sample Dataset');await expect(page.getByLabel('Display name')).toBeVisible();await page.getByLabel('Text size').selectOption('1.15');await fits(page);
  await page.locator('[data-action="about"]').click();await expect(page.locator('#aboutDialog')).toBeVisible();await fits(page);await page.locator('[data-action="close-about"]').last().click();
  await page.locator('[data-action="help"]').click();await expect(page.locator('#helpDialog')).toBeVisible();await fits(page);await page.locator('[data-action="close-help"]').last().click();
  await page.screenshot({path:`test-results/settings-${width}.png`,fullPage:true});
 });
}
test('Home renders during cold start and preserves unsent text',async({page})=>{
 await mockApi(page,{slow:true,empty:true});await page.goto('/');await expect(page.locator('#homeForm')).toBeVisible({timeout:1000});await page.locator('#homeQ').fill('Keep my question');await expect(page.locator('#page')).toContainText('Connecting');await expect(page.locator('#page')).toContainText('Your workspace is empty',{timeout:5000});await expect(page.locator('#homeQ')).toHaveValue('Keep my question');
});
test('Profile, text size and AI preferences persist after reload',async({page})=>{
 await mockApi(page,{empty:true});await page.goto('/');await navigate(page,'settings');await page.getByLabel('Display name').fill('Vishnu');await page.getByRole('button',{name:'Save profile',exact:true}).click();await page.getByLabel('Text size').selectOption('1.15');await page.getByLabel('Default AI',{exact:true}).selectOption('gemini');await page.reload();await navigate(page,'settings');await expect(page.getByLabel('Display name')).toHaveValue('Vishnu');await expect(page.getByLabel('Text size')).toHaveValue('1.15');await expect(page.getByLabel('Default AI',{exact:true})).toHaveValue('gemini');await expect(page.locator('.profile strong')).toHaveText('Vishnu');
});

test('Sent questions clear the composer and retain the chosen project',async({page})=>{
 await mockApi(page);await page.goto('/');await expect(page.locator('#page')).toContainText('Battery review');await navigate(page,'ask');await page.getByLabel('Ask in project').selectOption(records[0].project);await page.getByLabel('Message Recall').fill('Battery budget?');await page.getByRole('button',{name:'Send message',exact:true}).click();await expect(page.locator('.assistant')).toContainText('3500');await expect(page.getByLabel('Message Recall')).toHaveValue('');await expect(page.getByLabel('Ask in project')).toHaveValue(records[0].project);
});
