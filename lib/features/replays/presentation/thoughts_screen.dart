import 'dart:typed_data';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_assets.dart';
import '../data/member_account.dart';
import '../data/thoughts_repository.dart';

const _navy=Color(0xFF081B39), _gold=Color(0xFFE5BB75);

class ThoughtCard extends StatelessWidget {
  const ThoughtCard({super.key,required this.item,this.previewBytes,this.authorName,this.authorPhoto});
  final Map<String,dynamic> item;
  final Uint8List? previewBytes;
  final String? authorName,authorPhoto;
  @override Widget build(BuildContext context){
    final repo=ThoughtsRepository();
    final image=repo.absoluteImage(item['image_url']);
    final photo=authorPhoto??repo.absoluteImage(item['author_photo_url']);
    final reduce=MediaQuery.disableAnimationsOf(context);
    repo.close();
    var raised=false;
    return StatefulBuilder(builder:(context,refresh)=>GestureDetector(onTapDown:(_)=>refresh(()=>raised=true),onTapUp:(_)=>refresh(()=>raised=false),onTapCancel:()=>refresh(()=>raised=false),child:MouseRegion(onEnter:(_)=>refresh(()=>raised=true),onExit:(_)=>refresh(()=>raised=false),child:AnimatedContainer(duration:reduce?Duration.zero:const Duration(milliseconds:280),
      transform:Matrix4.identity()..setEntry(3,2,.0006)..rotateX(raised ? 0.012 : 0)..rotateY(raised ? -0.012 : 0),
      constraints:const BoxConstraints(minHeight:320),clipBehavior:Clip.antiAlias,
      decoration:BoxDecoration(borderRadius:BorderRadius.circular(26),color:_navy,
        boxShadow:const [BoxShadow(color:Color(0x29051632),blurRadius:26,offset:Offset(0,16))]),
      child:Stack(children:[
        Positioned.fill(child:previewBytes!=null?Image.memory(previewBytes!,fit:BoxFit.cover):image!=null?Image.network(image,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink()):Center(child:Opacity(opacity:.12,child:Image.asset(AppAssets.appIcon,width:220,height:220)))),
        const Positioned.fill(child:DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0x7707162D),Color(0xD9081B39),Color(0xFF081B39)])))),
        ConstrainedBox(constraints:const BoxConstraints(minHeight:320),child:Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.end,children:[
          DecoratedBox(decoration:BoxDecoration(color:const Color(0xAA081B39),border:Border.all(color:_gold),borderRadius:BorderRadius.circular(30)),child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:7),child:Text(item['content_type']=='thought_day'?'PENSÉE DU JOUR':'PENSÉE DE LA SEMAINE',style:const TextStyle(color:_gold,fontWeight:FontWeight.bold,fontSize:11,letterSpacing:1.2)))),
          const SizedBox(height:16),if((item['title']??'').toString().isNotEmpty&&item['title']!='Pensée') Text('${item['title']}',style:Theme.of(context).textTheme.titleLarge?.copyWith(color:Colors.white,fontWeight:FontWeight.bold)),
          const SizedBox(height:8),Text('${item['description']??''}',style:const TextStyle(color:Colors.white,fontSize:17,height:1.45)),
          if((item['scripture_reference']??'').toString().isNotEmpty) Padding(padding:const EdgeInsets.only(top:12),child:Text('${item['scripture_reference']}',style:const TextStyle(color:_gold,fontWeight:FontWeight.w700))),
          const SizedBox(height:18),const Divider(color:Colors.white38),Row(children:[CircleAvatar(radius:20,backgroundColor:const Color(0xFF24466F),backgroundImage:photo!=null?NetworkImage(photo):null,child:photo==null?Image.asset(AppAssets.appIcon,width:24,height:24):null),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(authorName??'${item['author_name']??'Auteur'}',style:const TextStyle(color:Colors.white,fontWeight:FontWeight.bold)),if(item['starts_at']!=null)Text('${item['starts_at']}',style:const TextStyle(color:Colors.white70,fontSize:12))]))]),
        ]))),
      ])))));
  }
}

