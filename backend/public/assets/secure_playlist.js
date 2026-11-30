(()=>{
 const videos=[...document.querySelectorAll('.pl-track')].map(x=>({
  title:x.dataset.title,description:x.dataset.description,source:x.dataset.source,
  poster:x.dataset.poster,download:x.dataset.download==='1',share:x.dataset.share}));
 let selected=0;
 const video=document.getElementById('pl-video'),replay=document.getElementById('pl-replay');
 const error=document.getElementById('pl-error'),download=document.getElementById('pl-download'),share=document.getElementById('pl-share');
 async function grant(source,action){
  const uri=new URL(source,location.origin);
  if(!/^\/api\/v1\/media\/replays\/\d+\/stream$/.test(uri.pathname))throw Error('Adresse vidéo invalide.');
  const response=await fetch(uri.pathname.replace(/\/stream$/,'/guest-access'),{
   method:'POST',headers:{'Content-Type':'application/json'},credentials:'same-origin',body:JSON.stringify({action})});
  if(!response.ok)throw Error('Vidéo indisponible (HTTP '+response.status+').');
  return uri.pathname.replace(/\/stream$/,action==='download'?'/download':'/stream');
 }
 async function select(index){
  selected=index;document.querySelectorAll('.pl-track').forEach((x,i)=>x.classList.toggle('active',i===index));
  const item=videos[index];document.getElementById('pl-title').textContent=item.title;
  document.getElementById('pl-description').textContent=item.description;
  video.pause();video.removeAttribute('src');video.load();replay.hidden=true;error.textContent='';
  download.hidden=!item.download;share.hidden=!item.share;if(item.share)share.href=item.share;
  try{await grant(item.source,'stream');if(index!==selected)return;video.poster=item.poster;video.src=item.source}
  catch(e){if(index===selected)error.textContent=e.message}
 }
 document.querySelectorAll('.pl-track').forEach(x=>x.addEventListener('click',()=>select(Number(x.dataset.index))));
 video.addEventListener('ended',()=>{replay.hidden=false});
 replay.addEventListener('click',()=>{video.currentTime=0;replay.hidden=true;video.play()});
 download.addEventListener('click',async()=>{try{error.textContent='';location.href=await grant(videos[selected].source,'download')}catch(e){error.textContent=e.message}});
 video.classList.remove('pl-hide');select(0);
})();
