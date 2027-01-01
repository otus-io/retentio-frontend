// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Rete';

  @override
  String appVersionLabel(String appName, String version) {
    return '$appName v$version';
  }

  @override
  String get login => 'Login';

  @override
  String get register => 'Register';

  @override
  String get forgotPassword => 'Forgot Password?';

  @override
  String get password => 'Password';

  @override
  String get loginPageTitle => 'Login';

  @override
  String get loginTagline =>
      'A journey of a thousand miles begins with a single step';

  @override
  String get loginOr => 'or';

  @override
  String get loginBrowseDiscovery => 'Browse public decks';

  @override
  String get registerPageTitle => 'Create Account';

  @override
  String get registerPageSubtitle =>
      'Start building your long-term memory decks';

  @override
  String get email => 'Email';

  @override
  String get confirmPassword => 'Confirm Password';

  @override
  String get pleaseFillAllFields => 'Please fill all fields';

  @override
  String get passwordNotMatch => 'Passwords do not match';

  @override
  String get usernameContainsSpaces => 'Username must not contain whitespace';

  @override
  String get usernameContainsAt => 'Username must not contain @';

  @override
  String get usernameOrEmail => 'Username or email';

  @override
  String get verifyEmailUsernameTaken =>
      'Someone took that username before you opened the link. Please sign up again.';

  @override
  String get verifyEmailAccountExists =>
      'An account with this email already exists. Log in, or use “Forgot password?” on the login screen.';

  @override
  String get usernameLengthInvalid =>
      'Username must be between 2 and 32 characters';

  @override
  String get passwordTooShort => 'Password must be at least 8 characters';

  @override
  String get passwordContainsSpaces => 'Password must not contain whitespace';

  @override
  String get passwordTooLong => 'Password must be at most 64 characters';

  @override
  String get passwordTooManyBytes =>
      'Password is too long when encoded (contains too many multi-byte characters)';

  @override
  String get registerSuccess => 'Register Success';

  @override
  String get loginSuccess => 'Login Success';

  @override
  String get loginFailed => 'Login Failed';

  @override
  String get backToLogin => 'Back to Login';

  @override
  String get resetPassword => 'Reset Password';

  @override
  String get resetPasswordSent =>
      'If an account exists, a reset link has been sent.';

  @override
  String get home => 'Home';

  @override
  String get decks => 'Decks';

  @override
  String get deckListSubtitle => 'Your study collections';

  @override
  String get profile => 'Profile';

  @override
  String get noDecksAvailable => 'No decks available';

  @override
  String get retry => 'Retry';

  @override
  String get words => 'words';

  @override
  String get progress => 'Studied';

  @override
  String get cards => 'cards';

  @override
  String get newCards => 'New';

  @override
  String get reviewedToday => 'Reviewed Today';

  @override
  String get review => 'Review';

  @override
  String get facts => 'Cards';

  @override
  String openDeck(String deckName) {
    return 'Open deck: $deckName';
  }

  @override
  String get logout => 'Logout';

  @override
  String get logoutConfirmTitle => 'Logout';

  @override
  String get logoutConfirmMessage => 'Are you sure you want to logout?';

  @override
  String get cancel => 'Cancel';

  @override
  String get changeLanguage => 'Change Language';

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
  String get changeTheme => 'Change Theme';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeSepia => 'Light';

  @override
  String get totalCards => 'Total';

  @override
  String get dueCards => 'Due';

  @override
  String get todaysDue => 'Due cards';

  @override
  String get noCardsInDeck => 'No cards in this deck';

  @override
  String get startLearning => 'Start Learning';

  @override
  String get allCaughtUp => 'All Caught Up!';

  @override
  String get noCardsForTagFilter => 'No cards with this tag';

  @override
  String noCardsForTagFilterNamed(String tagName) {
    return 'No cards with tag \"$tagName\"';
  }

  @override
  String get clearTagFilter => 'Clear filter';

  @override
  String startLearningDeck(String deckName) {
    return 'Start learning: $deckName';
  }

  @override
  String get showAnswer => 'Show Answer';

  @override
  String get hard => 'Hard';

  @override
  String get good => 'Good';

  @override
  String get easy => 'Easy';

  @override
  String get backToDeck => 'Back to Deck';

  @override
  String get viewCards => 'View';

  @override
  String get learnButton => 'Learn';

  @override
  String get manage => 'Manage';

  @override
  String get createDeck => 'Create Deck';

  @override
  String get createInputDeckName => 'Deck Name';

  @override
  String get createInputDeckDescription => 'Description';

  @override
  String get createInputDeckDescriptionHint =>
      'Describe this deck for people who discover it';

  @override
  String get deckEditorDescriptionRequired => 'Please enter a deck description';

  @override
  String get deckEditorFieldHint => 'e.g. English';

  @override
  String get deckEditorFieldHintSecond => 'e.g. Japanese';

  @override
  String get deckEditorAddFieldTooltip => 'Add column header';

  @override
  String get deckEditorPreview => 'Preview';

  @override
  String get deckCreateAddField => 'Add a column';

  @override
  String get deckEditorRemoveFieldTooltip => 'Remove column header';

  @override
  String get deckEditorNameRequired => 'Please enter a deck name';

  @override
  String get deckEditorMinTwoFields =>
      'Add another column header — at least two columns are required';

  @override
  String get deckEditorFieldNamesRequired => 'Fill in every column header';

  @override
  String get language => 'Language';

  @override
  String get rate => 'Rate';

  @override
  String get cardsPerDay => 'New cards per day';

  @override
  String get discardChangesTitle => 'Discard changes?';

  @override
  String get discardChangesConfirm => 'Discard';

  @override
  String get keepEditing => 'Keep editing';

  @override
  String get increase => 'Increase';

  @override
  String get decrease => 'Decrease';

  @override
  String get slow => 'Slow';

  @override
  String get fast => 'Fast';

  @override
  String get unidirectional => 'Unidirectional';

  @override
  String get bidirectional => 'Bidirectional';

  @override
  String get template => 'Template';

  @override
  String get scaleHint => 'Tap anywhere on the scale';

  @override
  String get noNetworkConnection =>
      'No network connection. Please check your internet settings.';

  @override
  String get reviewAgain => 'Review Again';

  @override
  String get editDeck => 'Edit Deck';

  @override
  String get editFact => 'Edit Card';

  @override
  String get hideCard => 'Hide Card';

  @override
  String get dontShowAgain => 'Don\'t show this again';

  @override
  String get deleteCard => 'Delete Card';

  @override
  String get deleteCardConfirm => 'This card will be deleted.';

  @override
  String get deleteCardFailed => 'Could not delete card';

  @override
  String get deleteDeck => 'Delete Deck';

  @override
  String deleteDeckConfirm(String deckName) {
    return '\"$deckName\" and all of its cards will be permanently deleted.';
  }

  @override
  String get noCardsInThisDeck => 'No cards in this deck';

  @override
  String get save => 'Save';

  @override
  String newCardEveryMinutes(int interval) {
    return 'Introduce a new card every $interval minutes';
  }

  @override
  String get addFact => 'Add card';

  @override
  String get addFactAddRow => 'Add row';

  @override
  String get addFactRemoveRow => 'Remove row';

  @override
  String get addFactFieldNameHint => 'Column name (optional)';

  @override
  String get addFactContentHint => 'Text (optional if you add media)';

  @override
  String get factRubyReadingHint => 'Reading';

  @override
  String get factRubyMenuLabel => 'Ruby';

  @override
  String factRubyReadingDialogTitle(String base) {
    return 'Reading for $base';
  }

  @override
  String get factRubyApply => 'Done';

  @override
  String get addFactAttachImage => 'Image';

  @override
  String get addFactAttachVideo => 'Video';

  @override
  String get addFactAttachAudio => 'Audio';

  @override
  String get addFactClearAttachment => 'Clear';

  @override
  String get addFactAttachMediaTooltip =>
      'Attach image, video, or audio. Long press to remove.';

  @override
  String get addFactGalleryMediaTooltip =>
      'Choose photo or video from your library. Long press to remove.';

  @override
  String get addFactRecordAudioTooltip =>
      'Record audio with the microphone. Tap again to stop and attach. Long press while recording to discard.';

  @override
  String get addFactStopRecordingTooltip =>
      'Stop recording and attach audio to this column';

  @override
  String get addFactRecordingTargetHint => 'Recording…';

  @override
  String get addFactMicPermissionDenied =>
      'Microphone access is required to record audio.';

  @override
  String get addFactRecordingFailed => 'Could not record audio. Try again.';

  @override
  String get addFactSubmit => 'Save card';

  @override
  String get addFactMarkVerified =>
      'I\'ve checked this card (mark as verified)';

  @override
  String get addFactUploadFailed => 'Upload failed. Try again.';

  @override
  String addFactFileTooLarge(int maxMb) {
    return 'File is too large (max $maxMb MB).';
  }

  @override
  String get addFactEntryNeedsContent =>
      'Each row needs text or at least one attachment.';

  @override
  String get addFactFileTypeNotSupported => 'This file type is not supported.';

  @override
  String get addFactFileWrongSlot =>
      'Pick a file that matches this attachment type.';

  @override
  String get addFactFailed => 'Could not add card';

  @override
  String get addFactSuccess => 'Card added';

  @override
  String get addFactSentToAuthor => 'Card added and sent to the author';

  @override
  String get addFactSavedUnsent =>
      'Card added. Couldn\'t send it to the author yet; retry from Contributions.';

  @override
  String get deckTagsSentToAuthor => 'Deck tags sent to the author';

  @override
  String get deckTagsSavedUnsent =>
      'Deck tags saved. Couldn\'t send them to the author yet; retry from Contributions.';

  @override
  String get factEditSavedUnsent =>
      'Edit saved. Couldn\'t send it to the author yet; retry from Contributions.';

  @override
  String get deckDescriptionSentToAuthor =>
      'Description suggestion sent to the author';

  @override
  String get deckDescriptionSavedUnsent =>
      'Couldn\'t send your description suggestion to the author yet; retry from Contributions.';

  @override
  String get deckDescriptionProposeHint =>
      'Suggest a better description; it\'s sent to the author for review';

  @override
  String get deckFieldNamesSentToAuthor =>
      'Column suggestion sent to the author';

  @override
  String get deckFieldNamesSavedUnsent =>
      'Couldn\'t send your column suggestion to the author yet; retry from Contributions.';

  @override
  String addFactFieldFallback(int number) {
    return 'Column $number';
  }

  @override
  String get addFactFieldShortLabel => 'Column';

  @override
  String get addFactPasteFromClipboard => 'Paste from clipboard';

  @override
  String get cardAudioUnavailable => 'Audio unavailable';

  @override
  String get font => 'Font';

  @override
  String get audioAutoplay => 'Autoplay audio';

  @override
  String get audioAutoplayHint =>
      'Turn on the columns whose audio should play by itself when you see a new card or flip it.';

  @override
  String get audioAutoplayOrderHint =>
      'If several are on screen, they play one after another.';

  @override
  String get deckFontSheetTitle => 'Font & ruby';

  @override
  String get deckFontMainSizeLabel => 'Main text size';

  @override
  String get deckFontRubySizeLabel => 'Ruby text size';

  @override
  String get deckFontPreviewCaption => 'Preview';

  @override
  String get deckFontTabFront => 'Front';

  @override
  String get deckFontTabBack => 'Back';

  @override
  String get tags => 'Tags';

  @override
  String get statistics => 'Statistics';

  @override
  String get statisticsAllDecks => 'All decks';

  @override
  String get statisticsDeckFilter => 'Deck';

  @override
  String statisticsDeckCards(String deck) {
    return 'Cards in $deck';
  }

  @override
  String statisticsRangeDays(int count) {
    return '$count days';
  }

  @override
  String get statisticsPeriodReviews => 'Reviews';

  @override
  String get statisticsTodayReviews => 'Today';

  @override
  String get statisticsActiveDays => 'Days active';

  @override
  String get statisticsDailyAverage => 'Per day';

  @override
  String get statisticsDailyActivity => 'By date';

  @override
  String get statisticsWeekdayDistribution => 'By weekday';

  @override
  String statisticsTimezoneNote(String timezone) {
    return 'Time zone: $timezone';
  }

  @override
  String get statisticsLearning => 'Learning';

  @override
  String get statisticsRemembered => 'Mastered';

  @override
  String get statisticsNoDecks => 'Create a deck to see your statistics.';

  @override
  String get statisticsNoActivity => 'No reviews in this time range.';

  @override
  String get statisticsLoadFailed => 'Could not load statistics.';

  @override
  String get statisticsRefreshFailed =>
      'Could not update. Showing earlier data.';

  @override
  String statisticsReviewsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reviews',
      one: '1 review',
    );
    return '$_temp0';
  }

  @override
  String statisticsDailyChartSemantics(String details) {
    return 'Reviews by date: $details';
  }

  @override
  String statisticsWeekdayChartSemantics(String details) {
    return 'Reviews by weekday: $details';
  }

  @override
  String get tagLabel => 'Tag';

  @override
  String get createTag => 'Create tag';

  @override
  String get editTag => 'Edit tag';

  @override
  String get deleteTag => 'Delete tag';

  @override
  String get tagName => 'Tag name';

  @override
  String get tagDescription => 'Description (optional)';

  @override
  String get tagNameHint => 'e.g. Grammar, Verbs…';

  @override
  String get tagNameRequired => 'Please enter a tag name';

  @override
  String get tagCreated => 'Tag created';

  @override
  String get tagUpdated => 'Tag updated';

  @override
  String get tagDeleted => 'Tag deleted';

  @override
  String get tagCreateFailed => 'Could not create tag';

  @override
  String get tagUpdateFailed => 'Could not update tag';

  @override
  String get tagDeleteFailed => 'Could not delete tag';

  @override
  String get tagAlreadyExists => 'A tag with this name already exists';

  @override
  String get tagLimitReached => 'You have reached the maximum of 1000 tags';

  @override
  String get noTags => 'No tags yet';

  @override
  String get manageTags => 'Manage tags';

  @override
  String get tagPickerTitle => 'Select tags';

  @override
  String get tagPickerSearchHint => 'Search tags…';

  @override
  String get tagPickerDone => 'Done';

  @override
  String tagPickerNoMatch(String query) {
    return 'No tags matching \"$query\"';
  }

  @override
  String get tagPickerEmptyHint =>
      'No tags yet. Tap below to create the first one.';

  @override
  String get filterAll => 'All';

  @override
  String get studyTagFilterTitle => 'Study by tag';

  @override
  String get tagFacts => 'Cards';

  @override
  String get noFactsInTag => 'No cards in this tag yet';

  @override
  String get discoveryTab => 'Discover';

  @override
  String get discoverySearchHint => 'Search decks, authors, tags';

  @override
  String get discoveryFilterLatest => 'Latest';

  @override
  String get discoveryFilterFavorites => 'Favorites';

  @override
  String get discoveryEmpty => 'No public decks yet';

  @override
  String get discoveryOffline =>
      'You\'re offline. Your downloaded decks are still ready to study.';

  @override
  String get discoveryFavoritesEmpty => 'No favorited decks';

  @override
  String get discoveryImport => 'Import';

  @override
  String get discoveryImporting => 'Importing…';

  @override
  String get offlineDownloading => 'Downloading for offline study…';

  @override
  String get offlineDownloadFailed => 'Download failed. Tap to retry';

  @override
  String get discoveryImported => 'Imported';

  @override
  String get discoveryGoStudy => 'Go study';

  @override
  String get discoveryImportSuccess => 'Added to your decks';

  @override
  String get discoveryFavorite => 'Favorite';

  @override
  String get shareDeckLink => 'Share link';

  @override
  String get deckLinkCopied => 'Link copied';

  @override
  String get discoveryUnfavorite => 'Unfavorite';

  @override
  String discoveryYearsAgo(int count) {
    return 'Updated ${count}y ago';
  }

  @override
  String discoveryMonthsAgo(int count) {
    return 'Updated ${count}mo ago';
  }

  @override
  String discoveryDaysAgo(int count) {
    return 'Updated ${count}d ago';
  }

  @override
  String discoveryHoursAgo(int count) {
    return 'Updated ${count}h ago';
  }

  @override
  String get discoveryJustNow => 'Updated just now';

  @override
  String get discoveryDeckUnavailable => 'Unavailable';

  @override
  String discoveryCardSemantics(String name, String factCount, String owner) {
    return '$name, $factCount, by $owner';
  }

  @override
  String get discoveryImportedBadgeSemantics => 'Imported to my decks';

  @override
  String get discoveryUnavailableBadgeSemantics => 'This deck is unavailable';

  @override
  String discoveryLoginToAccessTab(String tabLabel) {
    return 'Log in to access $tabLabel.';
  }

  @override
  String get deckOptionsTooltip => 'Deck options';

  @override
  String get discoveryNotFound => 'Deck not found or no longer available';

  @override
  String get discoveryImportSelf => 'You can\'t import your own deck';

  @override
  String get discoveryImportDuplicate => 'Already imported this deck';

  @override
  String get discoveryImportFailed => 'Import failed. Please try again.';

  @override
  String get discoveryLoginToImport => 'Sign in to import';

  @override
  String get discoveryLoginRequiredTitle => 'You\'re not logged in';

  @override
  String get discoveryRetry => 'Retry';

  @override
  String get publishDeck => 'Publish Deck';

  @override
  String get publishDeckHint =>
      'Once published, others can discover and import your deck in the Discovery tab.';

  @override
  String get publishDeckAction => 'Publish';

  @override
  String get publishingDeck => 'Publishing…';

  @override
  String get publishDeckSuccess => 'Published!';

  @override
  String get publishDeckFailed => 'Failed to publish. Please try again.';

  @override
  String get publishDeckAlreadyPublished => 'Published';

  @override
  String get publishDeckUpdate => 'Publish Changes';

  @override
  String get errorUnknown => 'An unexpected error occurred';

  @override
  String get authInvalidCredentials => 'Invalid username or password';

  @override
  String get authUsernameAlreadyExists => 'Username is already taken';

  @override
  String get authEmailAlreadyInUse => 'Email is already in use';

  @override
  String get authSessionExpired => 'Session expired. Please log in again.';

  @override
  String get authTokenRequired => 'Please log in to continue';

  @override
  String get authResetTokenInvalid => 'Reset link is invalid or expired';

  @override
  String get errorLoginFailed => 'Login failed. Please try again.';

  @override
  String get errorRegisterFailed => 'Registration failed. Please try again.';

  @override
  String get errorPublishedDeckCannotDelete =>
      'Published decks cannot be deleted';

  @override
  String get errorNoChangesToPublish => 'No changes to publish';

  @override
  String get errorSourceDeckNotImportable =>
      'This deck is not available for import';

  @override
  String get errorCannotImportImportedDeck =>
      'Cannot re-import an already imported deck';

  @override
  String get errorSourceDeckNotPublished =>
      'This deck has not been published yet';

  @override
  String get errorCannotModifyImportedDeck =>
      'Imported decks cannot be modified';

  @override
  String get discoveryDetailFields => 'Columns';

  @override
  String get discoveryDetailDescription => 'Description';

  @override
  String discoveryDetailFactCount(int count) {
    return '$count cards';
  }

  @override
  String discoveryDetailImportCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count imports',
      one: '1 import',
    );
    return '$_temp0';
  }

  @override
  String get imageLoadFailed => 'Load failed';

  @override
  String get homeDailyGoal => 'Daily Goal';

  @override
  String get homeLearningPath => 'Learning Path';

  @override
  String get homeToday => 'Today';

  @override
  String get homeTodayFocus => 'Today Focus';

  @override
  String get homeTodayFocusText =>
      'Finish one review round first, then add new cards from your study notes.';

  @override
  String get apiUserNotFound => 'User not found';

  @override
  String get apiInvalidRequestPayload => 'Invalid request. Please try again.';

  @override
  String get apiDeckNotFound => 'Deck not found';

  @override
  String get apiNotAuthorizedAccessDeck =>
      'You are not allowed to access this deck';

  @override
  String get apiNotAuthorizedModifyDeck =>
      'You are not allowed to modify this deck';

  @override
  String get apiNotAuthorizedDeleteDeck =>
      'You are not allowed to delete this deck';

  @override
  String get apiNotAuthorized => 'You are not authorized';

  @override
  String get apiServerRetrieveDeck => 'Could not load deck. Please try again.';

  @override
  String get apiServerParseDeck => 'Deck data is corrupted. Please try again.';

  @override
  String get apiRegisterFieldsRequired =>
      'Username, password, and email are required';

  @override
  String get apiLoginFieldsRequired => 'Username and password are required';

  @override
  String get apiServerCheckUsername =>
      'Could not verify username. Please try again.';

  @override
  String get apiServerCheckEmail => 'Could not verify email. Please try again.';

  @override
  String get apiServerHashPassword =>
      'Could not process password. Please try again.';

  @override
  String get apiServerSerializeUser =>
      'Could not save user data. Please try again.';

  @override
  String get apiServerCreateUser =>
      'Could not create account. Please try again.';

  @override
  String get apiServerRetrieveUser =>
      'Could not load user data. Please try again.';

  @override
  String get apiServerParseUser => 'User data is corrupted. Please try again.';

  @override
  String get apiServerGenerateToken => 'Could not sign in. Please try again.';

  @override
  String get apiServerLogout => 'Could not log out. Please try again.';

  @override
  String get apiEmailRequired => 'Email is required';

  @override
  String get apiEmailPasswordRequired => 'Email and password are required';

  @override
  String get apiServerGenerateResetToken =>
      'Could not send reset email. Please try again.';

  @override
  String get apiServerStoreResetToken =>
      'Could not process reset request. Please try again.';

  @override
  String get apiResetFieldsRequired =>
      'Reset token and new password are required';

  @override
  String get apiServerValidateResetToken =>
      'Could not validate reset link. Please try again.';

  @override
  String get apiServerResetPassword =>
      'Could not reset password. Please try again.';

  @override
  String get apiServerRetrieveProfile =>
      'Could not load profile. Please try again.';

  @override
  String get apiDeckNameRequired => 'Deck name is required';

  @override
  String get apiDeckFieldsRequired => 'At least one column name is required';

  @override
  String get apiDeckFieldNameEmpty => 'Each column name must be non-empty';

  @override
  String get apiDeckRateRequired =>
      'Daily new-card rate must be between 1 and 1000';

  @override
  String get apiTagsOrTagIds => 'Provide either tags or tag IDs, not both';

  @override
  String get apiDeckDescriptionInvalidChars =>
      'Deck description contains invalid characters';

  @override
  String get apiDeckDescriptionTooLong =>
      'Deck description must be at most 500 characters';

  @override
  String get apiTagIdRequired => 'Tag ID is required';

  @override
  String get apiMaxTagsPerDeck => 'Maximum tags per deck reached';

  @override
  String get apiTagNameRequired => 'Tag name is required';

  @override
  String get apiTagNameInvalidChars => 'Tag name contains invalid characters';

  @override
  String get apiTagNameTooLong => 'Tag name is too long (max 50 characters)';

  @override
  String get apiTagNotFound => 'Tag not found';

  @override
  String get apiServerResolveDeckTags =>
      'Could not resolve deck tags. Please try again.';

  @override
  String get apiServerGenerateDeckId =>
      'Could not create deck. Please try again.';

  @override
  String get apiServerMarshalDeck => 'Could not save deck. Please try again.';

  @override
  String get apiServerCreateDeck => 'Could not create deck. Please try again.';

  @override
  String get apiServerPrepareDeckMedia =>
      'Could not prepare media storage. Please try again.';

  @override
  String get apiDeckRateRange =>
      'Daily new-card rate must be between 1 and 1000';

  @override
  String get apiInvalidVisibility => 'Invalid visibility setting';

  @override
  String get apiCannotChangeVisibilityAfterPublish =>
      'Cannot change visibility after publishing';

  @override
  String get apiCannotChangeVisibilityImported =>
      'Cannot change visibility on an imported deck';

  @override
  String get apiCannotChangeFieldsImported =>
      'Cannot change columns on an imported deck';

  @override
  String get apiCannotChangeNameImported =>
      'Cannot change name on an imported deck';

  @override
  String get apiCannotChangeDescriptionImported =>
      'Cannot change description on an imported deck';

  @override
  String get apiImportedDeckRateRequired =>
      'Daily new-card rate is required for imported deck updates';

  @override
  String get apiServerSerializeDeck => 'Could not save deck. Please try again.';

  @override
  String get apiServerLoadCards => 'Could not load cards. Please try again.';

  @override
  String get apiServerRescheduleCards =>
      'Could not reschedule cards. Please try again.';

  @override
  String get apiServerUpdateDeckCards =>
      'Could not update deck. Please try again.';

  @override
  String get apiServerUpdateDeck => 'Could not update deck. Please try again.';

  @override
  String get apiServerLoadFactsDelete =>
      'Could not delete deck. Please try again.';

  @override
  String get apiServerCleanupTags => 'Could not delete deck. Please try again.';

  @override
  String get apiServerDeleteDeck => 'Could not delete deck. Please try again.';

  @override
  String get apiServerRevokeMediaGrants =>
      'Could not delete deck. Please try again.';

  @override
  String get apiServerRetrieveDecks =>
      'Could not load decks. Please try again.';

  @override
  String get apiServerRetrieveDeckData =>
      'Could not load deck. Please try again.';

  @override
  String get apiServerListCatalog =>
      'Could not load catalog. Please try again.';

  @override
  String get apiServerLoadCatalogDeck =>
      'Could not load deck details. Please try again.';

  @override
  String get apiFirstPublishPublic =>
      'First publish requires public visibility';

  @override
  String get apiCannotPublishImported => 'Imported decks cannot be published';

  @override
  String get apiSourceDeckIdRequired => 'Source deck ID is required';

  @override
  String get apiMaxFactTagsPerDeck => 'Maximum card tags per deck reached';

  @override
  String get apiUpdatesImportedOnly =>
      'Updates are only available for imported decks';

  @override
  String get apiNotImportedDeck => 'This is not an imported deck';

  @override
  String get apiSourceDeckMissing => 'Source deck is missing';

  @override
  String get apiFactsArrayRequired => 'Cards are required';

  @override
  String get apiInvalidFactOperation =>
      'Invalid operation. Supported: append, prepend, shuffle, spread.';

  @override
  String get apiDeckRateMinForFacts =>
      'Set the daily new-card rate to at least 1 before adding cards';

  @override
  String get apiAtLeastOneFact => 'At least one card is required';

  @override
  String get apiTemplateInvalid => 'Card template is invalid';

  @override
  String get apiEntryContentRequired =>
      'Each entry needs text, audio, image, video, or JSON';

  @override
  String get apiFactNotFound => 'Card not found';

  @override
  String get apiServerAddFacts => 'Could not add cards. Please try again.';

  @override
  String get apiServerMergeFacts => 'Could not add cards. Please try again.';

  @override
  String get apiServerSerializeFact => 'Could not save card. Please try again.';

  @override
  String get apiServerRebuildTemplate =>
      'Could not update card. Please try again.';

  @override
  String get apiServerRetrieveCards =>
      'Could not load cards. Please try again.';

  @override
  String get apiServerSerializeCard => 'Could not save card. Please try again.';

  @override
  String get apiServerUpdateFact => 'Could not update card. Please try again.';

  @override
  String get apiServerRemoveFactTags =>
      'Could not update card. Please try again.';

  @override
  String get apiServerRemoveFact => 'Could not remove card. Please try again.';

  @override
  String get apiServerDeleteFact => 'Could not delete card. Please try again.';

  @override
  String get apiServerRetrieveFacts =>
      'Could not load cards. Please try again.';

  @override
  String get apiServerRetrieveFactTags =>
      'Could not load card tags. Please try again.';

  @override
  String get apiServerCheckFact => 'Could not verify card. Please try again.';

  @override
  String get apiInvalidUsedOnFilter => 'Invalid filter value';

  @override
  String get apiUsedOnRequired => 'Filter type is required when deck ID is set';

  @override
  String get apiDeckIdRequiredForFact => 'Deck ID is required for card filter';

  @override
  String get apiServerRetrieveTags => 'Could not load tags. Please try again.';

  @override
  String get apiServerCheckTags => 'Could not verify tags. Please try again.';

  @override
  String get apiServerCheckTagName =>
      'Could not verify tag name. Please try again.';

  @override
  String get apiServerGenerateTagId =>
      'Could not create tag. Please try again.';

  @override
  String get apiServerCreateTag => 'Could not create tag. Please try again.';

  @override
  String get apiServerSerializeTag => 'Could not save tag. Please try again.';

  @override
  String get apiServerSaveTag => 'Could not save tag. Please try again.';

  @override
  String get apiServerAssociateTag => 'Could not add tag. Please try again.';

  @override
  String get apiServerRemoveTag => 'Could not remove tag. Please try again.';

  @override
  String get apiServerLoadTags => 'Could not load tags. Please try again.';

  @override
  String get apiFactIdRequired => 'Card ID is required';

  @override
  String get apiTemplateRequired => 'Card template is required';

  @override
  String get apiTemplateExists => 'A template already exists for this card';

  @override
  String get apiCardNotFound => 'Card not found';

  @override
  String get apiCardIdRequired => 'Card ID is required';

  @override
  String get apiCardIdEmpty => 'Card ID must not be empty';

  @override
  String get apiIntervalOrHiddenRequired =>
      'Include either interval or hidden field';

  @override
  String get apiIntervalAndHiddenConflict =>
      'Cannot send both interval and hidden in one request';

  @override
  String get apiLastReviewRequired =>
      'last_review is required with interval updates';

  @override
  String get apiLastReviewIntervalOnly =>
      'last_review is only valid with interval updates';

  @override
  String get apiLastReviewNumeric =>
      'last_review must be a numeric Unix timestamp';

  @override
  String get apiLastReviewWhole =>
      'last_review must be a whole-number Unix timestamp';

  @override
  String get apiLastReviewPositive =>
      'last_review must be a positive Unix timestamp';

  @override
  String get apiIntervalNumeric => 'interval must be a number';

  @override
  String get apiIntervalPositive => 'interval must be a positive number';

  @override
  String get apiHiddenBoolean => 'hidden must be true or false';

  @override
  String get apiUnsupportedCardOperation =>
      'Supported operations: interval, visibility';

  @override
  String get apiCardTemplateInvalidForFact => 'Invalid template for this card';

  @override
  String get apiServerUpdateCardRedis =>
      'Could not update card. Please try again.';

  @override
  String get apiServerCheckCardMembership =>
      'Could not verify card. Please try again.';

  @override
  String get apiServerParseCard => 'Card data is corrupted. Please try again.';

  @override
  String get apiServerUpdateCard => 'Could not update card. Please try again.';

  @override
  String get apiServerCheckCard => 'Could not verify card. Please try again.';

  @override
  String get apiServerDeleteCard => 'Could not delete card. Please try again.';

  @override
  String get apiServerGenerateCardId =>
      'Could not create card. Please try again.';

  @override
  String get apiServerMergeCard => 'Could not add card. Please try again.';

  @override
  String get apiServerAddCard => 'Could not add card. Please try again.';

  @override
  String get apiServerParseFact => 'Card data is corrupted. Please try again.';

  @override
  String get apiInvalidMultipart => 'Invalid file upload';

  @override
  String get apiMissingFileField => 'No file selected or file field is invalid';

  @override
  String get apiMediaDeckIdRequired => 'Deck ID is required for media upload';

  @override
  String get apiClientIdInUse => 'Upload ID already in use. Please retry.';

  @override
  String get apiFileTooLarge => 'File is too large';

  @override
  String get apiUnsupportedMediaType => 'Unsupported file type';

  @override
  String get apiInvalidJsonDocument => 'Invalid JSON file';

  @override
  String get apiMediaStorageNotConfigured => 'Media storage is not available';

  @override
  String get apiFailedCheckClientId => 'Upload failed. Please try again.';

  @override
  String get apiFailedVerifyDeck => 'Could not verify deck. Please try again.';

  @override
  String get apiFailedReadFile => 'Could not read file. Please try again.';

  @override
  String get apiFailedGenerateId => 'Upload failed. Please try again.';

  @override
  String get apiFailedPrepareMedia => 'Upload failed. Please try again.';

  @override
  String get apiFailedStoreFile => 'Could not save file. Please try again.';

  @override
  String get apiFailedSaveMetadata =>
      'Could not save file info. Please try again.';

  @override
  String get apiMediaVersionRequired =>
      'Version parameter is required for this media';

  @override
  String get apiAccessDenied => 'Access denied';

  @override
  String get apiMediaNotFound => 'Media not found';

  @override
  String get apiMediaFileNotFound => 'Media file not found';

  @override
  String get apiFailedListMedia => 'Could not load media. Please try again.';

  @override
  String get apiFailedLoadMedia => 'Could not load media. Please try again.';

  @override
  String get apiFeedbackImportedOnly =>
      'Contributions are only available on imported decks';

  @override
  String get apiFeedbackSourceNotPublished => 'Source deck is not published';

  @override
  String get apiFeedbackMessageLength => 'Message must be 1–2000 characters';

  @override
  String get apiEntryIndexOutOfRange => 'Entry index is out of range';

  @override
  String get apiProposedEntriesContent => 'Proposed entries must have content';

  @override
  String get apiProposedEntriesLength =>
      'Proposed entries must match the card\'s columns';

  @override
  String get apiProposedEntriesDiffer =>
      'Proposed entries must differ from the original';

  @override
  String get apiFactNotInSnapshot => 'Card is not in the pinned snapshot';

  @override
  String get apiFeedbackDeckNotFound => 'Deck not found';

  @override
  String get apiFeedbackFactNotFound => 'Card not found';

  @override
  String get apiFeedbackDailyLimit =>
      'Daily contribution limit reached. Try again tomorrow.';

  @override
  String get apiServerSubmitFeedback =>
      'Could not submit feedback. Please try again.';

  @override
  String get apiFeedbackInboxSourceOnly =>
      'Contribution inbox is only available on source decks';

  @override
  String get apiServerListFeedback =>
      'Could not load feedback. Please try again.';

  @override
  String get apiInvalidFeedbackStatus => 'Invalid feedback status';

  @override
  String get apiFeedbackNotFound => 'Contribution not found';

  @override
  String get apiServerUpdateFeedback =>
      'Could not update feedback. Please try again.';

  @override
  String get apiProposedEntriesRequiredAccept =>
      'Proposed entries are required to accept feedback';

  @override
  String get apiFactNotOnSourceDeck => 'Card not found on source deck';

  @override
  String get apiReportCannotBeAccepted => 'Report cannot be accepted';

  @override
  String get apiServerAcceptFeedback =>
      'Could not accept feedback. Please try again.';

  @override
  String get apiBadCertificate => 'Secure connection failed';

  @override
  String get apiBadResponse => 'Unexpected server response';

  @override
  String get apiRequestCancel => 'Request was cancelled';

  @override
  String get apiUnknownError => 'An unexpected error occurred';

  @override
  String get errorServerError =>
      'Something went wrong. Please try again later.';

  @override
  String apiFactEntryRequired(int index) {
    return 'Card $index: at least one entry is required';
  }

  @override
  String apiFactEntryContent(int index) {
    return 'Card $index: each entry needs text, audio, image, video, or JSON';
  }

  @override
  String get apiInvalidTemplate => 'Invalid template for this card';

  @override
  String apiNegativeInterval(String factId) {
    return 'Something went wrong with this card. Try removing entry $factId.';
  }

  @override
  String apiUnsupportedMediaMime(String mime) {
    return 'Unsupported file type: $mime';
  }

  @override
  String get apiInvalidTargetVersion => 'Invalid target version';

  @override
  String get errorSubmitCardFailed =>
      'Could not save card progress. Please try again.';

  @override
  String get deckCheckUpdates => 'Check updates';

  @override
  String get deckSyncNow => 'Update deck';

  @override
  String get deckUpToDate => 'Already up to date';

  @override
  String get deckSyncSuccess => 'Deck updated';

  @override
  String deckUpdatesVersion(int source, int latest) {
    return 'Current v$source -> latest v$latest';
  }

  @override
  String deckUpdatesCounts(int added, int edited, int removed, int media) {
    return 'Added $added, edited $edited, removed $removed, media changes $media';
  }

  @override
  String get feedbackSubmit => 'Submit feedback';

  @override
  String get feedbackMessageHint => 'Describe the issue for this card';

  @override
  String get feedbackMessageRequired => 'Please enter feedback message';

  @override
  String get feedbackSubmitSuccess => 'Feedback submitted';

  @override
  String get reportIssue => 'Report issue';

  @override
  String get reportIssueCategory => 'Issue type';

  @override
  String get reportIssueAudio => 'Audio';

  @override
  String get reportIssueContent => 'Content';

  @override
  String get reportIssueOther => 'Other';

  @override
  String get reportIssueDetailsHint => 'Add details (optional)';

  @override
  String get reportIssueOtherHint => 'Describe the issue';

  @override
  String get reportIssueDetailsRequired => 'Please describe the issue';

  @override
  String get reportIssueSubmit => 'Submit';

  @override
  String get reportIssueSuccess => 'Issue reported';

  @override
  String get factEditNoEntries => 'This card has no content';

  @override
  String deckUpdatesAddedSection(int entries, int cards) {
    String _temp0 = intl.Intl.pluralLogic(
      entries,
      locale: localeName,
      other: '$entries entries',
      one: '1 entry',
    );
    String _temp1 = intl.Intl.pluralLogic(
      cards,
      locale: localeName,
      other: '$cards cards',
      one: '1 card',
    );
    return 'Added: $_temp0 ($_temp1)';
  }

  @override
  String deckUpdatesRemovedSection(int entries, int cards) {
    String _temp0 = intl.Intl.pluralLogic(
      entries,
      locale: localeName,
      other: '$entries entries',
      one: '1 entry',
    );
    String _temp1 = intl.Intl.pluralLogic(
      cards,
      locale: localeName,
      other: '$cards cards',
      one: '1 card',
    );
    return 'Removed: $_temp0 ($_temp1)';
  }

  @override
  String deckUpdatesEditedSection(int entries, int cards) {
    String _temp0 = intl.Intl.pluralLogic(
      entries,
      locale: localeName,
      other: '$entries entries',
      one: '1 entry',
    );
    String _temp1 = intl.Intl.pluralLogic(
      cards,
      locale: localeName,
      other: '$cards cards',
      one: '1 card',
    );
    return 'Edited: $_temp0 ($_temp1)';
  }

  @override
  String deckUpdatesMediaSection(int count) {
    return 'Media changes ($count)';
  }

  @override
  String deckUpdatesTemplatesSection(int count) {
    return 'Card template changes ($count)';
  }

  @override
  String get deckUpdatesDescriptionSection => 'Description changed';

  @override
  String get deckUpdatesAccept => 'Accept';

  @override
  String get deckUpdatesKeepLocal => 'Reject';

  @override
  String get deckUpdatesAligned => 'aligned';

  @override
  String get deckUpdatesLocalOverlay => 'local overlay';

  @override
  String get deckUpdatesKeepHint => 'has local overlay';

  @override
  String get deckUpdatesAcceptHint => 'default accept';

  @override
  String get deckUpdatesBefore => 'Before update';

  @override
  String get deckUpdatesAfter => 'After update';

  @override
  String get deckUpdatesReviewChanges => 'Review changes';

  @override
  String get deckUpdatesHideReview => 'Hide review';

  @override
  String get contributeFactEdit => 'Submit edit to author';

  @override
  String get contributeFactEditSuccess => 'Edit submitted to author';

  @override
  String get contributeFactTags => 'Submit tag changes';

  @override
  String get contributeFactTagsSuccess => 'Tag changes submitted';

  @override
  String get contributeNoTagChanges => 'Change tags before submitting';

  @override
  String get contributeOptionalMessageHint => 'Optional message for the author';

  @override
  String get contributionTypeFactEdit => 'fact edit';

  @override
  String get contributionTypeFactAdd => 'fact add';

  @override
  String get contributionTypeFactTags => 'fact tag update';

  @override
  String get contributionTypeDeckTags => 'deck tag update';

  @override
  String get contributionTypeTemplateAdd => 'template add';

  @override
  String get contributionTypeFieldRename => 'field rename';

  @override
  String get contributionTypeDescriptionEdit => 'description edit';

  @override
  String get contributionTypeReport => 'report';

  @override
  String get contributionTypeOther => 'Contribution';

  @override
  String get videoLoadFailed => 'Couldn\'t load video';

  @override
  String get contributionsInbox => 'Inbox';

  @override
  String get contributionsEmpty => 'No open contributions';

  @override
  String get contributionsAccept => 'Accept';

  @override
  String contributionsAcceptAll(int count) {
    return 'Accept all ($count)';
  }

  @override
  String get contributionsAcceptAllConfirmTitle => 'Accept all?';

  @override
  String contributionsAcceptAllConfirmMessage(int count) {
    return 'Accept $count contributions into your working copy? Reports are skipped.';
  }

  @override
  String contributionsAcceptAllSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Accepted $count contributions',
      one: 'Accepted 1 contribution',
    );
    return '$_temp0';
  }

  @override
  String contributionsAcceptAllPartial(int sent, int failed) {
    return 'Accepted $sent; $failed failed';
  }

  @override
  String contributionsAcceptAllProgress(int done, int total) {
    return 'Accepting $done of $total…';
  }

  @override
  String get contributionsDismiss => 'Dismiss';

  @override
  String get contributionsMarkFixed => 'Mark fixed';

  @override
  String get contributionsImageChanged => 'Image changed';

  @override
  String get contributionsVideoChanged => 'Video changed';

  @override
  String get contributionsDataChanged => 'Data changed';

  @override
  String get myContributions => 'My contributions';

  @override
  String get myContributionsEmpty =>
      'No feedback yet. When a deck author reviews your suggestions or reports, you\'ll see it here.';

  @override
  String get myContributionsRecent => 'Recent feedback';

  @override
  String contributionOutcomeAccepted(String by, String target) {
    return '$by accepted your contribution to “$target”. Thank you!';
  }

  @override
  String contributionOutcomeFixed(String by, String target) {
    return '$by fixed the problem you reported on “$target”. Thanks for catching it!';
  }

  @override
  String contributionOutcomeClosed(String by, String target) {
    return '$by reviewed your suggestion on “$target” and kept it as is.';
  }

  @override
  String contributionOutcomeReportDismissed(String by, String target) {
    return '$by checked the problem you reported on “$target” and found no change was needed.';
  }

  @override
  String get contributionKindTotal => 'Total';

  @override
  String get contributionKindNewClips => 'New clips';

  @override
  String get contributionKindReplacedClips => 'Replaced clips';

  @override
  String get contributionKindTextEdits => 'Text edits';

  @override
  String get contributionKindNewFacts => 'New entries';

  @override
  String get contributionKindQaReviews => 'QA reviews';

  @override
  String get contributionKindQaFacts => 'QA entry sign-offs';

  @override
  String get contributionKindReports => 'Fixed reports';

  @override
  String get contributionKindOther => 'Other';

  @override
  String get contributionsAccepted => 'Contribution accepted';

  @override
  String get contributionsUpdated => 'Contribution updated';

  @override
  String get contributionsLoadMore => 'Load more';

  @override
  String get contributionsBefore => 'Before';

  @override
  String get contributionsAfter => 'After';

  @override
  String get contributionsProposed => 'Proposed';

  @override
  String get contributionsReported => 'Reported';

  @override
  String get contributionsFields => 'Columns';

  @override
  String get contributionsDescription => 'Description';

  @override
  String get contributionsTags => 'Tags';

  @override
  String get contributionsPlayBefore => 'Original';

  @override
  String get contributionsPlayAfter => 'Proposed';

  @override
  String get contributionsNoChanges => 'No changes to the current entry';

  @override
  String tagUsageCounts(int decks, int facts) {
    return '$decks decks · $facts entries';
  }

  @override
  String tagFactRefLabel(String deckId, String factId) {
    return 'Deck $deckId · Entry $factId';
  }

  @override
  String get pendingOutbox => 'Contributions';

  @override
  String get pendingOutboxHint =>
      'Local changes ready to send to the author, plus what you already sent from this device.';

  @override
  String pendingTabPending(int count) {
    return 'Pending ($count)';
  }

  @override
  String pendingTabSent(int count) {
    return 'Sent ($count)';
  }

  @override
  String get pendingEmpty =>
      'Nothing pending. Edit or add cards on this imported deck — they show up here until you send them.';

  @override
  String get pendingSentEmpty =>
      'No sent contributions stored on this device yet.';

  @override
  String pendingSelectAll(int count) {
    return 'Select all ($count)';
  }

  @override
  String get pendingSendSelected => 'Send selected';

  @override
  String pendingSendSelectedCount(int count) {
    return 'Send selected ($count)';
  }

  @override
  String get pendingDiscardSelected => 'Discard selected';

  @override
  String get pendingClearAll => 'Clear all';

  @override
  String get qaMode => 'Quality Check';

  @override
  String get qaModeEmpty => 'This deck has no cards to review.';

  @override
  String get qaModeFactLoadFailed => 'Could not load this card.';

  @override
  String get qaModeFactsLoadFailed =>
      'Could not load cards. Check your connection and try again.';

  @override
  String qaModeProgress(int verified, int total) {
    return '$verified / $total verified';
  }

  @override
  String get qaVerifiedBadge => 'Fully QA-verified';

  @override
  String get discoveryContributorsTitle => 'Contributors';

  @override
  String get discoveryContributorsShowAll => 'Show all';

  @override
  String discoveryContributorsOthers(int count) {
    return '+$count more';
  }

  @override
  String discoveryDetailContributorCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count contributors',
      one: '1 contributor',
    );
    return '$_temp0';
  }

  @override
  String qaModeVerifiedAspects(int verified, int total) {
    return 'Verified $verified/$total';
  }

  @override
  String qaModeEdited(int count) {
    return 'Edited $count';
  }

  @override
  String get qaModeColumnEmpty => 'Nothing to verify in this column';

  @override
  String get qaModeChooseColumns => 'Choose columns';

  @override
  String get qaModeChooseColumnsHint =>
      'Only selected columns appear during this quality check. Your choice is remembered for this deck.';

  @override
  String get qaModeStartWalk => 'Start QA';

  @override
  String qaModeColumnComplete(String label, int percent) {
    return '$label $percent%';
  }

  @override
  String qaModeColumnPercent(int percent) {
    return '$percent%';
  }

  @override
  String get qaModePrevious => 'Previous';

  @override
  String get qaModeSkip => 'Skip';

  @override
  String get qaModeVerify => 'Verified';

  @override
  String get qaModeWalkComplete =>
      'You\'re done with these columns. Thank you.';

  @override
  String get qaModeDeleteFact => 'Delete card';

  @override
  String get qaModeDeleteFactTitle => 'Delete this card?';

  @override
  String get qaModeDeleteFactConfirm =>
      'This card and everything linked to it, including its review history, will be permanently deleted.';

  @override
  String get qaModeHideFact => 'Hide card';

  @override
  String get qaModeHideFactTitle => 'Hide this card?';

  @override
  String get qaModeHideFactConfirm =>
      'This card won\'t show up in your review queue anymore.';

  @override
  String get qaModeFactDeleted => 'Card deleted';

  @override
  String get qaModeFactHidden => 'Card hidden';

  @override
  String get qaFlagRecheck => 'Flag for recheck';

  @override
  String get qaFlagRecheckDone => 'Card is back in Quality Check';

  @override
  String get qaReviewType => 'QA review';

  @override
  String qaReviewSummary(int facts, int aspects) {
    String _temp0 = intl.Intl.pluralLogic(
      facts,
      locale: localeName,
      other: 'Verified $facts entries',
      one: 'Verified 1 entry',
    );
    String _temp1 = intl.Intl.pluralLogic(
      aspects,
      locale: localeName,
      other: '$aspects checks',
      one: '1 check',
    );
    return '$_temp0 ($_temp1)';
  }

  @override
  String get qaReviewSharedNotice =>
      'Your sign-offs are shared with the deck author when you leave Quality Check.';

  @override
  String qaReviewSent(int aspects) {
    String _temp0 = intl.Intl.pluralLogic(
      aspects,
      locale: localeName,
      other: 'Sent $aspects checks to the author',
      one: 'Sent 1 check to the author',
    );
    return '$_temp0';
  }

  @override
  String get qaReviewNothingToSend =>
      'Nothing to send yet. Only checks that still match the author\'s version can be sent.';

  @override
  String get qaReviewOwnDeck =>
      'This is your own deck, so your sign-offs already count.';

  @override
  String qaReviewAccepted(int signed) {
    String _temp0 = intl.Intl.pluralLogic(
      signed,
      locale: localeName,
      other: 'Signed off $signed checks',
      one: 'Signed off 1 check',
    );
    return '$_temp0';
  }

  @override
  String get qaReviewViewFields => 'Review checks';

  @override
  String qaReviewPreviewSummary(int ready, int total) {
    return '$ready of $total checks ready to sign off';
  }

  @override
  String get qaReviewStatusReady => 'Ready';

  @override
  String get qaReviewStatusChanged => 'Changed since';

  @override
  String get qaReviewStatusVerified => 'Already verified';

  @override
  String get qaReviewStatusRemoved => 'Entry removed';

  @override
  String get qaReviewAspectText => 'text';

  @override
  String get qaReviewAspectAudio => 'audio';

  @override
  String get qaReviewNoFields => 'No checks in this request.';

  @override
  String get qaVerifyConfirmTitle => 'Send verification';

  @override
  String qaVerifyConfirmFields(String fields) {
    return 'Signing off: $fields';
  }

  @override
  String get qaEditSubmitted => 'Edit sent to the author';

  @override
  String pendingSendSuccess(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sent $count contributions',
      one: 'Sent 1 contribution',
    );
    return '$_temp0';
  }

  @override
  String pendingSendPartial(int sent, int failed) {
    return 'Sent $sent; $failed failed';
  }

  @override
  String pendingDiscarded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Discarded $count items',
      one: 'Discarded 1 item',
    );
    return '$_temp0';
  }

  @override
  String pendingCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cleared $count pending items',
      one: 'Cleared 1 pending item',
    );
    return '$_temp0';
  }

  @override
  String pendingSkippedGone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items were already sent or removed',
      one: '1 item was already sent or removed',
    );
    return '$_temp0';
  }

  @override
  String get pendingKindEdit => 'Entry edit';

  @override
  String get pendingKindAdd => 'New entry';

  @override
  String get pendingKindDeckTags => 'Deck tags';

  @override
  String get pendingKindFactTags => 'Entry tags';

  @override
  String get pendingKindTemplate => 'Template';

  @override
  String get pendingKindFieldRename => 'Column change';

  @override
  String get pendingKindDescription => 'Deck description';

  @override
  String get pendingKindReport => 'Report';

  @override
  String get pendingNotSubmittable => 'Can\'t send from outbox yet';

  @override
  String get forgotPasswordHint =>
      'Enter your account email and we will send a reset link.';

  @override
  String get resetPasswordTitle => 'Set a new password';

  @override
  String get resetPasswordHint => 'Choose a new password for your account.';

  @override
  String get resetPasswordSuccess =>
      'Password reset successfully. You can log in now.';

  @override
  String get resetPasswordMissingToken => 'Reset link is missing or invalid.';

  @override
  String get newPassword => 'New password';

  @override
  String get verifyEmailTitle => 'Verify email';

  @override
  String get verifyEmailContinueOnWeb => 'Continue on the web';

  @override
  String get verifyEmailSuccess => 'Email verified successfully.';

  @override
  String get verifyEmailMissingToken =>
      'Verification link is missing or invalid.';

  @override
  String get verifyEmailInProgress => 'Verifying your email…';

  @override
  String get registerSuccessCheckEmail =>
      'Check your email to finish signing up. Your account is created when you open the link.';

  @override
  String get signupCodeTitle => 'Enter the code';

  @override
  String signupCodeSentTo(String email) {
    return 'We emailed a 6-digit code to $email. It expires in 15 minutes.';
  }

  @override
  String get signupCodeLabel => '6-digit code';

  @override
  String get signupCodeSubmit => 'Finish signing up';

  @override
  String get signupCodeResend => 'Send a new code';

  @override
  String signupCodeResendIn(int seconds) {
    return 'Send a new code in ${seconds}s';
  }

  @override
  String get signupCodeResent => 'New code sent. Use the newest one.';

  @override
  String get signupCodeIncomplete => 'Enter all 6 digits.';

  @override
  String get signupCodeInvalid => 'That code is wrong or has expired.';

  @override
  String get signupCodeWait =>
      'Please wait a minute before asking for another code.';

  @override
  String get emailNotVerified =>
      'Your email is not verified yet. Verify it to publish decks and send contributions.';

  @override
  String get resendVerification => 'Resend verification email';

  @override
  String get verificationEmailSent =>
      'If the email is unverified, a verification link has been sent.';

  @override
  String get authVerifyTokenInvalid =>
      'Verification link is invalid or expired';

  @override
  String get verifyEmailLinkUsed =>
      'This link has already been used or has expired. If you already verified your email, log in. Otherwise, sign up again.';

  @override
  String get emailVerifiedBadge => 'Email verified';

  @override
  String get apiTokenRequired => 'Token is required';

  @override
  String get apiServerValidateVerifyToken =>
      'Could not validate verification token. Please try again.';

  @override
  String get apiServerVerifyEmail =>
      'Could not verify email. Please try again.';

  @override
  String get offlineDeckNeedsDownload =>
      'Connect to the internet to download this deck for offline study';

  @override
  String get studyLoadFailed => 'Could not load the next card';

  @override
  String get offlineSyncOffline => 'Offline';

  @override
  String get offlineSyncPending => 'Pending sync';

  @override
  String get offlineSyncSyncing => 'Syncing';

  @override
  String get offlineSyncFailed => 'Sync failed';

  @override
  String get offlineSyncNeedsLogin => 'Re-login required';

  @override
  String get offlineSyncNow => 'Sync now';

  @override
  String get logoutPendingSyncMessage =>
      'Some reviews have not been uploaded yet.';

  @override
  String get logoutSyncAndLogout => 'Sync and log out';

  @override
  String get logoutKeepAndLogout => 'Keep and log out';

  @override
  String get logoutDiscardAndLogout => 'Discard and log out';

  @override
  String get logoutSyncIncomplete =>
      'Some reviews could not be uploaded. Keep them or discard them?';

  @override
  String get offlineSyncRejectedTitle => 'Reviews not uploaded';

  @override
  String offlineSyncRejectedMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The server rejected $count reviews.',
      one: 'The server rejected 1 review.',
    );
    return '$_temp0';
  }

  @override
  String get offlineSyncDiscardRejected => 'Discard';

  @override
  String get deckAvailableOffline => 'Available offline';

  @override
  String get logoutSyncInProgress => 'Uploading reviews…';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountMessage =>
      'This permanently deletes your account, your private decks, and your study progress. Published decks stay available to people who imported them, without your name. Enter your password to confirm.';

  @override
  String get deleteAccountWrongPassword => 'Incorrect password';

  @override
  String get apiPasswordRequired => 'Password is required';

  @override
  String get apiTooManyDeleteAttempts =>
      'Too many attempts. Please try again later.';

  @override
  String get emailVerificationRequired =>
      'Verify your email first. Open Profile to resend the link or change your address.';

  @override
  String get invalidEmailAddress => 'Invalid email address';

  @override
  String get changeEmailSame => 'That is already your email';

  @override
  String get changeEmail => 'Change email';

  @override
  String changeEmailMessage(String email) {
    return 'Current email: $email. We will send a confirmation link to the new address; your email stays the same until you open it.';
  }

  @override
  String get newEmail => 'New email';

  @override
  String changeEmailSuccess(String email) {
    return 'Check $email for a confirmation link. Your email changes when you open it.';
  }

  @override
  String get apiTooManyAttempts => 'Too many attempts. Please try again later.';

  @override
  String get contributeHelpTitle => 'Improve this deck together';

  @override
  String get contributeHelpMessage =>
      'Anyone using this deck can fix its cards. Your edit applies to your copy right away and is sent to the author to review. If they accept it, everyone who uses this deck gets the fix.';

  @override
  String get contributeHelpGotIt => 'Got it';

  @override
  String get reportIssueFixYourself => 'Fix it yourself';

  @override
  String get factEditContributeNotice =>
      'Your edit will be sent to the author for review.';

  @override
  String get reportIssueFixYourselfHint =>
      'Know the right answer? Fix it yourself and the author will review your edit.';

  @override
  String get qaVerifiedBadgeExplain =>
      'All cards have been checked by a human.';

  @override
  String get displayName => 'Display name';

  @override
  String displayNameMessage(String username) {
    return 'Shown on decks you share and in contribution credits. Leave it empty to show your username, $username.';
  }

  @override
  String get displayNameUpdated => 'Display name updated';

  @override
  String get apiDisplayNameTaken => 'That display name is already taken';

  @override
  String get apiDisplayNameLength => 'Display name must be 2–32 characters';

  @override
  String get apiDisplayNameInvalid =>
      'Display name can\'t start with @ or contain line breaks or invisible characters';

  @override
  String get apiDisplayNameWait =>
      'You can change your display name once every 7 days';

  @override
  String get sharedSuggestionsTitle => 'Verified matches';

  @override
  String get sharedSuggestionsEnable =>
      'Suggest recordings and corrections from trusted signers';

  @override
  String sharedSuggestionsSummary(
    int open,
    int accepted,
    int dismissed,
    int withdrawn,
  ) {
    return '$open open · $accepted accepted · $dismissed dismissed · $withdrawn withdrawn';
  }

  @override
  String get sharedSuggestionsEmpty => 'No open suggestions';

  @override
  String get sharedSuggestionKindAdd => 'New recording';

  @override
  String get sharedSuggestionKindReplace => 'Better recording';

  @override
  String get sharedSuggestionKindCorrect => 'Text correction';

  @override
  String get sharedSuggestionsBefore => 'Now';

  @override
  String get sharedSuggestionsAfter => 'Suggested';

  @override
  String get sharedSuggestionsNoRecording => 'No recording';

  @override
  String sharedSuggestionsUnsigns(String columns) {
    return 'Accepting removes the sign-off of: $columns';
  }

  @override
  String sharedSuggestionsFrom(String signer, String deck) {
    return 'Signed off by $signer in $deck';
  }

  @override
  String sharedSuggestionsAcceptAll(int count) {
    return 'Accept all ($count)';
  }

  @override
  String get sharedSuggestionsDismissAll => 'Dismiss all';

  @override
  String sharedSuggestionsAccepted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Accepted $count suggestions',
      one: 'Accepted 1 suggestion',
      zero: 'Nothing to accept',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsRefreshed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count suggestions changed since you saw them and were not applied',
      one: '1 suggestion changed since you saw it and was not applied',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suggestions failed',
      one: '1 suggestion failed',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsWithdrawn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suggestions were withdrawn by their signer',
      one: '1 suggestion was withdrawn by its signer',
    );
    return '$_temp0';
  }

  @override
  String sharedSuggestionsDismissed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suggestions dismissed',
      one: 'Suggestion dismissed',
      zero: 'Nothing was dismissed',
    );
    return '$_temp0';
  }

  @override
  String get deckFieldTagLabel => 'Match tag (optional)';

  @override
  String get inboxVerifiedHelp =>
      'Recordings and text corrections from trusted signers that match your cards. Nothing listed here changes a card until you accept it.';

  @override
  String get inboxLearnersTitle => 'From learners';

  @override
  String get inboxLearnersHelp =>
      'Changes and reports from people who imported your deck. Accepting a change updates your working copy; publish to share it.';

  @override
  String get fieldTagAdd => '+ Tag';

  @override
  String get fieldTagHelp =>
      'Cards are matched only when both the text and the tag are the same.';

  @override
  String get fieldTagNone => 'No tag';

  @override
  String get fieldTagInvalid =>
      'Use letters, digits or hyphens, such as ja or zh-tw.';

  @override
  String get fieldTagSearch => 'Search languages or type a tag';

  @override
  String fieldTagUse(String tag) {
    return 'Use tag \"$tag\"';
  }

  @override
  String get postponeHeading =>
      'You don\'t have to review them all today. Choose how many.';

  @override
  String postponeSummary(int days, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards have',
      one: '1 card has',
    );
    return 'You haven\'t reviewed for $days days, and $_temp0 piled up.';
  }

  @override
  String postponeDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards',
      one: '1 card',
    );
    return '$_temp0';
  }

  @override
  String postponeSplit(int reviews, int newCards) {
    return '$reviews due and $newCards new';
  }

  @override
  String postponeWholeDeck(String tag) {
    return 'This changes the whole deck, not just $tag.';
  }

  @override
  String get postponeEncouragement => 'Start small and keep going.';

  @override
  String postponeApply(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Review $count cards',
      one: 'Review 1 card',
      zero: 'Move all to later',
    );
    return '$_temp0';
  }

  @override
  String get postponeFailed => 'Couldn\'t move your cards. Try again.';

  @override
  String get offlineCardsOutdated =>
      'Connect to the internet to update this deck\'s schedule';

  @override
  String studyDoneTitle(String name) {
    return 'No due cards left in $name';
  }

  @override
  String studyDoneCardDue(String name) {
    return 'A card is due in $name';
  }

  @override
  String get studyDoneGoal => 'Nice work!';

  @override
  String studyDoneAllSeen(String name) {
    return 'You\'ve seen every card in $name';
  }

  @override
  String studyDoneNextCard(String duration) {
    return 'Next due card in $duration';
  }

  @override
  String get studyContinue => 'Continue';

  @override
  String get studyKeepReviewing => 'Keep reviewing';

  @override
  String get studyAgain => 'Review again';

  @override
  String studyAgainAllReviewed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You\'ve been through all $count cards',
      one: 'You\'ve been through the only card',
    );
    return '$_temp0';
  }

  @override
  String studyAgainProgress(int count, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$count of $total cards seen',
      one: '$count of 1 card seen',
    );
    return '$_temp0';
  }

  @override
  String get studyLearnTitle => 'Learn new cards';

  @override
  String studyLearnButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Learn $count new cards',
      one: 'Learn 1 new card',
    );
    return '$_temp0';
  }

  @override
  String studyBatchProgress(int count, int total) {
    return '$count of $total';
  }

  @override
  String get studyStop => 'Stop';

  @override
  String studyRestDue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cards are due in the rest of the deck',
      one: '1 card is due in the rest of the deck',
    );
    return '$_temp0';
  }

  @override
  String studyRestUnseen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new cards in the rest of the deck',
      one: '1 new card in the rest of the deck',
    );
    return '$_temp0';
  }

  @override
  String countdownSeconds(int count) {
    return '$count sec';
  }

  @override
  String countdownMinutes(int count) {
    return '$count min';
  }

  @override
  String countdownHours(int count) {
    return '$count hr';
  }

  @override
  String countdownDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get hideCardConfirm =>
      'This card won\'t show up in your review queue anymore. You can unhide it from the deck menu.';

  @override
  String get hiddenCards => 'Hidden cards';

  @override
  String get hiddenCardsHint => 'These cards are not scheduled.';

  @override
  String get hiddenCardsEmpty => 'No hidden cards';

  @override
  String get unhideCard => 'Unhide';

  @override
  String get recentReviews => 'Recent reviews';

  @override
  String get recentReviewsHint => 'Tap a card to change your answer.';

  @override
  String get recentReviewsEmpty => 'No recent reviews on this device';

  @override
  String recentReviewAgo(String ago) {
    return '$ago ago';
  }

  @override
  String recentReviewSummary(String ago, String interval) {
    return '$ago ago · next after $interval';
  }

  @override
  String recentReviewChanged(String ago) {
    return '$ago ago · changed since';
  }

  @override
  String get cardListLoadFailed => 'Could not load the cards';

  @override
  String get cardListSaveFailed =>
      'Could not save the change. Please try again.';
}
