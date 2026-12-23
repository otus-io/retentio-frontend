/// A language offered as a column tag, named in each app language and as its
/// own speakers write it.
class FieldTagLanguage {
  const FieldTagLanguage(this.tag, this.en, this.zh, this.ja, this.native);

  final String tag;
  final String en;
  final String zh;
  final String ja;
  final String native;

  String name(String locale) => switch (locale) {
    'zh' => zh,
    'ja' => ja,
    _ => en,
  };

  /// "Japanese · 日本語", or one name when [locale] already uses the native one.
  String label(String locale) {
    final shown = name(locale);
    return shown == native ? shown : '$shown · $native';
  }

  /// Whether [query] is the code or one of the names in full.
  bool isNamed(String query) =>
      [tag, en, zh, ja, native].any((s) => s.toLowerCase() == query);

  /// Whether [query] is part of the code or of any of the names.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    return [tag, en, zh, ja, native].any((s) => s.toLowerCase().contains(q));
  }
}

/// How many are listed before searching.
const int kTopFieldTagCount = 11;

/// Ordered by native speakers, after Ethnologue 2026 as listed on Wikipedia's
/// "List of languages by number of native speakers". Mandarin has one tag per
/// script.
const List<FieldTagLanguage> kFieldTagLanguages = [
  FieldTagLanguage('zh-cn', 'Chinese (Simplified)', '简体中文', '中国語（簡体字）', '简体中文'),
  FieldTagLanguage(
    'zh-tw',
    'Chinese (Traditional)',
    '繁体中文',
    '中国語（繁体字）',
    '繁體中文',
  ),
  FieldTagLanguage('es', 'Spanish', '西班牙语', 'スペイン語', 'Español'),
  FieldTagLanguage('en', 'English', '英语', '英語', 'English'),
  FieldTagLanguage('hi', 'Hindi', '印地语', 'ヒンディー語', 'हिन्दी'),
  FieldTagLanguage('pt', 'Portuguese', '葡萄牙语', 'ポルトガル語', 'Português'),
  FieldTagLanguage('bn', 'Bengali', '孟加拉语', 'ベンガル語', 'বাংলা'),
  FieldTagLanguage('pa', 'Punjabi', '旁遮普语', 'パンジャブ語', 'ਪੰਜਾਬੀ'),
  FieldTagLanguage('ru', 'Russian', '俄语', 'ロシア語', 'Русский'),
  FieldTagLanguage('ja', 'Japanese', '日语', '日本語', '日本語'),
  FieldTagLanguage('tr', 'Turkish', '土耳其语', 'トルコ語', 'Türkçe'),
  FieldTagLanguage('vi', 'Vietnamese', '越南语', 'ベトナム語', 'Tiếng Việt'),
  FieldTagLanguage('yue', 'Cantonese', '粤语', '広東語', '粵語'),
  FieldTagLanguage('arz', 'Egyptian Arabic', '埃及阿拉伯语', 'エジプト・アラビア語', 'مصرى'),
  FieldTagLanguage('wuu', 'Wu Chinese', '吴语', '呉語', '吴语'),
  FieldTagLanguage('mr', 'Marathi', '马拉地语', 'マラーティー語', 'मराठी'),
  FieldTagLanguage('te', 'Telugu', '泰卢固语', 'テルグ語', 'తెలుగు'),
  FieldTagLanguage('ko', 'Korean', '韩语', '韓国語', '한국어'),
  FieldTagLanguage('ta', 'Tamil', '泰米尔语', 'タミル語', 'தமிழ்'),
  FieldTagLanguage('ur', 'Urdu', '乌尔都语', 'ウルドゥー語', 'اردو'),
  FieldTagLanguage('id', 'Indonesian', '印尼语', 'インドネシア語', 'Bahasa Indonesia'),
  FieldTagLanguage('de', 'German', '德语', 'ドイツ語', 'Deutsch'),
  FieldTagLanguage('fr', 'French', '法语', 'フランス語', 'Français'),
  FieldTagLanguage('jv', 'Javanese', '爪哇语', 'ジャワ語', 'Basa Jawa'),
  FieldTagLanguage('fa', 'Persian', '波斯语', 'ペルシア語', 'فارسی'),
  FieldTagLanguage('it', 'Italian', '意大利语', 'イタリア語', 'Italiano'),
  FieldTagLanguage('ha', 'Hausa', '豪萨语', 'ハウサ語', 'Hausa'),
  FieldTagLanguage('gu', 'Gujarati', '古吉拉特语', 'グジャラート語', 'ગુજરાતી'),
  FieldTagLanguage('apc', 'Levantine Arabic', '黎凡特阿拉伯语', 'レバント・アラビア語', 'شامي'),
  FieldTagLanguage('bho', 'Bhojpuri', '博杰普尔语', 'ボージュプリー語', 'भोजपुरी'),
];

/// The name of [tag] in [locale], or the tag itself when the list has none.
String fieldTagName(String tag, String locale) =>
    kFieldTagLanguages
        .where((l) => l.tag == tag)
        .map((l) => l.label(locale))
        .firstOrNull ??
    tag;
