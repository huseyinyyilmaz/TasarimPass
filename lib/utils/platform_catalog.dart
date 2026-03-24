import 'constants.dart';

class PlatformSuggestion {
  const PlatformSuggestion({
    required this.title,
    required this.category,
    required this.type,
    required this.domain,
    required this.aliases,
  });

  final String title;
  final String category;
  final String type;
  final String domain;
  final List<String> aliases;
}

const List<PlatformSuggestion> _platformCatalog = <PlatformSuggestion>[
  PlatformSuggestion(
    title: 'YouTube',
    category: categorySites,
    type: 'Site',
    domain: 'youtube.com',
    aliases: <String>['yt', 'youtube', 'google video'],
  ),
  PlatformSuggestion(
    title: 'Netflix',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'netflix.com',
    aliases: <String>['netflix'],
  ),
  PlatformSuggestion(
    title: 'Instagram',
    category: categorySocial,
    type: 'Uygulama',
    domain: 'instagram.com',
    aliases: <String>['instagram', 'insta'],
  ),
  PlatformSuggestion(
    title: 'Facebook',
    category: categorySocial,
    type: 'Uygulama',
    domain: 'facebook.com',
    aliases: <String>['facebook', 'fb'],
  ),
  PlatformSuggestion(
    title: 'X',
    category: categorySocial,
    type: 'Uygulama',
    domain: 'x.com',
    aliases: <String>['x', 'twitter'],
  ),
  PlatformSuggestion(
    title: 'TikTok',
    category: categorySocial,
    type: 'Uygulama',
    domain: 'tiktok.com',
    aliases: <String>['tiktok', 'tik tok'],
  ),
  PlatformSuggestion(
    title: 'WhatsApp',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'whatsapp.com',
    aliases: <String>['whatsapp', 'wa'],
  ),
  PlatformSuggestion(
    title: 'Telegram',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'telegram.org',
    aliases: <String>['telegram'],
  ),
  PlatformSuggestion(
    title: 'Discord',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'discord.com',
    aliases: <String>['discord'],
  ),
  PlatformSuggestion(
    title: 'Spotify',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'spotify.com',
    aliases: <String>['spotify'],
  ),
  PlatformSuggestion(
    title: 'Steam',
    category: categoryGames,
    type: 'Program',
    domain: 'steampowered.com',
    aliases: <String>['steam', 'steampowered'],
  ),
  PlatformSuggestion(
    title: 'Epic Games',
    category: categoryGames,
    type: 'Program',
    domain: 'epicgames.com',
    aliases: <String>['epic', 'epic games', 'epicgames', 'fortnite'],
  ),
  PlatformSuggestion(
    title: 'Origin',
    category: categoryGames,
    type: 'Program',
    domain: 'origin.com',
    aliases: <String>['origin', 'ea games'],
  ),
  PlatformSuggestion(
    title: 'Xbox',
    category: categoryGames,
    type: 'Program',
    domain: 'xbox.com',
    aliases: <String>['xbox', 'microsoft games'],
  ),
  PlatformSuggestion(
    title: 'PlayStation',
    category: categoryGames,
    type: 'Program',
    domain: 'playstation.com',
    aliases: <String>['playstation', 'psn', 'ps5', 'ps4'],
  ),
  PlatformSuggestion(
    title: 'GitHub',
    category: categorySites,
    type: 'Site',
    domain: 'github.com',
    aliases: <String>['github', 'gh'],
  ),
  PlatformSuggestion(
    title: 'GitLab',
    category: categorySites,
    type: 'Site',
    domain: 'gitlab.com',
    aliases: <String>['gitlab'],
  ),
  PlatformSuggestion(
    title: 'Reddit',
    category: categoryForum,
    type: 'Forum',
    domain: 'reddit.com',
    aliases: <String>['reddit', 'subreddit'],
  ),
  PlatformSuggestion(
    title: 'DonanimHaber',
    category: categoryForum,
    type: 'Forum',
    domain: 'forum.donanimhaber.com',
    aliases: <String>['donanimhaber', 'dh forum'],
  ),
  PlatformSuggestion(
    title: 'N8N',
    category: categoryPrograms,
    type: 'Program',
    domain: 'n8n.io',
    aliases: <String>['n8n'],
  ),
  PlatformSuggestion(
    title: 'ZimaOS',
    category: categoryPrograms,
    type: 'Program',
    domain: 'zimaos.com',
    aliases: <String>['zimaos', 'zima os'],
  ),
  PlatformSuggestion(
    title: 'CasaOS',
    category: categoryPrograms,
    type: 'Program',
    domain: 'casaos.io',
    aliases: <String>['casaos', 'casa os'],
  ),
  PlatformSuggestion(
    title: 'Windows',
    category: categoryPrograms,
    type: 'Program',
    domain: 'microsoft.com',
    aliases: <String>['windows', 'win10', 'win11', 'microsoft'],
  ),
  PlatformSuggestion(
    title: 'Linux',
    category: categoryPrograms,
    type: 'Program',
    domain: 'linux.org',
    aliases: <String>['linux', 'ubuntu', 'debian', 'fedora', 'arch'],
  ),
  PlatformSuggestion(
    title: 'macOS',
    category: categoryPrograms,
    type: 'Program',
    domain: 'apple.com',
    aliases: <String>['macos', 'mac', 'apple', 'osx'],
  ),
  PlatformSuggestion(
    title: 'Android',
    category: categoryPrograms,
    type: 'Program',
    domain: 'android.com',
    aliases: <String>['android', 'google android'],
  ),
  PlatformSuggestion(
    title: 'iOS',
    category: categoryPrograms,
    type: 'Program',
    domain: 'apple.com',
    aliases: <String>['ios', 'iphone', 'ipad'],
  ),
  PlatformSuggestion(
    title: 'Docker',
    category: categoryPrograms,
    type: 'Program',
    domain: 'docker.com',
    aliases: <String>['docker', 'container'],
  ),
  PlatformSuggestion(
    title: 'Portainer',
    category: categoryPrograms,
    type: 'Program',
    domain: 'portainer.io',
    aliases: <String>['portainer', 'docker gui'],
  ),
  PlatformSuggestion(
    title: 'Google',
    category: categorySites,
    type: 'Site',
    domain: 'google.com',
    aliases: <String>['google', 'gmail'],
  ),
  PlatformSuggestion(
    title: 'Outlook',
    category: categorySites,
    type: 'Site',
    domain: 'outlook.com',
    aliases: <String>['outlook', 'hotmail'],
  ),
  PlatformSuggestion(
    title: 'LinkedIn',
    category: categorySocial,
    type: 'Site',
    domain: 'linkedin.com',
    aliases: <String>['linkedin', 'linked in'],
  ),
  PlatformSuggestion(
    title: 'Pinterest',
    category: categorySocial,
    type: 'Site',
    domain: 'pinterest.com',
    aliases: <String>['pinterest', 'pin'],
  ),
  PlatformSuggestion(
    title: 'Snapchat',
    category: categorySocial,
    type: 'Uygulama',
    domain: 'snapchat.com',
    aliases: <String>['snapchat', 'snap'],
  ),
  PlatformSuggestion(
    title: 'Twitch',
    category: categorySites,
    type: 'Site',
    domain: 'twitch.tv',
    aliases: <String>['twitch', 'streaming'],
  ),
  PlatformSuggestion(
    title: 'Amazon',
    category: categorySites,
    type: 'Site',
    domain: 'amazon.com',
    aliases: <String>['amazon', 'aws'],
  ),
  PlatformSuggestion(
    title: 'Trendyol',
    category: categorySites,
    type: 'Site',
    domain: 'trendyol.com',
    aliases: <String>['trendyol', 'trendyol.com'],
  ),
  PlatformSuggestion(
    title: 'Hepsiburada',
    category: categorySites,
    type: 'Site',
    domain: 'hepsiburada.com',
    aliases: <String>['hepsiburada', 'hb'],
  ),
  PlatformSuggestion(
    title: 'PayPal',
    category: categorySites,
    type: 'Site',
    domain: 'paypal.com',
    aliases: <String>['paypal', 'pay pal'],
  ),
  PlatformSuggestion(
    title: 'Binance',
    category: categorySites,
    type: 'Site',
    domain: 'binance.com',
    aliases: <String>['binance', 'crypto'],
  ),
  PlatformSuggestion(
    title: 'Garanti BBVA',
    category: categorySites,
    type: 'Site',
    domain: 'garantibbva.com.tr',
    aliases: <String>['garanti', 'garanti bbva', 'banka'],
  ),
  PlatformSuggestion(
    title: 'İş Bankası',
    category: categorySites,
    type: 'Site',
    domain: 'isbank.com.tr',
    aliases: <String>['iş bankası', 'isbank', 'banka'],
  ),
  PlatformSuggestion(
    title: 'Akbank',
    category: categorySites,
    type: 'Site',
    domain: 'akbank.com',
    aliases: <String>['akbank', 'ak banka'],
  ),
  PlatformSuggestion(
    title: 'Yapı Kredi',
    category: categorySites,
    type: 'Site',
    domain: 'yapikredi.com.tr',
    aliases: <String>['yapı kredi', 'yapikredi'],
  ),
  PlatformSuggestion(
    title: 'Dropbox',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'dropbox.com',
    aliases: <String>['dropbox', 'cloud storage'],
  ),
  PlatformSuggestion(
    title: 'Google Drive',
    category: categoryApps,
    type: 'Site',
    domain: 'drive.google.com',
    aliases: <String>['google drive', 'gdrive'],
  ),
  PlatformSuggestion(
    title: 'OneDrive',
    category: categoryApps,
    type: 'Program',
    domain: 'onedrive.live.com',
    aliases: <String>['onedrive', 'microsoft drive'],
  ),
  PlatformSuggestion(
    title: 'Zoom',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'zoom.us',
    aliases: <String>['zoom', 'video konferans'],
  ),
  PlatformSuggestion(
    title: 'Microsoft Teams',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'teams.microsoft.com',
    aliases: <String>['teams', 'microsoft teams'],
  ),
  PlatformSuggestion(
    title: 'Slack',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'slack.com',
    aliases: <String>['slack', 'iş iletişimi'],
  ),
  PlatformSuggestion(
    title: 'Notion',
    category: categoryApps,
    type: 'Uygulama',
    domain: 'notion.so',
    aliases: <String>['notion', 'not defteri'],
  ),
  PlatformSuggestion(
    title: 'Trello',
    category: categoryApps,
    type: 'Site',
    domain: 'trello.com',
    aliases: <String>['trello', 'proje yönetimi'],
  ),
  PlatformSuggestion(
    title: 'VS Code',
    category: categoryPrograms,
    type: 'Program',
    domain: 'code.visualstudio.com',
    aliases: <String>['vscode', 'visual studio code', 'code'],
  ),
  PlatformSuggestion(
    title: 'IntelliJ IDEA',
    category: categoryPrograms,
    type: 'Program',
    domain: 'jetbrains.com',
    aliases: <String>['intellij', 'idea', 'jetbrains'],
  ),
  PlatformSuggestion(
    title: 'PyCharm',
    category: categoryPrograms,
    type: 'Program',
    domain: 'jetbrains.com',
    aliases: <String>['pycharm', 'python ide'],
  ),
  PlatformSuggestion(
    title: 'WebStorm',
    category: categoryPrograms,
    type: 'Program',
    domain: 'jetbrains.com',
    aliases: <String>['webstorm', 'javascript ide'],
  ),
  PlatformSuggestion(
    title: 'Adobe',
    category: categoryPrograms,
    type: 'Program',
    domain: 'adobe.com',
    aliases: <String>['adobe', 'photoshop', 'illustrator', 'premiere'],
  ),
  PlatformSuggestion(
    title: 'Figma',
    category: categoryPrograms,
    type: 'Program',
    domain: 'figma.com',
    aliases: <String>['figma', 'tasarım'],
  ),
  PlatformSuggestion(
    title: 'Canva',
    category: categorySites,
    type: 'Site',
    domain: 'canva.com',
    aliases: <String>['canva', 'grafik tasarım'],
  ),
  PlatformSuggestion(
    title: 'Kick',
    category: categorySites,
    type: 'Site',
    domain: 'kick.com',
    aliases: <String>['kick', 'kick streaming'],
  ),
];

