import 'dart:convert';
import 'package:file_selector/file_selector.dart';
import 'package:http/http.dart' as http;
import '../../../../core/config/environment.dart';

class ThoughtsRepository {
  ThoughtsRepository({http.Client? client}): _client=client??http.Client();
  final http.Client _client;
  String get _base => VodConfig.apiBaseUrl;
  String? absoluteImage(dynamic value) => value is String && RegExp(r'^/uploads/(thoughts|members)/[1-9][0-9]*/[a-f0-9]{40}\.(png|jpg|webp)$').hasMatch(value) ? Uri.parse(_base).origin+value : null;

  Future<List<Map<String,dynamic>>> active() async {
    final response=await _client.get(Uri.parse('$_base/thoughts')).timeout(const Duration(seconds: 20));
    if(response.statusCode!=200) throw StateError('Pensées indisponibles (HTTP ${response.statusCode}).');
    final data=(jsonDecode(utf8.decode(response.bodyBytes)) as Map)['data'] as List;
    return data.map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  }
  Future<Map<String,dynamic>> mine(String token) async {
    final response=await _client.get(Uri.parse('$_base/member/thoughts'),headers:{'Authorization':'Bearer $token'}).timeout(const Duration(seconds: 20));
    if(response.statusCode!=200) throw StateError('Gestion des pensées indisponible (HTTP ${response.statusCode}).');
    return Map<String,dynamic>.from((jsonDecode(utf8.decode(response.bodyBytes)) as Map)['data'] as Map);
  }
  Future<String> upload(XFile file,String token) async {
    final bytes=await file.readAsBytes();
    if(bytes.isEmpty||bytes.length>5*1024*1024) throw StateError('Image invalide (5 Mo maximum).');
    final request=http.MultipartRequest('POST',Uri.parse('$_base/member/thoughts/image'))
      ..headers['Authorization']='Bearer $token'
      ..files.add(http.MultipartFile.fromBytes('image',bytes,filename:file.name));
    final response=await http.Response.fromStream(await _client.send(request).timeout(const Duration(seconds: 30)));
    if(response.statusCode!=201) throw StateError('Image refusée (HTTP ${response.statusCode}).');
    return ((jsonDecode(utf8.decode(response.bodyBytes)) as Map)['data'] as Map)['image_url'] as String;
  }
  Future<void> save(String token,Map<String,dynamic> body,{int? id}) async {
    final response=await _client.post(Uri.parse('$_base/member/thoughts${id==null?'':'/$id'}'),headers:{'Authorization':'Bearer $token','Content-Type':'application/json'},body:jsonEncode(body)).timeout(const Duration(seconds: 20));
    if(response.statusCode!=200&&response.statusCode!=201) throw StateError('Publication refusée (HTTP ${response.statusCode}).');
  }
  void close()=>_client.close();
}
