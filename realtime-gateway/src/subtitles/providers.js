export class SpeechToTextProvider { async transcribeAudioChunk(_chunk, _context) { throw new Error('STT_PROVIDER_NOT_CONFIGURED'); } }
export class SubtitleTranslationProvider { async translate(_text, _sourceLanguage, _targetLanguage) { throw new Error('TRANSLATION_PROVIDER_NOT_CONFIGURED'); } }
export class SubtitlePipeline {
  constructor({ speechToText, translation, languages = ['fr','en','ru'] }) { this.speechToText=speechToText;this.translation=translation;this.languages=languages;this.cache=new Map(); }
  async process(chunk, context) { const startedAt=Date.now();const original=await this.speechToText.transcribeAudioChunk(chunk,context);const segments=[];for(const language of this.languages){const key=`${original.sourceLanguage}:${language}:${original.text}`;let text=this.cache.get(key);if(!text){text=language===original.sourceLanguage?original.text:await this.translation.translate(original.text,original.sourceLanguage,language);this.cache.set(key,text);}segments.push({channel_id:context.channelId,sequence:context.sequence,start_ms:original.startMs,end_ms:original.endMs,language,text,source:'chbp_generated',latency_ms:Date.now()-startedAt});}return segments;}
}