String _normalizeToken(String value) {
  var out = value.toLowerCase().trim();
  out = out
      .replaceAll('ı', 'i')
      .replaceAll('ğ', 'g')
      .replaceAll('ü', 'u')
      .replaceAll('ş', 's')
      .replaceAll('ö', 'o')
      .replaceAll('ç', 'c');
  out = out.replaceAll(RegExp(r'[^a-z0-9]+'), '');
  return out;
}

PlatformSuggestion? findExactPlatform(String rawTitle) {
  final query = _normalizeToken(rawTitle);
  if (query.isEmpty) return null;
  for (final item in _platformCatalog) {
    if (_normalizeToken(item.title) == query) return item;
    if (item.aliases.any((alias) => _normalizeToken(alias) == query)) return item;
  }
  return null;
}

List<PlatformSuggestion> searchPlatformSuggestions(String rawQuery, {int limit = 8}) {
  final query = _normalizeToken(rawQuery);
  if (query.isEmpty) {
    // Boş query'de popüler platformları göster
    return _platformCatalog.take(limit).toList(growable: false);
  }

  final starts = <PlatformSuggestion>[];
  final contains = <PlatformSuggestion>[];

  for (final item in _platformCatalog) {
    final allTokens = <String>[
      _normalizeToken(item.title),
      ...item.aliases.map(_normalizeToken),
    ];
    final startsMatch = allTokens.any((token) => token.startsWith(query));
    final containsMatch = allTokens.any((token) => token.contains(query));
    if (startsMatch) {
      starts.add(item);
    } else if (containsMatch) {
      contains.add(item);
    }
  }

  final merged = <PlatformSuggestion>[...starts, ...contains];
  final out = <PlatformSuggestion>[];
  final seen = <String>{};
  for (final item in merged) {
    if (seen.add(item.title)) out.add(item);
    if (out.length >= limit) break;
  }
  return out;
}

