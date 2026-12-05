const {defineConfig}=require('@playwright/test');
module.exports=defineConfig({testDir:'.',testMatch:'*.spec.cjs',timeout:30000,workers:2,use:{baseURL:'http://127.0.0.1:4173',screenshot:'only-on-failure'},webServer:{command:'python -m http.server 4173 --directory ../recall-web',url:'http://127.0.0.1:4173',reuseExistingServer:!process.env.CI}});
