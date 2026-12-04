// File types are inferred from the filename, not from file contents.
(() => {
 const groups=[
  ['画像','image','png jpg jpeg gif webp bmp svg avif ico heic tiff tif'],
  ['PDF','pdf','pdf'],
  ['文書','document','doc docx odt rtf'],
  ['表計算','sheet','xls xlsx xlsm ods csv tsv'],
  ['スライド','slides','ppt pptx odp'],
  ['音声','audio','mp3 wav m4a aac flac ogg wma'],
  ['動画','video','mp4 mov webm avi mkv m4v wmv'],
  ['圧縮ファイル','archive','zip 7z rar tar gz bz2 xz'],
  ['設定・データ','data','json yaml yml xml toml ini'],
  ['テキスト','text','txt md markdown log'],
  ['プログラム','code','js mjs cjs ts tsx jsx html htm css py ps1 cs sh bat cmd sql']
 ];
 const symbols={image:'▧',pdf:'PDF',document:'文',sheet:'▦',slides:'▤',audio:'♪',video:'▶',archive:'ZIP',data:'{ }',text:'≡',code:'</>',file:'FILE'};
 function decorate(){
  for(const item of document.querySelectorAll('#asset-list > .asset')){
   if(item.querySelector('.asset-filetype'))continue;
   const nameElement=Array.from(item.children).find(e=>e.tagName==='DIV');
   const name=nameElement?.textContent||'';
   if(nameElement){nameElement.classList.add('asset-name');nameElement.title=name;}
   const match=name.match(/\.([^.\s]+)$/);const ext=match?match[1].toLowerCase():'';
   const group=groups.find(g=>g[2].split(' ').includes(ext));
   const label=group?.[0]||'ファイル',kind=group?.[1]||'file';
   const badge=document.createElement('div');badge.className='asset-filetype type-'+kind;
   badge.title=label+'（拡張子から判定）';
   const icon=document.createElement('span');icon.className='asset-type-icon';icon.setAttribute('aria-hidden','true');icon.textContent=symbols[kind];
   const text=document.createElement('span');text.textContent=(ext?ext.toUpperCase()+' · ':'')+label;
   badge.append(icon,text);item.prepend(badge);
   if(!item.querySelector('img'))item.classList.add('asset-without-preview');
   const actions=document.createElement('div');actions.className='asset-actions';
   for(const button of Array.from(item.children).filter(e=>e.tagName==='BUTTON'))actions.append(button);
   item.append(actions);
  }
 }
 new MutationObserver(decorate).observe(document.getElementById('asset-list'),{childList:true,subtree:true});
 decorate();
})();

