// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appName => 'SmartDTM';

  @override
  String get tagline => 'La télévision hybride, partout';

  @override
  String get home => 'Accueil';

  @override
  String get live => 'Direct';

  @override
  String get programs => 'Programmes';

  @override
  String get replays => 'Rediffusions';

  @override
  String get settings => 'Paramètres';

  @override
  String get news => 'Actualités';

  @override
  String get favorites => 'Favoris';

  @override
  String get search => 'Recherche';

  @override
  String get profile => 'Profil';

  @override
  String get watchLive => 'Regarder en direct';

  @override
  String get play => 'Lire';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Reprendre';

  @override
  String get restart => 'Recommencer';

  @override
  String get retry => 'Réessayer';

  @override
  String get seeAll => 'Voir tout';

  @override
  String get addFavorite => 'Ajouter aux favoris';

  @override
  String get removeFavorite => 'Retirer des favoris';

  @override
  String get share => 'Partager';

  @override
  String get next => 'Suivant';

  @override
  String get back => 'Retour';

  @override
  String get start => 'Commencer';

  @override
  String get skip => 'Ignorer';

  @override
  String get cancel => 'Annuler';

  @override
  String get confirm => 'Confirmer';

  @override
  String get close => 'Fermer';

  @override
  String get liveNow => 'En direct maintenant';

  @override
  String get streamUnavailable => 'Diffusion indisponible';

  @override
  String get videoUnavailable => 'Vidéo indisponible';

  @override
  String get loading => 'Chargement';

  @override
  String get buffering => 'Mise en mémoire tampon';

  @override
  String get noInternet => 'Aucune connexion Internet';

  @override
  String get connectionRestored => 'Connexion rétablie';

  @override
  String get liveLoadError => 'Impossible de charger le direct';

  @override
  String get replayLoadError => 'Impossible de charger cette émission';

  @override
  String get continueWatching => 'Continuer à regarder';

  @override
  String get upNext => 'À voir ensuite';

  @override
  String get currentProgram => 'Programme actuel';

  @override
  String get nextProgram => 'Programme suivant';

  @override
  String get today => 'Aujourd’hui';

  @override
  String get tomorrow => 'Demain';

  @override
  String get thisWeek => 'Cette semaine';

  @override
  String get completed => 'Terminé';

  @override
  String get upcoming => 'À venir';

  @override
  String get replayAvailable => 'Rediffusion disponible';

  @override
  String get viewReplay => 'Voir la rediffusion';

  @override
  String get recentReplays => 'Rediffusions récentes';

  @override
  String get popularShows => 'Émissions populaires';

  @override
  String get recommendedShows => 'Émissions recommandées';

  @override
  String get allCategories => 'Toutes les catégories';

  @override
  String get noReplay => 'Aucun replay disponible';

  @override
  String get noResults => 'Aucun résultat';

  @override
  String get newEpisode => 'Nouvel épisode';

  @override
  String get duration => 'Durée';

  @override
  String get broadcastDate => 'Date de diffusion';

  @override
  String get presenter => 'Présentateur';

  @override
  String get season => 'Saison';

  @override
  String get episode => 'Épisode';

  @override
  String get category => 'Catégorie';

  @override
  String get description => 'Description';

  @override
  String get similarContent => 'Contenus similaires';

  @override
  String get language => 'Langue';

  @override
  String get theme => 'Thème';

  @override
  String get light => 'Clair';

  @override
  String get dark => 'Sombre';

  @override
  String get system => 'Système';

  @override
  String get autoplay => 'Lecture automatique';

  @override
  String get autoNext => 'Prochaine rediffusion automatique';

  @override
  String get autoQuality => 'Qualité automatique';

  @override
  String get clearHistory => 'Effacer l’historique';

  @override
  String get clearFavorites => 'Effacer les favoris';

  @override
  String get about => 'À propos';

  @override
  String get version => 'Version';

  @override
  String get poweredBy => 'Propulsé par SmartDTM';

  @override
  String get all => 'Toutes';

  @override
  String get recent => 'Récentes';

  @override
  String get popular => 'Populaires';

  @override
  String get unfinished => 'Non terminées';

  @override
  String get oldest => 'Plus anciennes';

  @override
  String get newest => 'Plus récentes';

  @override
  String get titleAZ => 'Titre A-Z';

  @override
  String get popularity => 'Popularité';

  @override
  String get onboardingLiveTitle => 'La télévision en direct';

  @override
  String get onboardingLiveBody => 'Regardez votre chaîne où que vous soyez.';

  @override
  String get onboardingReplayTitle => 'Vos émissions, à tout moment';

  @override
  String get onboardingReplayBody => 'Retrouvez les programmes déjà diffusés.';

  @override
  String get onboardingMobileTitle => 'Une expérience mobile';

  @override
  String get onboardingMobileBody => 'Accédez aux contenus partout sur mobile.';

  @override
  String get featured => 'À la une';

  @override
  String get emptyFavorites => 'Aucun favori pour le moment';

  @override
  String get searchHint => 'Rechercher une émission…';

  @override
  String resumeAt(Object position) {
    return 'Reprendre à $position';
  }

  @override
  String get showDetails => 'Détail de l’émission';

  @override
  String get notImplementedTrack =>
      'Les pistes multilingues seront disponibles dans une phase future.';

  @override
  String get liveStreamError => 'Impossible de charger la diffusion en direct.';

  @override
  String get liveWifiHint =>
      'Vérifiez que le téléphone est connecté au même réseau Wi-Fi que le serveur.';

  @override
  String get retrying => 'Nouvelle tentative…';

  @override
  String get fullscreen => 'Plein écran';

  @override
  String get exitFullscreen => 'Quitter le plein écran';

  @override
  String get mute => 'Couper le son';

  @override
  String get unmute => 'Activer le son';

  @override
  String get liveChannels => 'Chaînes en direct';

  @override
  String get refresh => 'Actualiser';

  @override
  String get noChannels => 'Aucune chaîne disponible';

  @override
  String get channelOffline => 'Cette chaîne n’est pas actuellement en direct.';

  @override
  String get channelMaintenance => 'Cette chaîne est en maintenance.';

  @override
  String get latestAvailableData => 'Dernières données disponibles';

  @override
  String get watch => 'Regarder';

  @override
  String get viewReplays => 'Voir les rediffusions';

  @override
  String get viewSchedule => 'Consulter le programme';

  @override
  String get serverUnavailable => 'Impossible de contacter le serveur.';

  @override
  String get offlineStatus => 'Hors ligne';

  @override
  String get maintenanceStatus => 'Maintenance';

  @override
  String get featuredChannels => 'Chaînes à la une';

  @override
  String get congoChannels => '🇨🇩 RDC';

  @override
  String get internationalChannels => '🌍 International';

  @override
  String get searchChannels => 'Rechercher une chaîne';

  @override
  String get viewAll => 'Voir tout';

  @override
  String get viewersOnChbp => 'spectateurs sur SmartDTM';

  @override
  String get yourOpinionLive => 'Votre avis sur ce direct';

  @override
  String get like => 'J’aime';

  @override
  String get dislike => 'Je n’aime pas';

  @override
  String get subtitles => 'Sous-titres';

  @override
  String get subtitlesOff => 'Désactivés';

  @override
  String get subtitlesUnavailable => 'Sous-titres indisponibles';

  @override
  String get chbpSubtitles => 'Sous-titres SmartDTM';
}
