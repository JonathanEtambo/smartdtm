import 'package:flutter/material.dart';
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
  bool register = false;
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
      Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(register ? 'Créer un compte fidèle' : 'Connexion fidèle',
            style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          if (register) TextField(controller: name, textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nom d’affichage')),
          if (register) const SizedBox(height: 8),
          TextField(controller: email, keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'E-mail')),
          const SizedBox(height: 8),
          TextField(controller: password, obscureText: true,
            autofillHints: [register ? AutofillHints.newPassword : AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Mot de passe (12 caractères minimum)')),
          if (register) const SizedBox(height: 8),
          if (register) TextField(controller: confirmation, obscureText: true,
            decoration: const InputDecoration(labelText: 'Confirmer le mot de passe')),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 12),
          FilledButton(onPressed: account.loading ? null : submit,
            child: Text(register ? 'Créer mon compte' : 'Se connecter')),
          TextButton(onPressed: account.loading ? null : () => setState(() { register = !register; error = null; }),
            child: Text(register ? 'J’ai déjà un compte' : 'Créer un compte')),
        ],
      ))));
  }
}
