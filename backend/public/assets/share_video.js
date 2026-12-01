(()=>{
  const video=document.getElementById('video');
  const error=document.getElementById('auth-error');
  const playButton=document.getElementById('play-video');
  const replay=document.getElementById('replay-video');
  const download=document.getElementById('download-video');
  if(!video||!error)return;
  const source=video.dataset.source;
  async function grant(action){
    const endpoint=new URL(source,location.origin);
    if(endpoint.origin!==location.origin||!/^\/api\/v1\/media\/replays\/\d+\/stream$/.test(endpoint.pathname))throw Error('Adresse vidéo invalide.');
    const r=await fetch(endpoint.pathname.replace(/\/stream$/,'/guest-access'),{
      method:'POST',headers:{'Content-Type':'application/json'},credentials:'same-origin',
      body:JSON.stringify({action})});
    if(!r.ok)throw Error('Vidéo indisponible (HTTP '+r.status+').');
    return endpoint.pathname.replace(/\/stream$/,action==='download'?'/download':'/stream');
  }
  async function open(){try{await grant('stream');video.src=source;error.textContent='';if(playButton)playButton.disabled=false;}catch(e){error.textContent=e.message;error.setAttribute('role','alert')}}
  video.addEventListener('error',()=>{error.textContent='La lecture de cette vidéo est momentanément indisponible.';error.setAttribute('role','alert')});
  video.addEventListener('playing',async()=>{
    if(video.dataset.viewSent==='1')return;
    video.dataset.viewSent='1';
    try{
      const bytes=new Uint8Array(16);crypto.getRandomValues(bytes);
      const eventId=Array.from(bytes,b=>b.toString(16).padStart(2,'0')).join('');
      const response=await fetch('/api/v1/media/views',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({kind:'replay',id:Number(video.dataset.replayId),event_id:eventId})});
      if(!response.ok)return;
      const result=await response.json();
      const count=Number(result?.data?.view_count);
      if(Number.isSafeInteger(count)&&count>=0){const label=document.getElementById('view-count');if(label)label.textContent=count+' vues sur SmartDTM';}
    }catch(_){/* Playback works independently of analytics. */}
  });
  playButton?.addEventListener('click',async()=>{try{if(video.ended)video.currentTime=0;await video.play()}catch(_){error.textContent='La lecture de cette vidéo est momentanément indisponible.'}});
  video.addEventListener('play',()=>{replay.hidden=true;if(playButton)playButton.hidden=true});
  video.addEventListener('pause',()=>{if(playButton&&!video.ended){playButton.hidden=false;playButton.textContent='▶ Reprendre la lecture'}});
  video.addEventListener('ended',()=>{replay.hidden=false;if(playButton){playButton.hidden=false;playButton.textContent='▶ Relire la vidéo'}});
  replay.addEventListener('click',()=>{video.currentTime=0;replay.hidden=true;video.play()});
  download?.addEventListener('click',async()=>{try{error.textContent='';location.href=await grant('download')}catch(e){error.textContent=e.message}});
  open();
})();
