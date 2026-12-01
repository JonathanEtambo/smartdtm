import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart';
import '../../../core/constants/app_assets.dart';
import '../../client_features/presentation/client_features_screens.dart';
import '../data/member_account.dart';
import 'member_video_player.dart';
import 'thoughts_screen.dart';

class MyDtmScreen extends ConsumerStatefulWidget {
  const MyDtmScreen({super.key});
  @override
  ConsumerState<MyDtmScreen> createState() => _MyDtmScreenState();
}

class _MyDtmScreenState extends ConsumerState<MyDtmScreen> {
  bool form = false, register = false;
  String? error;

  Future<void> _changePhoto() async {
    const group=XTypeGroup(label:'Photos',extensions:['jpg','jpeg','png','webp']);
    final file=await openFile(acceptedTypeGroups:[group]);if(file==null)return;
    final bytes=await file.readAsBytes();
    if(!mounted)return;
    final confirmed=await showDialog<bool>(context:context,builder:(context)=>AlertDialog(title:const Text('Aperçu de la photo'),content:ClipOval(child:Image.memory(bytes,width:180,height:180,fit:BoxFit.cover)),actions:[TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Annuler')),FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Utiliser cette photo'))]));
    if(confirmed!=true)return;
    try{await ref.read(memberAccountProvider).updatePhoto(file);if(mounted)setState(()=>error=null);}
    catch(e){if(mounted)setState(()=>error='Photo refusée : $e');}
  }

  Future<void> _editProfile() async {
    final account = ref.read(memberAccountProvider);
    final controller = TextEditingController(text: account.displayName);
    final name = await showDialog<String>(context: context, builder: (context) => AlertDialog(
      title: const Text('Modifier mon profil'),
      content: TextField(controller: controller, maxLength: 120,
        decoration: const InputDecoration(labelText: 'Nom d’affichage')),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Enregistrer'))],
    ));
    controller.dispose();
    if (name == null) return;
    try { await account.updateProfile(name); }
    catch (_) { if (mounted) setState(() => error = 'Modification impossible. Vérifiez le nom et la connexion.'); }
  }

  Future<void> _changePassword() async {
    final old = TextEditingController(), next = TextEditingController(), confirm = TextEditingController();
    final submitted = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Changer mon mot de passe'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: old, obscureText: true, decoration: const InputDecoration(labelText: 'Mot de passe actuel')),
        TextField(controller: next, obscureText: true, decoration: const InputDecoration(labelText: 'Nouveau mot de passe')),
        TextField(controller: confirm, obscureText: true, decoration: const InputDecoration(labelText: 'Confirmer')),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Enregistrer'))],
    ));
    if (submitted == true) {
      if (next.text != confirm.text) { if (mounted) setState(() => error = 'Les mots de passe ne correspondent pas.'); }
      else { try { await ref.read(memberAccountProvider).changePassword(old.text, next.text); if (mounted) setState(() => error = null); }
        catch (_) { if (mounted) setState(() => error = 'Changement refusé. Vérifiez votre mot de passe actuel.'); } }
    }
    old.dispose(); next.dispose(); confirm.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.read(memberAccountProvider);
    return Scaffold(appBar: AppBar(title: const Text('My DTM')),
      body: ListenableBuilder(listenable: account, builder: (context, _) => Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            DecoratedBox(decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF071A3D), Color(0xFF17365D)]),
              borderRadius: BorderRadius.circular(22)),
              child: Padding(padding: const EdgeInsets.all(24), child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Image.asset(AppAssets.appIcon, width: 52, height: 52),
                  const SizedBox(height: 10),
                  Text('My DTM', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  const Text('Votre espace personnel pour les demandes de prière et votre profil.', style: TextStyle(color: Colors.white70)),
                ]))),
            const SizedBox(height: 20),
            if (error != null) Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            if (account.signedIn) ...[
              Card(clipBehavior:Clip.antiAlias,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24)),child:Column(children: [
                Container(width:double.infinity,padding:const EdgeInsets.all(24),decoration:const BoxDecoration(gradient:LinearGradient(colors:[Color(0xFF0B2448),Color(0xFF1C4269)])),child:Wrap(spacing:18,runSpacing:14,crossAxisAlignment:WrapCrossAlignment.center,children:[
                  CircleAvatar(radius:43,backgroundColor:const Color(0xFFD6B56C),backgroundImage:account.photoUrl==null?null:NetworkImage(account.photoUrl!),child:account.photoUrl==null?Image.asset(AppAssets.appIcon,width:62,height:62):null),
                  Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('MON PROFIL',style:TextStyle(color:Color(0xFFD6B56C),letterSpacing:1.5,fontSize:11,fontWeight:FontWeight.bold)),const SizedBox(height:5),Text(account.displayName??'Membre My DTM',style:Theme.of(context).textTheme.titleLarge?.copyWith(color:Colors.white,fontWeight:FontWeight.bold)),Text(account.email??'',style:const TextStyle(color:Colors.white70)),if(account.canPublishThoughts)Padding(padding:const EdgeInsets.only(top:8),child:Text(account.thoughtsRole=='pastor'?'Pasteur · publication autorisée':'Responsable · publication autorisée',style:const TextStyle(color:Color(0xFFD6B56C),fontWeight:FontWeight.w600)))]),
                ])),
                if(account.canPublishThoughts) ListTile(leading:const Icon(Icons.auto_awesome),title:const Text('Publier une pensée'),subtitle:Text(account.thoughtsRole=='pastor'?'Pasteur autorisé':'Responsable autorisé'),onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const ThoughtsManageScreen()))),
                ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Modifier mon profil'), onTap: _editProfile),
                ListTile(leading:const Icon(Icons.photo_camera_outlined),title:const Text('Changer ma photo'),onTap:_changePhoto),
                if(account.photoUrl!=null) ListTile(leading:const Icon(Icons.delete_outline),title:const Text('Supprimer ma photo'),onTap:()async{try{await account.removePhoto();}catch(e){if(mounted)setState(()=>error='$e');}}),
                ListTile(leading: const Icon(Icons.lock_outline), title: const Text('Changer mon mot de passe'), onTap: _changePassword),
                ListTile(leading: const Icon(Icons.favorite_outline), title: const Text('Demander une prière'),
                  onTap: account.tenantId == null ? null : () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PrayerRequestScreen(tenant: account.tenantId!)))),
              ])),
              const SizedBox(height: 12),
              OutlinedButton.icon(onPressed: account.signOut, icon: const Icon(Icons.logout), label: const Text('Se déconnecter')),
            ] else if (form) ...[
              MemberSignInCard(key: ValueKey(register), initialRegister: register,
                onAuthenticated: () => setState(() => form = false)),
              TextButton(onPressed: () => setState(() => form = false), child: const Text('Continuer sans compte')),
            ] else ...[
              const Card(child: Padding(padding: EdgeInsets.all(18), child: Text(
                'Créez un compte pour envoyer vos demandes de prière et gérer votre profil. Les vidéos, téléchargements, la Bible et les notes restent accessibles sans compte.'))),
              const SizedBox(height: 10),
              FilledButton(onPressed: () => setState(() { form = true; register = true; }), child: const Text('Créer mon compte')),
              OutlinedButton(onPressed: () => setState(() { form = true; register = false; }), child: const Text('Se connecter')),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Continuer sans compte')),
            ],
          ]))),
      ));
  }
}
