const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://192.168.1.131:3000',
);

const int apiTimeoutSeconds = 10;

const String localPasswordsStorageKeyV2 = 'local_password_cache_v2';
const String pendingDeleteStorageKeyV1 = 'pending_delete_ids_v1';
const String pendingRestoreStorageKeyV1 = 'pending_restore_ids_v1';
const int trashRetentionDays = 7;

const String categoryAll = 'Tumu';
const String categoryPersonal = 'Kisisel';
const String categoryApps = 'Uygulamalar';
const String categorySites = 'Siteler';
const String categoryPrograms = 'Programlar';
const String categoryForum = 'Forum';
const String categorySocial = 'Sosyal Medya';
const String categoryGames = 'Oyunlar';

const List<String> passwordCategories = <String>[
  categoryPersonal,
  categoryApps,
  categorySites,
  categoryPrograms,
  categoryForum,
  categorySocial,
  categoryGames,
];

String normalizeCategory(String? raw) {
  final value = (raw ?? '').trim().toLowerCase();
  switch (value) {
    case 'kisisel':
    case 'ki�isel':
    case 'personal':
      return categoryPersonal;
    case 'uygulama':
    case 'uygulamalar':
    case 'application':
    case 'app':
    case 'apps':
      return categoryApps;
    case 'site':
    case 'siteler':
    case 'website':
    case 'web':
      return categorySites;
    case 'program':
    case 'programlar':
    case 'software':
      return categoryPrograms;
    case 'forum':
    case 'forums':
      return categoryForum;
    case 'sosyal medya':
    case 'sosyal':
    case 'social':
    case 'social media':
      return categorySocial;
    case 'is':
    case 'i�':
    case 'work':
      return categoryPrograms;
    case 'eglence':
    case 'e�lence':
    case 'entertainment':
      return categoryApps;
    case 'oyun':
    case 'oyunlar':
    case 'game':
    case 'games':
      return categoryGames;
    case 'tumu':
    case 'tum':
    case 't�m�':
    case 'all':
      return categoryAll;
    default:
      return categoryPersonal;
  }
}
