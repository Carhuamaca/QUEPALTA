const CACHE_NAME="quepalta-web-v1";
const APP_SHELL=["/","/index.html","/api/config.js","/manifest.webmanifest","/privacy.html","/icon.svg"];
self.addEventListener("install",event=>{event.waitUntil(caches.open(CACHE_NAME).then(cache=>cache.addAll(APP_SHELL)));self.skipWaiting()});
self.addEventListener("activate",event=>{event.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(key=>key!==CACHE_NAME).map(key=>caches.delete(key)))).then(()=>self.clients.claim()))});
self.addEventListener("fetch",event=>{
 const req=event.request;if(req.method!=="GET")return;
 const url=new URL(req.url);if(url.origin!==self.location.origin)return;
 if(url.pathname==="/api/config.js"){event.respondWith(fetch(req,{cache:"no-store"}));return;}
 if(req.mode==="navigate"){event.respondWith(fetch(req).then(response=>{const copy=response.clone();caches.open(CACHE_NAME).then(cache=>cache.put("/",copy));return response}).catch(()=>caches.match(req).then(hit=>hit||caches.match("/"))));return}
 event.respondWith(caches.match(req).then(hit=>hit||fetch(req).then(response=>{if(response.ok)caches.open(CACHE_NAME).then(cache=>cache.put(req,response.clone()));return response})));
});