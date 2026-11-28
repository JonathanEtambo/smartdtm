// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appName => 'SmartDTM';

  @override
  String get tagline => 'Гибридное телевидение повсюду';

  @override
  String get home => 'Главная';

  @override
  String get live => 'Прямой эфир';

  @override
  String get programs => 'Программы';

  @override
  String get replays => 'Повторы';

  @override
  String get settings => 'Настройки';

  @override
  String get news => 'Новости';

  @override
  String get favorites => 'Избранное';

  @override
  String get search => 'Поиск';

  @override
  String get profile => 'Профиль';

  @override
  String get watchLive => 'Смотреть в прямом эфире';

  @override
  String get play => 'Воспроизвести';

  @override
  String get pause => 'Пауза';

  @override
  String get resume => 'Продолжить';

  @override
  String get restart => 'Начать сначала';

  @override
  String get retry => 'Повторить';

  @override
  String get seeAll => 'Показать все';

  @override
  String get addFavorite => 'Добавить в избранное';

  @override
  String get removeFavorite => 'Удалить из избранного';

  @override
  String get share => 'Поделиться';

  @override
  String get next => 'Далее';

  @override
  String get back => 'Назад';

  @override
  String get start => 'Начать';

  @override
  String get skip => 'Пропустить';

  @override
  String get cancel => 'Отмена';

  @override
  String get confirm => 'Подтвердить';

  @override
  String get close => 'Закрыть';

  @override
  String get liveNow => 'Сейчас в эфире';

  @override
  String get streamUnavailable => 'Трансляция недоступна';

  @override
  String get videoUnavailable => 'Видео недоступно';

  @override
  String get loading => 'Загрузка';

  @override
  String get buffering => 'Буферизация';

  @override
  String get noInternet => 'Нет подключения к Интернету';

  @override
  String get connectionRestored => 'Соединение восстановлено';

  @override
  String get liveLoadError => 'Не удалось загрузить прямой эфир';

  @override
  String get replayLoadError => 'Не удалось загрузить эту программу';

  @override
  String get continueWatching => 'Продолжить просмотр';

  @override
  String get upNext => 'Далее';

  @override
  String get currentProgram => 'Текущая программа';

  @override
  String get nextProgram => 'Следующая программа';

  @override
  String get today => 'Сегодня';

  @override
  String get tomorrow => 'Завтра';

  @override
  String get thisWeek => 'На этой неделе';

  @override
  String get completed => 'Завершено';

  @override
  String get upcoming => 'Скоро';

  @override
  String get replayAvailable => 'Повтор доступен';

  @override
  String get viewReplay => 'Смотреть повтор';

  @override
  String get recentReplays => 'Недавние повторы';

  @override
  String get popularShows => 'Популярные программы';

  @override
  String get recommendedShows => 'Рекомендуемые программы';

  @override
  String get allCategories => 'Все категории';

  @override
  String get noReplay => 'Нет доступных повторов';

  @override
  String get noResults => 'Нет результатов';

  @override
  String get newEpisode => 'Новый выпуск';

  @override
  String get duration => 'Продолжительность';

  @override
  String get broadcastDate => 'Дата эфира';

  @override
  String get presenter => 'Ведущий';

  @override
  String get season => 'Сезон';

  @override
  String get episode => 'Эпизод';

  @override
  String get category => 'Категория';

  @override
  String get description => 'Описание';

  @override
  String get similarContent => 'Похожие материалы';

  @override
  String get language => 'Язык';

  @override
  String get theme => 'Тема';

  @override
  String get light => 'Светлая';

  @override
  String get dark => 'Тёмная';

  @override
  String get system => 'Системная';

  @override
  String get autoplay => 'Автовоспроизведение';

  @override
  String get autoNext => 'Автовоспроизведение следующего повтора';

  @override
  String get autoQuality => 'Автоматическое качество';

  @override
  String get clearHistory => 'Очистить историю';

  @override
  String get clearFavorites => 'Очистить избранное';

  @override
  String get about => 'О приложении';

  @override
  String get version => 'Версия';

  @override
  String get poweredBy => 'Работает на SmartDTM';

  @override
  String get all => 'Все';

  @override
  String get recent => 'Недавние';

  @override
  String get popular => 'Популярные';

  @override
  String get unfinished => 'Незавершённые';

  @override
  String get oldest => 'Сначала старые';

  @override
  String get newest => 'Сначала новые';

  @override
  String get titleAZ => 'Название А-Я';

  @override
  String get popularity => 'Популярность';

  @override
  String get onboardingLiveTitle => 'Телевидение в прямом эфире';

  @override
  String get onboardingLiveBody =>
      'Смотрите свой канал, где бы вы ни находились.';

  @override
  String get onboardingReplayTitle => 'Ваши программы в любое время';

  @override
  String get onboardingReplayBody => 'Смотрите уже вышедшие программы.';

  @override
  String get onboardingMobileTitle => 'Мобильный просмотр';

  @override
  String get onboardingMobileBody =>
      'Получайте доступ к контенту везде с телефона.';

  @override
  String get featured => 'Рекомендуем';

  @override
  String get emptyFavorites => 'В избранном пока пусто';

  @override
  String get searchHint => 'Найти программу…';

  @override
  String resumeAt(Object position) {
    return 'Продолжить с $position';
  }

  @override
  String get showDetails => 'О программе';

  @override
  String get notImplementedTrack =>
      'Многоязычные дорожки появятся на следующем этапе.';

  @override
  String get liveStreamError => 'Не удалось загрузить прямую трансляцию.';

  @override
  String get liveWifiHint =>
      'Убедитесь, что телефон подключен к той же сети Wi-Fi, что и сервер.';

  @override
  String get retrying => 'Повторная попытка…';

  @override
  String get fullscreen => 'На весь экран';

  @override
  String get exitFullscreen => 'Выйти из полноэкранного режима';

  @override
  String get mute => 'Выключить звук';

  @override
  String get unmute => 'Включить звук';

  @override
  String get liveChannels => 'Телеканалы';

  @override
  String get refresh => 'Обновить';

  @override
  String get noChannels => 'Нет доступных каналов';

  @override
  String get channelOffline => 'Этот канал сейчас не в эфире.';

  @override
  String get channelMaintenance => 'Канал находится на обслуживании.';

  @override
  String get latestAvailableData => 'Последние доступные данные';

  @override
  String get watch => 'Смотреть';

  @override
  String get viewReplays => 'Смотреть повторы';

  @override
  String get viewSchedule => 'Программа передач';

  @override
  String get serverUnavailable => 'Не удалось связаться с сервером.';

  @override
  String get offlineStatus => 'Не в эфире';

  @override
  String get maintenanceStatus => 'Обслуживание';

  @override
  String get featuredChannels => 'Избранные каналы';

  @override
  String get congoChannels => '🇨🇩 ДР Конго';

  @override
  String get internationalChannels => '🌍 Международные';

  @override
  String get searchChannels => 'Поиск каналов';

  @override
  String get viewAll => 'Смотреть все';

  @override
  String get viewersOnChbp => 'зрителей в SmartDTM';

  @override
  String get yourOpinionLive => 'Ваше мнение об эфире';

  @override
  String get like => 'Нравится';

  @override
  String get dislike => 'Не нравится';

  @override
  String get subtitles => 'Субтитры';

  @override
  String get subtitlesOff => 'Выключены';

  @override
  String get subtitlesUnavailable => 'Субтитры недоступны';

  @override
  String get chbpSubtitles => 'Субтитры SmartDTM';
}
