// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Rete';

  @override
  String appVersionLabel(String appName, String version) {
    return '$appName v$version';
  }

  @override
  String get login => 'ログイン';

  @override
  String get register => '登録';

  @override
  String get forgotPassword => 'パスワードをお忘れですか？';

  @override
  String get password => 'パスワード';

  @override
  String get loginPageTitle => 'ログイン';

  @override
  String get loginTagline => '千里の道も一歩から';

  @override
  String get loginOr => 'または';

  @override
  String get loginBrowseDiscovery => '公開デッキを見る';

  @override
  String get registerPageTitle => 'アカウントを作成';

  @override
  String get registerPageSubtitle => '長期記憶デッキを作り始めましょう';

  @override
  String get email => 'メールアドレス';

  @override
  String get confirmPassword => 'パスワード（確認）';

  @override
  String get pleaseFillAllFields => 'すべての項目を入力してください';

  @override
  String get passwordNotMatch => 'パスワードが一致しません';

  @override
  String get usernameContainsSpaces => 'ユーザー名に空白文字は使えません';

  @override
  String get usernameContainsAt => 'ユーザー名に @ は使えません';

  @override
  String get usernameOrEmail => 'ユーザー名またはメールアドレス';

  @override
  String get verifyEmailUsernameTaken =>
      'リンクを開く前に、そのユーザー名は他の人に使われました。登録し直してください。';

  @override
  String get verifyEmailAccountExists =>
      'このメールアドレスのアカウントは既にあります。ログインするか、ログイン画面の「パスワードをお忘れですか？」をご利用ください。';

  @override
  String get usernameLengthInvalid => 'ユーザー名は2〜32文字にしてください';

  @override
  String get passwordTooShort => 'パスワードは8文字以上にしてください';

  @override
  String get passwordContainsSpaces => 'パスワードに空白文字は使えません';

  @override
  String get passwordTooLong => 'パスワードは64文字以内にしてください';

  @override
  String get passwordTooManyBytes => 'パスワードはエンコードすると長すぎます（マルチバイト文字が多すぎます）';

  @override
  String get registerSuccess => '登録が完了しました';

  @override
  String get loginSuccess => 'ログインしました';

  @override
  String get loginFailed => 'ログインに失敗しました';

  @override
  String get backToLogin => 'ログインに戻る';

  @override
  String get resetPassword => 'パスワードをリセット';

  @override
  String get resetPasswordSent => 'アカウントが存在する場合、リセットリンクを送信しました。';

  @override
  String get home => 'ホーム';

  @override
  String get decks => 'デッキ';

  @override
  String get deckListSubtitle => 'あなたの学習デッキ';

  @override
  String get profile => 'プロフィール';

  @override
  String get noDecksAvailable => 'デッキがありません';

  @override
  String get retry => '再試行';

  @override
  String get words => '単語';

  @override
  String get progress => '学習済み';

  @override
  String get cards => 'カード';

  @override
  String get newCards => '新規';

  @override
  String get reviewedToday => '今日の復習';

  @override
  String get review => '復習';

  @override
  String get facts => 'カード';

  @override
  String openDeck(String deckName) {
    return 'デッキを開く：$deckName';
  }

  @override
  String get logout => 'ログアウト';

  @override
  String get logoutConfirmTitle => 'ログアウト';

  @override
  String get logoutConfirmMessage => 'ログアウトしますか？';

  @override
  String get cancel => 'キャンセル';

  @override
  String get changeLanguage => '言語を変更';

  @override
  String get languageJapanese => '日本語';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageChinese => '简体中文';

  @override
  String get languageJapaneseShort => '日';

  @override
  String get languageEnglishShort => 'EN';

  @override
  String get languageChineseShort => '中';

  @override
  String get changeTheme => 'テーマを変更';

  @override
  String get themeDark => 'ダーク';

  @override
  String get themeSepia => 'ライト';

  @override
  String get totalCards => '合計';

  @override
  String get dueCards => '要復習';

  @override
  String get todaysDue => '要復習';

  @override
  String get noCardsInDeck => 'このデッキにカードがありません';

  @override
  String get startLearning => '学習を開始';

  @override
  String get allCaughtUp => 'すべて完了しました！';

  @override
  String get noCardsForTagFilter => 'このタグのカードはありません';

  @override
  String noCardsForTagFilterNamed(String tagName) {
    return 'タグ「$tagName」のカードはありません';
  }

  @override
  String get clearTagFilter => 'フィルターをクリア';

  @override
  String startLearningDeck(String deckName) {
    return '学習を開始：$deckName';
  }

  @override
  String get showAnswer => '答えを表示';

  @override
  String get hard => '難しい';

  @override
  String get good => '普通';

  @override
  String get easy => '簡単';

  @override
  String get backToDeck => 'デッキに戻る';

  @override
  String get viewCards => '一覧';

  @override
  String get learnButton => '学習';

  @override
  String get manage => '管理';

  @override
  String get createDeck => 'デッキを作成';

  @override
  String get createInputDeckName => 'デッキ名';

  @override
  String get createInputDeckDescription => '説明';

  @override
  String get createInputDeckDescriptionHint => 'このデッキを見つけた人向けの説明';

  @override
  String get deckEditorDescriptionRequired => 'デッキの説明を入力してください';

  @override
  String get deckEditorFieldHint => '例：英語';

  @override
  String get deckEditorFieldHintSecond => '例：日本語';

  @override
  String get deckEditorAddFieldTooltip => '列見出しを追加';

  @override
  String get deckEditorPreview => 'プレビュー';

  @override
  String get deckCreateAddField => '列を追加';

  @override
  String get deckEditorRemoveFieldTooltip => '列見出しを削除';

  @override
  String get deckEditorNameRequired => 'デッキ名を入力してください';

  @override
  String get deckEditorMinTwoFields => '列見出しをもう1つ追加してください（最低2列必要）';

  @override
  String get deckEditorFieldNamesRequired => 'すべての列見出しを入力してください';

  @override
  String get language => '言語';

  @override
  String get rate => 'ペース';

  @override
  String get cardsPerDay => '1日の新規カード数';

  @override
  String get discardChangesTitle => '変更を破棄しますか？';

  @override
  String get discardChangesConfirm => '破棄';

  @override
  String get keepEditing => '編集を続ける';

  @override
  String get increase => '増やす';

  @override
  String get decrease => '減らす';

  @override
  String get slow => '遅い';

  @override
  String get fast => '速い';

  @override
  String get unidirectional => '一方向';

  @override
  String get bidirectional => '双方向';

  @override
  String get template => 'テンプレート';

  @override
  String get scaleHint => 'スケールのどこでもタップ';

  @override
  String get noNetworkConnection => 'ネットワークに接続できません。インターネット設定を確認してください。';

  @override
  String get reviewAgain => 'もう一度復習';

  @override
  String get editDeck => 'デッキを編集';

  @override
  String get editFact => 'カードを編集';

  @override
  String get hideCard => 'カードを非表示';

  @override
  String get dontShowAgain => '今後は表示しない';

  @override
  String get deleteCard => 'カードを削除';

  @override
  String get deleteCardConfirm => 'このカードは削除されます。';

  @override
  String get deleteCardFailed => 'カードを削除できませんでした';

  @override
  String get deleteDeck => 'デッキを削除';

  @override
  String deleteDeckConfirm(String deckName) {
    return '「$deckName」とそのすべてのカードが完全に削除されます。';
  }

  @override
  String get noCardsInThisDeck => 'このデッキにカードがありません';

  @override
  String get save => '保存';

  @override
  String newCardEveryMinutes(int interval) {
    return '$interval分ごとに新しいカードを追加';
  }

  @override
  String get addFact => 'カードを追加';

  @override
  String get addFactAddRow => '行を追加';

  @override
  String get addFactRemoveRow => '行を削除';

  @override
  String get addFactFieldNameHint => '列名（任意）';

  @override
  String get addFactContentHint => 'テキスト（メディアを追加する場合は省略可）';

  @override
  String get factRubyReadingHint => '読み';

  @override
  String get factRubyMenuLabel => 'ルビ';

  @override
  String factRubyReadingDialogTitle(String base) {
    return '$baseの読み';
  }

  @override
  String get factRubyApply => '完了';

  @override
  String get addFactAttachImage => '画像';

  @override
  String get addFactAttachVideo => '動画';

  @override
  String get addFactAttachAudio => '音声';

  @override
  String get addFactClearAttachment => 'クリア';

  @override
  String get addFactAttachMediaTooltip => '画像・動画・音声を添付。長押しで削除。';

  @override
  String get addFactGalleryMediaTooltip => 'ライブラリから写真または動画を選択。長押しで削除。';

  @override
  String get addFactRecordAudioTooltip => 'マイクで録音。もう一度タップで停止して添付。録音中に長押しで破棄。';

  @override
  String get addFactStopRecordingTooltip => '録音を停止してこの列に音声を添付';

  @override
  String get addFactRecordingTargetHint => '録音中…';

  @override
  String get addFactMicPermissionDenied => '録音にはマイクへのアクセスが必要です。';

  @override
  String get addFactRecordingFailed => '録音できませんでした。もう一度お試しください。';

  @override
  String get addFactSubmit => 'カードを保存';

  @override
  String get addFactMarkVerified => 'このカードを確認しました（確認済みにする）';

  @override
  String get addFactUploadFailed => 'アップロードに失敗しました。もう一度お試しください。';

  @override
  String addFactFileTooLarge(int maxMb) {
    return 'ファイルが大きすぎます（最大 $maxMb MB）。';
  }

  @override
  String get addFactEntryNeedsContent => '各行にはテキストまたは少なくとも1つの添付が必要です。';

  @override
  String get addFactFileTypeNotSupported => 'このファイル形式はサポートされていません。';

  @override
  String get addFactFileWrongSlot => 'この添付タイプに合うファイルを選択してください。';

  @override
  String get addFactFailed => 'カードを追加できませんでした';

  @override
  String get addFactSuccess => 'カードを追加しました';

  @override
  String get addFactSentToAuthor => 'カードを追加し、作成者に送りました';

  @override
  String get addFactSavedUnsent => 'カードを追加しましたが、作成者に送れませんでした。「貢献」から再送できます。';

  @override
  String get deckTagsSentToAuthor => 'デッキのタグを作成者に送りました';

  @override
  String get deckTagsSavedUnsent => 'デッキのタグを保存しましたが、作成者に送れませんでした。「貢献」から再送できます。';

  @override
  String get factEditSavedUnsent => '編集を保存しましたが、作成者に送れませんでした。「貢献」から再送できます。';

  @override
  String get deckDescriptionSentToAuthor => '説明の提案を作成者に送りました';

  @override
  String get deckDescriptionSavedUnsent => '説明の提案を作成者に送れませんでした。「貢献」から再送できます。';

  @override
  String get deckDescriptionProposeHint => 'より良い説明を提案できます。作成者に送られ、確認されます';

  @override
  String get deckFieldNamesSentToAuthor => '列の提案を作成者に送りました';

  @override
  String get deckFieldNamesSavedUnsent => '列の提案を作成者に送れませんでした。「貢献」から再送できます。';

  @override
  String addFactFieldFallback(int number) {
    return '列 $number';
  }

  @override
  String get addFactFieldShortLabel => '列';

  @override
  String get addFactPasteFromClipboard => 'クリップボードから貼り付け';

  @override
  String get cardAudioUnavailable => '音声を再生できません';

  @override
  String get font => 'フォント';

  @override
  String get audioAutoplay => '音声を自動再生';

  @override
  String get audioAutoplayHint =>
      '音声を自動再生する列をオンにします。新しいカードが表示されたときやカードをめくったときに再生されます。';

  @override
  String get audioAutoplayOrderHint => '画面に複数ある場合は、順番に再生されます。';

  @override
  String get deckFontSheetTitle => 'フォントとルビ';

  @override
  String get deckFontMainSizeLabel => '本文のサイズ';

  @override
  String get deckFontRubySizeLabel => 'ルビのサイズ';

  @override
  String get deckFontPreviewCaption => 'プレビュー';

  @override
  String get deckFontTabFront => '表面';

  @override
  String get deckFontTabBack => '裏面';

  @override
  String get tags => 'タグ';

  @override
  String get statistics => '統計';

  @override
  String get statisticsAllDecks => 'すべてのデッキ';

  @override
  String get statisticsDeckFilter => 'デッキ';

  @override
  String statisticsDeckCards(String deck) {
    return '「$deck」のカード';
  }

  @override
  String statisticsRangeDays(int count) {
    return '$count日';
  }

  @override
  String get statisticsPeriodReviews => '復習回数';

  @override
  String get statisticsTodayReviews => '今日';

  @override
  String get statisticsActiveDays => '学習日数';

  @override
  String get statisticsDailyAverage => '1日平均';

  @override
  String get statisticsDailyActivity => '日付別';

  @override
  String get statisticsWeekdayDistribution => '曜日別';

  @override
  String statisticsTimezoneNote(String timezone) {
    return 'タイムゾーン：$timezone';
  }

  @override
  String get statisticsLearning => '学習中';

  @override
  String get statisticsRemembered => '習得済み';

  @override
  String get statisticsNoDecks => 'デッキを作成すると統計が表示されます。';

  @override
  String get statisticsNoActivity => 'この期間には復習記録がありません。';

  @override
  String get statisticsLoadFailed => '統計を読み込めませんでした。';

  @override
  String get statisticsRefreshFailed => '更新できませんでした。前回のデータを表示しています。';

  @override
  String statisticsReviewsCount(int count) {
    return '$count回の復習';
  }

  @override
  String statisticsDailyChartSemantics(String details) {
    return '日付別の復習回数：$details';
  }

  @override
  String statisticsWeekdayChartSemantics(String details) {
    return '曜日別復習回数：$details';
  }

  @override
  String get tagLabel => 'タグ';

  @override
  String get createTag => 'タグを作成';

  @override
  String get editTag => 'タグを編集';

  @override
  String get deleteTag => 'タグを削除';

  @override
  String get tagName => 'タグ名';

  @override
  String get tagDescription => '説明（任意）';

  @override
  String get tagNameHint => '例：文法、動詞…';

  @override
  String get tagNameRequired => 'タグ名を入力してください';

  @override
  String get tagCreated => 'タグを作成しました';

  @override
  String get tagUpdated => 'タグを更新しました';

  @override
  String get tagDeleted => 'タグを削除しました';

  @override
  String get tagCreateFailed => 'タグを作成できませんでした';

  @override
  String get tagUpdateFailed => 'タグを更新できませんでした';

  @override
  String get tagDeleteFailed => 'タグを削除できませんでした';

  @override
  String get tagAlreadyExists => '同じ名前のタグが既に存在します';

  @override
  String get tagLimitReached => 'タグの上限（1000個）に達しました';

  @override
  String get noTags => 'タグがありません';

  @override
  String get manageTags => 'タグを管理';

  @override
  String get tagPickerTitle => 'タグを選択';

  @override
  String get tagPickerSearchHint => 'タグを検索…';

  @override
  String get tagPickerDone => '完了';

  @override
  String tagPickerNoMatch(String query) {
    return '「$query」に一致するタグはありません';
  }

  @override
  String get tagPickerEmptyHint => 'タグがありません。下をタップして最初のタグを作成してください。';

  @override
  String get filterAll => 'すべて';

  @override
  String get studyTagFilterTitle => 'タグで復習';

  @override
  String get tagFacts => 'カード';

  @override
  String get noFactsInTag => 'このタグにはまだカードがありません';

  @override
  String get discoveryTab => '発見';

  @override
  String get discoverySearchHint => 'デッキ、作者、タグを検索';

  @override
  String get discoveryFilterLatest => '最新';

  @override
  String get discoveryFilterFavorites => 'お気に入り';

  @override
  String get discoveryEmpty => '公開デッキはまだありません';

  @override
  String get discoveryOffline => 'オフラインです。ダウンロード済みのデッキは引き続き学習できます。';

  @override
  String get discoveryFavoritesEmpty => 'お気に入りのデッキはありません';

  @override
  String get discoveryImport => 'インポート';

  @override
  String get discoveryImporting => 'インポート中…';

  @override
  String get offlineDownloading => 'オフライン学習用にダウンロード中…';

  @override
  String get offlineDownloadFailed => 'ダウンロードに失敗しました。タップして再試行';

  @override
  String get discoveryImported => 'インポート済み';

  @override
  String get discoveryGoStudy => '学習する';

  @override
  String get discoveryImportSuccess => 'デッキに追加しました';

  @override
  String get discoveryFavorite => 'お気に入り';

  @override
  String get shareDeckLink => 'リンクを共有';

  @override
  String get deckLinkCopied => 'リンクをコピーしました';

  @override
  String get discoveryUnfavorite => 'お気に入り解除';

  @override
  String discoveryYearsAgo(int count) {
    return '$count年前に更新';
  }

  @override
  String discoveryMonthsAgo(int count) {
    return '$countか月前に更新';
  }

  @override
  String discoveryDaysAgo(int count) {
    return '$count日前に更新';
  }

  @override
  String discoveryHoursAgo(int count) {
    return '$count時間前に更新';
  }

  @override
  String get discoveryJustNow => 'たった今更新';

  @override
  String get discoveryDeckUnavailable => '利用不可';

  @override
  String discoveryCardSemantics(String name, String factCount, String owner) {
    return '$name、$factCount、作者 $owner';
  }

  @override
  String get discoveryImportedBadgeSemantics => 'マイデッキにインポート済み';

  @override
  String get discoveryUnavailableBadgeSemantics => 'このデッキは利用できません';

  @override
  String discoveryLoginToAccessTab(String tabLabel) {
    return '$tabLabelを使うにはログインしてください。';
  }

  @override
  String get deckOptionsTooltip => 'デッキオプション';

  @override
  String get discoveryNotFound => 'デッキが見つからないか、利用できなくなりました';

  @override
  String get discoveryImportSelf => '自分のデッキはインポートできません';

  @override
  String get discoveryImportDuplicate => 'このデッキは既にインポート済みです';

  @override
  String get discoveryImportFailed => 'インポートに失敗しました。もう一度お試しください。';

  @override
  String get discoveryLoginToImport => 'インポートするにはログインしてください';

  @override
  String get discoveryLoginRequiredTitle => 'ログインしていません';

  @override
  String get discoveryRetry => '再試行';

  @override
  String get publishDeck => 'デッキを公開';

  @override
  String get publishDeckHint => '公開すると、「発見」タブで他のユーザーがデッキを見つけてインポートできます。';

  @override
  String get publishDeckAction => '公開';

  @override
  String get publishingDeck => '公開中…';

  @override
  String get publishDeckSuccess => '公開しました！';

  @override
  String get publishDeckFailed => '公開に失敗しました。もう一度お試しください。';

  @override
  String get publishDeckAlreadyPublished => '公開済み';

  @override
  String get publishDeckUpdate => '変更を公開';

  @override
  String get errorUnknown => '予期しないエラーが発生しました';

  @override
  String get authInvalidCredentials => 'ユーザー名またはパスワードが正しくありません';

  @override
  String get authUsernameAlreadyExists => 'このユーザー名は既に使われています';

  @override
  String get authEmailAlreadyInUse => 'このメールアドレスは既に登録されています';

  @override
  String get authSessionExpired => 'セッションの有効期限が切れました。再度ログインしてください。';

  @override
  String get authTokenRequired => '続行するにはログインしてください';

  @override
  String get authResetTokenInvalid => 'リセットリンクが無効か、期限切れです';

  @override
  String get errorLoginFailed => 'ログインに失敗しました。もう一度お試しください。';

  @override
  String get errorRegisterFailed => '登録に失敗しました。もう一度お試しください。';

  @override
  String get errorPublishedDeckCannotDelete => '公開済みのデッキは削除できません';

  @override
  String get errorNoChangesToPublish => '公開する変更がありません';

  @override
  String get errorSourceDeckNotImportable => 'このデッキはインポートできません';

  @override
  String get errorCannotImportImportedDeck => '既にインポートしたデッキを再インポートできません';

  @override
  String get errorSourceDeckNotPublished => 'このデッキはまだ公開されていません';

  @override
  String get errorCannotModifyImportedDeck => 'インポートしたデッキは変更できません';

  @override
  String get discoveryDetailFields => '列名';

  @override
  String get discoveryDetailDescription => '説明';

  @override
  String discoveryDetailFactCount(int count) {
    return '$count枚';
  }

  @override
  String discoveryDetailImportCount(int count) {
    return '$count回インポート';
  }

  @override
  String get imageLoadFailed => '画像を読み込めませんでした';

  @override
  String get homeDailyGoal => '毎日の目標';

  @override
  String get homeLearningPath => '学習パス';

  @override
  String get homeToday => '今日';

  @override
  String get homeTodayFocus => '今日の重点';

  @override
  String get homeTodayFocusText => 'まず復習を1ラウンド終えてから、学習ノートから新しいカードを追加しましょう。';

  @override
  String get apiUserNotFound => 'ユーザーが見つかりません';

  @override
  String get apiInvalidRequestPayload => 'リクエストが無効です。もう一度お試しください。';

  @override
  String get apiDeckNotFound => 'デッキが見つかりません';

  @override
  String get apiNotAuthorizedAccessDeck => 'このデッキへのアクセス権限がありません';

  @override
  String get apiNotAuthorizedModifyDeck => 'このデッキを変更する権限がありません';

  @override
  String get apiNotAuthorizedDeleteDeck => 'このデッキを削除する権限がありません';

  @override
  String get apiNotAuthorized => 'この操作を行う権限がありません';

  @override
  String get apiServerRetrieveDeck => 'デッキを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerParseDeck => 'デッキデータが不正です。もう一度お試しください。';

  @override
  String get apiRegisterFieldsRequired => 'ユーザー名、パスワード、メールが必要です';

  @override
  String get apiLoginFieldsRequired => 'ユーザー名とパスワードが必要です';

  @override
  String get apiServerCheckUsername => 'ユーザー名を確認できませんでした。もう一度お試しください。';

  @override
  String get apiServerCheckEmail => 'メールを確認できませんでした。もう一度お試しください。';

  @override
  String get apiServerHashPassword => 'パスワードを処理できませんでした。もう一度お試しください。';

  @override
  String get apiServerSerializeUser => 'ユーザーデータを保存できませんでした。もう一度お試しください。';

  @override
  String get apiServerCreateUser => 'アカウントを作成できませんでした。もう一度お試しください。';

  @override
  String get apiServerRetrieveUser => 'ユーザーデータを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerParseUser => 'ユーザーデータが不正です。もう一度お試しください。';

  @override
  String get apiServerGenerateToken => 'ログインできませんでした。もう一度お試しください。';

  @override
  String get apiServerLogout => 'ログアウトできませんでした。もう一度お試しください。';

  @override
  String get apiEmailRequired => 'メールが必要です';

  @override
  String get apiEmailPasswordRequired => 'メールアドレスとパスワードが必要です';

  @override
  String get apiServerGenerateResetToken => 'リセットメールを送信できませんでした。もう一度お試しください。';

  @override
  String get apiServerStoreResetToken => 'リセットリクエストを処理できませんでした。もう一度お試しください。';

  @override
  String get apiResetFieldsRequired => 'リセットトークンと新しいパスワードが必要です';

  @override
  String get apiServerValidateResetToken => 'リセットリンクを検証できませんでした。もう一度お試しください。';

  @override
  String get apiServerResetPassword => 'パスワードをリセットできませんでした。もう一度お試しください。';

  @override
  String get apiServerRetrieveProfile => 'プロフィールを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiDeckNameRequired => 'デッキ名が必要です';

  @override
  String get apiDeckFieldsRequired => '少なくとも1つの列名が必要です';

  @override
  String get apiDeckFieldNameEmpty => '列名を空にすることはできません';

  @override
  String get apiDeckRateRequired => '1日の新規カード数は1〜1000の間である必要があります';

  @override
  String get apiTagsOrTagIds => 'タグ名またはタグIDのどちらか一方のみを指定してください';

  @override
  String get apiDeckDescriptionInvalidChars => 'デッキ説明に無効な文字が含まれています';

  @override
  String get apiDeckDescriptionTooLong => 'デッキ説明は最大500文字です';

  @override
  String get apiTagIdRequired => 'タグIDが必要です';

  @override
  String get apiMaxTagsPerDeck => 'デッキのタグ数が上限に達しました';

  @override
  String get apiTagNameRequired => 'タグ名が必要です';

  @override
  String get apiTagNameInvalidChars => 'タグ名に無効な文字が含まれています';

  @override
  String get apiTagNameTooLong => 'タグ名が長すぎます（最大50文字）';

  @override
  String get apiTagNotFound => 'タグが見つかりません';

  @override
  String get apiServerResolveDeckTags => 'デッキタグを解決できませんでした。もう一度お試しください。';

  @override
  String get apiServerGenerateDeckId => 'デッキを作成できませんでした。もう一度お試しください。';

  @override
  String get apiServerMarshalDeck => 'デッキを保存できませんでした。もう一度お試しください。';

  @override
  String get apiServerCreateDeck => 'デッキを作成できませんでした。もう一度お試しください。';

  @override
  String get apiServerPrepareDeckMedia => 'メディアストレージを準備できませんでした。もう一度お試しください。';

  @override
  String get apiDeckRateRange => '1日の新規カード数は1〜1000の間である必要があります';

  @override
  String get apiInvalidVisibility => '公開設定が無効です';

  @override
  String get apiCannotChangeVisibilityAfterPublish => '公開後は公開設定を変更できません';

  @override
  String get apiCannotChangeVisibilityImported => 'インポートしたデッキの公開設定は変更できません';

  @override
  String get apiCannotChangeFieldsImported => 'インポートしたデッキの列は変更できません';

  @override
  String get apiCannotChangeNameImported => 'インポートしたデッキの名前は変更できません';

  @override
  String get apiCannotChangeDescriptionImported => 'インポートしたデッキの説明は変更できません';

  @override
  String get apiImportedDeckRateRequired => 'インポートデッキの更新には1日の新規カード数が必要です';

  @override
  String get apiServerSerializeDeck => 'デッキを保存できませんでした。もう一度お試しください。';

  @override
  String get apiServerLoadCards => 'カードを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerRescheduleCards => 'カードを再スケジュールできませんでした。もう一度お試しください。';

  @override
  String get apiServerUpdateDeckCards => 'デッキを更新できませんでした。もう一度お試しください。';

  @override
  String get apiServerUpdateDeck => 'デッキを更新できませんでした。もう一度お試しください。';

  @override
  String get apiServerLoadFactsDelete => 'デッキを削除できませんでした。もう一度お試しください。';

  @override
  String get apiServerCleanupTags => 'デッキを削除できませんでした。もう一度お試しください。';

  @override
  String get apiServerDeleteDeck => 'デッキを削除できませんでした。もう一度お試しください。';

  @override
  String get apiServerRevokeMediaGrants => 'デッキを削除できませんでした。もう一度お試しください。';

  @override
  String get apiServerRetrieveDecks => 'デッキ一覧を読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerRetrieveDeckData => 'デッキを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerListCatalog => 'カタログを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerLoadCatalogDeck => 'デッキ詳細を読み込めませんでした。もう一度お試しください。';

  @override
  String get apiFirstPublishPublic => '初回公開は公開設定である必要があります';

  @override
  String get apiCannotPublishImported => 'インポートしたデッキは公開できません';

  @override
  String get apiSourceDeckIdRequired => 'ソースデッキIDが必要です';

  @override
  String get apiMaxFactTagsPerDeck => 'カードタグ数が上限に達しました';

  @override
  String get apiUpdatesImportedOnly => '更新はインポートしたデッキでのみ利用できます';

  @override
  String get apiNotImportedDeck => 'これはインポートしたデッキではありません';

  @override
  String get apiSourceDeckMissing => 'ソースデッキが存在しません';

  @override
  String get apiFactsArrayRequired => 'カードデータが必要です';

  @override
  String get apiInvalidFactOperation =>
      '無効な操作です。対応：append、prepend、shuffle、spread';

  @override
  String get apiDeckRateMinForFacts => 'カードを追加する前に、1日の新規カード数を1以上に設定してください';

  @override
  String get apiAtLeastOneFact => '少なくとも1枚のカードが必要です';

  @override
  String get apiTemplateInvalid => 'カードテンプレートが無効です';

  @override
  String get apiEntryContentRequired => '各エントリにはテキスト、音声、画像、動画、またはJSONが必要です';

  @override
  String get apiFactNotFound => 'カードが見つかりません';

  @override
  String get apiServerAddFacts => 'カードを追加できませんでした。もう一度お試しください。';

  @override
  String get apiServerMergeFacts => 'カードを追加できませんでした。もう一度お試しください。';

  @override
  String get apiServerSerializeFact => 'カードを保存できませんでした。もう一度お試しください。';

  @override
  String get apiServerRebuildTemplate => 'カードを更新できませんでした。もう一度お試しください。';

  @override
  String get apiServerRetrieveCards => 'カードを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerSerializeCard => 'カードを保存できませんでした。もう一度お試しください。';

  @override
  String get apiServerUpdateFact => 'カードを更新できませんでした。もう一度お試しください。';

  @override
  String get apiServerRemoveFactTags => 'カードを更新できませんでした。もう一度お試しください。';

  @override
  String get apiServerRemoveFact => 'カードを削除できませんでした。もう一度お試しください。';

  @override
  String get apiServerDeleteFact => 'カードを削除できませんでした。もう一度お試しください。';

  @override
  String get apiServerRetrieveFacts => 'カードを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerRetrieveFactTags => 'カードタグを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerCheckFact => 'カードを確認できませんでした。もう一度お試しください。';

  @override
  String get apiInvalidUsedOnFilter => 'フィルター値が無効です';

  @override
  String get apiUsedOnRequired => 'デッキIDを設定する場合はフィルタータイプが必要です';

  @override
  String get apiDeckIdRequiredForFact => 'カードフィルターにはデッキIDが必要です';

  @override
  String get apiServerRetrieveTags => 'タグを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiServerCheckTags => 'タグを確認できませんでした。もう一度お試しください。';

  @override
  String get apiServerCheckTagName => 'タグ名を確認できませんでした。もう一度お試しください。';

  @override
  String get apiServerGenerateTagId => 'タグを作成できませんでした。もう一度お試しください。';

  @override
  String get apiServerCreateTag => 'タグを作成できませんでした。もう一度お試しください。';

  @override
  String get apiServerSerializeTag => 'タグを保存できませんでした。もう一度お試しください。';

  @override
  String get apiServerSaveTag => 'タグを保存できませんでした。もう一度お試しください。';

  @override
  String get apiServerAssociateTag => 'タグを追加できませんでした。もう一度お試しください。';

  @override
  String get apiServerRemoveTag => 'タグを削除できませんでした。もう一度お試しください。';

  @override
  String get apiServerLoadTags => 'タグを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiFactIdRequired => 'カードIDが必要です';

  @override
  String get apiTemplateRequired => 'カードテンプレートが必要です';

  @override
  String get apiTemplateExists => 'このカードには既にテンプレートがあります';

  @override
  String get apiCardNotFound => 'カードが見つかりません';

  @override
  String get apiCardIdRequired => 'カードIDが必要です';

  @override
  String get apiCardIdEmpty => 'カードIDを空にすることはできません';

  @override
  String get apiIntervalOrHiddenRequired => 'intervalまたはhiddenフィールドを指定してください';

  @override
  String get apiIntervalAndHiddenConflict =>
      '1つのリクエストでintervalとhiddenの両方を送信できません';

  @override
  String get apiLastReviewRequired => '間隔の更新にはlast_reviewが必要です';

  @override
  String get apiLastReviewIntervalOnly => 'last_reviewは間隔の更新でのみ有効です';

  @override
  String get apiLastReviewNumeric => 'last_reviewは数値のUnixタイムスタンプである必要があります';

  @override
  String get apiLastReviewWhole => 'last_reviewは整数のUnixタイムスタンプである必要があります';

  @override
  String get apiLastReviewPositive => 'last_reviewは正のUnixタイムスタンプである必要があります';

  @override
  String get apiIntervalNumeric => 'intervalは数値である必要があります';

  @override
  String get apiIntervalPositive => 'intervalは正の数である必要があります';

  @override
  String get apiHiddenBoolean => 'hiddenは真偽値である必要があります';

  @override
  String get apiUnsupportedCardOperation => '対応する操作：interval、visibility';

  @override
  String get apiCardTemplateInvalidForFact => 'このカードのテンプレートが無効です';

  @override
  String get apiServerUpdateCardRedis => 'カードを更新できませんでした。もう一度お試しください。';

  @override
  String get apiServerCheckCardMembership => 'カードを確認できませんでした。もう一度お試しください。';

  @override
  String get apiServerParseCard => 'カードデータが不正です。もう一度お試しください。';

  @override
  String get apiServerUpdateCard => 'カードを更新できませんでした。もう一度お試しください。';

  @override
  String get apiServerCheckCard => 'カードを確認できませんでした。もう一度お試しください。';

  @override
  String get apiServerDeleteCard => 'カードを削除できませんでした。もう一度お試しください。';

  @override
  String get apiServerGenerateCardId => 'カードを作成できませんでした。もう一度お試しください。';

  @override
  String get apiServerMergeCard => 'カードを追加できませんでした。もう一度お試しください。';

  @override
  String get apiServerAddCard => 'カードを追加できませんでした。もう一度お試しください。';

  @override
  String get apiServerParseFact => 'カードデータが不正です。もう一度お試しください。';

  @override
  String get apiInvalidMultipart => 'ファイルアップロードが無効です';

  @override
  String get apiMissingFileField => 'ファイルが選択されていないか、ファイルフィールドが無効です';

  @override
  String get apiMediaDeckIdRequired => 'メディアのアップロードにはデッキIDが必要です';

  @override
  String get apiClientIdInUse => 'アップロードIDは既に使用されています。もう一度お試しください。';

  @override
  String get apiFileTooLarge => 'ファイルが大きすぎます';

  @override
  String get apiUnsupportedMediaType => 'サポートされていないファイル形式です';

  @override
  String get apiInvalidJsonDocument => 'JSONファイルが無効です';

  @override
  String get apiMediaStorageNotConfigured => 'メディアストレージを利用できません';

  @override
  String get apiFailedCheckClientId => 'アップロードに失敗しました。もう一度お試しください。';

  @override
  String get apiFailedVerifyDeck => 'デッキを確認できませんでした。もう一度お試しください。';

  @override
  String get apiFailedReadFile => 'ファイルを読み取れませんでした。もう一度お試しください。';

  @override
  String get apiFailedGenerateId => 'アップロードに失敗しました。もう一度お試しください。';

  @override
  String get apiFailedPrepareMedia => 'アップロードに失敗しました。もう一度お試しください。';

  @override
  String get apiFailedStoreFile => 'ファイルを保存できませんでした。もう一度お試しください。';

  @override
  String get apiFailedSaveMetadata => 'ファイル情報を保存できませんでした。もう一度お試しください。';

  @override
  String get apiMediaVersionRequired => 'このメディアにはバージョンパラメータが必要です';

  @override
  String get apiAccessDenied => 'アクセスが拒否されました';

  @override
  String get apiMediaNotFound => 'メディアが見つかりません';

  @override
  String get apiMediaFileNotFound => 'メディアファイルが見つかりません';

  @override
  String get apiFailedListMedia => 'メディアを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiFailedLoadMedia => 'メディアを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiFeedbackImportedOnly => '貢献はインポートしたデッキでのみ利用できます';

  @override
  String get apiFeedbackSourceNotPublished => 'ソースデッキが公開されていません';

  @override
  String get apiFeedbackMessageLength => 'メッセージは1〜2000文字である必要があります';

  @override
  String get apiEntryIndexOutOfRange => 'エントリのインデックスが範囲外です';

  @override
  String get apiProposedEntriesContent => '提案エントリに内容が必要です';

  @override
  String get apiProposedEntriesLength => '提案エントリの数はカードと一致する必要があります';

  @override
  String get apiProposedEntriesDiffer => '提案エントリは原文と異なる必要があります';

  @override
  String get apiFactNotInSnapshot => 'カードが固定スナップショットにありません';

  @override
  String get apiFeedbackDeckNotFound => 'デッキが見つかりません';

  @override
  String get apiFeedbackFactNotFound => 'カードが見つかりません';

  @override
  String get apiFeedbackDailyLimit => '今日の貢献上限に達しました。明日もう一度お試しください。';

  @override
  String get apiServerSubmitFeedback => 'フィードバックを送信できませんでした。もう一度お試しください。';

  @override
  String get apiFeedbackInboxSourceOnly => '貢献受信箱はソースデッキでのみ利用できます';

  @override
  String get apiServerListFeedback => 'フィードバックを読み込めませんでした。もう一度お試しください。';

  @override
  String get apiInvalidFeedbackStatus => 'フィードバックのステータスが無効です';

  @override
  String get apiFeedbackNotFound => '貢献が見つかりません';

  @override
  String get apiServerUpdateFeedback => 'フィードバックを更新できませんでした。もう一度お試しください。';

  @override
  String get apiProposedEntriesRequiredAccept => 'フィードバックを受け入れるには提案エントリが必要です';

  @override
  String get apiFactNotOnSourceDeck => 'ソースデッキにそのカードが見つかりません';

  @override
  String get apiReportCannotBeAccepted => '報告フィードバックは受け入れられません';

  @override
  String get apiServerAcceptFeedback => 'フィードバックを受け入れられませんでした。もう一度お試しください。';

  @override
  String get apiBadCertificate => '安全な接続に失敗しました';

  @override
  String get apiBadResponse => 'サーバーの応答が異常です';

  @override
  String get apiRequestCancel => 'リクエストがキャンセルされました';

  @override
  String get apiUnknownError => '予期しないエラーが発生しました';

  @override
  String get errorServerError => '問題が発生しました。しばらくしてからもう一度お試しください。';

  @override
  String apiFactEntryRequired(int index) {
    return 'カード $index：少なくとも1つのエントリが必要です';
  }

  @override
  String apiFactEntryContent(int index) {
    return 'カード $index：各エントリにはテキスト、音声、画像、動画、またはJSONが必要です';
  }

  @override
  String get apiInvalidTemplate => 'このカードのテンプレートが無効です';

  @override
  String apiNegativeInterval(String factId) {
    return 'このカードに問題があります。項目 $factId の削除を試してください。';
  }

  @override
  String apiUnsupportedMediaMime(String mime) {
    return 'サポートされていないファイル形式：$mime';
  }

  @override
  String get apiInvalidTargetVersion => 'ターゲットバージョンが無効です';

  @override
  String get errorSubmitCardFailed => 'カードの進捗を保存できませんでした。もう一度お試しください。';

  @override
  String get deckCheckUpdates => '更新を確認';

  @override
  String get deckSyncNow => 'デッキを更新';

  @override
  String get deckUpToDate => '最新です';

  @override
  String get deckSyncSuccess => 'デッキを更新しました';

  @override
  String deckUpdatesVersion(int source, int latest) {
    return '現在 v$source → 最新 v$latest';
  }

  @override
  String deckUpdatesCounts(int added, int edited, int removed, int media) {
    return '追加 $added、編集 $edited、削除 $removed、メディア変更 $media';
  }

  @override
  String get feedbackSubmit => 'フィードバックを送信';

  @override
  String get feedbackMessageHint => 'このカードの問題を説明してください';

  @override
  String get feedbackMessageRequired => 'フィードバック内容を入力してください';

  @override
  String get feedbackSubmitSuccess => 'フィードバックを送信しました';

  @override
  String get reportIssue => '問題を報告';

  @override
  String get reportIssueCategory => '問題の種類';

  @override
  String get reportIssueAudio => '音声';

  @override
  String get reportIssueContent => '内容';

  @override
  String get reportIssueOther => 'その他';

  @override
  String get reportIssueDetailsHint => '詳細を追加（任意）';

  @override
  String get reportIssueOtherHint => '問題を説明してください';

  @override
  String get reportIssueDetailsRequired => '問題を説明してください';

  @override
  String get reportIssueSubmit => '送信';

  @override
  String get reportIssueSuccess => '問題を報告しました';

  @override
  String get factEditNoEntries => 'このカードには編集可能な内容がありません';

  @override
  String deckUpdatesAddedSection(int entries, int cards) {
    return '追加：$entries件の項目（$cards枚のカード）';
  }

  @override
  String deckUpdatesRemovedSection(int entries, int cards) {
    return '削除：$entries件の項目（$cards枚のカード）';
  }

  @override
  String deckUpdatesEditedSection(int entries, int cards) {
    return '編集：$entries件の項目（$cards枚のカード）';
  }

  @override
  String deckUpdatesMediaSection(int count) {
    return 'メディア変更（$count）';
  }

  @override
  String deckUpdatesTemplatesSection(int count) {
    return 'カードテンプレート変更（$count）';
  }

  @override
  String get deckUpdatesDescriptionSection => '説明が変更されました';

  @override
  String get deckUpdatesAccept => '承認';

  @override
  String get deckUpdatesKeepLocal => '拒否';

  @override
  String get deckUpdatesAligned => '揃っています';

  @override
  String get deckUpdatesLocalOverlay => 'ローカルオーバーレイ';

  @override
  String get deckUpdatesKeepHint => 'ローカルオーバーレイあり';

  @override
  String get deckUpdatesAcceptHint => 'デフォルトで承認';

  @override
  String get deckUpdatesBefore => '更新前';

  @override
  String get deckUpdatesAfter => '更新後';

  @override
  String get deckUpdatesReviewChanges => '変更を確認';

  @override
  String get deckUpdatesHideReview => 'レビューを非表示';

  @override
  String get contributeFactEdit => '作者に編集を提出';

  @override
  String get contributeFactEditSuccess => '編集を作者に提出しました';

  @override
  String get contributeFactTags => 'タグ変更を提出';

  @override
  String get contributeFactTagsSuccess => 'タグ変更を提出しました';

  @override
  String get contributeNoTagChanges => '提出する前にタグを変更してください';

  @override
  String get contributeOptionalMessageHint => '作者への任意メッセージ';

  @override
  String get contributionTypeFactEdit => '項目の編集';

  @override
  String get contributionTypeFactAdd => '項目の追加';

  @override
  String get contributionTypeFactTags => '項目タグの変更';

  @override
  String get contributionTypeDeckTags => 'デッキタグの変更';

  @override
  String get contributionTypeTemplateAdd => 'テンプレートの追加';

  @override
  String get contributionTypeFieldRename => '列名の変更';

  @override
  String get contributionTypeDescriptionEdit => '説明の編集';

  @override
  String get contributionTypeReport => '問題の報告';

  @override
  String get contributionTypeOther => 'その他の貢献';

  @override
  String get videoLoadFailed => '動画を読み込めませんでした';

  @override
  String get contributionsInbox => '受信箱';

  @override
  String get contributionsEmpty => '未処理の貢献はありません';

  @override
  String get contributionsAccept => '承認';

  @override
  String contributionsAcceptAll(int count) {
    return 'すべて承認（$count）';
  }

  @override
  String get contributionsAcceptAllConfirmTitle => 'すべて承認しますか？';

  @override
  String contributionsAcceptAllConfirmMessage(int count) {
    return '$count件の貢献を作業コピーに反映しますか？報告はスキップされます。';
  }

  @override
  String contributionsAcceptAllSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件の貢献を承認しました',
      one: '1件の貢献を承認しました',
    );
    return '$_temp0';
  }

  @override
  String contributionsAcceptAllPartial(int sent, int failed) {
    return '$sent件を承認、$failed件が失敗';
  }

  @override
  String contributionsAcceptAllProgress(int done, int total) {
    return '承認中 $done/$total…';
  }

  @override
  String get contributionsDismiss => '却下';

  @override
  String get contributionsMarkFixed => '修正済みにする';

  @override
  String get contributionsImageChanged => '画像を変更';

  @override
  String get contributionsVideoChanged => '動画を変更';

  @override
  String get contributionsDataChanged => 'データを変更';

  @override
  String get myContributions => '自分の貢献';

  @override
  String get myContributionsEmpty =>
      'まだフィードバックはありません。デッキの作者があなたの提案や報告を確認すると、ここに表示されます。';

  @override
  String get myContributionsRecent => '最近のフィードバック';

  @override
  String contributionOutcomeAccepted(String by, String target) {
    return '$by さんが「$target」へのあなたの貢献を採用しました。ありがとうございます！';
  }

  @override
  String contributionOutcomeFixed(String by, String target) {
    return '$by さんが「$target」で報告された問題を修正しました。見つけてくれてありがとうございます！';
  }

  @override
  String contributionOutcomeClosed(String by, String target) {
    return '$by さんが「$target」へのあなたの提案を確認し、現状のままにしました。';
  }

  @override
  String contributionOutcomeReportDismissed(String by, String target) {
    return '$by さんが「$target」で報告された問題を確認し、修正は不要と判断しました。';
  }

  @override
  String get contributionKindTotal => '合計';

  @override
  String get contributionKindNewClips => '新しい音声';

  @override
  String get contributionKindReplacedClips => '差し替えた音声';

  @override
  String get contributionKindTextEdits => 'テキスト修正';

  @override
  String get contributionKindNewFacts => '新しい項目';

  @override
  String get contributionKindQaReviews => 'QA レビュー';

  @override
  String get contributionKindQaFacts => 'QA 項目承認回数';

  @override
  String get contributionKindReports => '修正された報告';

  @override
  String get contributionKindOther => 'その他';

  @override
  String get contributionsAccepted => '貢献を承認しました';

  @override
  String get contributionsUpdated => '貢献の状態を更新しました';

  @override
  String get contributionsLoadMore => 'さらに読み込む';

  @override
  String get contributionsBefore => '変更前';

  @override
  String get contributionsAfter => '変更後';

  @override
  String get contributionsProposed => '提案内容';

  @override
  String get contributionsReported => '報告内容';

  @override
  String get contributionsFields => '列名';

  @override
  String get contributionsDescription => '説明';

  @override
  String get contributionsTags => 'タグ';

  @override
  String get contributionsPlayBefore => '元の音声';

  @override
  String get contributionsPlayAfter => '提案';

  @override
  String get contributionsNoChanges => '現在の項目からの変更はありません';

  @override
  String tagUsageCounts(int decks, int facts) {
    return '$decks デッキ · $facts 項目';
  }

  @override
  String tagFactRefLabel(String deckId, String factId) {
    return 'デッキ $deckId · 項目 $factId';
  }

  @override
  String get pendingOutbox => '貢献';

  @override
  String get pendingOutboxHint => '作者に送れるローカル変更と、この端末から送信済みの記録です。';

  @override
  String pendingTabPending(int count) {
    return '送信待ち（$count）';
  }

  @override
  String pendingTabSent(int count) {
    return '送信済み（$count）';
  }

  @override
  String get pendingEmpty => '送信待ちはありません。インポートしたデッキでカードを編集または追加するとここに表示されます。';

  @override
  String get pendingSentEmpty => 'この端末にはまだ送信済みの記録がありません。';

  @override
  String pendingSelectAll(int count) {
    return 'すべて選択（$count）';
  }

  @override
  String get pendingSendSelected => '選択したものを送信';

  @override
  String pendingSendSelectedCount(int count) {
    return '選択したものを送信（$count）';
  }

  @override
  String get pendingDiscardSelected => '選択したものを破棄';

  @override
  String get pendingClearAll => 'すべてクリア';

  @override
  String get qaMode => '品質チェック';

  @override
  String get qaModeEmpty => 'このデッキに確認できるカードはありません。';

  @override
  String get qaModeFactLoadFailed => 'このカードを読み込めませんでした。';

  @override
  String get qaModeFactsLoadFailed => 'カードを読み込めませんでした。接続を確認して、もう一度お試しください。';

  @override
  String qaModeProgress(int verified, int total) {
    return '確認済み $verified / $total';
  }

  @override
  String get qaVerifiedBadge => 'QA確認済み';

  @override
  String get discoveryContributorsTitle => '貢献者';

  @override
  String get discoveryContributorsShowAll => 'すべて表示';

  @override
  String discoveryContributorsOthers(int count) {
    return 'ほか$count人';
  }

  @override
  String discoveryDetailContributorCount(int count) {
    return '貢献者 $count人';
  }

  @override
  String qaModeVerifiedAspects(int verified, int total) {
    return '確認済み $verified/$total';
  }

  @override
  String qaModeEdited(int count) {
    return '編集 $count';
  }

  @override
  String get qaModeColumnEmpty => 'この列に確認する内容はありません';

  @override
  String get qaModeChooseColumns => '列を選ぶ';

  @override
  String get qaModeChooseColumnsHint =>
      '選んだ列だけがこの品質チェックに表示されます。選択はこのデッキ用に保存されます。';

  @override
  String get qaModeStartWalk => 'QA を開始';

  @override
  String qaModeColumnComplete(String label, int percent) {
    return '$label $percent%';
  }

  @override
  String qaModeColumnPercent(int percent) {
    return '$percent%';
  }

  @override
  String get qaModePrevious => '前へ';

  @override
  String get qaModeSkip => 'スキップ';

  @override
  String get qaModeVerify => '確認済みにする';

  @override
  String get qaModeWalkComplete => 'この列の確認は完了です。ありがとうございます。';

  @override
  String get qaModeDeleteFact => 'カードを削除';

  @override
  String get qaModeDeleteFactTitle => 'このカードを削除しますか？';

  @override
  String get qaModeDeleteFactConfirm => 'このカードと関連するすべての内容（復習履歴を含む）が完全に削除されます。';

  @override
  String get qaModeHideFact => 'カードを非表示';

  @override
  String get qaModeHideFactTitle => 'このカードを非表示にしますか？';

  @override
  String get qaModeHideFactConfirm => 'このカードは復習キューに表示されなくなります。';

  @override
  String get qaModeFactDeleted => 'カードを削除しました';

  @override
  String get qaModeFactHidden => 'カードを非表示にしました';

  @override
  String get qaFlagRecheck => '再確認に回す';

  @override
  String get qaFlagRecheckDone => 'カードを品質チェックに戻しました';

  @override
  String get qaReviewType => 'QAレビュー';

  @override
  String qaReviewSummary(int facts, int aspects) {
    return '$facts件の項目を確認（確認$aspects件）';
  }

  @override
  String get qaReviewSharedNotice => '品質チェックを終了すると、あなたの確認結果はデッキの作成者と共有されます。';

  @override
  String qaReviewSent(int aspects) {
    return '$aspects件の確認を作成者に送りました';
  }

  @override
  String get qaReviewNothingToSend => 'まだ送れる内容がありません。作成者の現在の内容と一致する確認だけを送れます。';

  @override
  String get qaReviewOwnDeck => '自分のデッキなので、あなたの確認はすでに有効です。';

  @override
  String qaReviewAccepted(int signed) {
    return '$signed件の確認を承認しました';
  }

  @override
  String get qaReviewViewFields => '確認内容を見る';

  @override
  String qaReviewPreviewSummary(int ready, int total) {
    return '確認$total件中$ready件が承認可能';
  }

  @override
  String get qaReviewStatusReady => '承認可能';

  @override
  String get qaReviewStatusChanged => '内容が変更済み';

  @override
  String get qaReviewStatusVerified => '確認済み';

  @override
  String get qaReviewStatusRemoved => '項目が削除済み';

  @override
  String get qaReviewAspectText => 'テキスト';

  @override
  String get qaReviewAspectAudio => '音声';

  @override
  String get qaReviewNoFields => 'このリクエストに確認はありません。';

  @override
  String get qaVerifyConfirmTitle => '確認を送信';

  @override
  String qaVerifyConfirmFields(String fields) {
    return '確認する項目：$fields';
  }

  @override
  String get qaEditSubmitted => '編集を作者に送信しました';

  @override
  String pendingSendSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件の貢献を送信しました',
      one: '1件の貢献を送信しました',
    );
    return '$_temp0';
  }

  @override
  String pendingSendPartial(int sent, int failed) {
    return '$sent件を送信しました。$failed件が失敗しました';
  }

  @override
  String pendingDiscarded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件を破棄しました',
      one: '1件を破棄しました',
    );
    return '$_temp0';
  }

  @override
  String pendingCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '送信待ち$count件をクリアしました',
      one: '送信待ち1件をクリアしました',
    );
    return '$_temp0';
  }

  @override
  String pendingSkippedGone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count件はすでに送信済みか削除されています',
      one: '1件はすでに送信済みか削除されています',
    );
    return '$_temp0';
  }

  @override
  String get pendingKindEdit => '項目編集';

  @override
  String get pendingKindAdd => '新規項目';

  @override
  String get pendingKindDeckTags => 'デッキタグ';

  @override
  String get pendingKindFactTags => '項目タグ';

  @override
  String get pendingKindTemplate => 'テンプレート';

  @override
  String get pendingKindFieldRename => '列の変更';

  @override
  String get pendingKindDescription => 'デッキの説明';

  @override
  String get pendingKindReport => '報告';

  @override
  String get pendingNotSubmittable => '送信箱からはまだ送れません';

  @override
  String get forgotPasswordHint => 'アカウントのメールアドレスを入力すると、リセットリンクを送信します。';

  @override
  String get resetPasswordTitle => '新しいパスワードを設定';

  @override
  String get resetPasswordHint => 'アカウントの新しいパスワードを選んでください。';

  @override
  String get resetPasswordSuccess => 'パスワードをリセットしました。ログインしてください。';

  @override
  String get resetPasswordMissingToken => 'リセットリンクがないか、無効です。';

  @override
  String get newPassword => '新しいパスワード';

  @override
  String get verifyEmailTitle => 'メールアドレスを確認';

  @override
  String get verifyEmailContinueOnWeb => 'ウェブで続ける';

  @override
  String get verifyEmailSuccess => 'メールアドレスの確認が完了しました。';

  @override
  String get verifyEmailMissingToken => '確認リンクがないか、無効です。';

  @override
  String get verifyEmailInProgress => 'メールアドレスを確認しています…';

  @override
  String get registerSuccessCheckEmail =>
      'メールを確認して登録を完了してください。リンクを開くとアカウントが作成されます。';

  @override
  String get signupCodeTitle => 'コードを入力';

  @override
  String signupCodeSentTo(String email) {
    return '$email に6桁のコードを送信しました。有効期限は15分です。';
  }

  @override
  String get signupCodeLabel => '6桁のコード';

  @override
  String get signupCodeSubmit => '登録を完了';

  @override
  String get signupCodeResend => '新しいコードを送信';

  @override
  String signupCodeResendIn(int seconds) {
    return '$seconds秒後に再送信できます';
  }

  @override
  String get signupCodeResent => '新しいコードを送信しました。最新のコードを入力してください。';

  @override
  String get signupCodeIncomplete => '6桁すべて入力してください。';

  @override
  String get signupCodeInvalid => 'コードが正しくないか、期限切れです。';

  @override
  String get signupCodeWait => '1分ほど待ってから、もう一度コードを送信してください。';

  @override
  String get emailNotVerified => 'メールアドレスはまだ確認されていません。確認するとデッキの公開や提案の送信ができます。';

  @override
  String get resendVerification => '確認メールを再送信';

  @override
  String get verificationEmailSent => 'メールが未確認の場合、確認リンクを送信しました。';

  @override
  String get authVerifyTokenInvalid => '確認リンクが無効か、期限切れです';

  @override
  String get verifyEmailLinkUsed =>
      'このリンクは使用済みか、期限切れです。確認済みの場合はログインしてください。まだの場合は、もう一度登録してください。';

  @override
  String get emailVerifiedBadge => 'メール確認済み';

  @override
  String get apiTokenRequired => 'トークンが必要です';

  @override
  String get apiServerValidateVerifyToken => '確認トークンを検証できませんでした。もう一度お試しください。';

  @override
  String get apiServerVerifyEmail => 'メールを確認できませんでした。もう一度お試しください。';

  @override
  String get offlineDeckNeedsDownload =>
      'オフライン学習するには、ネットに接続してこのデッキをダウンロードしてください';

  @override
  String get studyLoadFailed => '次のカードを読み込めませんでした';

  @override
  String get offlineSyncOffline => 'オフライン';

  @override
  String get offlineSyncPending => '同期待ち';

  @override
  String get offlineSyncSyncing => '同期中';

  @override
  String get offlineSyncFailed => '同期失敗';

  @override
  String get offlineSyncNeedsLogin => '再ログインが必要です';

  @override
  String get offlineSyncNow => '今すぐ同期';

  @override
  String get logoutPendingSyncMessage => 'まだアップロードされていない学習記録があります。';

  @override
  String get logoutSyncAndLogout => '同期してログアウト';

  @override
  String get logoutKeepAndLogout => '保持してログアウト';

  @override
  String get logoutDiscardAndLogout => '破棄してログアウト';

  @override
  String get logoutSyncIncomplete => '一部の記録をアップロードできませんでした。保持しますか、破棄しますか？';

  @override
  String get offlineSyncRejectedTitle => '学習記録が未アップロードです';

  @override
  String offlineSyncRejectedMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'サーバーが$count件の学習記録を拒否しました。',
      one: 'サーバーが1件の学習記録を拒否しました。',
    );
    return '$_temp0';
  }

  @override
  String get offlineSyncDiscardRejected => '破棄';

  @override
  String get deckAvailableOffline => 'オフラインで利用可能';

  @override
  String get logoutSyncInProgress => '学習記録をアップロード中…';

  @override
  String get deleteAccount => 'アカウントを削除';

  @override
  String get deleteAccountMessage =>
      'アカウント、非公開のデッキ、学習記録が完全に削除されます。公開済みのデッキは、インポートした人が引き続き利用できますが、あなたの名前は表示されません。確認のためパスワードを入力してください。';

  @override
  String get deleteAccountWrongPassword => 'パスワードが正しくありません';

  @override
  String get apiPasswordRequired => 'パスワードを入力してください';

  @override
  String get apiTooManyDeleteAttempts => '試行回数が多すぎます。しばらくしてからもう一度お試しください。';

  @override
  String get emailVerificationRequired =>
      '先にメールアドレスを確認してください。プロフィールからリンクの再送信やアドレスの変更ができます。';

  @override
  String get invalidEmailAddress => 'メールアドレスが無効です';

  @override
  String get changeEmailSame => 'すでにこのメールアドレスを使用しています';

  @override
  String get changeEmail => 'メールアドレスを変更';

  @override
  String changeEmailMessage(String email) {
    return '現在のメールアドレス：$email。新しいアドレスに確認リンクを送ります。リンクを開くまでメールアドレスは変わりません。';
  }

  @override
  String get newEmail => '新しいメールアドレス';

  @override
  String changeEmailSuccess(String email) {
    return '$email に届く確認リンクを開いてください。開くとメールアドレスが変更されます。';
  }

  @override
  String get apiTooManyAttempts => '試行回数が多すぎます。しばらくしてからもう一度お試しください。';

  @override
  String get contributeHelpTitle => 'みんなでデッキを改善';

  @override
  String get contributeHelpMessage =>
      'このデッキを使う人は誰でもカードを修正できます。変更はすぐに自分のコピーに反映され、確認のため作者に送信されます。作者が採用すると、このデッキを使う全員に修正が届きます。';

  @override
  String get contributeHelpGotIt => 'OK';

  @override
  String get reportIssueFixYourself => '自分で修正する';

  @override
  String get factEditContributeNotice => '編集内容は確認のため作者に送信されます。';

  @override
  String get reportIssueFixYourselfHint => '正しい内容がわかりますか？自分で修正すると、作者が確認します。';

  @override
  String get qaVerifiedBadgeExplain => 'すべてのカードは人の手で確認済みです。';

  @override
  String get displayName => '表示名';

  @override
  String displayNameMessage(String username) {
    return '共有したデッキや貢献のクレジットに表示されます。空欄にするとユーザー名 $username が表示されます。';
  }

  @override
  String get displayNameUpdated => '表示名を更新しました';

  @override
  String get apiDisplayNameTaken => 'その表示名はすでに使われています';

  @override
  String get apiDisplayNameLength => '表示名は2〜32文字にしてください';

  @override
  String get apiDisplayNameInvalid => '表示名は @ で始めたり、改行や見えない文字を含めたりできません';

  @override
  String get apiDisplayNameWait => '表示名は 7 日に 1 回だけ変更できます';

  @override
  String get sharedSuggestionsTitle => '確認済みの一致';

  @override
  String get sharedSuggestionsEnable => '信頼できる署名者からの録音と修正を提案する';

  @override
  String sharedSuggestionsSummary(
    int open,
    int accepted,
    int dismissed,
    int withdrawn,
  ) {
    return '未処理 $open · 承認 $accepted · 却下 $dismissed · 取り下げ $withdrawn';
  }

  @override
  String get sharedSuggestionsEmpty => '未処理の提案はありません';

  @override
  String get sharedSuggestionKindAdd => '新しい録音';

  @override
  String get sharedSuggestionKindReplace => 'より良い録音';

  @override
  String get sharedSuggestionKindCorrect => 'テキストの修正';

  @override
  String get sharedSuggestionsBefore => '現在';

  @override
  String get sharedSuggestionsAfter => '提案';

  @override
  String get sharedSuggestionsNoRecording => '録音なし';

  @override
  String sharedSuggestionsUnsigns(String columns) {
    return '承認すると次の列の確認が外れます：$columns';
  }

  @override
  String sharedSuggestionsFrom(String signer, String deck) {
    return '$deck の $signer が確認';
  }

  @override
  String sharedSuggestionsAcceptAll(int count) {
    return 'すべて承認（$count）';
  }

  @override
  String get sharedSuggestionsDismissAll => 'すべて却下';

  @override
  String sharedSuggestionsAccepted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の提案を承認しました',
      zero: '承認する提案はありません',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsRefreshed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の提案は表示後に変更されたため適用されませんでした',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の提案が失敗しました',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の提案は署名者により取り下げられました',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsDismissed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件の提案を却下しました',
      zero: '却下する提案はありませんでした',
    );
    return '$_temp0';
  }

  @override
  String get deckFieldTagLabel => '一致タグ（任意）';

  @override
  String get inboxVerifiedHelp =>
      '信頼できる署名者による、あなたのカードに一致する録音と本文の修正です。承認するまで、ここの内容でカードが変わることはありません。';

  @override
  String get inboxLearnersTitle => '学習者から';

  @override
  String get inboxLearnersHelp =>
      'あなたのデッキをインポートした人からの変更と報告です。変更を承認すると作業コピーが更新され、公開すると共有されます。';

  @override
  String get fieldTagAdd => '+ タグ';

  @override
  String get fieldTagHelp => '本文とタグの両方が同じ場合にのみ、カードが一致します。';

  @override
  String get fieldTagNone => 'タグなし';

  @override
  String get fieldTagInvalid => '英数字とハイフンのみ使えます（例: ja、zh-tw）。';

  @override
  String get fieldTagSearch => '言語を検索またはタグを入力';

  @override
  String fieldTagUse(String tag) {
    return 'タグ「$tag」を使う';
  }

  @override
  String get postponeHeading => '全部復習しなくても大丈夫。\n今日の枚数を選びましょう。';

  @override
  String postponeSummary(int days, int count) {
    return '$days 日間復習していないので、\n$count 枚のカードがたまっています。';
  }

  @override
  String postponeDue(int count) {
    return '$count 枚';
  }

  @override
  String postponeSplit(int reviews, int newCards) {
    return '要復習 $reviews 枚、新規 $newCards 枚';
  }

  @override
  String postponeWholeDeck(String tag) {
    return '「$tag」だけでなく、デッキ全体が対象です。';
  }

  @override
  String get postponeEncouragement => '少しずつ、続けていきましょう。';

  @override
  String postponeApply(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 枚復習する',
      zero: 'すべて後日に回す',
    );
    return '$_temp0';
  }

  @override
  String get postponeFailed => 'カードを後日に回せませんでした。もう一度お試しください。';

  @override
  String get offlineCardsOutdated => 'ネットに接続して、このデッキの復習予定を更新してください';

  @override
  String studyDoneTitle(String name) {
    return '「$name」に期限の来たカードはありません';
  }

  @override
  String studyDoneCardDue(String name) {
    return '「$name」に期限の来たカードがあります';
  }

  @override
  String get studyDoneGoal => 'お疲れさまでした！';

  @override
  String studyDoneAllSeen(String name) {
    return '「$name」のカードをすべて学習しました';
  }

  @override
  String studyDoneNextCard(String duration) {
    return '次のカードの期限まで $duration';
  }

  @override
  String get studyContinue => '続ける';

  @override
  String get studyKeepReviewing => '復習を続ける';

  @override
  String get studyAgain => 'もう一度復習する';

  @override
  String studyAgainAllReviewed(int count) {
    return '$count 枚すべてを一通り復習しました';
  }

  @override
  String studyAgainProgress(int count, int total) {
    return '$total 枚中 $count 枚を確認';
  }

  @override
  String get studyLearnTitle => '新規カードを学習';

  @override
  String studyLearnButton(int count) {
    return '新規カードを $count 枚学習';
  }

  @override
  String studyBatchProgress(int count, int total) {
    return '$count/$total';
  }

  @override
  String get studyStop => 'やめる';

  @override
  String studyRestDue(int count) {
    return 'デッキの残りに要復習が $count 枚あります';
  }

  @override
  String studyRestUnseen(int count) {
    return 'デッキの残りに新規カードが $count 枚あります';
  }

  @override
  String countdownSeconds(int count) {
    return '$count 秒';
  }

  @override
  String countdownMinutes(int count) {
    return '$count 分';
  }

  @override
  String countdownHours(int count) {
    return '$count 時間';
  }

  @override
  String countdownDays(int count) {
    return '$count 日';
  }

  @override
  String get hideCardConfirm => 'このカードは復習キューに表示されなくなります。デッキメニューから再表示できます。';

  @override
  String get hiddenCards => '非表示のカード';

  @override
  String get hiddenCardsHint => 'これらのカードは復習の予定に入りません。';

  @override
  String get hiddenCardsEmpty => '非表示のカードはありません';

  @override
  String get unhideCard => '再表示';

  @override
  String get recentReviews => '最近の復習';

  @override
  String get recentReviewsHint => 'カードをタップすると回答を変更できます。';

  @override
  String get recentReviewsEmpty => 'この端末での最近の復習はありません';

  @override
  String recentReviewAgo(String ago) {
    return '$ago前';
  }

  @override
  String recentReviewSummary(String ago, String interval) {
    return '$ago前 · 次は$interval後';
  }

  @override
  String recentReviewChanged(String ago) {
    return '$ago前 · その後変更あり';
  }

  @override
  String get cardListLoadFailed => 'カードを読み込めませんでした';

  @override
  String get cardListSaveFailed => '変更を保存できませんでした。もう一度お試しください。';
}
