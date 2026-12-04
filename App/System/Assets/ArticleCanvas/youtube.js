(()=>{
// Provider recognition is separate from the article document and delivery adapters.
function videoEmbed(raw){
 try{
 const u=new URL(raw);if(!['https:','http:'].includes(u.protocol)||u.username||u.password||u.port)return null;
 const host=u.hostname.toLowerCase();let id;
 if(host==='youtu.be')id=u.pathname.slice(1);
 else if(['youtube.com','www.youtube.com','m.youtube.com'].includes(host)){
 if(u.pathname==='/watch')id=u.searchParams.get('v');
 else id=u.pathname.match(/^\/(?:embed|shorts|live)\/([^/]+)\/?$/)?.[1];
 }else return null;
 if(!/^[A-Za-z0-9_-]{11}$/.test(id||''))return null;
 const target=new URL('https://www.youtube.com/embed/'+id);target.searchParams.set('autoplay','0');target.searchParams.set('playsinline','1');
 const t=u.searchParams.get('start')||u.searchParams.get('t')||'';
 let start=0;if(/^\d+$/.test(t))start=Number(t);else{const m=t.match(/^(?:(\d+)h)?(?:(\d+)m)?(?:(\d+)s)?$/);if(m)start=Number(m[1]||0)*3600+Number(m[2]||0)*60+Number(m[3]||0);}
 if(Number.isSafeInteger(start)&&start>0&&start<86400)target.searchParams.set('start',String(start));
 return {provider:'YouTube',src:target.href};
 }catch{return null;}
}
function enhanceYouTubeCards(){
 for(const card of document.querySelectorAll('.media .link-card')){
  if(card.querySelector('iframe'))continue;
  const raw=card.querySelector('small')?.textContent||'';
  const spec=videoEmbed(raw);if(!spec)continue;
  const player=document.createElement('iframe');player.src=spec.src;player.title='YouTube 動画';
  player.referrerPolicy='strict-origin-when-cross-origin';player.allow='encrypted-media; picture-in-picture; fullscreen';player.allowFullscreen=true;player.loading='lazy';
  const hint=document.createElement('small');hint.textContent='動画の表示・再生にはインターネット接続が必要です。再生できない場合は下のURLをブラウザーで開いてください。';
  const url=document.createElement('input');url.readOnly=true;url.value=raw;url.setAttribute('aria-label','YouTube動画のURL');url.onclick=()=>url.select();
  card.classList.add('youtube-card');card.replaceChildren(player,hint,url);
 }
}
new MutationObserver(enhanceYouTubeCards).observe(document.getElementById('article'),{childList:true,subtree:true});
enhanceYouTubeCards();
})();
