// Compact insert menu; existing editor handlers remain responsible for insertion.
(() => {
 const menu=document.getElementById('menu');
 menu.setAttribute('aria-label','挿入');
 menu.querySelector('h3').textContent='挿入';
 const paths={
  image:'<rect x="3" y="3" width="18" height="18" rx="1"/><circle cx="8" cy="8" r="1.4"/><path d="m4 18 5-6 4 4 3-3 5 5"/>',
  link:'<path d="M10 8H7a4 4 0 0 0 0 8h3m4-8h3a4 4 0 0 1 0 8h-3M8 12h8"/>',
  embed:'<path d="m8 5-6 7 6 7m8-14 6 7-6 7M14 3l-4 18"/>',
  file:'<path d="M5 2h9l5 5v15H5zM14 2v6h5"/>',
  tableOfContents:'<path d="M8 6h13M8 12h13M8 18h13M3 6h1M3 12h1M3 18h1"/>',
  paragraph:'<path d="M4 5h16M4 10h16M4 15h16M4 20h11"/>'
 };
 Object.assign(paths,{
 bulletList:'<path d="M8 6h13M8 12h13M8 18h13M3 6h1M3 12h1M3 18h1"/>',
 orderedList:'<path d="M9 6h12M9 12h12M9 18h12M3 3h1v5M2 8h4M2 12h4l-4 7h4"/>',
 blockquote:'<path d="M4 6h6v7H6c0 3-1 4-3 5M14 6h6v7h-4c0 3-1 4-3 5"/>',
 codeBlock:'<path d="m8 5-6 7 6 7m8-14 6 7-6 7M14 3l-4 18"/>',
 horizontalRule:'<path d="M3 12h18M5 5v2h14V5M5 19v-2h14v2"/>'
 });
 const labels={image:'画像',link:'リンクカード',embed:'YouTube・埋め込み',file:'ファイル',tableOfContents:'目次',heading:'大見出し',subheading:'小見出し',paragraph:'文章'};
 Object.assign(labels,{bulletList:'箇条書きリスト',orderedList:'番号付きリスト',blockquote:'引用',codeBlock:'コード',horizontalRule:'区切り線',paidBoundary:'ここから有料'});
 const list=menu.querySelector('.menu-grid');
 for(const type of ['bulletList','orderedList','blockquote','codeBlock','horizontalRule','paidBoundary']){
 const b=document.createElement('button');b.type='button';b.dataset.insert=type;
 b.onclick=()=>{menu.close();window.canvasApi.insertBlock(type);};list.append(b);
 }
 for(const type of ['image','link','embed','file','tableOfContents','heading','subheading','bulletList','orderedList','blockquote','codeBlock','horizontalRule','paidBoundary','paragraph']){
  const b=list.querySelector(`[data-insert="${type}"]`);if(!b)continue;
  b.replaceChildren();const icon=document.createElement('span');icon.className='insert-icon';icon.setAttribute('aria-hidden','true');
  if(type==='paidBoundary')icon.textContent='￥';
  else if(type==='heading'||type==='subheading')icon.textContent=type==='heading'?'h2':'h3';
  else icon.innerHTML=`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">${paths[type]}</svg>`;
  const label=document.createElement('span');label.textContent=labels[type];b.append(icon,label);list.append(b);
 }
 const close=menu.querySelector('.close');close.textContent='×';close.title='閉じる';close.setAttribute('aria-label','挿入メニューを閉じる');
 let anchor=null;
 document.addEventListener('pointerdown',e=>{if(!menu.open&&e.target.closest('button'))anchor=e.target.closest('button');},true);
 document.addEventListener('keydown',e=>{if(!menu.open&&(e.key==='Enter'||e.key===' '))anchor=document.activeElement;},true);
 function position(){
  const a=anchor?.isConnected?anchor:document.getElementById('add-top');const r=a.getBoundingClientRect();
  menu.style.maxHeight=Math.max(100,window.innerHeight-16)+'px';
  const w=menu.offsetWidth,h=menu.offsetHeight;
  let left=r.right+8,top=r.top;
  if(a.id==='add-top'){left=r.left;top=r.bottom+6;}
  if(left+w>window.innerWidth-8)left=r.left-w-8;
  menu.style.left=Math.max(8,Math.min(left,window.innerWidth-w-8))+'px';
  menu.style.top=Math.max(8,Math.min(top,window.innerHeight-h-8))+'px';
 }
 const show=menu.showModal.bind(menu);
 menu.showModal=()=>{show();position();};
 menu.addEventListener('click',e=>{if(e.target!==menu)return;const r=menu.getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)menu.close();});
 window.addEventListener('resize',()=>{if(menu.open)position();});
})();