class ThoughtsHomeSection extends StatefulWidget {
  const ThoughtsHomeSection({super.key, this.refresh = 0});
  final int refresh;
  @override State<ThoughtsHomeSection> createState()=>_ThoughtsHomeSectionState();
}
class _ThoughtsHomeSectionState extends State<ThoughtsHomeSection>{
  final repo=ThoughtsRepository();late Future<List<Map<String,dynamic>>> future;
  Set<String>? seenIds;
  @override void initState(){super.initState();_load(false);}
  @override void didUpdateWidget(covariant ThoughtsHomeSection oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.refresh!=widget.refresh)_load(true);}
  void _load(bool notify){
    final next=repo.active();
    future=next;
    next.then<void>((items){
      if(!mounted||future!=next)return;
      final ids=items.map((item)=>'${item['id']}').toSet();
      if(notify&&seenIds!=null&&ids.difference(seenIds!).isNotEmpty){
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Une nouvelle pensée a été publiée dans My DTM.')));
      }
      seenIds=ids;
      setState((){});
    },onError:(Object _){/* The section remains quiet when offline. */});
  }
  @override void dispose(){repo.close();super.dispose();}
  @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,dynamic>>>(future:future,builder:(context,snapshot){
    if(!snapshot.hasData||snapshot.data!.isEmpty)return const SizedBox.shrink();
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Une pensée pour aujourd’hui',style:Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.bold)),const SizedBox(height:14),LayoutBuilder(builder:(context,box){final width=box.maxWidth<800?box.maxWidth:(box.maxWidth-16)/2;return Wrap(spacing:16,runSpacing:16,children:[for(final item in snapshot.data!) SizedBox(width:width,child:ThoughtCard(item:item))]);}),const SizedBox(height:20)]);
  });
}