String inferCategoryFromTitle(String title) {
  final exact = findExactPlatform(title);
  if (exact != null) return exact.category;

  final normalized = _normalizeToken(title);
  if (normalized.isEmpty) return categoryPersonal;

  if (normalized.contains('forum') ||
      normalized.contains('reddit') ||
      normalized.contains('donanimhaber') ||
      normalized.contains('xenforo')) {
    return categoryForum;
  }
  if (normalized.contains('program') ||
      normalized.contains('software') ||
      normalized.contains('tool') ||
      normalized.contains('studio') ||
      normalized.contains('n8n') ||
      normalized.contains('zimaos') ||
      normalized.contains('casaos')) {
    return categoryPrograms;
  }
  if (normalized.contains('app') ||
      normalized.contains('uygulama') ||
      normalized.contains('telegram') ||
      normalized.contains('discord') ||
      normalized.contains('spotify') ||
      normalized.contains('netflix')) {
    return categoryApps;
  }
  if (normalized.contains('game') ||
      normalized.contains('oyun') ||
      normalized.contains('steam')) {
    return categoryGames;
  }
  if (normalized.contains('instagram') ||
      normalized.contains('facebook') ||
      normalized.contains('tiktok') ||
      normalized == 'x' ||
      normalized.contains('twitter')) {
    return categorySocial;
  }
  if (title.contains('.') || title.contains('://')) {
    return categorySites;
  }
  return categoryPersonal;
}

String? inferDomainFromTitle(String title) {
  final exact = findExactPlatform(title);
  if (exact != null) return exact.domain;

  var out = title.trim().toLowerCase();
  if (out.isEmpty) return null;
  if (out.contains('://')) {
    final host = Uri.tryParse(out)?.host;
    if (host != null && host.isNotEmpty) {
      out = host.toLowerCase();
    }
  }
  out = out.split('/').first;
  out = out.split('?').first;
  out = out.split('#').first;
  if (out.startsWith('www.')) out = out.substring(4);
  out = out.replaceAll(RegExp(r'[^a-z0-9.-]'), '');
  out = out.trim();
  if (out.isEmpty) return null;
  if (out.contains('.')) return out;
  return null;
}

String normalizeTitleWithCatalog(String rawTitle) {
  final trimmed = rawTitle.trim();
  if (trimmed.isEmpty) return '';
  final exact = findExactPlatform(trimmed);
  return exact?.title ?? trimmed;
}
