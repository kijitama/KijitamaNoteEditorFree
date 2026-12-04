(() => {
 const cover=document.getElementById('cover');
 const icon='<svg viewBox="0 0 24 24" width="23" height="23" fill="none" stroke="currentColor" stroke-width="1.7"><path d="M19 11v9H4V5h9M7 16l3-4 3 3 2-2 3 4M18 2v7M14.5 5.5h7"/><circle cx="8" cy="9" r="1"/></svg>';
 const dialog=document.createElement('dialog');dialog.id='cover-crop';
 dialog.innerHTML='<div class="crop-stage"><canvas width="1280" height="670" tabindex="0" aria-label="切り抜き位置。ドラッグまたは矢印キーで移動"></canvas></div><div class="crop-controls"><span>小</span><input type="range" min="1" max="4" step="0.01" value="1" aria-label="画像の拡大率"><span>大</span></div><p class="crop-help">画像をドラッグして位置を調整できます（矢印キーでも移動）。</p><div class="crop-actions"><button class="crop-replace">画像を選び直す</button><button class="crop-cancel">キャンセル</button><button class="crop-save">保存</button></div><p class="crop-error" role="alert"></p>';
 document.body.append(dialog);
 const canvas=dialog.querySelector('canvas'),ctx=canvas.getContext('2d'),slider=dialog.querySelector('input');
 const picker=document.createElement('input');picker.type='file';picker.accept='image/png,image/jpeg,image/webp,image/gif,image/bmp';picker.hidden=true;document.body.append(picker);
 let knownAssets=[];
 window.chrome.webview.addEventListener('message',e=>{if(e.data.assets)knownAssets=e.data.assets;});
 let img=null,source='',sourceName='',zoom=1,x=0,y=0,drag=null,busy=false;
 function clamp(){const scale=Math.max(1280/img.naturalWidth,670/img.naturalHeight)*zoom; x=Math.max(1280-img.naturalWidth*scale,Math.min(0,x));y=Math.max(670-img.naturalHeight*scale,Math.min(0,y));return scale;}
 function paint(){if(!img)return;const scale=clamp();ctx.clearRect(0,0,1280,670);ctx.drawImage(img,x,y,img.naturalWidth*scale,img.naturalHeight*scale);}
 async function open(url,name){try{const image=new Image();image.src=url;await image.decode();if(image.naturalWidth*image.naturalHeight>60000000)throw Error('画像は6000万画素以内にしてください。');img=image;source=url;sourceName=name||'cover-original.png';zoom=1;slider.value='1';const s=Math.max(1280/img.naturalWidth,670/img.naturalHeight);x=(1280-img.naturalWidth*s)/2;y=(670-img.naturalHeight*s)/2;paint();dialog.querySelector('.crop-error').textContent='';if(!dialog.open)dialog.showModal();}catch(e){window.chrome?.webview?.postMessage({action:"editorStatus",message:'画像を開けません：'+e.message});}}
 picker.onchange=async()=>{const file=picker.files[0];if(!file)return;if(file.size>20*1024*1024){window.chrome?.webview?.postMessage({action:"editorStatus",message:'画像は20MB以内にしてください。'});return;}const reader=new FileReader();reader.onload=()=>open(reader.result,file.name);reader.readAsDataURL(file);};
 function choose(){picker.value='';picker.click();}
 slider.oninput=()=>{if(!img)return;const before=zoom;zoom=Number(slider.value);x=640-(640-x)*zoom/before;y=335-(335-y)*zoom/before;paint();};
 canvas.onpointerdown=e=>{if(!img)return;drag={px:e.clientX,py:e.clientY,x,y};canvas.setPointerCapture(e.pointerId);};
 canvas.onpointermove=e=>{if(!drag)return;const r=canvas.getBoundingClientRect();x=drag.x+(e.clientX-drag.px)*1280/r.width;y=drag.y+(e.clientY-drag.py)*670/r.height;paint();};
 canvas.onpointerup=canvas.onpointercancel=()=>drag=null;
 canvas.onkeydown=e=>{const d={ArrowLeft:[-10,0],ArrowRight:[10,0],ArrowUp:[0,-10],ArrowDown:[0,10]}[e.key];if(d){e.preventDefault();x+=d[0];y+=d[1];paint();}};
 dialog.querySelector('.crop-cancel').onclick=()=>{if(!busy)dialog.close();};
 dialog.querySelector('.crop-replace').onclick=choose;
 dialog.addEventListener('cancel',e=>{if(busy)e.preventDefault();});
 dialog.querySelector('.crop-save').onclick=()=>{if(!img||busy)return;busy=true;dialog.querySelector('.crop-save').disabled=true;window.chrome.webview.postMessage({action:'saveCoverCrop',original:source,name:sourceName,cropped:canvas.toDataURL('image/png')});};
 window.chrome.webview.addEventListener('message',e=>{
  const m=e.data;if(m.action!=='coverCropSaved'&&m.action!=='error')return;
  if(!busy)return;busy=false;dialog.querySelector('.crop-save').disabled=false;
  if(m.action==='error'){dialog.querySelector('.crop-error').textContent=m.message;return;}
  window.canvasApi.assets({assets:m.assets});
  // Apply through the editor's existing cover form, preserving its document and undo history.
  const originalButton=cover.querySelector(':scope > div:not(.cover-custom) button');
  originalButton.click();document.getElementById('asset-select').value=m.selected;
  document.getElementById('properties-form').requestSubmit();dialog.close();
 });
 function decorate(){
  if(cover.querySelector('.cover-custom'))return;
  const url=cover.querySelector(':scope > img')?.src;
  const controls=document.createElement('div');controls.className='cover-custom';
  const add=document.createElement('button');add.className=url?'cover-edit':'cover-add';add.title=url?'アイキャッチの切り抜きを変更':'アイキャッチを追加';add.setAttribute('aria-label',add.title);add.innerHTML=url?'切り抜きを変更':icon;
  add.onclick=()=>{if(!url){choose();return;}const current=knownAssets.find(a=>a.url===url);const original=knownAssets.find(a=>a.id===current?.crop_source_id);open(original?.url||url,original?.name||'cover-original.png');};controls.append(add);
  if(url){const remove=document.createElement('button');remove.className='cover-remove';remove.textContent='×';remove.title='アイキャッチを取り消す';remove.setAttribute('aria-label',remove.title);remove.onclick=()=>{const buttons=cover.querySelectorAll(':scope > div:not(.cover-custom) button');buttons[buttons.length-1].click();};controls.append(remove);}
  cover.append(controls);
 }
 new MutationObserver(decorate).observe(cover,{childList:true});decorate();
})();

