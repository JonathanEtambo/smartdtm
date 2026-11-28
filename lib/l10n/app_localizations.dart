import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_ru.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
    Locale('ru'),
  ];

  /// No description provided for @appName.
  ///
  /// In fr, this message translates to:
  /// **'SmartDTM'**
  String get appName;

  /// No description provided for @tagline.
  ///
  /// In fr, this message translates to:
  /// **'La télévision hybride, partout'**
  String get tagline;

  /// No description provided for @home.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get home;

  /// No description provided for @live.
  ///
  /// In fr, this message translates to:
  /// **'Direct'**
  String get live;

  /// No description provided for @programs.
  ///
  /// In fr, this message translates to:
  /// **'Programmes'**
  String get programs;

  /// No description provided for @replays.
  ///
  /// In fr, this message translates to:
  /// **'Rediffusions'**
  String get replays;

  /// No description provided for @settings.
  ///
  /// In fr, this message translates to:
  /// **'Paramètres'**
  String get settings;

  /// No description provided for @news.
  ///
  /// In fr, this message translates to:
  /// **'Actualités'**
  String get news;

  /// No description provided for @favorites.
  ///
  /// In fr, this message translates to:
  /// **'Favoris'**
  String get favorites;

  /// No description provided for @search.
  ///
  /// In fr, this message translates to:
  /// **'Recherche'**
  String get search;

  /// No description provided for @profile.
  ///
  /// In fr, this message translates to:
  /// **'Profil'**
  String get profile;

  /// No description provided for @watchLive.
  ///
  /// In fr, this message translates to:
  /// **'Regarder en direct'**
  String get watchLive;

  /// No description provided for @play.
  ///
  /// In fr, this message translates to:
  /// **'Lire'**
  String get play;

  /// No description provided for @pause.
  ///
  /// In fr, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @resume.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre'**
  String get resume;

  /// No description provided for @restart.
  ///
  /// In fr, this message translates to:
  /// **'Recommencer'**
  String get restart;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @seeAll.
  ///
  /// In fr, this message translates to:
  /// **'Voir tout'**
  String get seeAll;

  /// No description provided for @addFavorite.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter aux favoris'**
  String get addFavorite;

  /// No description provided for @removeFavorite.
  ///
  /// In fr, this message translates to:
  /// **'Retirer des favoris'**
  String get removeFavorite;

  /// No description provided for @share.
  ///
  /// In fr, this message translates to:
  /// **'Partager'**
  String get share;

  /// No description provided for @next.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get next;

  /// No description provided for @back.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get back;

  /// No description provided for @start.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get start;

  /// No description provided for @skip.
  ///
  /// In fr, this message translates to:
  /// **'Ignorer'**
  String get skip;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get confirm;

  /// No description provided for @close.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get close;

  /// No description provided for @liveNow.
  ///
  /// In fr, this message translates to:
  /// **'En direct maintenant'**
  String get liveNow;

  /// No description provided for @streamUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Diffusion indisponible'**
  String get streamUnavailable;

  /// No description provided for @videoUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo indisponible'**
  String get videoUnavailable;

  /// No description provided for @loading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement'**
  String get loading;

  /// No description provided for @buffering.
  ///
  /// In fr, this message translates to:
  /// **'Mise en mémoire tampon'**
  String get buffering;

  /// No description provided for @noInternet.
  ///
  /// In fr, this message translates to:
  /// **'Aucune connexion Internet'**
  String get noInternet;

  /// No description provided for @connectionRestored.
  ///
  /// In fr, this message translates to:
  /// **'Connexion rétablie'**
  String get connectionRestored;

  /// No description provided for @liveLoadError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger le direct'**
  String get liveLoadError;

  /// No description provided for @replayLoadError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger cette émission'**
  String get replayLoadError;

  /// No description provided for @continueWatching.
  ///
  /// In fr, this message translates to:
  /// **'Continuer à regarder'**
  String get continueWatching;

  /// No description provided for @upNext.
  ///
  /// In fr, this message translates to:
  /// **'À voir ensuite'**
  String get upNext;

  /// No description provided for @currentProgram.
  ///
  /// In fr, this message translates to:
  /// **'Programme actuel'**
  String get currentProgram;

  /// No description provided for @nextProgram.
  ///
  /// In fr, this message translates to:
  /// **'Programme suivant'**
  String get nextProgram;

  /// No description provided for @today.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd’hui'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In fr, this message translates to:
  /// **'Demain'**
  String get tomorrow;

  /// No description provided for @thisWeek.
  ///
  /// In fr, this message translates to:
  /// **'Cette semaine'**
  String get thisWeek;

  /// No description provided for @completed.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get completed;

  /// No description provided for @upcoming.
  ///
  /// In fr, this message translates to:
  /// **'À venir'**
  String get upcoming;

  /// No description provided for @replayAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Rediffusion disponible'**
  String get replayAvailable;

  /// No description provided for @viewReplay.
  ///
  /// In fr, this message translates to:
  /// **'Voir la rediffusion'**
  String get viewReplay;

  /// No description provided for @recentReplays.
  ///
  /// In fr, this message translates to:
  /// **'Rediffusions récentes'**
  String get recentReplays;

  /// No description provided for @popularShows.
  ///
  /// In fr, this message translates to:
  /// **'Émissions populaires'**
  String get popularShows;

  /// No description provided for @recommendedShows.
  ///
  /// In fr, this message translates to:
  /// **'Émissions recommandées'**
  String get recommendedShows;

  /// No description provided for @allCategories.
  ///
  /// In fr, this message translates to:
  /// **'Toutes les catégories'**
  String get allCategories;

  /// No description provided for @noReplay.
  ///
  /// In fr, this message translates to:
  /// **'Aucun replay disponible'**
  String get noReplay;

  /// No description provided for @noResults.
  ///
  /// In fr, this message translates to:
  /// **'Aucun résultat'**
  String get noResults;

  /// No description provided for @newEpisode.
  ///
  /// In fr, this message translates to:
  /// **'Nouvel épisode'**
  String get newEpisode;

  /// No description provided for @duration.
  ///
  /// In fr, this message translates to:
  /// **'Durée'**
  String get duration;

  /// No description provided for @broadcastDate.
  ///
  /// In fr, this message translates to:
  /// **'Date de diffusion'**
  String get broadcastDate;

  /// No description provided for @presenter.
  ///
  /// In fr, this message translates to:
  /// **'Présentateur'**
  String get presenter;

  /// No description provided for @season.
  ///
  /// In fr, this message translates to:
  /// **'Saison'**
  String get season;

  /// No description provided for @episode.
  ///
  /// In fr, this message translates to:
  /// **'Épisode'**
  String get episode;

  /// No description provided for @category.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie'**
  String get category;

  /// No description provided for @description.
  ///
  /// In fr, this message translates to:
  /// **'Description'**
  String get description;

  /// No description provided for @similarContent.
  ///
  /// In fr, this message translates to:
  /// **'Contenus similaires'**
  String get similarContent;

  /// No description provided for @language.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get language;

  /// No description provided for @theme.
  ///
  /// In fr, this message translates to:
  /// **'Thème'**
  String get theme;

  /// No description provided for @light.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get light;

  /// No description provided for @dark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get dark;

  /// No description provided for @system.
  ///
  /// In fr, this message translates to:
  /// **'Système'**
  String get system;

  /// No description provided for @autoplay.
  ///
  /// In fr, this message translates to:
  /// **'Lecture automatique'**
  String get autoplay;

  /// No description provided for @autoNext.
  ///
  /// In fr, this message translates to:
  /// **'Prochaine rediffusion automatique'**
  String get autoNext;

  /// No description provided for @autoQuality.
  ///
  /// In fr, this message translates to:
  /// **'Qualité automatique'**
  String get autoQuality;

  /// No description provided for @clearHistory.
  ///
  /// In fr, this message translates to:
  /// **'Effacer l’historique'**
  String get clearHistory;

  /// No description provided for @clearFavorites.
  ///
  /// In fr, this message translates to:
  /// **'Effacer les favoris'**
  String get clearFavorites;

  /// No description provided for @about.
  ///
  /// In fr, this message translates to:
  /// **'À propos'**
  String get about;

  /// No description provided for @version.
  ///
  /// In fr, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @poweredBy.
  ///
  /// In fr, this message translates to:
  /// **'Propulsé par SmartDTM'**
  String get poweredBy;

  /// No description provided for @all.
  ///
  /// In fr, this message translates to:
  /// **'Toutes'**
  String get all;

  /// No description provided for @recent.
  ///
  /// In fr, this message translates to:
  /// **'Récentes'**
  String get recent;

  /// No description provided for @popular.
  ///
  /// In fr, this message translates to:
  /// **'Populaires'**
  String get popular;

  /// No description provided for @unfinished.
  ///
  /// In fr, this message translates to:
  /// **'Non terminées'**
  String get unfinished;

  /// No description provided for @oldest.
  ///
  /// In fr, this message translates to:
  /// **'Plus anciennes'**
  String get oldest;

  /// No description provided for @newest.
  ///
  /// In fr, this message translates to:
  /// **'Plus récentes'**
  String get newest;

  /// No description provided for @titleAZ.
  ///
  /// In fr, this message translates to:
  /// **'Titre A-Z'**
  String get titleAZ;

  /// No description provided for @popularity.
  ///
  /// In fr, this message translates to:
  /// **'Popularité'**
  String get popularity;

  /// No description provided for @onboardingLiveTitle.
  ///
  /// In fr, this message translates to:
  /// **'La télévision en direct'**
  String get onboardingLiveTitle;

  /// No description provided for @onboardingLiveBody.
  ///
  /// In fr, this message translates to:
  /// **'Regardez votre chaîne où que vous soyez.'**
  String get onboardingLiveBody;

  /// No description provided for @onboardingReplayTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vos émissions, à tout moment'**
  String get onboardingReplayTitle;

  /// No description provided for @onboardingReplayBody.
  ///
  /// In fr, this message translates to:
  /// **'Retrouvez les programmes déjà diffusés.'**
  String get onboardingReplayBody;

  /// No description provided for @onboardingMobileTitle.
  ///
  /// In fr, this message translates to:
  /// **'Une expérience mobile'**
  String get onboardingMobileTitle;

  /// No description provided for @onboardingMobileBody.
  ///
  /// In fr, this message translates to:
  /// **'Accédez aux contenus partout sur mobile.'**
  String get onboardingMobileBody;

  /// No description provided for @featured.
  ///
  /// In fr, this message translates to:
  /// **'À la une'**
  String get featured;

  /// No description provided for @emptyFavorites.
  ///
  /// In fr, this message translates to:
  /// **'Aucun favori pour le moment'**
  String get emptyFavorites;

  /// No description provided for @searchHint.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher une émission…'**
  String get searchHint;

  /// No description provided for @resumeAt.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre à {position}'**
  String resumeAt(Object position);

  /// No description provided for @showDetails.
  ///
  /// In fr, this message translates to:
  /// **'Détail de l’émission'**
  String get showDetails;

  /// No description provided for @notImplementedTrack.
  ///
  /// In fr, this message translates to:
  /// **'Les pistes multilingues seront disponibles dans une phase future.'**
  String get notImplementedTrack;

  /// No description provided for @liveStreamError.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger la diffusion en direct.'**
  String get liveStreamError;

  /// No description provided for @liveWifiHint.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez que le téléphone est connecté au même réseau Wi-Fi que le serveur.'**
  String get liveWifiHint;

  /// No description provided for @retrying.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle tentative…'**
  String get retrying;

  /// No description provided for @fullscreen.
  ///
  /// In fr, this message translates to:
  /// **'Plein écran'**
  String get fullscreen;

  /// No description provided for @exitFullscreen.
  ///
  /// In fr, this message translates to:
  /// **'Quitter le plein écran'**
  String get exitFullscreen;

  /// No description provided for @mute.
  ///
  /// In fr, this message translates to:
  /// **'Couper le son'**
  String get mute;

  /// No description provided for @unmute.
  ///
  /// In fr, this message translates to:
  /// **'Activer le son'**
  String get unmute;

  /// No description provided for @liveChannels.
  ///
  /// In fr, this message translates to:
  /// **'Chaînes en direct'**
  String get liveChannels;

  /// No description provided for @refresh.
  ///
  /// In fr, this message translates to:
  /// **'Actualiser'**
  String get refresh;

  /// No description provided for @noChannels.
  ///
  /// In fr, this message translates to:
  /// **'Aucune chaîne disponible'**
  String get noChannels;

  /// No description provided for @channelOffline.
  ///
  /// In fr, this message translates to:
  /// **'Cette chaîne n’est pas actuellement en direct.'**
  String get channelOffline;

  /// No description provided for @channelMaintenance.
  ///
  /// In fr, this message translates to:
  /// **'Cette chaîne est en maintenance.'**
  String get channelMaintenance;

  /// No description provided for @latestAvailableData.
  ///
  /// In fr, this message translates to:
  /// **'Dernières données disponibles'**
  String get latestAvailableData;

  /// No description provided for @watch.
  ///
  /// In fr, this message translates to:
  /// **'Regarder'**
  String get watch;

  /// No description provided for @viewReplays.
  ///
  /// In fr, this message translates to:
  /// **'Voir les rediffusions'**
  String get viewReplays;

  /// No description provided for @viewSchedule.
  ///
  /// In fr, this message translates to:
  /// **'Consulter le programme'**
  String get viewSchedule;

  /// No description provided for @serverUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de contacter le serveur.'**
  String get serverUnavailable;

  /// No description provided for @offlineStatus.
  ///
  /// In fr, this message translates to:
  /// **'Hors ligne'**
  String get offlineStatus;

  /// No description provided for @maintenanceStatus.
  ///
  /// In fr, this message translates to:
  /// **'Maintenance'**
  String get maintenanceStatus;

  /// No description provided for @featuredChannels.
  ///
  /// In fr, this message translates to:
  /// **'Chaînes à la une'**
  String get featuredChannels;

  /// No description provided for @congoChannels.
  ///
  /// In fr, this message translates to:
  /// **'🇨🇩 RDC'**
  String get congoChannels;

  /// No description provided for @internationalChannels.
  ///
  /// In fr, this message translates to:
  /// **'🌍 International'**
  String get internationalChannels;

  /// No description provided for @searchChannels.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher une chaîne'**
  String get searchChannels;

  /// No description provided for @viewAll.
  ///
  /// In fr, this message translates to:
  /// **'Voir tout'**
  String get viewAll;

  /// No description provided for @viewersOnChbp.
  ///
  /// In fr, this message translates to:
  /// **'spectateurs sur SmartDTM'**
  String get viewersOnChbp;

  /// No description provided for @yourOpinionLive.
  ///
  /// In fr, this message translates to:
  /// **'Votre avis sur ce direct'**
  String get yourOpinionLive;

  /// No description provided for @like.
  ///
  /// In fr, this message translates to:
  /// **'J’aime'**
  String get like;

  /// No description provided for @dislike.
  ///
  /// In fr, this message translates to:
  /// **'Je n’aime pas'**
  String get dislike;

  /// No description provided for @subtitles.
  ///
  /// In fr, this message translates to:
  /// **'Sous-titres'**
  String get subtitles;

  /// No description provided for @subtitlesOff.
  ///
  /// In fr, this message translates to:
  /// **'Désactivés'**
  String get subtitlesOff;

  /// No description provided for @subtitlesUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Sous-titres indisponibles'**
  String get subtitlesUnavailable;

  /// No description provided for @chbpSubtitles.
  ///
  /// In fr, this message translates to:
  /// **'Sous-titres SmartDTM'**
  String get chbpSubtitles;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr', 'ru'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
    case 'ru':
      return AppLocalizationsRu();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
