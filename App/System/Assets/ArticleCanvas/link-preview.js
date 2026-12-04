(() => {
 const cache=new Map(),pending=new Set();
 function draw(card,url,label,preview){
  card.classList.add('rich-link-card');card.replaceChildren();card.title='標準ブラウザーで開く：'+url;card.tabIndex=0;card.setAttribute('role','link');
  const copy=document.createElement('div');copy.className='rich-link-copy';
  const title=document.createElement('strong');title.textContent=(label&&label!==url?label:preview?.title)||label||url;copy.append(title);
  if(preview?.description){const description=document.createElement('p');description.textContent=preview.description;copy.append(description);}
  const site=document.createElement('small');site.textContent=preview?.title?new URL(url).hostname:url;copy.append(site);card.append(copy);
  if(preview?.image?.startsWith('data:image/')){const img=document.createElement('img');img.className='rich-link-image';img.src=preview.image;img.alt='';img.onerror=()=>img.remove();card.append(img);}
 }
 function refresh(){
  for(const card of document.querySelectorAll('.media .link-card:not(.youtube-card)')){
   if(card.querySelector('iframe'))continue;
   let url=card.dataset.previewUrl,label=card.dataset.previewLabel;
   if(!url){url=card.querySelector('small')?.textContent||'';label=card.querySelector('strong')?.textContent||'';try{const u=new URL(url);if(!['http:','https:'].includes(u.protocol)||u.username||u.password)continue;}catch{continue;}card.dataset.previewUrl=url;card.dataset.previewLabel=label;draw(card,url,label,cache.get(url));}
   if(!cache.has(url)&&!pending.has(url)){pending.add(url);window.chrome.webview.postMessage({action:'requestLinkPreview',url});}
  }
 }
 function openCard(event){
  const card=event.target.closest('.rich-link-card[data-preview-url]');
  if(!card || (event.type==='keydown' && (event.key!=='Enter' || event.repeat)))return;
  event.preventDefault();
  event.stopPropagation();
  if(event.type!=='dblclick' && !(event.type==='click' && event.detail>1)){
   window.chrome.webview.postMessage({action:'openExternalLink',url:card.dataset.previewUrl});
  }
 }
 const article=document.getElementById('article');
 article.addEventListener('click',event=>{
  const link=event.target.closest('.ProseMirror a[href]');
  if(!link||link.closest('.media,.article-toc')||event.button!==0)return;
  event.preventDefault();
  if(event.detail>1||window.getSelection()?.isCollapsed===false)return;
  let url;
  try{url=new URL(link.getAttribute('href'));}catch{return;}
  if(!['https:','http:'].includes(url.protocol)||url.username||url.password)return;
  event.stopPropagation();
  window.chrome.webview.postMessage({action:'openExternalLink',url:url.href});
 },true);
 for(const type of ['click','keydown','dblclick'])article.addEventListener(type,openCard,true);
 window.chrome.webview.addEventListener('message',e=>{
  const m=e.data;if(m.action!=='linkPreview')return;
  pending.delete(m.url);
  if(m.preview?.retry){setTimeout(refresh,1500);return;}
  cache.set(m.url,m.preview||{});
  for(const card of document.querySelectorAll('.rich-link-card'))if(card.dataset.previewUrl===m.url)draw(card,m.url,card.dataset.previewLabel,m.preview);
 });
 new MutationObserver(refresh).observe(document.getElementById('article'),{childList:true,subtree:true});refresh();
})();
