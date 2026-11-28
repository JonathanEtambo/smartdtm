import { WebSocketServer, WebSocket } from 'ws';
import crypto from 'node:crypto';

const VERSION = 1;
const MAX_PAYLOAD = 16 * 1024;
const CHANNEL_PATTERN = /^(?:chbp:\d+|iptv_org:[A-Za-z0-9@._:-]{1,190})$/;

export class MemoryPresenceStore {
  constructor(timeoutMs = 45_000) { this.timeoutMs = timeoutMs; this.sessions = new Map(); }
  touch(channelId, sessionId, socket) { this.sessions.set(sessionId, { channelId, socket, seenAt: Date.now() }); }
  leave(sessionId) { const old = this.sessions.get(sessionId); this.sessions.delete(sessionId); return old?.channelId; }
  expire(now = Date.now()) { const channels = new Set(); for (const [id, value] of this.sessions) if (now - value.seenAt > this.timeoutMs) { channels.add(value.channelId); this.sessions.delete(id); } return channels; }
  count(channelId) { return [...this.sessions.values()].filter((value) => value.channelId === channelId).length; }
}

export class MemoryReactionStore {
  constructor() { this.byTarget = new Map(); }
  set(target, sessionId, reaction) { const values = this.byTarget.get(target) ?? new Map(); if (reaction === null) values.delete(sessionId); else values.set(sessionId, reaction); this.byTarget.set(target, values); return this.totals(target); }
  totals(target) { const values = this.byTarget.get(target) ?? new Map(); return { likes: [...values.values()].filter(v => v === 'like').length, dislikes: [...values.values()].filter(v => v === 'dislike').length }; }
}

export function createGateway({ port = 0, presence = new MemoryPresenceStore(), reactions = new MemoryReactionStore(), workerToken = process.env.CHBP_SUBTITLE_WORKER_TOKEN ?? '' } = {}) {
  const wss = new WebSocketServer({ port, maxPayload: MAX_PAYLOAD });
  const rate = new WeakMap();
  const broadcast = (message, predicate = () => true) => { const text = JSON.stringify({ protocol_version: VERSION, ...message }); for (const client of wss.clients) if (client.readyState === WebSocket.OPEN && predicate(client)) client.send(text); };
  const counts = channelId => broadcast({ type: 'viewer_count', channel_id: channelId, count: presence.count(channelId) }, ws => ws.channelId === channelId);
  wss.on('connection', socket => {
    socket.sessionId = crypto.randomUUID();socket.subtitles = new Set();
    socket.on('message', raw => {
      const now = Date.now();const history = (rate.get(socket) ?? []).filter(at => now - at < 1000);if (history.length >= 20) return socket.send(JSON.stringify({ type: 'error', code: 'RATE_LIMITED', protocol_version: VERSION }));history.push(now);rate.set(socket, history);
      let msg;try { msg = JSON.parse(raw.toString()); } catch { return socket.send(JSON.stringify({ type: 'error', code: 'INVALID_JSON', protocol_version: VERSION })); }
      if (msg.protocol_version !== VERSION) return socket.send(JSON.stringify({ type: 'error', code: 'UNSUPPORTED_PROTOCOL', protocol_version: VERSION }));
      if (msg.type === 'join_channel') { if (!CHANNEL_PATTERN.test(msg.channel_id ?? '') || typeof msg.session_id !== 'string') return socket.send(JSON.stringify({ type: 'error', code: 'INVALID_CHANNEL', protocol_version: VERSION })); const previous = presence.leave(msg.session_id);socket.sessionId=msg.session_id;socket.channelId=msg.channel_id;presence.touch(msg.channel_id,msg.session_id,socket);if(previous&&previous!==msg.channel_id)counts(previous);counts(msg.channel_id); }
      else if (msg.type === 'heartbeat') { if(socket.channelId)presence.touch(socket.channelId,socket.sessionId,socket);socket.send(JSON.stringify({type:'pong',protocol_version:VERSION,at:now})); }
      else if (msg.type === 'leave_channel') { const channel=presence.leave(socket.sessionId);socket.channelId=null;if(channel)counts(channel); }
      else if (msg.type === 'reaction') { const type=msg.target_type;const id=String(msg.target_id??'');const reaction=msg.reaction??null;if(!['program','live_channel'].includes(type)||!id||![null,'like','dislike'].includes(reaction))return socket.send(JSON.stringify({type:'error',code:'INVALID_REACTION',protocol_version:VERSION}));const target=`${type}:${id}`;const totals=reactions.set(target,socket.sessionId,reaction);broadcast({type:'reaction_update',target_type:type,target_id:id,...totals},ws=>ws.channelId===socket.channelId); }
      else if (msg.type === 'subtitle_subscribe') socket.subtitles.add(`${msg.channel_id}:${msg.language}`);
      else if (msg.type === 'subtitle_unsubscribe') socket.subtitles.delete(`${msg.channel_id}:${msg.language}`);
      else if (msg.type === 'subtitle_publish') { if(!workerToken||msg.worker_token!==workerToken)return socket.send(JSON.stringify({type:'error',code:'UNAUTHORIZED',protocol_version:VERSION}));broadcast({...msg,type:'subtitle_segment',worker_token:undefined},ws=>ws.subtitles.has(`${msg.channel_id}:${msg.language}`)); }
      else socket.send(JSON.stringify({ type: 'error', code: 'UNKNOWN_TYPE', protocol_version: VERSION }));
    });
    socket.on('close',()=>{const channel=presence.leave(socket.sessionId);if(channel)counts(channel);});
  });
  const timer=setInterval(()=>{for(const channel of presence.expire())counts(channel);},5000);timer.unref();
  return { wss, close: () => new Promise(resolve => { clearInterval(timer); for(const client of wss.clients)client.terminate();wss.close(resolve); }) };
}
