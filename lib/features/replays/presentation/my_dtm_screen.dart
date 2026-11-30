import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_assets.dart';
import '../../client_features/presentation/client_features_screens.dart';
import '../data/member_account.dart';
import 'member_video_player.dart';

class MyDtmScreen extends ConsumerStatefulWidget {
  const MyDtmScreen({super.key});
  @override
  ConsumerState<MyDtmScreen> createState() => _MyDtmScreenState();
}

class _MyDtmScreenState extends ConsumerState<MyDtmScreen> {
  bool form = false, register = false;
  String? error;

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
              Card(child: Column(children: [
                ListTile(leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                  title: Text(account.displayName ?? 'Membre My DTM'), subtitle: Text(account.email ?? '')),
                ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Modifier mon profil'), onTap: _editProfile),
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