class ThoughtsManageScreen extends ConsumerStatefulWidget {const ThoughtsManageScreen({super.key});@override ConsumerState<ThoughtsManageScreen> createState()=>_ThoughtsManageScreenState();}
class _ThoughtsManageScreenState extends ConsumerState<ThoughtsManageScreen>{
  final repo=ThoughtsRepository(),title=TextEditingController(),body=TextEditingController(),verse=TextEditingController();
  String type='thought_day',status='published';bool consent=false,busy=false;XFile? image;Uint8List? preview;String? imageUrl,error;int? editId;late Future<Map<String,dynamic>> mine;
  @override void initState(){super.initState();_reload();for(final c in [title,body,verse]){c.addListener(_refreshPreview);}}
  void _refreshPreview(){if(mounted)setState((){});}
  void _reload(){final token=ref.read(memberAccountProvider).token;mine=token==null?Future.value({'items':<dynamic>[],'can_publish':false}):repo.mine(token);}
  @override void dispose(){repo.close();title.dispose();body.dispose();verse.dispose();super.dispose();}
  Future<void> _pick()async{const group=XTypeGroup(label:'Images',extensions:['jpg','jpeg','png','webp']);final picked=await openFile(acceptedTypeGroups:[group]);if(picked==null)return;final bytes=await picked.readAsBytes();if(bytes.length>5*1024*1024){setState(()=>error='Image trop grande (5 Mo maximum).');return;}setState((){image=picked;preview=bytes;imageUrl=null;error=null;});}
  Future<void> _save()async{
    if(body.text.trim().length<3){setState(()=>error='Ajoutez le texte de la pensée.');return;}
    if(status=='published'&&!consent){setState(()=>error='Confirmez la publication de votre nom et de votre photo sous la pensée.');return;}
    final token=ref.read(memberAccountProvider).token;if(token==null)return;
    setState((){busy=true;error=null;});try{
      if(image!=null&&imageUrl==null)imageUrl=await repo.upload(image!,token);
      await repo.save(token,{'content_type':type,'title':title.text.trim(),'description':body.text.trim(),'scripture_reference':verse.text.trim(),'image_url':imageUrl,'status':status,'author_public_consent':consent},id:editId);
      if(!mounted)return;title.clear();body.clear();verse.clear();setState((){image=null;preview=null;imageUrl=null;editId=null;_reload();});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Pensée enregistrée.')));
    }catch(e){if(mounted)setState(()=>error='$e');}finally{if(mounted)setState(()=>busy=false);}
  }
  void _edit(Map<String,dynamic> item){setState((){editId=int.tryParse('${item['id']}');title.text='${item['title']??''}';body.text='${item['description']??''}';verse.text='${item['scripture_reference']??''}';type='${item['content_type']}';status='${item['status']}';consent=item['author_public_consent']==true||item['author_public_consent']==1||item['author_public_consent']=='1';imageUrl=item['image_url'] as String?;image=null;preview=null;});}
  @override Widget build(BuildContext context){final account=ref.read(memberAccountProvider);return Scaffold(appBar:AppBar(title:const Text('Mes pensées')),body:FutureBuilder<Map<String,dynamic>>(future:mine,builder:(context,snapshot){if(snapshot.hasError)return Center(child:Text('${snapshot.error}'));if(!snapshot.hasData)return const Center(child:CircularProgressIndicator());if(snapshot.data!['can_publish']!=true)return const Center(child:Text('Votre compte peut consulter les pensées, mais ne dispose pas du droit de publication.'));final items=(snapshot.data!['items'] as List? ?? []);return Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:940),child:ListView(padding:const EdgeInsets.all(20),children:[
    Text(editId==null?'Créer une pensée':'Modifier ma pensée',style:Theme.of(context).textTheme.headlineMedium),const SizedBox(height:16),
    DropdownButtonFormField<String>(value:type,decoration:const InputDecoration(labelText:'Type'),items:const [DropdownMenuItem(value:'thought_day',child:Text('Pensée du jour')),DropdownMenuItem(value:'thought_week',child:Text('Pensée de la semaine'))],onChanged:busy?null:(v)=>setState(()=>type=v!)),const SizedBox(height:12),
    TextField(controller:title,maxLength:190,decoration:const InputDecoration(labelText:'Titre (facultatif)')),TextField(controller:body,maxLength:5000,minLines:4,maxLines:10,decoration:const InputDecoration(labelText:'Texte de la pensée')),TextField(controller:verse,maxLength:190,decoration:const InputDecoration(labelText:'Référence biblique (facultatif)')),
    Wrap(spacing:10,children:[OutlinedButton.icon(onPressed:busy?null:_pick,icon:const Icon(Icons.image_outlined),label:Text(image==null?'Choisir une image':'Changer l’image')),TextButton(onPressed:busy?null:()=>setState((){image=null;preview=null;imageUrl=null;}),child:const Text('Fond SmartDTM'))]),
    const SizedBox(height:12),ThoughtCard(item:{'content_type':type,'title':title.text,'description':body.text.isEmpty?'Aperçu de votre pensée':body.text,'scripture_reference':verse.text,'image_url':imageUrl},previewBytes:preview,authorName:account.displayName,authorPhoto:account.photoUrl),const SizedBox(height:12),
    SwitchListTile(value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v),title:const Text('Afficher mon nom et ma photo sous cette pensée'),subtitle:const Text('Votre e-mail et les autres données du profil restent privés.')),
    DropdownButtonFormField<String>(value:status,decoration:const InputDecoration(labelText:'Statut'),items:const [DropdownMenuItem(value:'draft',child:Text('Brouillon')),DropdownMenuItem(value:'published',child:Text('Publier')),DropdownMenuItem(value:'disabled',child:Text('Désactiver'))],onChanged:busy?null:(v)=>setState(()=>status=v!)),
    if(error!=null)Padding(padding:const EdgeInsets.all(8),child:Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),const SizedBox(height:12),FilledButton(onPressed:busy?null:_save,child:Text(busy?'Enregistrement…':status=='published'?'Publier la pensée':'Enregistrer')),const SizedBox(height:30),Text('Mes pensées',style:Theme.of(context).textTheme.titleLarge),
    for(final raw in items) ListTile(title:Text('${raw['title']}'),subtitle:Text('${raw['status']} · ${raw['content_type']}'),trailing:const Icon(Icons.edit_outlined),onTap:()=>_edit(Map<String,dynamic>.from(raw as Map))),
  ])));}));}
}
