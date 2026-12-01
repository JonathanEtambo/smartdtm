import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/member_account.dart';
import '../data/guest_media_access.dart';
import 'hosted_video_player.dart';

/// Requests a short-lived capability for a published hosted replay.
class MemberVideoPlayer extends StatefulWidget {
  const MemberVideoPlayer({super.key, required this.url, this.autoplay = false,
    this.onProgress, this.onStarted});
  final String url;
  final bool autoplay;
  final ValueChanged<Duration>? onProgress;
  final VoidCallback? onStarted;

  @override
  State<MemberVideoPlayer> createState() => _MemberVideoPlayerState();
}

class _MemberVideoPlayerState extends State<MemberVideoPlayer> {
  Future<String>? _grant;
  @override
  void initState() { super.initState(); _request(); }
  @override
  void didUpdateWidget(covariant MemberVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _request();
  }
  void _request() {
    final uri = Uri.tryParse(widget.url);
    _grant = uri == null || !RegExp(r'/api/v1/media/replays/\d+/stream$').hasMatch(uri.path)
        ? null : GuestMediaAccess.grant(uri, download: false);
  }
  @override
  Widget build(BuildContext context) {
    if (!RegExp(r'/api/v1/media/replays/\d+/stream$').hasMatch(Uri.tryParse(widget.url)?.path ?? '')) {
      return HostedVideoPlayer(url: widget.url, autoplay: widget.autoplay,
        onProgress: widget.onProgress, onStarted: widget.onStarted);
    }
    return FutureBuilder<String>(future: _grant, builder: (context, snapshot) {
      if (snapshot.hasError) { return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('Lecture indisponible. Vérifiez la connexion et réessayez.'),
        TextButton(onPressed: () => setState(_request), child: const Text('Réessayer')),
      ])); }
      if (!snapshot.hasData) { return const AspectRatio(aspectRatio: 16 / 9,
        child: Center(child: CircularProgressIndicator())); }
      return HostedVideoPlayer(key: ValueKey(widget.url),
        url: widget.url, authorizationToken: snapshot.data, autoplay: widget.autoplay,
        onProgress: widget.onProgress, onStarted: widget.onStarted);
    });
  }
}

class MemberSignInCard extends ConsumerStatefulWidget {
  const MemberSignInCard({super.key, this.onAuthenticated, this.initialRegister = false});
  final VoidCallback? onAuthenticated;
  final bool initialRegister;
  @override
  ConsumerState<MemberSignInCard> createState() => _MemberSignInCardState();
}

class _MemberSignInCardState extends ConsumerState<MemberSignInCard> {
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  final confirmation = TextEditingController();
  XFile? profilePhoto;
  bool register = false, showPassword = false;
  String? error;

  @override
  void initState() { super.initState(); register = widget.initialRegister; }
  @override
  void dispose() { email.dispose(); password.dispose(); name.dispose(); confirmation.dispose(); super.dispose(); }

  Future<void> submit() async {
    if (register && (name.text.trim().length < 2 || name.text.trim().length > 120)) {
      setState(() => error = 'Saisissez un nom d’affichage de 2 à 120 caractères.'); return;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.text.trim())) {
      setState(() => error = 'Saisissez une adresse e-mail valide.'); return;
    }
    if (password.text.length < 12) {
      setState(() => error = 'Le mot de passe doit comporter au moins 12 caractères.'); return;
    }
    if (register && password.text != confirmation.text) {
      setState(() => error = 'Les mots de passe ne correspondent pas.'); return;
    }
    try {
      await ref.read(memberAccountProvider).signIn(email.text, password.text,
        register: register, displayName: name.text);
      if(register&&profilePhoto!=null){
        try{await ref.read(memberAccountProvider).updatePhoto(profilePhoto!);}
        catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Compte créé. Vous pourrez ajouter votre photo depuis le profil.')));}
      }
      if (mounted) setState(() => error = null);
      if (mounted) widget.onAuthenticated?.call();
    } on MemberAccountFailure catch (failure) {
      if (mounted) setState(() => error = failure.message);
    } catch (_) {
      if (mounted) setState(() => error = 'Une erreur locale empêche la connexion. Réessayez, puis consultez les journaux si elle persiste.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.read(memberAccountProvider);
    return ListenableBuilder(listenable: account, builder: (context, _) =>
      Card(clipBehavior:Clip.antiAlias,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(24)),child: Padding(padding: const EdgeInsets.all(24), child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(register ? 'Créer un compte fidèle' : 'Connexion fidèle',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight:FontWeight.bold)),
          const SizedBox(height:4),Text(register?'Un espace personnel pour prier et partager avec votre église.':'Retrouvez votre espace My DTM.',style:TextStyle(color:Theme.of(context).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          if (register) TextField(controller: name, textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nom d’affichage')),
          if (register) const SizedBox(height: 8),
          if(register) OutlinedButton.icon(onPressed:account.loading?null:()async{const group=XTypeGroup(label:'Photos',extensions:['jpg','jpeg','png','webp']);final file=await openFile(acceptedTypeGroups:[group]);if(file!=null&&mounted)setState(()=>profilePhoto=file);},icon:const Icon(Icons.photo_camera_outlined),label:Text(profilePhoto?.name??'Photo de profil (facultative)')),
          if (register) const SizedBox(height: 8),
          TextField(controller: email, keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'E-mail')),
          const SizedBox(height: 8),
          TextField(controller: password, obscureText: !showPassword,
            autofillHints: [register ? AutofillHints.newPassword : AutofillHints.password],
            decoration: InputDecoration(labelText: 'Mot de passe (12 caractères minimum)',suffixIcon:IconButton(onPressed:()=>setState(()=>showPassword=!showPassword),icon:Icon(showPassword?Icons.visibility_off:Icons.visibility)))),
          if (register) const SizedBox(height: 8),
          if (register) TextField(controller: confirmation, obscureText: !showPassword,
            decoration: const InputDecoration(labelText: 'Confirmer le mot de passe')),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 12),
          FilledButton(onPressed: account.loading ? null : submit,
            child: account.loading?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)):Text(register ? 'Créer mon compte' : 'Se connecter')),
          TextButton(onPressed: account.loading ? null : () => setState(() { register = !register; error = null; }),
            child: Text(register ? 'J’ai déjà un compte' : 'Créer un compte')),
        ],
      ))));
  }
}
