import WebSocket from 'ws';
const ws=new WebSocket(process.env.CHBP_REALTIME_URL??'ws://127.0.0.1:8081');
ws.on('open',()=>ws.send(JSON.stringify({type:'join_channel',channel_id:process.env.CHBP_CHANNEL_ID??'iptv_org:BarakaTelevision.cd@SD',session_id:'manual-second-client',protocol_version:1})));
ws.on('message',raw=>console.log(raw.toString()));
setTimeout(()=>ws.send(JSON.stringify({type:'leave_channel',protocol_version:1})),8000);
setTimeout(()=>ws.close(),9000);
