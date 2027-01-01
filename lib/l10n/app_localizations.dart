import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_zh.dart';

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

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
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
    Locale('ja'),
    Locale('zh'),
  ];

  /// Application title
  ///
  /// In en, this message translates to:
  /// **'Rete'**
  String get appTitle;

  /// App name and version shown at the bottom of the profile screen
  ///
  /// In en, this message translates to:
  /// **'{appName} v{version}'**
  String appVersionLabel(String appName, String version);

  /// Login button text
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// Register button text
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get register;

  /// Forgot password link text
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// Password input field label
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// Login page title
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get loginPageTitle;

  /// Brand tagline under the app name on the login screen
  ///
  /// In en, this message translates to:
  /// **'A journey of a thousand miles begins with a single step'**
  String get loginTagline;

  /// Divider label between the login card and the guest discovery button
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get loginOr;

  /// Login screen button that opens the public discovery catalog without signing in
  ///
  /// In en, this message translates to:
  /// **'Browse public decks'**
  String get loginBrowseDiscovery;

  /// Register page title heading
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get registerPageTitle;

  /// Register page subtitle under the title
  ///
  /// In en, this message translates to:
  /// **'Start building your long-term memory decks'**
  String get registerPageSubtitle;

  /// Email input field label
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// Confirm password input field label
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// Validation error message when fields are empty
  ///
  /// In en, this message translates to:
  /// **'Please fill all fields'**
  String get pleaseFillAllFields;

  /// Validation error message when passwords don't match
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordNotMatch;

  /// Username contains whitespace after trim
  ///
  /// In en, this message translates to:
  /// **'Username must not contain whitespace'**
  String get usernameContainsSpaces;

  /// Username contains @ (reserved for email login)
  ///
  /// In en, this message translates to:
  /// **'Username must not contain @'**
  String get usernameContainsAt;

  /// Login field label: accepts a username or the account email
  ///
  /// In en, this message translates to:
  /// **'Username or email'**
  String get usernameOrEmail;

  /// Verify sign-up link: the username was claimed meanwhile
  ///
  /// In en, this message translates to:
  /// **'Someone took that username before you opened the link. Please sign up again.'**
  String get verifyEmailUsernameTaken;

  /// Verify link: an account already uses this email
  ///
  /// In en, this message translates to:
  /// **'An account with this email already exists. Log in, or use “Forgot password?” on the login screen.'**
  String get verifyEmailAccountExists;

  /// Username length must be 2 to 32 characters
  ///
  /// In en, this message translates to:
  /// **'Username must be between 2 and 32 characters'**
  String get usernameLengthInvalid;

  /// Password shorter than 8 characters
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters'**
  String get passwordTooShort;

  /// Password contains whitespace
  ///
  /// In en, this message translates to:
  /// **'Password must not contain whitespace'**
  String get passwordContainsSpaces;

  /// Password longer than 64 characters
  ///
  /// In en, this message translates to:
  /// **'Password must be at most 64 characters'**
  String get passwordTooLong;

  /// Password longer than bcrypt's 72-byte limit
  ///
  /// In en, this message translates to:
  /// **'Password is too long when encoded (contains too many multi-byte characters)'**
  String get passwordTooManyBytes;

  /// Success message after successful registration
  ///
  /// In en, this message translates to:
  /// **'Register Success'**
  String get registerSuccess;

  /// Success message after successful login
  ///
  /// In en, this message translates to:
  /// **'Login Success'**
  String get loginSuccess;

  /// Error message when login fails
  ///
  /// In en, this message translates to:
  /// **'Login Failed'**
  String get loginFailed;

  /// Link text to navigate back to login page
  ///
  /// In en, this message translates to:
  /// **'Back to Login'**
  String get backToLogin;

  /// Reset password button text
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// Confirmation message that password reset email was sent
  ///
  /// In en, this message translates to:
  /// **'If an account exists, a reset link has been sent.'**
  String get resetPasswordSent;

  /// Home tab label in bottom navigation
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// Decks tab label in bottom navigation and deck list screen title
  ///
  /// In en, this message translates to:
  /// **'Decks'**
  String get decks;

  /// Subtitle under the Decks screen title
  ///
  /// In en, this message translates to:
  /// **'Your study collections'**
  String get deckListSubtitle;

  /// Profile tab label in bottom navigation
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// Message shown when there are no decks
  ///
  /// In en, this message translates to:
  /// **'No decks available'**
  String get noDecksAvailable;

  /// Retry button text
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// Words label
  ///
  /// In en, this message translates to:
  /// **'words'**
  String get words;

  /// Label for cards studied at least once / total cards
  ///
  /// In en, this message translates to:
  /// **'Studied'**
  String get progress;

  /// Cards label
  ///
  /// In en, this message translates to:
  /// **'cards'**
  String get cards;

  /// New cards label
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get newCards;

  /// Card reviews done today in a deck
  ///
  /// In en, this message translates to:
  /// **'Reviewed Today'**
  String get reviewedToday;

  /// Learn tab label in bottom navigation
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// Facts label
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get facts;

  /// Message when opening a deck
  ///
  /// In en, this message translates to:
  /// **'Open deck: {deckName}'**
  String openDeck(String deckName);

  /// Logout button text
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// Logout confirmation dialog title
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logoutConfirmTitle;

  /// Logout confirmation dialog message
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to logout?'**
  String get logoutConfirmMessage;

  /// Cancel button text
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Change language setting
  ///
  /// In en, this message translates to:
  /// **'Change Language'**
  String get changeLanguage;

  /// Native display name for the Japanese locale
  ///
  /// In en, this message translates to:
  /// **'日本語'**
  String get languageJapanese;

  /// Native display name for the English locale
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Native display name for the Simplified Chinese locale
  ///
  /// In en, this message translates to:
  /// **'简体中文'**
  String get languageChinese;

  /// Compact label for the Japanese locale in the login toolbar
  ///
  /// In en, this message translates to:
  /// **'日'**
  String get languageJapaneseShort;

  /// Compact label for the English locale in the login toolbar
  ///
  /// In en, this message translates to:
  /// **'EN'**
  String get languageEnglishShort;

  /// Compact label for the Simplified Chinese locale in the login toolbar
  ///
  /// In en, this message translates to:
  /// **'中'**
  String get languageChineseShort;

  /// Change theme setting
  ///
  /// In en, this message translates to:
  /// **'Change Theme'**
  String get changeTheme;

  /// Name of the dark green theme
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// Name of the light green theme
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeSepia;

  /// Total cards count label
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get totalCards;

  /// Due cards label
  ///
  /// In en, this message translates to:
  /// **'Due'**
  String get dueCards;

  /// Study-session due-clearing progress label under the progress bar
  ///
  /// In en, this message translates to:
  /// **'Due cards'**
  String get todaysDue;

  /// Message shown when deck has no cards
  ///
  /// In en, this message translates to:
  /// **'No cards in this deck'**
  String get noCardsInDeck;

  /// Start learning button text
  ///
  /// In en, this message translates to:
  /// **'Start Learning'**
  String get startLearning;

  /// Message when no cards to study
  ///
  /// In en, this message translates to:
  /// **'All Caught Up!'**
  String get allCaughtUp;

  /// Message when an active tag filter returns no due cards
  ///
  /// In en, this message translates to:
  /// **'No cards with this tag'**
  String get noCardsForTagFilter;

  /// Message when a named tag filter returns no due cards
  ///
  /// In en, this message translates to:
  /// **'No cards with tag \"{tagName}\"'**
  String noCardsForTagFilterNamed(String tagName);

  /// Button to clear the active study tag filter
  ///
  /// In en, this message translates to:
  /// **'Clear filter'**
  String get clearTagFilter;

  /// Message when starting to learn a deck
  ///
  /// In en, this message translates to:
  /// **'Start learning: {deckName}'**
  String startLearningDeck(String deckName);

  /// Button text to show answer
  ///
  /// In en, this message translates to:
  /// **'Show Answer'**
  String get showAnswer;

  /// Difficulty rating: Hard (in slider context)
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get hard;

  /// Difficulty rating: Good
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get good;

  /// Difficulty rating: Easy (in slider context)
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get easy;

  /// Button to go back to deck
  ///
  /// In en, this message translates to:
  /// **'Back to Deck'**
  String get backToDeck;

  /// Button to view all cards
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get viewCards;

  /// Button to start learning
  ///
  /// In en, this message translates to:
  /// **'Learn'**
  String get learnButton;

  /// Button to manage deck
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get manage;

  /// Create a deck
  ///
  /// In en, this message translates to:
  /// **'Create Deck'**
  String get createDeck;

  /// Label for deck name input field
  ///
  /// In en, this message translates to:
  /// **'Deck Name'**
  String get createInputDeckName;

  /// Label for deck description input field
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get createInputDeckDescription;

  /// Hint text for deck description input field
  ///
  /// In en, this message translates to:
  /// **'Describe this deck for people who discover it'**
  String get createInputDeckDescriptionHint;

  /// Snackbar when saving deck without a description
  ///
  /// In en, this message translates to:
  /// **'Please enter a deck description'**
  String get deckEditorDescriptionRequired;

  /// Hint for first (and other non-second) deck column header row
  ///
  /// In en, this message translates to:
  /// **'e.g. English'**
  String get deckEditorFieldHint;

  /// Hint for second deck column header row
  ///
  /// In en, this message translates to:
  /// **'e.g. Japanese'**
  String get deckEditorFieldHintSecond;

  /// Tooltip for button that adds another deck column header row
  ///
  /// In en, this message translates to:
  /// **'Add column header'**
  String get deckEditorAddFieldTooltip;

  /// Label above the example table in the deck editor
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get deckEditorPreview;

  /// Text button to add a new deck field in create-deck sheet
  ///
  /// In en, this message translates to:
  /// **'Add a column'**
  String get deckCreateAddField;

  /// Tooltip for button that removes a deck column header row
  ///
  /// In en, this message translates to:
  /// **'Remove column header'**
  String get deckEditorRemoveFieldTooltip;

  /// Snackbar when saving deck without a name
  ///
  /// In en, this message translates to:
  /// **'Please enter a deck name'**
  String get deckEditorNameRequired;

  /// Snackbar when fewer than two column header rows exist
  ///
  /// In en, this message translates to:
  /// **'Add another column header — at least two columns are required'**
  String get deckEditorMinTwoFields;

  /// Snackbar when a column header is empty
  ///
  /// In en, this message translates to:
  /// **'Fill in every column header'**
  String get deckEditorFieldNamesRequired;

  /// Language label
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// Rate label
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get rate;

  /// Label beside the deck's new-card rate stepper
  ///
  /// In en, this message translates to:
  /// **'New cards per day'**
  String get cardsPerDay;

  /// Dialog title when closing the deck editor with unsaved changes
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get discardChangesTitle;

  /// Dialog button that closes the editor and drops the changes
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discardChangesConfirm;

  /// Dialog button that goes back to the editor
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get keepEditing;

  /// Tooltip on the + button of a number stepper
  ///
  /// In en, this message translates to:
  /// **'Increase'**
  String get increase;

  /// Tooltip on the - button of a number stepper
  ///
  /// In en, this message translates to:
  /// **'Decrease'**
  String get decrease;

  /// Slow speed label
  ///
  /// In en, this message translates to:
  /// **'Slow'**
  String get slow;

  /// Fast speed label
  ///
  /// In en, this message translates to:
  /// **'Fast'**
  String get fast;

  /// Unidirectional label
  ///
  /// In en, this message translates to:
  /// **'Unidirectional'**
  String get unidirectional;

  /// Bidirectional label
  ///
  /// In en, this message translates to:
  /// **'Bidirectional'**
  String get bidirectional;

  /// Template label
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get template;

  /// Hint under the review interval scale: one tap picks the interval and moves to the next card
  ///
  /// In en, this message translates to:
  /// **'Tap anywhere on the scale'**
  String get scaleHint;

  /// Error message when there is no network connection
  ///
  /// In en, this message translates to:
  /// **'No network connection. Please check your internet settings.'**
  String get noNetworkConnection;

  /// Button text to start reviewing again
  ///
  /// In en, this message translates to:
  /// **'Review Again'**
  String get reviewAgain;

  /// Menu item to edit deck
  ///
  /// In en, this message translates to:
  /// **'Edit Deck'**
  String get editDeck;

  /// Menu item to edit a fact
  ///
  /// In en, this message translates to:
  /// **'Edit Card'**
  String get editFact;

  /// Tooltip, menu item and confirm button to hide the current card
  ///
  /// In en, this message translates to:
  /// **'Hide Card'**
  String get hideCard;

  /// Checkbox in a confirmation dialog: skip the dialog from now on
  ///
  /// In en, this message translates to:
  /// **'Don\'t show this again'**
  String get dontShowAgain;

  /// Menu item to delete current card
  ///
  /// In en, this message translates to:
  /// **'Delete Card'**
  String get deleteCard;

  /// Confirmation message before deleting a card
  ///
  /// In en, this message translates to:
  /// **'This card will be deleted.'**
  String get deleteCardConfirm;

  /// Snackbar when delete card API fails
  ///
  /// In en, this message translates to:
  /// **'Could not delete card'**
  String get deleteCardFailed;

  /// Menu item to delete deck
  ///
  /// In en, this message translates to:
  /// **'Delete Deck'**
  String get deleteDeck;

  /// Confirmation message before deleting a deck
  ///
  /// In en, this message translates to:
  /// **'\"{deckName}\" and all of its cards will be permanently deleted.'**
  String deleteDeckConfirm(String deckName);

  /// Message when deck has no cards
  ///
  /// In en, this message translates to:
  /// **'No cards in this deck'**
  String get noCardsInThisDeck;

  /// Save button text
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Description of card introduction interval
  ///
  /// In en, this message translates to:
  /// **'Introduce a new card every {interval} minutes'**
  String newCardEveryMinutes(int interval);

  /// Menu and sheet title for adding a fact to a deck
  ///
  /// In en, this message translates to:
  /// **'Add card'**
  String get addFact;

  /// Button to add another entry row
  ///
  /// In en, this message translates to:
  /// **'Add row'**
  String get addFactAddRow;

  /// Semantics label for removing an entry row
  ///
  /// In en, this message translates to:
  /// **'Remove row'**
  String get addFactRemoveRow;

  /// Hint for optional column label
  ///
  /// In en, this message translates to:
  /// **'Column name (optional)'**
  String get addFactFieldNameHint;

  /// Hint for entry text field
  ///
  /// In en, this message translates to:
  /// **'Text (optional if you add media)'**
  String get addFactContentHint;

  /// Hint for the furigana field above kanji in the ruby fact editor
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get factRubyReadingHint;

  /// Selection toolbar action to wrap selected text as ruby
  ///
  /// In en, this message translates to:
  /// **'Ruby'**
  String get factRubyMenuLabel;

  /// Title of the dialog that asks for a reading for selected base text
  ///
  /// In en, this message translates to:
  /// **'Reading for {base}'**
  String factRubyReadingDialogTitle(String base);

  /// Confirm button on the ruby reading dialog
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get factRubyApply;

  /// Label for attaching an image
  ///
  /// In en, this message translates to:
  /// **'Image'**
  String get addFactAttachImage;

  /// Label for attaching a video
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get addFactAttachVideo;

  /// Label for attaching audio
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get addFactAttachAudio;

  /// Remove selected media attachment
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get addFactClearAttachment;

  /// Single media icon: tap to pick file, long press clears attachment
  ///
  /// In en, this message translates to:
  /// **'Attach image, video, or audio. Long press to remove.'**
  String get addFactAttachMediaTooltip;

  /// Add-fact toolbar: open gallery for image or video
  ///
  /// In en, this message translates to:
  /// **'Choose photo or video from your library. Long press to remove.'**
  String get addFactGalleryMediaTooltip;

  /// Add-fact toolbar: start voice recording
  ///
  /// In en, this message translates to:
  /// **'Record audio with the microphone. Tap again to stop and attach. Long press while recording to discard.'**
  String get addFactRecordAudioTooltip;

  /// Add-fact toolbar: finish voice recording
  ///
  /// In en, this message translates to:
  /// **'Stop recording and attach audio to this column'**
  String get addFactStopRecordingTooltip;

  /// Shown on the entry row that will receive the in-progress mic recording
  ///
  /// In en, this message translates to:
  /// **'Recording…'**
  String get addFactRecordingTargetHint;

  /// Snackbar when user denies mic permission for add-fact recording
  ///
  /// In en, this message translates to:
  /// **'Microphone access is required to record audio.'**
  String get addFactMicPermissionDenied;

  /// Snackbar when starting or stopping recording fails
  ///
  /// In en, this message translates to:
  /// **'Could not record audio. Try again.'**
  String get addFactRecordingFailed;

  /// Submit add-fact form
  ///
  /// In en, this message translates to:
  /// **'Save card'**
  String get addFactSubmit;

  /// Checkbox in the add-fact form: the author signs off the new fact's text and audio
  ///
  /// In en, this message translates to:
  /// **'I\'ve checked this card (mark as verified)'**
  String get addFactMarkVerified;

  /// Snackbar when media upload fails
  ///
  /// In en, this message translates to:
  /// **'Upload failed. Try again.'**
  String get addFactUploadFailed;

  /// When picked file exceeds API size limit
  ///
  /// In en, this message translates to:
  /// **'File is too large (max {maxMb} MB).'**
  String addFactFileTooLarge(int maxMb);

  /// Validation when a row is empty
  ///
  /// In en, this message translates to:
  /// **'Each row needs text or at least one attachment.'**
  String get addFactEntryNeedsContent;

  /// When extension is not image/audio/video
  ///
  /// In en, this message translates to:
  /// **'This file type is not supported.'**
  String get addFactFileTypeNotSupported;

  /// When file kind does not match image/video/audio slot
  ///
  /// In en, this message translates to:
  /// **'Pick a file that matches this attachment type.'**
  String get addFactFileWrongSlot;

  /// When add-facts API fails
  ///
  /// In en, this message translates to:
  /// **'Could not add card'**
  String get addFactFailed;

  /// Snackbar after a fact was saved to the deck
  ///
  /// In en, this message translates to:
  /// **'Card added'**
  String get addFactSuccess;

  /// No description provided for @addFactSentToAuthor.
  ///
  /// In en, this message translates to:
  /// **'Card added and sent to the author'**
  String get addFactSentToAuthor;

  /// No description provided for @addFactSavedUnsent.
  ///
  /// In en, this message translates to:
  /// **'Card added. Couldn\'t send it to the author yet; retry from Contributions.'**
  String get addFactSavedUnsent;

  /// No description provided for @deckTagsSentToAuthor.
  ///
  /// In en, this message translates to:
  /// **'Deck tags sent to the author'**
  String get deckTagsSentToAuthor;

  /// No description provided for @deckTagsSavedUnsent.
  ///
  /// In en, this message translates to:
  /// **'Deck tags saved. Couldn\'t send them to the author yet; retry from Contributions.'**
  String get deckTagsSavedUnsent;

  /// No description provided for @factEditSavedUnsent.
  ///
  /// In en, this message translates to:
  /// **'Edit saved. Couldn\'t send it to the author yet; retry from Contributions.'**
  String get factEditSavedUnsent;

  /// No description provided for @deckDescriptionSentToAuthor.
  ///
  /// In en, this message translates to:
  /// **'Description suggestion sent to the author'**
  String get deckDescriptionSentToAuthor;

  /// No description provided for @deckDescriptionSavedUnsent.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send your description suggestion to the author yet; retry from Contributions.'**
  String get deckDescriptionSavedUnsent;

  /// No description provided for @deckDescriptionProposeHint.
  ///
  /// In en, this message translates to:
  /// **'Suggest a better description; it\'s sent to the author for review'**
  String get deckDescriptionProposeHint;

  /// No description provided for @deckFieldNamesSentToAuthor.
  ///
  /// In en, this message translates to:
  /// **'Column suggestion sent to the author'**
  String get deckFieldNamesSentToAuthor;

  /// No description provided for @deckFieldNamesSavedUnsent.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send your column suggestion to the author yet; retry from Contributions.'**
  String get deckFieldNamesSavedUnsent;

  /// Default column label when deck has fewer names than rows
  ///
  /// In en, this message translates to:
  /// **'Column {number}'**
  String addFactFieldFallback(int number);

  /// Compact label for column name; tap to edit on add-fact form
  ///
  /// In en, this message translates to:
  /// **'Column'**
  String get addFactFieldShortLabel;

  /// Tooltip for pasting plain text into add/edit fact fields
  ///
  /// In en, this message translates to:
  /// **'Paste from clipboard'**
  String get addFactPasteFromClipboard;

  /// Card review when the audio file is missing, empty, or invalid
  ///
  /// In en, this message translates to:
  /// **'Audio unavailable'**
  String get cardAudioUnavailable;

  /// Deck study overflow menu item to adjust card text and ruby sizes
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get font;

  /// Deck menu item and sheet title: choose columns whose audio plays automatically while studying
  ///
  /// In en, this message translates to:
  /// **'Autoplay audio'**
  String get audioAutoplay;

  /// Explains the per-column autoplay switches
  ///
  /// In en, this message translates to:
  /// **'Turn on the columns whose audio should play by itself when you see a new card or flip it.'**
  String get audioAutoplayHint;

  /// Note below the autoplay switches about playing several columns
  ///
  /// In en, this message translates to:
  /// **'If several are on screen, they play one after another.'**
  String get audioAutoplayOrderHint;

  /// Title of bottom sheet for deck card typography
  ///
  /// In en, this message translates to:
  /// **'Font & ruby'**
  String get deckFontSheetTitle;

  /// Slider label for base script font size on cards
  ///
  /// In en, this message translates to:
  /// **'Main text size'**
  String get deckFontMainSizeLabel;

  /// Slider label for reading (ruby) font size on cards
  ///
  /// In en, this message translates to:
  /// **'Ruby text size'**
  String get deckFontRubySizeLabel;

  /// Caption above Japanese sample with wiki ruby markup
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get deckFontPreviewCaption;

  /// Font sheet tab for card front typography
  ///
  /// In en, this message translates to:
  /// **'Front'**
  String get deckFontTabFront;

  /// Font sheet tab for card back typography
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get deckFontTabBack;

  /// Tags section label
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @statistics.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statistics;

  /// No description provided for @statisticsAllDecks.
  ///
  /// In en, this message translates to:
  /// **'All decks'**
  String get statisticsAllDecks;

  /// No description provided for @statisticsDeckFilter.
  ///
  /// In en, this message translates to:
  /// **'Deck'**
  String get statisticsDeckFilter;

  /// No description provided for @statisticsDeckCards.
  ///
  /// In en, this message translates to:
  /// **'Cards in {deck}'**
  String statisticsDeckCards(String deck);

  /// No description provided for @statisticsRangeDays.
  ///
  /// In en, this message translates to:
  /// **'{count} days'**
  String statisticsRangeDays(int count);

  /// No description provided for @statisticsPeriodReviews.
  ///
  /// In en, this message translates to:
  /// **'Reviews'**
  String get statisticsPeriodReviews;

  /// No description provided for @statisticsTodayReviews.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get statisticsTodayReviews;

  /// No description provided for @statisticsActiveDays.
  ///
  /// In en, this message translates to:
  /// **'Days active'**
  String get statisticsActiveDays;

  /// No description provided for @statisticsDailyAverage.
  ///
  /// In en, this message translates to:
  /// **'Per day'**
  String get statisticsDailyAverage;

  /// No description provided for @statisticsDailyActivity.
  ///
  /// In en, this message translates to:
  /// **'By date'**
  String get statisticsDailyActivity;

  /// No description provided for @statisticsWeekdayDistribution.
  ///
  /// In en, this message translates to:
  /// **'By weekday'**
  String get statisticsWeekdayDistribution;

  /// No description provided for @statisticsTimezoneNote.
  ///
  /// In en, this message translates to:
  /// **'Time zone: {timezone}'**
  String statisticsTimezoneNote(String timezone);

  /// No description provided for @statisticsLearning.
  ///
  /// In en, this message translates to:
  /// **'Learning'**
  String get statisticsLearning;

  /// No description provided for @statisticsRemembered.
  ///
  /// In en, this message translates to:
  /// **'Mastered'**
  String get statisticsRemembered;

  /// No description provided for @statisticsNoDecks.
  ///
  /// In en, this message translates to:
  /// **'Create a deck to see your statistics.'**
  String get statisticsNoDecks;

  /// No description provided for @statisticsNoActivity.
  ///
  /// In en, this message translates to:
  /// **'No reviews in this time range.'**
  String get statisticsNoActivity;

  /// No description provided for @statisticsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load statistics.'**
  String get statisticsLoadFailed;

  /// No description provided for @statisticsRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update. Showing earlier data.'**
  String get statisticsRefreshFailed;

  /// No description provided for @statisticsReviewsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 review} other{{count} reviews}}'**
  String statisticsReviewsCount(int count);

  /// No description provided for @statisticsDailyChartSemantics.
  ///
  /// In en, this message translates to:
  /// **'Reviews by date: {details}'**
  String statisticsDailyChartSemantics(String details);

  /// No description provided for @statisticsWeekdayChartSemantics.
  ///
  /// In en, this message translates to:
  /// **'Reviews by weekday: {details}'**
  String statisticsWeekdayChartSemantics(String details);

  /// Single tag label
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get tagLabel;

  /// Button to create a new tag
  ///
  /// In en, this message translates to:
  /// **'Create tag'**
  String get createTag;

  /// Menu item to edit a tag
  ///
  /// In en, this message translates to:
  /// **'Edit tag'**
  String get editTag;

  /// Menu item to delete a tag
  ///
  /// In en, this message translates to:
  /// **'Delete tag'**
  String get deleteTag;

  /// Input label for tag name
  ///
  /// In en, this message translates to:
  /// **'Tag name'**
  String get tagName;

  /// Input label for tag description
  ///
  /// In en, this message translates to:
  /// **'Description (optional)'**
  String get tagDescription;

  /// Hint text for tag name input
  ///
  /// In en, this message translates to:
  /// **'e.g. Grammar, Verbs…'**
  String get tagNameHint;

  /// Validation error when tag name is empty
  ///
  /// In en, this message translates to:
  /// **'Please enter a tag name'**
  String get tagNameRequired;

  /// Snackbar after a tag is created
  ///
  /// In en, this message translates to:
  /// **'Tag created'**
  String get tagCreated;

  /// Snackbar after a tag is updated
  ///
  /// In en, this message translates to:
  /// **'Tag updated'**
  String get tagUpdated;

  /// Snackbar after a tag is deleted
  ///
  /// In en, this message translates to:
  /// **'Tag deleted'**
  String get tagDeleted;

  /// Snackbar when create tag API fails
  ///
  /// In en, this message translates to:
  /// **'Could not create tag'**
  String get tagCreateFailed;

  /// Snackbar when update tag API fails
  ///
  /// In en, this message translates to:
  /// **'Could not update tag'**
  String get tagUpdateFailed;

  /// Snackbar when delete tag API fails
  ///
  /// In en, this message translates to:
  /// **'Could not delete tag'**
  String get tagDeleteFailed;

  /// Error when tag name conflicts with existing tag (409)
  ///
  /// In en, this message translates to:
  /// **'A tag with this name already exists'**
  String get tagAlreadyExists;

  /// Error when user hits 1000-tag limit
  ///
  /// In en, this message translates to:
  /// **'You have reached the maximum of 1000 tags'**
  String get tagLimitReached;

  /// Empty state for tag list
  ///
  /// In en, this message translates to:
  /// **'No tags yet'**
  String get noTags;

  /// Menu item or page title to manage all tags
  ///
  /// In en, this message translates to:
  /// **'Manage tags'**
  String get manageTags;

  /// Title of the tag picker bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Select tags'**
  String get tagPickerTitle;

  /// Hint in tag picker filter field
  ///
  /// In en, this message translates to:
  /// **'Search tags…'**
  String get tagPickerSearchHint;

  /// Done button in tag picker sheet
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get tagPickerDone;

  /// Empty state when search has no results
  ///
  /// In en, this message translates to:
  /// **'No tags matching \"{query}\"'**
  String tagPickerNoMatch(String query);

  /// Empty state when user has no tags at all
  ///
  /// In en, this message translates to:
  /// **'No tags yet. Tap below to create the first one.'**
  String get tagPickerEmptyHint;

  /// Filter chip label meaning no filter / show everything
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// Title for the deck study tag filter bottom sheet
  ///
  /// In en, this message translates to:
  /// **'Study by tag'**
  String get studyTagFilterTitle;

  /// Screen title showing all facts belonging to a tag
  ///
  /// In en, this message translates to:
  /// **'Cards'**
  String get tagFacts;

  /// Empty state for tag facts screen
  ///
  /// In en, this message translates to:
  /// **'No cards in this tag yet'**
  String get noFactsInTag;

  /// Discovery tab label
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get discoveryTab;

  /// Search bar placeholder
  ///
  /// In en, this message translates to:
  /// **'Search decks, authors, tags'**
  String get discoverySearchHint;

  /// Latest filter chip
  ///
  /// In en, this message translates to:
  /// **'Latest'**
  String get discoveryFilterLatest;

  /// Favorites filter chip
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get discoveryFilterFavorites;

  /// Empty state for latest list
  ///
  /// In en, this message translates to:
  /// **'No public decks yet'**
  String get discoveryEmpty;

  /// Discover tab error when the catalog cannot be reached over the network
  ///
  /// In en, this message translates to:
  /// **'You\'re offline. Your downloaded decks are still ready to study.'**
  String get discoveryOffline;

  /// Empty state for favorites
  ///
  /// In en, this message translates to:
  /// **'No favorited decks'**
  String get discoveryFavoritesEmpty;

  /// Import button label
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get discoveryImport;

  /// Import in-progress label
  ///
  /// In en, this message translates to:
  /// **'Importing…'**
  String get discoveryImporting;

  /// Label beside the progress ring while a deck downloads for offline study
  ///
  /// In en, this message translates to:
  /// **'Downloading for offline study…'**
  String get offlineDownloading;

  /// Retry button label after a deck's offline download failed
  ///
  /// In en, this message translates to:
  /// **'Download failed. Tap to retry'**
  String get offlineDownloadFailed;

  /// Already imported badge
  ///
  /// In en, this message translates to:
  /// **'Imported'**
  String get discoveryImported;

  /// Navigate to study after import
  ///
  /// In en, this message translates to:
  /// **'Go study'**
  String get discoveryGoStudy;

  /// Import success snackbar
  ///
  /// In en, this message translates to:
  /// **'Added to your decks'**
  String get discoveryImportSuccess;

  /// Favorite tooltip
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get discoveryFavorite;

  /// Share a public deck link (tooltip and menu item)
  ///
  /// In en, this message translates to:
  /// **'Share link'**
  String get shareDeckLink;

  /// Toast when sharing failed and the deck link was copied instead
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get deckLinkCopied;

  /// Unfavorite tooltip
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get discoveryUnfavorite;

  /// Relative time in years for discovery card
  ///
  /// In en, this message translates to:
  /// **'Updated {count}y ago'**
  String discoveryYearsAgo(int count);

  /// Relative time in months for discovery card
  ///
  /// In en, this message translates to:
  /// **'Updated {count}mo ago'**
  String discoveryMonthsAgo(int count);

  /// Relative time in days for discovery card
  ///
  /// In en, this message translates to:
  /// **'Updated {count}d ago'**
  String discoveryDaysAgo(int count);

  /// Relative time in hours for discovery card
  ///
  /// In en, this message translates to:
  /// **'Updated {count}h ago'**
  String discoveryHoursAgo(int count);

  /// Relative time for just-published discovery cards
  ///
  /// In en, this message translates to:
  /// **'Updated just now'**
  String get discoveryJustNow;

  /// Badge text when a favorited deck is no longer available
  ///
  /// In en, this message translates to:
  /// **'Unavailable'**
  String get discoveryDeckUnavailable;

  /// Accessibility label for discovery card
  ///
  /// In en, this message translates to:
  /// **'{name}, {factCount}, by {owner}'**
  String discoveryCardSemantics(String name, String factCount, String owner);

  /// Accessibility label for imported badge on discovery card
  ///
  /// In en, this message translates to:
  /// **'Imported to my decks'**
  String get discoveryImportedBadgeSemantics;

  /// Accessibility label for unavailable badge on discovery card
  ///
  /// In en, this message translates to:
  /// **'This deck is unavailable'**
  String get discoveryUnavailableBadgeSemantics;

  /// Placeholder text for tabs that require authentication
  ///
  /// In en, this message translates to:
  /// **'Log in to access {tabLabel}.'**
  String discoveryLoginToAccessTab(String tabLabel);

  /// Tooltip for deck menu button
  ///
  /// In en, this message translates to:
  /// **'Deck options'**
  String get deckOptionsTooltip;

  /// 404 error for catalog deck
  ///
  /// In en, this message translates to:
  /// **'Deck not found or no longer available'**
  String get discoveryNotFound;

  /// 403 error importing own deck
  ///
  /// In en, this message translates to:
  /// **'You can\'t import your own deck'**
  String get discoveryImportSelf;

  /// Already imported error
  ///
  /// In en, this message translates to:
  /// **'Already imported this deck'**
  String get discoveryImportDuplicate;

  /// Generic import error
  ///
  /// In en, this message translates to:
  /// **'Import failed. Please try again.'**
  String get discoveryImportFailed;

  /// Prompt for unauthenticated import
  ///
  /// In en, this message translates to:
  /// **'Sign in to import'**
  String get discoveryLoginToImport;

  /// Title of the dialog shown when a guest taps Import on a discovery deck
  ///
  /// In en, this message translates to:
  /// **'You\'re not logged in'**
  String get discoveryLoginRequiredTitle;

  /// Retry button in discovery error state
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get discoveryRetry;

  /// Publish deck sheet title
  ///
  /// In en, this message translates to:
  /// **'Publish Deck'**
  String get publishDeck;

  /// Hint text in publish sheet
  ///
  /// In en, this message translates to:
  /// **'Once published, others can discover and import your deck in the Discovery tab.'**
  String get publishDeckHint;

  /// Publish action button label
  ///
  /// In en, this message translates to:
  /// **'Publish'**
  String get publishDeckAction;

  /// Publishing in-progress label
  ///
  /// In en, this message translates to:
  /// **'Publishing…'**
  String get publishingDeck;

  /// Success state in publish sheet
  ///
  /// In en, this message translates to:
  /// **'Published!'**
  String get publishDeckSuccess;

  /// Error state in publish sheet
  ///
  /// In en, this message translates to:
  /// **'Failed to publish. Please try again.'**
  String get publishDeckFailed;

  /// Badge for already-published deck
  ///
  /// In en, this message translates to:
  /// **'Published'**
  String get publishDeckAlreadyPublished;

  /// Re-publish to push a new version
  ///
  /// In en, this message translates to:
  /// **'Publish Changes'**
  String get publishDeckUpdate;

  /// Generic fallback error message
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred'**
  String get errorUnknown;

  /// Login failure: wrong credentials
  ///
  /// In en, this message translates to:
  /// **'Invalid username or password'**
  String get authInvalidCredentials;

  /// Register failure: username conflict
  ///
  /// In en, this message translates to:
  /// **'Username is already taken'**
  String get authUsernameAlreadyExists;

  /// Register failure: email conflict
  ///
  /// In en, this message translates to:
  /// **'Email is already in use'**
  String get authEmailAlreadyInUse;

  /// JWT is invalid, expired, or revoked
  ///
  /// In en, this message translates to:
  /// **'Session expired. Please log in again.'**
  String get authSessionExpired;

  /// Request made without auth token
  ///
  /// In en, this message translates to:
  /// **'Please log in to continue'**
  String get authTokenRequired;

  /// Forgot-password reset token validation failed
  ///
  /// In en, this message translates to:
  /// **'Reset link is invalid or expired'**
  String get authResetTokenInvalid;

  /// Generic login failure fallback
  ///
  /// In en, this message translates to:
  /// **'Login failed. Please try again.'**
  String get errorLoginFailed;

  /// Generic register failure fallback
  ///
  /// In en, this message translates to:
  /// **'Registration failed. Please try again.'**
  String get errorRegisterFailed;

  /// 409 when deleting a published source deck
  ///
  /// In en, this message translates to:
  /// **'Published decks cannot be deleted'**
  String get errorPublishedDeckCannotDelete;

  /// 409 when re-publishing with no new changes
  ///
  /// In en, this message translates to:
  /// **'No changes to publish'**
  String get errorNoChangesToPublish;

  /// 403 when source deck visibility blocks import
  ///
  /// In en, this message translates to:
  /// **'This deck is not available for import'**
  String get errorSourceDeckNotImportable;

  /// 403 when trying to import an import deck
  ///
  /// In en, this message translates to:
  /// **'Cannot re-import an already imported deck'**
  String get errorCannotImportImportedDeck;

  /// 403 when source deck has no published version
  ///
  /// In en, this message translates to:
  /// **'This deck has not been published yet'**
  String get errorSourceDeckNotPublished;

  /// 403 when editing facts on an imported deck
  ///
  /// In en, this message translates to:
  /// **'Imported decks cannot be modified'**
  String get errorCannotModifyImportedDeck;

  /// Section label for deck fields in discovery detail
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get discoveryDetailFields;

  /// Section label for deck description in discovery detail
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get discoveryDetailDescription;

  /// Fact count label in discovery detail
  ///
  /// In en, this message translates to:
  /// **'{count} cards'**
  String discoveryDetailFactCount(int count);

  /// Total number of times a catalog deck was imported, in discovery detail
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 import} other{{count} imports}}'**
  String discoveryDetailImportCount(int count);

  /// Error text shown when a network image fails to load
  ///
  /// In en, this message translates to:
  /// **'Load failed'**
  String get imageLoadFailed;

  /// Home screen daily goal card title
  ///
  /// In en, this message translates to:
  /// **'Daily Goal'**
  String get homeDailyGoal;

  /// Home screen learning path section title
  ///
  /// In en, this message translates to:
  /// **'Learning Path'**
  String get homeLearningPath;

  /// Home screen today pill label
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get homeToday;

  /// Home screen today focus section title
  ///
  /// In en, this message translates to:
  /// **'Today Focus'**
  String get homeTodayFocus;

  /// Home screen coaching text in today focus section
  ///
  /// In en, this message translates to:
  /// **'Finish one review round first, then add new cards from your study notes.'**
  String get homeTodayFocusText;

  /// API error: apiUserNotFound
  ///
  /// In en, this message translates to:
  /// **'User not found'**
  String get apiUserNotFound;

  /// API error: apiInvalidRequestPayload
  ///
  /// In en, this message translates to:
  /// **'Invalid request. Please try again.'**
  String get apiInvalidRequestPayload;

  /// API error: apiDeckNotFound
  ///
  /// In en, this message translates to:
  /// **'Deck not found'**
  String get apiDeckNotFound;

  /// API error: apiNotAuthorizedAccessDeck
  ///
  /// In en, this message translates to:
  /// **'You are not allowed to access this deck'**
  String get apiNotAuthorizedAccessDeck;

  /// API error: apiNotAuthorizedModifyDeck
  ///
  /// In en, this message translates to:
  /// **'You are not allowed to modify this deck'**
  String get apiNotAuthorizedModifyDeck;

  /// API error: apiNotAuthorizedDeleteDeck
  ///
  /// In en, this message translates to:
  /// **'You are not allowed to delete this deck'**
  String get apiNotAuthorizedDeleteDeck;

  /// API error: apiNotAuthorized
  ///
  /// In en, this message translates to:
  /// **'You are not authorized'**
  String get apiNotAuthorized;

  /// API error: apiServerRetrieveDeck
  ///
  /// In en, this message translates to:
  /// **'Could not load deck. Please try again.'**
  String get apiServerRetrieveDeck;

  /// API error: apiServerParseDeck
  ///
  /// In en, this message translates to:
  /// **'Deck data is corrupted. Please try again.'**
  String get apiServerParseDeck;

  /// API error: apiRegisterFieldsRequired
  ///
  /// In en, this message translates to:
  /// **'Username, password, and email are required'**
  String get apiRegisterFieldsRequired;

  /// API error: apiLoginFieldsRequired
  ///
  /// In en, this message translates to:
  /// **'Username and password are required'**
  String get apiLoginFieldsRequired;

  /// API error: apiServerCheckUsername
  ///
  /// In en, this message translates to:
  /// **'Could not verify username. Please try again.'**
  String get apiServerCheckUsername;

  /// API error: apiServerCheckEmail
  ///
  /// In en, this message translates to:
  /// **'Could not verify email. Please try again.'**
  String get apiServerCheckEmail;

  /// API error: apiServerHashPassword
  ///
  /// In en, this message translates to:
  /// **'Could not process password. Please try again.'**
  String get apiServerHashPassword;

  /// API error: apiServerSerializeUser
  ///
  /// In en, this message translates to:
  /// **'Could not save user data. Please try again.'**
  String get apiServerSerializeUser;

  /// API error: apiServerCreateUser
  ///
  /// In en, this message translates to:
  /// **'Could not create account. Please try again.'**
  String get apiServerCreateUser;

  /// API error: apiServerRetrieveUser
  ///
  /// In en, this message translates to:
  /// **'Could not load user data. Please try again.'**
  String get apiServerRetrieveUser;

  /// API error: apiServerParseUser
  ///
  /// In en, this message translates to:
  /// **'User data is corrupted. Please try again.'**
  String get apiServerParseUser;

  /// API error: apiServerGenerateToken
  ///
  /// In en, this message translates to:
  /// **'Could not sign in. Please try again.'**
  String get apiServerGenerateToken;

  /// API error: apiServerLogout
  ///
  /// In en, this message translates to:
  /// **'Could not log out. Please try again.'**
  String get apiServerLogout;

  /// API error: apiEmailRequired
  ///
  /// In en, this message translates to:
  /// **'Email is required'**
  String get apiEmailRequired;

  /// API error: apiEmailPasswordRequired
  ///
  /// In en, this message translates to:
  /// **'Email and password are required'**
  String get apiEmailPasswordRequired;

  /// API error: apiServerGenerateResetToken
  ///
  /// In en, this message translates to:
  /// **'Could not send reset email. Please try again.'**
  String get apiServerGenerateResetToken;

  /// API error: apiServerStoreResetToken
  ///
  /// In en, this message translates to:
  /// **'Could not process reset request. Please try again.'**
  String get apiServerStoreResetToken;

  /// API error: apiResetFieldsRequired
  ///
  /// In en, this message translates to:
  /// **'Reset token and new password are required'**
  String get apiResetFieldsRequired;

  /// API error: apiServerValidateResetToken
  ///
  /// In en, this message translates to:
  /// **'Could not validate reset link. Please try again.'**
  String get apiServerValidateResetToken;

  /// API error: apiServerResetPassword
  ///
  /// In en, this message translates to:
  /// **'Could not reset password. Please try again.'**
  String get apiServerResetPassword;

  /// API error: apiServerRetrieveProfile
  ///
  /// In en, this message translates to:
  /// **'Could not load profile. Please try again.'**
  String get apiServerRetrieveProfile;

  /// API error: apiDeckNameRequired
  ///
  /// In en, this message translates to:
  /// **'Deck name is required'**
  String get apiDeckNameRequired;

  /// API error: apiDeckFieldsRequired
  ///
  /// In en, this message translates to:
  /// **'At least one column name is required'**
  String get apiDeckFieldsRequired;

  /// API error: apiDeckFieldNameEmpty
  ///
  /// In en, this message translates to:
  /// **'Each column name must be non-empty'**
  String get apiDeckFieldNameEmpty;

  /// API error: apiDeckRateRequired
  ///
  /// In en, this message translates to:
  /// **'Daily new-card rate must be between 1 and 1000'**
  String get apiDeckRateRequired;

  /// API error: apiTagsOrTagIds
  ///
  /// In en, this message translates to:
  /// **'Provide either tags or tag IDs, not both'**
  String get apiTagsOrTagIds;

  /// API error: apiDeckDescriptionInvalidChars
  ///
  /// In en, this message translates to:
  /// **'Deck description contains invalid characters'**
  String get apiDeckDescriptionInvalidChars;

  /// API error: apiDeckDescriptionTooLong
  ///
  /// In en, this message translates to:
  /// **'Deck description must be at most 500 characters'**
  String get apiDeckDescriptionTooLong;

  /// API error: apiTagIdRequired
  ///
  /// In en, this message translates to:
  /// **'Tag ID is required'**
  String get apiTagIdRequired;

  /// API error: apiMaxTagsPerDeck
  ///
  /// In en, this message translates to:
  /// **'Maximum tags per deck reached'**
  String get apiMaxTagsPerDeck;

  /// API error: apiTagNameRequired
  ///
  /// In en, this message translates to:
  /// **'Tag name is required'**
  String get apiTagNameRequired;

  /// API error: apiTagNameInvalidChars
  ///
  /// In en, this message translates to:
  /// **'Tag name contains invalid characters'**
  String get apiTagNameInvalidChars;

  /// API error: apiTagNameTooLong
  ///
  /// In en, this message translates to:
  /// **'Tag name is too long (max 50 characters)'**
  String get apiTagNameTooLong;

  /// API error: apiTagNotFound
  ///
  /// In en, this message translates to:
  /// **'Tag not found'**
  String get apiTagNotFound;

  /// API error: apiServerResolveDeckTags
  ///
  /// In en, this message translates to:
  /// **'Could not resolve deck tags. Please try again.'**
  String get apiServerResolveDeckTags;

  /// API error: apiServerGenerateDeckId
  ///
  /// In en, this message translates to:
  /// **'Could not create deck. Please try again.'**
  String get apiServerGenerateDeckId;

  /// API error: apiServerMarshalDeck
  ///
  /// In en, this message translates to:
  /// **'Could not save deck. Please try again.'**
  String get apiServerMarshalDeck;

  /// API error: apiServerCreateDeck
  ///
  /// In en, this message translates to:
  /// **'Could not create deck. Please try again.'**
  String get apiServerCreateDeck;

  /// API error: apiServerPrepareDeckMedia
  ///
  /// In en, this message translates to:
  /// **'Could not prepare media storage. Please try again.'**
  String get apiServerPrepareDeckMedia;

  /// API error: apiDeckRateRange
  ///
  /// In en, this message translates to:
  /// **'Daily new-card rate must be between 1 and 1000'**
  String get apiDeckRateRange;

  /// API error: apiInvalidVisibility
  ///
  /// In en, this message translates to:
  /// **'Invalid visibility setting'**
  String get apiInvalidVisibility;

  /// API error: apiCannotChangeVisibilityAfterPublish
  ///
  /// In en, this message translates to:
  /// **'Cannot change visibility after publishing'**
  String get apiCannotChangeVisibilityAfterPublish;

  /// API error: apiCannotChangeVisibilityImported
  ///
  /// In en, this message translates to:
  /// **'Cannot change visibility on an imported deck'**
  String get apiCannotChangeVisibilityImported;

  /// API error: apiCannotChangeFieldsImported
  ///
  /// In en, this message translates to:
  /// **'Cannot change columns on an imported deck'**
  String get apiCannotChangeFieldsImported;

  /// API error: apiCannotChangeNameImported
  ///
  /// In en, this message translates to:
  /// **'Cannot change name on an imported deck'**
  String get apiCannotChangeNameImported;

  /// API error: apiCannotChangeDescriptionImported
  ///
  /// In en, this message translates to:
  /// **'Cannot change description on an imported deck'**
  String get apiCannotChangeDescriptionImported;

  /// API error: apiImportedDeckRateRequired
  ///
  /// In en, this message translates to:
  /// **'Daily new-card rate is required for imported deck updates'**
  String get apiImportedDeckRateRequired;

  /// API error: apiServerSerializeDeck
  ///
  /// In en, this message translates to:
  /// **'Could not save deck. Please try again.'**
  String get apiServerSerializeDeck;

  /// API error: apiServerLoadCards
  ///
  /// In en, this message translates to:
  /// **'Could not load cards. Please try again.'**
  String get apiServerLoadCards;

  /// API error: apiServerRescheduleCards
  ///
  /// In en, this message translates to:
  /// **'Could not reschedule cards. Please try again.'**
  String get apiServerRescheduleCards;

  /// API error: apiServerUpdateDeckCards
  ///
  /// In en, this message translates to:
  /// **'Could not update deck. Please try again.'**
  String get apiServerUpdateDeckCards;

  /// API error: apiServerUpdateDeck
  ///
  /// In en, this message translates to:
  /// **'Could not update deck. Please try again.'**
  String get apiServerUpdateDeck;

  /// API error: apiServerLoadFactsDelete
  ///
  /// In en, this message translates to:
  /// **'Could not delete deck. Please try again.'**
  String get apiServerLoadFactsDelete;

  /// API error: apiServerCleanupTags
  ///
  /// In en, this message translates to:
  /// **'Could not delete deck. Please try again.'**
  String get apiServerCleanupTags;

  /// API error: apiServerDeleteDeck
  ///
  /// In en, this message translates to:
  /// **'Could not delete deck. Please try again.'**
  String get apiServerDeleteDeck;

  /// API error: apiServerRevokeMediaGrants
  ///
  /// In en, this message translates to:
  /// **'Could not delete deck. Please try again.'**
  String get apiServerRevokeMediaGrants;

  /// API error: apiServerRetrieveDecks
  ///
  /// In en, this message translates to:
  /// **'Could not load decks. Please try again.'**
  String get apiServerRetrieveDecks;

  /// API error: apiServerRetrieveDeckData
  ///
  /// In en, this message translates to:
  /// **'Could not load deck. Please try again.'**
  String get apiServerRetrieveDeckData;

  /// API error: apiServerListCatalog
  ///
  /// In en, this message translates to:
  /// **'Could not load catalog. Please try again.'**
  String get apiServerListCatalog;

  /// API error: apiServerLoadCatalogDeck
  ///
  /// In en, this message translates to:
  /// **'Could not load deck details. Please try again.'**
  String get apiServerLoadCatalogDeck;

  /// API error: apiFirstPublishPublic
  ///
  /// In en, this message translates to:
  /// **'First publish requires public visibility'**
  String get apiFirstPublishPublic;

  /// API error: apiCannotPublishImported
  ///
  /// In en, this message translates to:
  /// **'Imported decks cannot be published'**
  String get apiCannotPublishImported;

  /// API error: apiSourceDeckIdRequired
  ///
  /// In en, this message translates to:
  /// **'Source deck ID is required'**
  String get apiSourceDeckIdRequired;

  /// API error: apiMaxFactTagsPerDeck
  ///
  /// In en, this message translates to:
  /// **'Maximum card tags per deck reached'**
  String get apiMaxFactTagsPerDeck;

  /// API error: apiUpdatesImportedOnly
  ///
  /// In en, this message translates to:
  /// **'Updates are only available for imported decks'**
  String get apiUpdatesImportedOnly;

  /// API error: apiNotImportedDeck
  ///
  /// In en, this message translates to:
  /// **'This is not an imported deck'**
  String get apiNotImportedDeck;

  /// API error: apiSourceDeckMissing
  ///
  /// In en, this message translates to:
  /// **'Source deck is missing'**
  String get apiSourceDeckMissing;

  /// API error: apiFactsArrayRequired
  ///
  /// In en, this message translates to:
  /// **'Cards are required'**
  String get apiFactsArrayRequired;

  /// API error: apiInvalidFactOperation
  ///
  /// In en, this message translates to:
  /// **'Invalid operation. Supported: append, prepend, shuffle, spread.'**
  String get apiInvalidFactOperation;

  /// API error: apiDeckRateMinForFacts
  ///
  /// In en, this message translates to:
  /// **'Set the daily new-card rate to at least 1 before adding cards'**
  String get apiDeckRateMinForFacts;

  /// API error: apiAtLeastOneFact
  ///
  /// In en, this message translates to:
  /// **'At least one card is required'**
  String get apiAtLeastOneFact;

  /// API error: apiTemplateInvalid
  ///
  /// In en, this message translates to:
  /// **'Card template is invalid'**
  String get apiTemplateInvalid;

  /// API error: apiEntryContentRequired
  ///
  /// In en, this message translates to:
  /// **'Each entry needs text, audio, image, video, or JSON'**
  String get apiEntryContentRequired;

  /// API error: apiFactNotFound
  ///
  /// In en, this message translates to:
  /// **'Card not found'**
  String get apiFactNotFound;

  /// API error: apiServerAddFacts
  ///
  /// In en, this message translates to:
  /// **'Could not add cards. Please try again.'**
  String get apiServerAddFacts;

  /// API error: apiServerMergeFacts
  ///
  /// In en, this message translates to:
  /// **'Could not add cards. Please try again.'**
  String get apiServerMergeFacts;

  /// API error: apiServerSerializeFact
  ///
  /// In en, this message translates to:
  /// **'Could not save card. Please try again.'**
  String get apiServerSerializeFact;

  /// API error: apiServerRebuildTemplate
  ///
  /// In en, this message translates to:
  /// **'Could not update card. Please try again.'**
  String get apiServerRebuildTemplate;

  /// API error: apiServerRetrieveCards
  ///
  /// In en, this message translates to:
  /// **'Could not load cards. Please try again.'**
  String get apiServerRetrieveCards;

  /// API error: apiServerSerializeCard
  ///
  /// In en, this message translates to:
  /// **'Could not save card. Please try again.'**
  String get apiServerSerializeCard;

  /// API error: apiServerUpdateFact
  ///
  /// In en, this message translates to:
  /// **'Could not update card. Please try again.'**
  String get apiServerUpdateFact;

  /// API error: apiServerRemoveFactTags
  ///
  /// In en, this message translates to:
  /// **'Could not update card. Please try again.'**
  String get apiServerRemoveFactTags;

  /// API error: apiServerRemoveFact
  ///
  /// In en, this message translates to:
  /// **'Could not remove card. Please try again.'**
  String get apiServerRemoveFact;

  /// API error: apiServerDeleteFact
  ///
  /// In en, this message translates to:
  /// **'Could not delete card. Please try again.'**
  String get apiServerDeleteFact;

  /// API error: apiServerRetrieveFacts
  ///
  /// In en, this message translates to:
  /// **'Could not load cards. Please try again.'**
  String get apiServerRetrieveFacts;

  /// API error: apiServerRetrieveFactTags
  ///
  /// In en, this message translates to:
  /// **'Could not load card tags. Please try again.'**
  String get apiServerRetrieveFactTags;

  /// API error: apiServerCheckFact
  ///
  /// In en, this message translates to:
  /// **'Could not verify card. Please try again.'**
  String get apiServerCheckFact;

  /// API error: apiInvalidUsedOnFilter
  ///
  /// In en, this message translates to:
  /// **'Invalid filter value'**
  String get apiInvalidUsedOnFilter;

  /// API error: apiUsedOnRequired
  ///
  /// In en, this message translates to:
  /// **'Filter type is required when deck ID is set'**
  String get apiUsedOnRequired;

  /// API error: apiDeckIdRequiredForFact
  ///
  /// In en, this message translates to:
  /// **'Deck ID is required for card filter'**
  String get apiDeckIdRequiredForFact;

  /// API error: apiServerRetrieveTags
  ///
  /// In en, this message translates to:
  /// **'Could not load tags. Please try again.'**
  String get apiServerRetrieveTags;

  /// API error: apiServerCheckTags
  ///
  /// In en, this message translates to:
  /// **'Could not verify tags. Please try again.'**
  String get apiServerCheckTags;

  /// API error: apiServerCheckTagName
  ///
  /// In en, this message translates to:
  /// **'Could not verify tag name. Please try again.'**
  String get apiServerCheckTagName;

  /// API error: apiServerGenerateTagId
  ///
  /// In en, this message translates to:
  /// **'Could not create tag. Please try again.'**
  String get apiServerGenerateTagId;

  /// API error: apiServerCreateTag
  ///
  /// In en, this message translates to:
  /// **'Could not create tag. Please try again.'**
  String get apiServerCreateTag;

  /// API error: apiServerSerializeTag
  ///
  /// In en, this message translates to:
  /// **'Could not save tag. Please try again.'**
  String get apiServerSerializeTag;

  /// API error: apiServerSaveTag
  ///
  /// In en, this message translates to:
  /// **'Could not save tag. Please try again.'**
  String get apiServerSaveTag;

  /// API error: apiServerAssociateTag
  ///
  /// In en, this message translates to:
  /// **'Could not add tag. Please try again.'**
  String get apiServerAssociateTag;

  /// API error: apiServerRemoveTag
  ///
  /// In en, this message translates to:
  /// **'Could not remove tag. Please try again.'**
  String get apiServerRemoveTag;

  /// API error: apiServerLoadTags
  ///
  /// In en, this message translates to:
  /// **'Could not load tags. Please try again.'**
  String get apiServerLoadTags;

  /// API error: apiFactIdRequired
  ///
  /// In en, this message translates to:
  /// **'Card ID is required'**
  String get apiFactIdRequired;

  /// API error: apiTemplateRequired
  ///
  /// In en, this message translates to:
  /// **'Card template is required'**
  String get apiTemplateRequired;

  /// API error: apiTemplateExists
  ///
  /// In en, this message translates to:
  /// **'A template already exists for this card'**
  String get apiTemplateExists;

  /// API error: apiCardNotFound
  ///
  /// In en, this message translates to:
  /// **'Card not found'**
  String get apiCardNotFound;

  /// API error: apiCardIdRequired
  ///
  /// In en, this message translates to:
  /// **'Card ID is required'**
  String get apiCardIdRequired;

  /// API error: apiCardIdEmpty
  ///
  /// In en, this message translates to:
  /// **'Card ID must not be empty'**
  String get apiCardIdEmpty;

  /// API error: apiIntervalOrHiddenRequired
  ///
  /// In en, this message translates to:
  /// **'Include either interval or hidden field'**
  String get apiIntervalOrHiddenRequired;

  /// API error: apiIntervalAndHiddenConflict
  ///
  /// In en, this message translates to:
  /// **'Cannot send both interval and hidden in one request'**
  String get apiIntervalAndHiddenConflict;

  /// API error: apiLastReviewRequired
  ///
  /// In en, this message translates to:
  /// **'last_review is required with interval updates'**
  String get apiLastReviewRequired;

  /// API error: apiLastReviewIntervalOnly
  ///
  /// In en, this message translates to:
  /// **'last_review is only valid with interval updates'**
  String get apiLastReviewIntervalOnly;

  /// API error: apiLastReviewNumeric
  ///
  /// In en, this message translates to:
  /// **'last_review must be a numeric Unix timestamp'**
  String get apiLastReviewNumeric;

  /// API error: apiLastReviewWhole
  ///
  /// In en, this message translates to:
  /// **'last_review must be a whole-number Unix timestamp'**
  String get apiLastReviewWhole;

  /// API error: apiLastReviewPositive
  ///
  /// In en, this message translates to:
  /// **'last_review must be a positive Unix timestamp'**
  String get apiLastReviewPositive;

  /// API error: apiIntervalNumeric
  ///
  /// In en, this message translates to:
  /// **'interval must be a number'**
  String get apiIntervalNumeric;

  /// API error: apiIntervalPositive
  ///
  /// In en, this message translates to:
  /// **'interval must be a positive number'**
  String get apiIntervalPositive;

  /// API error: apiHiddenBoolean
  ///
  /// In en, this message translates to:
  /// **'hidden must be true or false'**
  String get apiHiddenBoolean;

  /// API error: apiUnsupportedCardOperation
  ///
  /// In en, this message translates to:
  /// **'Supported operations: interval, visibility'**
  String get apiUnsupportedCardOperation;

  /// API error: apiCardTemplateInvalidForFact
  ///
  /// In en, this message translates to:
  /// **'Invalid template for this card'**
  String get apiCardTemplateInvalidForFact;

  /// API error: apiServerUpdateCardRedis
  ///
  /// In en, this message translates to:
  /// **'Could not update card. Please try again.'**
  String get apiServerUpdateCardRedis;

  /// API error: apiServerCheckCardMembership
  ///
  /// In en, this message translates to:
  /// **'Could not verify card. Please try again.'**
  String get apiServerCheckCardMembership;

  /// API error: apiServerParseCard
  ///
  /// In en, this message translates to:
  /// **'Card data is corrupted. Please try again.'**
  String get apiServerParseCard;

  /// API error: apiServerUpdateCard
  ///
  /// In en, this message translates to:
  /// **'Could not update card. Please try again.'**
  String get apiServerUpdateCard;

  /// API error: apiServerCheckCard
  ///
  /// In en, this message translates to:
  /// **'Could not verify card. Please try again.'**
  String get apiServerCheckCard;

  /// API error: apiServerDeleteCard
  ///
  /// In en, this message translates to:
  /// **'Could not delete card. Please try again.'**
  String get apiServerDeleteCard;

  /// API error: apiServerGenerateCardId
  ///
  /// In en, this message translates to:
  /// **'Could not create card. Please try again.'**
  String get apiServerGenerateCardId;

  /// API error: apiServerMergeCard
  ///
  /// In en, this message translates to:
  /// **'Could not add card. Please try again.'**
  String get apiServerMergeCard;

  /// API error: apiServerAddCard
  ///
  /// In en, this message translates to:
  /// **'Could not add card. Please try again.'**
  String get apiServerAddCard;

  /// API error: apiServerParseFact
  ///
  /// In en, this message translates to:
  /// **'Card data is corrupted. Please try again.'**
  String get apiServerParseFact;

  /// API error: apiInvalidMultipart
  ///
  /// In en, this message translates to:
  /// **'Invalid file upload'**
  String get apiInvalidMultipart;

  /// API error: apiMissingFileField
  ///
  /// In en, this message translates to:
  /// **'No file selected or file field is invalid'**
  String get apiMissingFileField;

  /// API error: apiMediaDeckIdRequired
  ///
  /// In en, this message translates to:
  /// **'Deck ID is required for media upload'**
  String get apiMediaDeckIdRequired;

  /// API error: apiClientIdInUse
  ///
  /// In en, this message translates to:
  /// **'Upload ID already in use. Please retry.'**
  String get apiClientIdInUse;

  /// API error: apiFileTooLarge
  ///
  /// In en, this message translates to:
  /// **'File is too large'**
  String get apiFileTooLarge;

  /// API error: apiUnsupportedMediaType
  ///
  /// In en, this message translates to:
  /// **'Unsupported file type'**
  String get apiUnsupportedMediaType;

  /// API error: apiInvalidJsonDocument
  ///
  /// In en, this message translates to:
  /// **'Invalid JSON file'**
  String get apiInvalidJsonDocument;

  /// API error: apiMediaStorageNotConfigured
  ///
  /// In en, this message translates to:
  /// **'Media storage is not available'**
  String get apiMediaStorageNotConfigured;

  /// API error: apiFailedCheckClientId
  ///
  /// In en, this message translates to:
  /// **'Upload failed. Please try again.'**
  String get apiFailedCheckClientId;

  /// API error: apiFailedVerifyDeck
  ///
  /// In en, this message translates to:
  /// **'Could not verify deck. Please try again.'**
  String get apiFailedVerifyDeck;

  /// API error: apiFailedReadFile
  ///
  /// In en, this message translates to:
  /// **'Could not read file. Please try again.'**
  String get apiFailedReadFile;

  /// API error: apiFailedGenerateId
  ///
  /// In en, this message translates to:
  /// **'Upload failed. Please try again.'**
  String get apiFailedGenerateId;

  /// API error: apiFailedPrepareMedia
  ///
  /// In en, this message translates to:
  /// **'Upload failed. Please try again.'**
  String get apiFailedPrepareMedia;

  /// API error: apiFailedStoreFile
  ///
  /// In en, this message translates to:
  /// **'Could not save file. Please try again.'**
  String get apiFailedStoreFile;

  /// API error: apiFailedSaveMetadata
  ///
  /// In en, this message translates to:
  /// **'Could not save file info. Please try again.'**
  String get apiFailedSaveMetadata;

  /// API error: apiMediaVersionRequired
  ///
  /// In en, this message translates to:
  /// **'Version parameter is required for this media'**
  String get apiMediaVersionRequired;

  /// API error: apiAccessDenied
  ///
  /// In en, this message translates to:
  /// **'Access denied'**
  String get apiAccessDenied;

  /// API error: apiMediaNotFound
  ///
  /// In en, this message translates to:
  /// **'Media not found'**
  String get apiMediaNotFound;

  /// API error: apiMediaFileNotFound
  ///
  /// In en, this message translates to:
  /// **'Media file not found'**
  String get apiMediaFileNotFound;

  /// API error: apiFailedListMedia
  ///
  /// In en, this message translates to:
  /// **'Could not load media. Please try again.'**
  String get apiFailedListMedia;

  /// API error: apiFailedLoadMedia
  ///
  /// In en, this message translates to:
  /// **'Could not load media. Please try again.'**
  String get apiFailedLoadMedia;

  /// API error: apiFeedbackImportedOnly
  ///
  /// In en, this message translates to:
  /// **'Contributions are only available on imported decks'**
  String get apiFeedbackImportedOnly;

  /// API error: apiFeedbackSourceNotPublished
  ///
  /// In en, this message translates to:
  /// **'Source deck is not published'**
  String get apiFeedbackSourceNotPublished;

  /// API error: apiFeedbackMessageLength
  ///
  /// In en, this message translates to:
  /// **'Message must be 1–2000 characters'**
  String get apiFeedbackMessageLength;

  /// API error: apiEntryIndexOutOfRange
  ///
  /// In en, this message translates to:
  /// **'Entry index is out of range'**
  String get apiEntryIndexOutOfRange;

  /// API error: apiProposedEntriesContent
  ///
  /// In en, this message translates to:
  /// **'Proposed entries must have content'**
  String get apiProposedEntriesContent;

  /// API error: apiProposedEntriesLength
  ///
  /// In en, this message translates to:
  /// **'Proposed entries must match the card\'s columns'**
  String get apiProposedEntriesLength;

  /// API error: apiProposedEntriesDiffer
  ///
  /// In en, this message translates to:
  /// **'Proposed entries must differ from the original'**
  String get apiProposedEntriesDiffer;

  /// API error: apiFactNotInSnapshot
  ///
  /// In en, this message translates to:
  /// **'Card is not in the pinned snapshot'**
  String get apiFactNotInSnapshot;

  /// API error: apiFeedbackDeckNotFound
  ///
  /// In en, this message translates to:
  /// **'Deck not found'**
  String get apiFeedbackDeckNotFound;

  /// API error: apiFeedbackFactNotFound
  ///
  /// In en, this message translates to:
  /// **'Card not found'**
  String get apiFeedbackFactNotFound;

  /// API error: apiFeedbackDailyLimit
  ///
  /// In en, this message translates to:
  /// **'Daily contribution limit reached. Try again tomorrow.'**
  String get apiFeedbackDailyLimit;

  /// API error: apiServerSubmitFeedback
  ///
  /// In en, this message translates to:
  /// **'Could not submit feedback. Please try again.'**
  String get apiServerSubmitFeedback;

  /// API error: apiFeedbackInboxSourceOnly
  ///
  /// In en, this message translates to:
  /// **'Contribution inbox is only available on source decks'**
  String get apiFeedbackInboxSourceOnly;

  /// API error: apiServerListFeedback
  ///
  /// In en, this message translates to:
  /// **'Could not load feedback. Please try again.'**
  String get apiServerListFeedback;

  /// API error: apiInvalidFeedbackStatus
  ///
  /// In en, this message translates to:
  /// **'Invalid feedback status'**
  String get apiInvalidFeedbackStatus;

  /// API error: apiFeedbackNotFound
  ///
  /// In en, this message translates to:
  /// **'Contribution not found'**
  String get apiFeedbackNotFound;

  /// API error: apiServerUpdateFeedback
  ///
  /// In en, this message translates to:
  /// **'Could not update feedback. Please try again.'**
  String get apiServerUpdateFeedback;

  /// API error: apiProposedEntriesRequiredAccept
  ///
  /// In en, this message translates to:
  /// **'Proposed entries are required to accept feedback'**
  String get apiProposedEntriesRequiredAccept;

  /// API error: apiFactNotOnSourceDeck
  ///
  /// In en, this message translates to:
  /// **'Card not found on source deck'**
  String get apiFactNotOnSourceDeck;

  /// API error: apiReportCannotBeAccepted
  ///
  /// In en, this message translates to:
  /// **'Report cannot be accepted'**
  String get apiReportCannotBeAccepted;

  /// API error: apiServerAcceptFeedback
  ///
  /// In en, this message translates to:
  /// **'Could not accept feedback. Please try again.'**
  String get apiServerAcceptFeedback;

  /// API error: apiBadCertificate
  ///
  /// In en, this message translates to:
  /// **'Secure connection failed'**
  String get apiBadCertificate;

  /// API error: apiBadResponse
  ///
  /// In en, this message translates to:
  /// **'Unexpected server response'**
  String get apiBadResponse;

  /// API error: apiRequestCancel
  ///
  /// In en, this message translates to:
  /// **'Request was cancelled'**
  String get apiRequestCancel;

  /// API error: apiUnknownError
  ///
  /// In en, this message translates to:
  /// **'An unexpected error occurred'**
  String get apiUnknownError;

  /// API error: errorServerError
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again later.'**
  String get errorServerError;

  /// API error pattern: apiFactEntryRequired
  ///
  /// In en, this message translates to:
  /// **'Card {index}: at least one entry is required'**
  String apiFactEntryRequired(int index);

  /// API error pattern: apiFactEntryContent
  ///
  /// In en, this message translates to:
  /// **'Card {index}: each entry needs text, audio, image, video, or JSON'**
  String apiFactEntryContent(int index);

  /// API error pattern: apiInvalidTemplate
  ///
  /// In en, this message translates to:
  /// **'Invalid template for this card'**
  String get apiInvalidTemplate;

  /// API error pattern: apiNegativeInterval
  ///
  /// In en, this message translates to:
  /// **'Something went wrong with this card. Try removing entry {factId}.'**
  String apiNegativeInterval(String factId);

  /// API error pattern: apiUnsupportedMediaMime
  ///
  /// In en, this message translates to:
  /// **'Unsupported file type: {mime}'**
  String apiUnsupportedMediaMime(String mime);

  /// API error pattern: apiInvalidTargetVersion
  ///
  /// In en, this message translates to:
  /// **'Invalid target version'**
  String get apiInvalidTargetVersion;

  /// Deck study submit failure
  ///
  /// In en, this message translates to:
  /// **'Could not save card progress. Please try again.'**
  String get errorSubmitCardFailed;

  /// Menu action to check imported deck updates
  ///
  /// In en, this message translates to:
  /// **'Check updates'**
  String get deckCheckUpdates;

  /// Action label to sync imported deck
  ///
  /// In en, this message translates to:
  /// **'Update deck'**
  String get deckSyncNow;

  /// Shown when imported deck has no updates
  ///
  /// In en, this message translates to:
  /// **'Already up to date'**
  String get deckUpToDate;

  /// Toast after imported deck sync succeeds
  ///
  /// In en, this message translates to:
  /// **'Deck updated'**
  String get deckSyncSuccess;

  /// Version comparison for imported deck updates
  ///
  /// In en, this message translates to:
  /// **'Current v{source} -> latest v{latest}'**
  String deckUpdatesVersion(int source, int latest);

  /// Fact/media change counts in imported deck updates
  ///
  /// In en, this message translates to:
  /// **'Added {added}, edited {edited}, removed {removed}, media changes {media}'**
  String deckUpdatesCounts(int added, int edited, int removed, int media);

  /// Action to submit feedback for imported deck fact
  ///
  /// In en, this message translates to:
  /// **'Submit feedback'**
  String get feedbackSubmit;

  /// Hint text for feedback message input
  ///
  /// In en, this message translates to:
  /// **'Describe the issue for this card'**
  String get feedbackMessageHint;

  /// Validation error when feedback message is empty
  ///
  /// In en, this message translates to:
  /// **'Please enter feedback message'**
  String get feedbackMessageRequired;

  /// Toast after feedback submission succeeds
  ///
  /// In en, this message translates to:
  /// **'Feedback submitted'**
  String get feedbackSubmitSuccess;

  /// Card menu action to report a problem on an imported fact
  ///
  /// In en, this message translates to:
  /// **'Report issue'**
  String get reportIssue;

  /// Label for report issue category dropdown
  ///
  /// In en, this message translates to:
  /// **'Issue type'**
  String get reportIssueCategory;

  /// Report issue category: audio
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get reportIssueAudio;

  /// Report issue category: content
  ///
  /// In en, this message translates to:
  /// **'Content'**
  String get reportIssueContent;

  /// Report issue category: free-text other
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get reportIssueOther;

  /// Hint for optional details when a preset category is selected
  ///
  /// In en, this message translates to:
  /// **'Add details (optional)'**
  String get reportIssueDetailsHint;

  /// Hint for required details when Other is selected
  ///
  /// In en, this message translates to:
  /// **'Describe the issue'**
  String get reportIssueOtherHint;

  /// Validation when Other is selected without details
  ///
  /// In en, this message translates to:
  /// **'Please describe the issue'**
  String get reportIssueDetailsRequired;

  /// Primary button on report issue dialog
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get reportIssueSubmit;

  /// Toast after report issue submission succeeds
  ///
  /// In en, this message translates to:
  /// **'Issue reported'**
  String get reportIssueSuccess;

  /// Shown when fact edit opens an invalid empty fact
  ///
  /// In en, this message translates to:
  /// **'This card has no content'**
  String get factEditNoEntries;

  /// No description provided for @deckUpdatesAddedSection.
  ///
  /// In en, this message translates to:
  /// **'Added: {entries, plural, =1{1 entry} other{{entries} entries}} ({cards, plural, =1{1 card} other{{cards} cards}})'**
  String deckUpdatesAddedSection(int entries, int cards);

  /// No description provided for @deckUpdatesRemovedSection.
  ///
  /// In en, this message translates to:
  /// **'Removed: {entries, plural, =1{1 entry} other{{entries} entries}} ({cards, plural, =1{1 card} other{{cards} cards}})'**
  String deckUpdatesRemovedSection(int entries, int cards);

  /// No description provided for @deckUpdatesEditedSection.
  ///
  /// In en, this message translates to:
  /// **'Edited: {entries, plural, =1{1 entry} other{{entries} entries}} ({cards, plural, =1{1 card} other{{cards} cards}})'**
  String deckUpdatesEditedSection(int entries, int cards);

  /// No description provided for @deckUpdatesMediaSection.
  ///
  /// In en, this message translates to:
  /// **'Media changes ({count})'**
  String deckUpdatesMediaSection(int count);

  /// No description provided for @deckUpdatesTemplatesSection.
  ///
  /// In en, this message translates to:
  /// **'Card template changes ({count})'**
  String deckUpdatesTemplatesSection(int count);

  /// Shown when the deck description differs between source and latest
  ///
  /// In en, this message translates to:
  /// **'Description changed'**
  String get deckUpdatesDescriptionSection;

  /// Accept author publish for this fact on sync
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get deckUpdatesAccept;

  /// Reject the author publish for this fact and keep the local overlay when syncing
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get deckUpdatesKeepLocal;

  /// Hint that a fact update is already aligned with local overlay
  ///
  /// In en, this message translates to:
  /// **'aligned'**
  String get deckUpdatesAligned;

  /// Hint that the fact has a private local overlay
  ///
  /// In en, this message translates to:
  /// **'local overlay'**
  String get deckUpdatesLocalOverlay;

  /// Hint under Keep Local for facts with a private overlay
  ///
  /// In en, this message translates to:
  /// **'has local overlay'**
  String get deckUpdatesKeepHint;

  /// Hint under Accept for the default sync decision
  ///
  /// In en, this message translates to:
  /// **'default accept'**
  String get deckUpdatesAcceptHint;

  /// Label for fact content before the author update
  ///
  /// In en, this message translates to:
  /// **'Before update'**
  String get deckUpdatesBefore;

  /// Label for fact content after the author update
  ///
  /// In en, this message translates to:
  /// **'After update'**
  String get deckUpdatesAfter;

  /// Expand per-fact update review list
  ///
  /// In en, this message translates to:
  /// **'Review changes'**
  String get deckUpdatesReviewChanges;

  /// Collapse per-fact update review list
  ///
  /// In en, this message translates to:
  /// **'Hide review'**
  String get deckUpdatesHideReview;

  /// Submit private overlay as fact_edit contribution
  ///
  /// In en, this message translates to:
  /// **'Submit edit to author'**
  String get contributeFactEdit;

  /// No description provided for @contributeFactEditSuccess.
  ///
  /// In en, this message translates to:
  /// **'Edit submitted to author'**
  String get contributeFactEditSuccess;

  /// Submit fact tag add/remove as contribution
  ///
  /// In en, this message translates to:
  /// **'Submit tag changes'**
  String get contributeFactTags;

  /// No description provided for @contributeFactTagsSuccess.
  ///
  /// In en, this message translates to:
  /// **'Tag changes submitted'**
  String get contributeFactTagsSuccess;

  /// No description provided for @contributeNoTagChanges.
  ///
  /// In en, this message translates to:
  /// **'Change tags before submitting'**
  String get contributeNoTagChanges;

  /// No description provided for @contributeOptionalMessageHint.
  ///
  /// In en, this message translates to:
  /// **'Optional message for the author'**
  String get contributeOptionalMessageHint;

  /// No description provided for @contributionTypeFactEdit.
  ///
  /// In en, this message translates to:
  /// **'fact edit'**
  String get contributionTypeFactEdit;

  /// No description provided for @contributionTypeFactAdd.
  ///
  /// In en, this message translates to:
  /// **'fact add'**
  String get contributionTypeFactAdd;

  /// No description provided for @contributionTypeFactTags.
  ///
  /// In en, this message translates to:
  /// **'fact tag update'**
  String get contributionTypeFactTags;

  /// No description provided for @contributionTypeDeckTags.
  ///
  /// In en, this message translates to:
  /// **'deck tag update'**
  String get contributionTypeDeckTags;

  /// No description provided for @contributionTypeTemplateAdd.
  ///
  /// In en, this message translates to:
  /// **'template add'**
  String get contributionTypeTemplateAdd;

  /// No description provided for @contributionTypeFieldRename.
  ///
  /// In en, this message translates to:
  /// **'field rename'**
  String get contributionTypeFieldRename;

  /// No description provided for @contributionTypeDescriptionEdit.
  ///
  /// In en, this message translates to:
  /// **'description edit'**
  String get contributionTypeDescriptionEdit;

  /// No description provided for @contributionTypeReport.
  ///
  /// In en, this message translates to:
  /// **'report'**
  String get contributionTypeReport;

  /// No description provided for @contributionTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Contribution'**
  String get contributionTypeOther;

  /// No description provided for @videoLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load video'**
  String get videoLoadFailed;

  /// Author inbox menu for source decks
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get contributionsInbox;

  /// No description provided for @contributionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No open contributions'**
  String get contributionsEmpty;

  /// No description provided for @contributionsAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get contributionsAccept;

  /// No description provided for @contributionsAcceptAll.
  ///
  /// In en, this message translates to:
  /// **'Accept all ({count})'**
  String contributionsAcceptAll(int count);

  /// No description provided for @contributionsAcceptAllConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Accept all?'**
  String get contributionsAcceptAllConfirmTitle;

  /// No description provided for @contributionsAcceptAllConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Accept {count} contributions into your working copy? Reports are skipped.'**
  String contributionsAcceptAllConfirmMessage(int count);

  /// No description provided for @contributionsAcceptAllSuccess.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Accepted 1 contribution} other{Accepted {count} contributions}}'**
  String contributionsAcceptAllSuccess(int count);

  /// No description provided for @contributionsAcceptAllPartial.
  ///
  /// In en, this message translates to:
  /// **'Accepted {sent}; {failed} failed'**
  String contributionsAcceptAllPartial(int sent, int failed);

  /// No description provided for @contributionsAcceptAllProgress.
  ///
  /// In en, this message translates to:
  /// **'Accepting {done} of {total}…'**
  String contributionsAcceptAllProgress(int done, int total);

  /// No description provided for @contributionsDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get contributionsDismiss;

  /// Inbox button on a report: the author already fixed the fact, so close the report as resolved
  ///
  /// In en, this message translates to:
  /// **'Mark fixed'**
  String get contributionsMarkFixed;

  /// Inbox: a proposed edit changes this entry's image
  ///
  /// In en, this message translates to:
  /// **'Image changed'**
  String get contributionsImageChanged;

  /// Inbox: a proposed edit changes this entry's video
  ///
  /// In en, this message translates to:
  /// **'Video changed'**
  String get contributionsVideoChanged;

  /// Inbox: a proposed edit changes this entry's attached data (json)
  ///
  /// In en, this message translates to:
  /// **'Data changed'**
  String get contributionsDataChanged;

  /// Profile entry and screen title for the user's own contribution feedback
  ///
  /// In en, this message translates to:
  /// **'My contributions'**
  String get myContributions;

  /// Shown on My contributions when no author has reviewed anything yet
  ///
  /// In en, this message translates to:
  /// **'No feedback yet. When a deck author reviews your suggestions or reports, you\'ll see it here.'**
  String get myContributionsEmpty;

  /// Heading above the list of outcomes on My contributions
  ///
  /// In en, this message translates to:
  /// **'Recent feedback'**
  String get myContributionsRecent;

  /// An author accepted the user's contribution; target is the fact text or deck name
  ///
  /// In en, this message translates to:
  /// **'{by} accepted your contribution to “{target}”. Thank you!'**
  String contributionOutcomeAccepted(String by, String target);

  /// An author fixed what the user reported; target is the fact text or deck name
  ///
  /// In en, this message translates to:
  /// **'{by} fixed the problem you reported on “{target}”. Thanks for catching it!'**
  String contributionOutcomeFixed(String by, String target);

  /// An author closed the user's contribution without changes; target is the fact text or deck name
  ///
  /// In en, this message translates to:
  /// **'{by} reviewed your suggestion on “{target}” and kept it as is.'**
  String contributionOutcomeClosed(String by, String target);

  /// An author dismissed the user's report; target is the fact text or deck name
  ///
  /// In en, this message translates to:
  /// **'{by} checked the problem you reported on “{target}” and found no change was needed.'**
  String contributionOutcomeReportDismissed(String by, String target);

  /// Contribution count label: all accepted contributions
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get contributionKindTotal;

  /// Contribution count label: audio clips added where there was none
  ///
  /// In en, this message translates to:
  /// **'New clips'**
  String get contributionKindNewClips;

  /// Contribution count label: existing audio clips replaced
  ///
  /// In en, this message translates to:
  /// **'Replaced clips'**
  String get contributionKindReplacedClips;

  /// Contribution count label: edits that changed text
  ///
  /// In en, this message translates to:
  /// **'Text edits'**
  String get contributionKindTextEdits;

  /// Contribution count label: facts added
  ///
  /// In en, this message translates to:
  /// **'New entries'**
  String get contributionKindNewFacts;

  /// Contribution count label: QA reviews accepted
  ///
  /// In en, this message translates to:
  /// **'QA reviews'**
  String get contributionKindQaReviews;

  /// Contribution count label: entry sign-offs from accepted QA reviews; an entry signed again counts again
  ///
  /// In en, this message translates to:
  /// **'QA entry sign-offs'**
  String get contributionKindQaFacts;

  /// Contribution count label: reports the author fixed
  ///
  /// In en, this message translates to:
  /// **'Fixed reports'**
  String get contributionKindReports;

  /// Contribution count label: tags, fields, description and other changes
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get contributionKindOther;

  /// No description provided for @contributionsAccepted.
  ///
  /// In en, this message translates to:
  /// **'Contribution accepted'**
  String get contributionsAccepted;

  /// No description provided for @contributionsUpdated.
  ///
  /// In en, this message translates to:
  /// **'Contribution updated'**
  String get contributionsUpdated;

  /// No description provided for @contributionsLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get contributionsLoadMore;

  /// Label for baseline fact content in author contribution review
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get contributionsBefore;

  /// Label for proposed fact content in author contribution review
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get contributionsAfter;

  /// No description provided for @contributionsProposed.
  ///
  /// In en, this message translates to:
  /// **'Proposed'**
  String get contributionsProposed;

  /// No description provided for @contributionsReported.
  ///
  /// In en, this message translates to:
  /// **'Reported'**
  String get contributionsReported;

  /// No description provided for @contributionsFields.
  ///
  /// In en, this message translates to:
  /// **'Columns'**
  String get contributionsFields;

  /// No description provided for @contributionsDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get contributionsDescription;

  /// No description provided for @contributionsTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get contributionsTags;

  /// Label next to audio player for baseline contribution audio
  ///
  /// In en, this message translates to:
  /// **'Original'**
  String get contributionsPlayBefore;

  /// Label next to audio player for proposed contribution audio
  ///
  /// In en, this message translates to:
  /// **'Proposed'**
  String get contributionsPlayAfter;

  /// Shown in a fact edit contribution when no entry differs from the source fact
  ///
  /// In en, this message translates to:
  /// **'No changes to the current entry'**
  String get contributionsNoChanges;

  /// No description provided for @tagUsageCounts.
  ///
  /// In en, this message translates to:
  /// **'{decks} decks · {facts} entries'**
  String tagUsageCounts(int decks, int facts);

  /// No description provided for @tagFactRefLabel.
  ///
  /// In en, this message translates to:
  /// **'Deck {deckId} · Entry {factId}'**
  String tagFactRefLabel(String deckId, String factId);

  /// Importer menu for pending and sent contributions
  ///
  /// In en, this message translates to:
  /// **'Contributions'**
  String get pendingOutbox;

  /// No description provided for @pendingOutboxHint.
  ///
  /// In en, this message translates to:
  /// **'Local changes ready to send to the author, plus what you already sent from this device.'**
  String get pendingOutboxHint;

  /// No description provided for @pendingTabPending.
  ///
  /// In en, this message translates to:
  /// **'Pending ({count})'**
  String pendingTabPending(int count);

  /// No description provided for @pendingTabSent.
  ///
  /// In en, this message translates to:
  /// **'Sent ({count})'**
  String pendingTabSent(int count);

  /// No description provided for @pendingEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing pending. Edit or add cards on this imported deck — they show up here until you send them.'**
  String get pendingEmpty;

  /// No description provided for @pendingSentEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sent contributions stored on this device yet.'**
  String get pendingSentEmpty;

  /// No description provided for @pendingSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all ({count})'**
  String pendingSelectAll(int count);

  /// No description provided for @pendingSendSelected.
  ///
  /// In en, this message translates to:
  /// **'Send selected'**
  String get pendingSendSelected;

  /// No description provided for @pendingSendSelectedCount.
  ///
  /// In en, this message translates to:
  /// **'Send selected ({count})'**
  String pendingSendSelectedCount(int count);

  /// No description provided for @pendingDiscardSelected.
  ///
  /// In en, this message translates to:
  /// **'Discard selected'**
  String get pendingDiscardSelected;

  /// No description provided for @pendingClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get pendingClearAll;

  /// No description provided for @qaMode.
  ///
  /// In en, this message translates to:
  /// **'Quality Check'**
  String get qaMode;

  /// No description provided for @qaModeEmpty.
  ///
  /// In en, this message translates to:
  /// **'This deck has no cards to review.'**
  String get qaModeEmpty;

  /// No description provided for @qaModeFactLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load this card.'**
  String get qaModeFactLoadFailed;

  /// No description provided for @qaModeFactsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load cards. Check your connection and try again.'**
  String get qaModeFactsLoadFailed;

  /// QA walk header: facts verified in the picked columns out of all facts to verify
  ///
  /// In en, this message translates to:
  /// **'{verified} / {total} verified'**
  String qaModeProgress(int verified, int total);

  /// Tooltip on the badge of a deck whose every text/audio field is human-verified
  ///
  /// In en, this message translates to:
  /// **'Fully QA-verified'**
  String get qaVerifiedBadge;

  /// Discovery detail: section crediting importers whose contributions the author accepted
  ///
  /// In en, this message translates to:
  /// **'Contributors'**
  String get discoveryContributorsTitle;

  /// No description provided for @discoveryContributorsShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get discoveryContributorsShowAll;

  /// Discovery detail: contributors credited beyond the listed ones
  ///
  /// In en, this message translates to:
  /// **'+{count} more'**
  String discoveryContributorsOthers(int count);

  /// Discovery detail stat chip: people credited for accepted contributions
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 contributor} other{{count} contributors}}'**
  String discoveryDetailContributorCount(int count);

  /// No description provided for @qaModeVerifiedAspects.
  ///
  /// In en, this message translates to:
  /// **'Verified {verified}/{total}'**
  String qaModeVerifiedAspects(int verified, int total);

  /// No description provided for @qaModeEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited {count}'**
  String qaModeEdited(int count);

  /// No description provided for @qaModeColumnEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing to verify in this column'**
  String get qaModeColumnEmpty;

  /// No description provided for @qaModeChooseColumns.
  ///
  /// In en, this message translates to:
  /// **'Choose columns'**
  String get qaModeChooseColumns;

  /// No description provided for @qaModeChooseColumnsHint.
  ///
  /// In en, this message translates to:
  /// **'Only selected columns appear during this quality check. Your choice is remembered for this deck.'**
  String get qaModeChooseColumnsHint;

  /// No description provided for @qaModeStartWalk.
  ///
  /// In en, this message translates to:
  /// **'Start QA'**
  String get qaModeStartWalk;

  /// No description provided for @qaModeColumnComplete.
  ///
  /// In en, this message translates to:
  /// **'{label} {percent}%'**
  String qaModeColumnComplete(String label, int percent);

  /// No description provided for @qaModeColumnPercent.
  ///
  /// In en, this message translates to:
  /// **'{percent}%'**
  String qaModeColumnPercent(int percent);

  /// No description provided for @qaModePrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get qaModePrevious;

  /// QA walk: move to the next fact without signing this one off
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get qaModeSkip;

  /// No description provided for @qaModeVerify.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get qaModeVerify;

  /// No description provided for @qaModeWalkComplete.
  ///
  /// In en, this message translates to:
  /// **'You\'re done with these columns. Thank you.'**
  String get qaModeWalkComplete;

  /// No description provided for @qaModeDeleteFact.
  ///
  /// In en, this message translates to:
  /// **'Delete card'**
  String get qaModeDeleteFact;

  /// No description provided for @qaModeDeleteFactTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this card?'**
  String get qaModeDeleteFactTitle;

  /// No description provided for @qaModeDeleteFactConfirm.
  ///
  /// In en, this message translates to:
  /// **'This card and everything linked to it, including its review history, will be permanently deleted.'**
  String get qaModeDeleteFactConfirm;

  /// No description provided for @qaModeHideFact.
  ///
  /// In en, this message translates to:
  /// **'Hide card'**
  String get qaModeHideFact;

  /// No description provided for @qaModeHideFactTitle.
  ///
  /// In en, this message translates to:
  /// **'Hide this card?'**
  String get qaModeHideFactTitle;

  /// No description provided for @qaModeHideFactConfirm.
  ///
  /// In en, this message translates to:
  /// **'This card won\'t show up in your review queue anymore.'**
  String get qaModeHideFactConfirm;

  /// No description provided for @qaModeFactDeleted.
  ///
  /// In en, this message translates to:
  /// **'Card deleted'**
  String get qaModeFactDeleted;

  /// No description provided for @qaModeFactHidden.
  ///
  /// In en, this message translates to:
  /// **'Card hidden'**
  String get qaModeFactHidden;

  /// No description provided for @qaFlagRecheck.
  ///
  /// In en, this message translates to:
  /// **'Flag for recheck'**
  String get qaFlagRecheck;

  /// No description provided for @qaFlagRecheckDone.
  ///
  /// In en, this message translates to:
  /// **'Card is back in Quality Check'**
  String get qaFlagRecheckDone;

  /// Inbox label for a contribution asking the author to adopt an importer's QA sign-offs
  ///
  /// In en, this message translates to:
  /// **'QA review'**
  String get qaReviewType;

  /// No description provided for @qaReviewSummary.
  ///
  /// In en, this message translates to:
  /// **'{facts, plural, =1{Verified 1 entry} other{Verified {facts} entries}} ({aspects, plural, =1{1 check} other{{aspects} checks}})'**
  String qaReviewSummary(int facts, int aspects);

  /// No description provided for @qaReviewSharedNotice.
  ///
  /// In en, this message translates to:
  /// **'Your sign-offs are shared with the deck author when you leave Quality Check.'**
  String get qaReviewSharedNotice;

  /// No description provided for @qaReviewSent.
  ///
  /// In en, this message translates to:
  /// **'{aspects, plural, =1{Sent 1 check to the author} other{Sent {aspects} checks to the author}}'**
  String qaReviewSent(int aspects);

  /// No description provided for @qaReviewNothingToSend.
  ///
  /// In en, this message translates to:
  /// **'Nothing to send yet. Only checks that still match the author\'s version can be sent.'**
  String get qaReviewNothingToSend;

  /// No description provided for @qaReviewOwnDeck.
  ///
  /// In en, this message translates to:
  /// **'This is your own deck, so your sign-offs already count.'**
  String get qaReviewOwnDeck;

  /// No description provided for @qaReviewAccepted.
  ///
  /// In en, this message translates to:
  /// **'{signed, plural, =1{Signed off 1 check} other{Signed off {signed} checks}}'**
  String qaReviewAccepted(int signed);

  /// No description provided for @qaReviewViewFields.
  ///
  /// In en, this message translates to:
  /// **'Review checks'**
  String get qaReviewViewFields;

  /// No description provided for @qaReviewPreviewSummary.
  ///
  /// In en, this message translates to:
  /// **'{ready} of {total} checks ready to sign off'**
  String qaReviewPreviewSummary(int ready, int total);

  /// No description provided for @qaReviewStatusReady.
  ///
  /// In en, this message translates to:
  /// **'Ready'**
  String get qaReviewStatusReady;

  /// No description provided for @qaReviewStatusChanged.
  ///
  /// In en, this message translates to:
  /// **'Changed since'**
  String get qaReviewStatusChanged;

  /// No description provided for @qaReviewStatusVerified.
  ///
  /// In en, this message translates to:
  /// **'Already verified'**
  String get qaReviewStatusVerified;

  /// No description provided for @qaReviewStatusRemoved.
  ///
  /// In en, this message translates to:
  /// **'Entry removed'**
  String get qaReviewStatusRemoved;

  /// No description provided for @qaReviewAspectText.
  ///
  /// In en, this message translates to:
  /// **'text'**
  String get qaReviewAspectText;

  /// No description provided for @qaReviewAspectAudio.
  ///
  /// In en, this message translates to:
  /// **'audio'**
  String get qaReviewAspectAudio;

  /// No description provided for @qaReviewNoFields.
  ///
  /// In en, this message translates to:
  /// **'No checks in this request.'**
  String get qaReviewNoFields;

  /// No description provided for @qaVerifyConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Send verification'**
  String get qaVerifyConfirmTitle;

  /// No description provided for @qaVerifyConfirmFields.
  ///
  /// In en, this message translates to:
  /// **'Signing off: {fields}'**
  String qaVerifyConfirmFields(String fields);

  /// No description provided for @qaEditSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Edit sent to the author'**
  String get qaEditSubmitted;

  /// No description provided for @pendingSendSuccess.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Sent 1 contribution} other{Sent {count} contributions}}'**
  String pendingSendSuccess(int count);

  /// No description provided for @pendingSendPartial.
  ///
  /// In en, this message translates to:
  /// **'Sent {sent}; {failed} failed'**
  String pendingSendPartial(int sent, int failed);

  /// No description provided for @pendingDiscarded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Discarded 1 item} other{Discarded {count} items}}'**
  String pendingDiscarded(int count);

  /// No description provided for @pendingCleared.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Cleared 1 pending item} other{Cleared {count} pending items}}'**
  String pendingCleared(int count);

  /// No description provided for @pendingSkippedGone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item was already sent or removed} other{{count} items were already sent or removed}}'**
  String pendingSkippedGone(int count);

  /// No description provided for @pendingKindEdit.
  ///
  /// In en, this message translates to:
  /// **'Entry edit'**
  String get pendingKindEdit;

  /// No description provided for @pendingKindAdd.
  ///
  /// In en, this message translates to:
  /// **'New entry'**
  String get pendingKindAdd;

  /// No description provided for @pendingKindDeckTags.
  ///
  /// In en, this message translates to:
  /// **'Deck tags'**
  String get pendingKindDeckTags;

  /// No description provided for @pendingKindFactTags.
  ///
  /// In en, this message translates to:
  /// **'Entry tags'**
  String get pendingKindFactTags;

  /// No description provided for @pendingKindTemplate.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get pendingKindTemplate;

  /// No description provided for @pendingKindFieldRename.
  ///
  /// In en, this message translates to:
  /// **'Column change'**
  String get pendingKindFieldRename;

  /// No description provided for @pendingKindDescription.
  ///
  /// In en, this message translates to:
  /// **'Deck description'**
  String get pendingKindDescription;

  /// No description provided for @pendingKindReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get pendingKindReport;

  /// No description provided for @pendingNotSubmittable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t send from outbox yet'**
  String get pendingNotSubmittable;

  /// Forgot password sheet subtitle
  ///
  /// In en, this message translates to:
  /// **'Enter your account email and we will send a reset link.'**
  String get forgotPasswordHint;

  /// Reset password screen title
  ///
  /// In en, this message translates to:
  /// **'Set a new password'**
  String get resetPasswordTitle;

  /// Reset password screen subtitle
  ///
  /// In en, this message translates to:
  /// **'Choose a new password for your account.'**
  String get resetPasswordHint;

  /// Shown after successful password reset
  ///
  /// In en, this message translates to:
  /// **'Password reset successfully. You can log in now.'**
  String get resetPasswordSuccess;

  /// Reset screen opened without a token
  ///
  /// In en, this message translates to:
  /// **'Reset link is missing or invalid.'**
  String get resetPasswordMissingToken;

  /// New password field label
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// Verify email screen title
  ///
  /// In en, this message translates to:
  /// **'Verify email'**
  String get verifyEmailTitle;

  /// Verify email screen link that opens the web login page in the browser
  ///
  /// In en, this message translates to:
  /// **'Continue on the web'**
  String get verifyEmailContinueOnWeb;

  /// Shown after successful email verification
  ///
  /// In en, this message translates to:
  /// **'Email verified successfully.'**
  String get verifyEmailSuccess;

  /// Verify screen opened without a token
  ///
  /// In en, this message translates to:
  /// **'Verification link is missing or invalid.'**
  String get verifyEmailMissingToken;

  /// Shown while verifying email token
  ///
  /// In en, this message translates to:
  /// **'Verifying your email…'**
  String get verifyEmailInProgress;

  /// Register success with soft verification hint
  ///
  /// In en, this message translates to:
  /// **'Check your email to finish signing up. Your account is created when you open the link.'**
  String get registerSuccessCheckEmail;

  /// Heading of the sign-up code screen
  ///
  /// In en, this message translates to:
  /// **'Enter the code'**
  String get signupCodeTitle;

  /// Sign-up code screen: where the code was sent
  ///
  /// In en, this message translates to:
  /// **'We emailed a 6-digit code to {email}. It expires in 15 minutes.'**
  String signupCodeSentTo(String email);

  /// Sign-up code field label
  ///
  /// In en, this message translates to:
  /// **'6-digit code'**
  String get signupCodeLabel;

  /// Button that submits the sign-up code
  ///
  /// In en, this message translates to:
  /// **'Finish signing up'**
  String get signupCodeSubmit;

  /// Button that emails another sign-up code
  ///
  /// In en, this message translates to:
  /// **'Send a new code'**
  String get signupCodeResend;

  /// Disabled resend button while waiting
  ///
  /// In en, this message translates to:
  /// **'Send a new code in {seconds}s'**
  String signupCodeResendIn(int seconds);

  /// Shown after another sign-up code was emailed
  ///
  /// In en, this message translates to:
  /// **'New code sent. Use the newest one.'**
  String get signupCodeResent;

  /// Sign-up code is too short
  ///
  /// In en, this message translates to:
  /// **'Enter all 6 digits.'**
  String get signupCodeIncomplete;

  /// API error: Invalid or expired code
  ///
  /// In en, this message translates to:
  /// **'That code is wrong or has expired.'**
  String get signupCodeInvalid;

  /// API error: sign-up email requested again too soon
  ///
  /// In en, this message translates to:
  /// **'Please wait a minute before asking for another code.'**
  String get signupCodeWait;

  /// Profile banner when email_verified is false
  ///
  /// In en, this message translates to:
  /// **'Your email is not verified yet. Verify it to publish decks and send contributions.'**
  String get emailNotVerified;

  /// Button to resend verification email
  ///
  /// In en, this message translates to:
  /// **'Resend verification email'**
  String get resendVerification;

  /// Anti-enumeration confirmation after resend verification
  ///
  /// In en, this message translates to:
  /// **'If the email is unverified, a verification link has been sent.'**
  String get verificationEmailSent;

  /// Invalid or expired email verification token
  ///
  /// In en, this message translates to:
  /// **'Verification link is invalid or expired'**
  String get authVerifyTokenInvalid;

  /// Verify-email screen when the link was already used or expired; retrying cannot help
  ///
  /// In en, this message translates to:
  /// **'This link has already been used or has expired. If you already verified your email, log in. Otherwise, sign up again.'**
  String get verifyEmailLinkUsed;

  /// Tooltip on the check icon next to the profile email when email_verified is true
  ///
  /// In en, this message translates to:
  /// **'Email verified'**
  String get emailVerifiedBadge;

  /// API error: Token is required
  ///
  /// In en, this message translates to:
  /// **'Token is required'**
  String get apiTokenRequired;

  /// API error validating verification token
  ///
  /// In en, this message translates to:
  /// **'Could not validate verification token. Please try again.'**
  String get apiServerValidateVerifyToken;

  /// API error verifying email
  ///
  /// In en, this message translates to:
  /// **'Could not verify email. Please try again.'**
  String get apiServerVerifyEmail;

  /// Shown when an undownloaded deck is opened offline
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to download this deck for offline study'**
  String get offlineDeckNeedsDownload;

  /// Shown on the study screen when loading the next card fails
  ///
  /// In en, this message translates to:
  /// **'Could not load the next card'**
  String get studyLoadFailed;

  /// Sync status: device offline
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get offlineSyncOffline;

  /// Sync status: reviews waiting to upload
  ///
  /// In en, this message translates to:
  /// **'Pending sync'**
  String get offlineSyncPending;

  /// Sync status: uploading reviews
  ///
  /// In en, this message translates to:
  /// **'Syncing'**
  String get offlineSyncSyncing;

  /// Sync status: some reviews were rejected
  ///
  /// In en, this message translates to:
  /// **'Sync failed'**
  String get offlineSyncFailed;

  /// Sync status: login expired
  ///
  /// In en, this message translates to:
  /// **'Re-login required'**
  String get offlineSyncNeedsLogin;

  /// Tooltip for the manual sync button
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get offlineSyncNow;

  /// Logout dialog when the offline queue is not empty
  ///
  /// In en, this message translates to:
  /// **'Some reviews have not been uploaded yet.'**
  String get logoutPendingSyncMessage;

  /// Logout option: upload first
  ///
  /// In en, this message translates to:
  /// **'Sync and log out'**
  String get logoutSyncAndLogout;

  /// Logout option: keep unsynced reviews
  ///
  /// In en, this message translates to:
  /// **'Keep and log out'**
  String get logoutKeepAndLogout;

  /// Logout option: delete unsynced reviews
  ///
  /// In en, this message translates to:
  /// **'Discard and log out'**
  String get logoutDiscardAndLogout;

  /// Logout dialog after a failed upload
  ///
  /// In en, this message translates to:
  /// **'Some reviews could not be uploaded. Keep them or discard them?'**
  String get logoutSyncIncomplete;

  /// Title of the dialog for reviews the server rejected
  ///
  /// In en, this message translates to:
  /// **'Reviews not uploaded'**
  String get offlineSyncRejectedTitle;

  /// Dialog message: number of queued reviews the server rejected
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The server rejected 1 review.} other{The server rejected {count} reviews.}}'**
  String offlineSyncRejectedMessage(int count);

  /// Dialog action: delete the reviews the server rejected
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get offlineSyncDiscardRejected;

  /// Tooltip for the deck list marker of decks downloaded for offline study
  ///
  /// In en, this message translates to:
  /// **'Available offline'**
  String get deckAvailableOffline;

  /// Progress dialog while unsynced reviews upload before logout
  ///
  /// In en, this message translates to:
  /// **'Uploading reviews…'**
  String get logoutSyncInProgress;

  /// Profile row, dialog title, and confirm button for account deletion
  ///
  /// In en, this message translates to:
  /// **'Delete account'**
  String get deleteAccount;

  /// Account deletion confirmation dialog message
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your account, your private decks, and your study progress. Published decks stay available to people who imported them, without your name. Enter your password to confirm.'**
  String get deleteAccountMessage;

  /// Account deletion error when the password is wrong
  ///
  /// In en, this message translates to:
  /// **'Incorrect password'**
  String get deleteAccountWrongPassword;

  /// API error: apiPasswordRequired
  ///
  /// In en, this message translates to:
  /// **'Password is required'**
  String get apiPasswordRequired;

  /// API error: apiTooManyDeleteAttempts
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get apiTooManyDeleteAttempts;

  /// API 403 email_not_verified on publish or contribute
  ///
  /// In en, this message translates to:
  /// **'Verify your email first. Open Profile to resend the link or change your address.'**
  String get emailVerificationRequired;

  /// API error: invalid email format
  ///
  /// In en, this message translates to:
  /// **'Invalid email address'**
  String get invalidEmailAddress;

  /// Change email: new address equals the current one
  ///
  /// In en, this message translates to:
  /// **'That is already your email'**
  String get changeEmailSame;

  /// Profile button and dialog title to change the account email
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get changeEmail;

  /// Change email dialog body with the current address
  ///
  /// In en, this message translates to:
  /// **'Current email: {email}. We will send a confirmation link to the new address; your email stays the same until you open it.'**
  String changeEmailMessage(String email);

  /// Change email dialog: new address field label
  ///
  /// In en, this message translates to:
  /// **'New email'**
  String get newEmail;

  /// Snack after changing the email
  ///
  /// In en, this message translates to:
  /// **'Check {email} for a confirmation link. Your email changes when you open it.'**
  String changeEmailSuccess(String email);

  /// API 429: too many failed password confirmations (change email)
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Please try again later.'**
  String get apiTooManyAttempts;

  /// Title and tooltip of the help explaining importer edits go to the author
  ///
  /// In en, this message translates to:
  /// **'Improve this deck together'**
  String get contributeHelpTitle;

  /// Help text explaining importer edits are sent to the deck author
  ///
  /// In en, this message translates to:
  /// **'Anyone using this deck can fix its cards. Your edit applies to your copy right away and is sent to the author to review. If they accept it, everyone who uses this deck gets the fix.'**
  String get contributeHelpMessage;

  /// Button closing the contribute help dialog
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get contributeHelpGotIt;

  /// Report sheet button that opens Edit Fact instead of reporting
  ///
  /// In en, this message translates to:
  /// **'Fix it yourself'**
  String get reportIssueFixYourself;

  /// Notice in Edit Fact on imported decks
  ///
  /// In en, this message translates to:
  /// **'Your edit will be sent to the author for review.'**
  String get factEditContributeNotice;

  /// Report sheet callout promoting Fix it yourself
  ///
  /// In en, this message translates to:
  /// **'Know the right answer? Fix it yourself and the author will review your edit.'**
  String get reportIssueFixYourselfHint;

  /// Tooltip shown when tapping the verified badge
  ///
  /// In en, this message translates to:
  /// **'All cards have been checked by a human.'**
  String get qaVerifiedBadgeExplain;

  /// Edit button tooltip and dialog title for the public display name
  ///
  /// In en, this message translates to:
  /// **'Display name'**
  String get displayName;

  /// Display name dialog: where the name appears and what an empty name does
  ///
  /// In en, this message translates to:
  /// **'Shown on decks you share and in contribution credits. Leave it empty to show your username, {username}.'**
  String displayNameMessage(String username);

  /// Snack after saving the display name
  ///
  /// In en, this message translates to:
  /// **'Display name updated'**
  String get displayNameUpdated;

  /// Server: display name held by another user or reserved
  ///
  /// In en, this message translates to:
  /// **'That display name is already taken'**
  String get apiDisplayNameTaken;

  /// Server: display name length out of range
  ///
  /// In en, this message translates to:
  /// **'Display name must be 2–32 characters'**
  String get apiDisplayNameLength;

  /// Server: display name has disallowed characters
  ///
  /// In en, this message translates to:
  /// **'Display name can\'t start with @ or contain line breaks or invisible characters'**
  String get apiDisplayNameInvalid;

  /// Server: display name was changed less than 7 days ago
  ///
  /// In en, this message translates to:
  /// **'You can change your display name once every 7 days'**
  String get apiDisplayNameWait;

  /// Menu item and sheet title for recordings and corrections offered by trusted signers
  ///
  /// In en, this message translates to:
  /// **'Verified matches'**
  String get sharedSuggestionsTitle;

  /// Switch that turns shared suggestions on or off for a deck
  ///
  /// In en, this message translates to:
  /// **'Suggest recordings and corrections from trusted signers'**
  String get sharedSuggestionsEnable;

  /// Counts of shared suggestions by status
  ///
  /// In en, this message translates to:
  /// **'{open} open · {accepted} accepted · {dismissed} dismissed · {withdrawn} withdrawn'**
  String sharedSuggestionsSummary(
    int open,
    int accepted,
    int dismissed,
    int withdrawn,
  );

  /// Empty state of the shared suggestions sheet
  ///
  /// In en, this message translates to:
  /// **'No open suggestions'**
  String get sharedSuggestionsEmpty;

  /// Suggestion kind: a recording for a card without one
  ///
  /// In en, this message translates to:
  /// **'New recording'**
  String get sharedSuggestionKindAdd;

  /// Suggestion kind: a signer's recording replaces the card's
  ///
  /// In en, this message translates to:
  /// **'Better recording'**
  String get sharedSuggestionKindReplace;

  /// Suggestion kind: corrected text
  ///
  /// In en, this message translates to:
  /// **'Text correction'**
  String get sharedSuggestionKindCorrect;

  /// Label of the card's current content
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get sharedSuggestionsBefore;

  /// Label of the suggested content
  ///
  /// In en, this message translates to:
  /// **'Suggested'**
  String get sharedSuggestionsAfter;

  /// Shown when one side of a suggestion has no recording
  ///
  /// In en, this message translates to:
  /// **'No recording'**
  String get sharedSuggestionsNoRecording;

  /// Warning on a correction: other columns lose their sign-off
  ///
  /// In en, this message translates to:
  /// **'Accepting removes the sign-off of: {columns}'**
  String sharedSuggestionsUnsigns(String columns);

  /// Who signed the suggested content
  ///
  /// In en, this message translates to:
  /// **'Signed off by {signer} in {deck}'**
  String sharedSuggestionsFrom(String signer, String deck);

  /// Accept every open shared suggestion
  ///
  /// In en, this message translates to:
  /// **'Accept all ({count})'**
  String sharedSuggestionsAcceptAll(int count);

  /// Dismiss every open shared suggestion
  ///
  /// In en, this message translates to:
  /// **'Dismiss all'**
  String get sharedSuggestionsDismissAll;

  /// Toast after accepting shared suggestions
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing to accept} =1{Accepted 1 suggestion} other{Accepted {count} suggestions}}'**
  String sharedSuggestionsAccepted(int count);

  /// Toast when suggestions changed before they were accepted
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 suggestion changed since you saw it and was not applied} other{{count} suggestions changed since you saw them and were not applied}}'**
  String sharedSuggestionsRefreshed(int count);

  /// Toast when accepting some suggestions failed
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 suggestion failed} other{{count} suggestions failed}}'**
  String sharedSuggestionsFailed(int count);

  /// Toast part: suggestions the signer withdrew before they were accepted
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 suggestion was withdrawn by its signer} other{{count} suggestions were withdrawn by their signer}}'**
  String sharedSuggestionsWithdrawn(int count);

  /// Toast after dismissing shared suggestions
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing was dismissed} =1{Suggestion dismissed} other{{count} suggestions dismissed}}'**
  String sharedSuggestionsDismissed(int count);

  /// Optional per-column tag, such as ja or en, that keeps look-alike texts apart when sharing recordings
  ///
  /// In en, this message translates to:
  /// **'Match tag (optional)'**
  String get deckFieldTagLabel;

  /// No description provided for @inboxVerifiedHelp.
  ///
  /// In en, this message translates to:
  /// **'Recordings and text corrections from trusted signers that match your cards. Nothing listed here changes a card until you accept it.'**
  String get inboxVerifiedHelp;

  /// No description provided for @inboxLearnersTitle.
  ///
  /// In en, this message translates to:
  /// **'From learners'**
  String get inboxLearnersTitle;

  /// No description provided for @inboxLearnersHelp.
  ///
  /// In en, this message translates to:
  /// **'Changes and reports from people who imported your deck. Accepting a change updates your working copy; publish to share it.'**
  String get inboxLearnersHelp;

  /// No description provided for @fieldTagAdd.
  ///
  /// In en, this message translates to:
  /// **'+ Tag'**
  String get fieldTagAdd;

  /// No description provided for @fieldTagHelp.
  ///
  /// In en, this message translates to:
  /// **'Cards are matched only when both the text and the tag are the same.'**
  String get fieldTagHelp;

  /// No description provided for @fieldTagNone.
  ///
  /// In en, this message translates to:
  /// **'No tag'**
  String get fieldTagNone;

  /// No description provided for @fieldTagInvalid.
  ///
  /// In en, this message translates to:
  /// **'Use letters, digits or hyphens, such as ja or zh-tw.'**
  String get fieldTagInvalid;

  /// No description provided for @fieldTagSearch.
  ///
  /// In en, this message translates to:
  /// **'Search languages or type a tag'**
  String get fieldTagSearch;

  /// No description provided for @fieldTagUse.
  ///
  /// In en, this message translates to:
  /// **'Use tag \"{tag}\"'**
  String fieldTagUse(String tag);

  /// Heading of the prompt offering to move cards to later days after a break
  ///
  /// In en, this message translates to:
  /// **'You don\'t have to review them all today. Choose how many.'**
  String get postponeHeading;

  /// Above the heading: time since the last review and all due cards, new ones included
  ///
  /// In en, this message translates to:
  /// **'You haven\'t reviewed for {days} days, and {count, plural, =1{1 card has} other{{count} cards have}} piled up.'**
  String postponeSummary(int days, int count);

  /// Cards to review today, at the ends and handle of the postpone slider
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 card} other{{count} cards}}'**
  String postponeDue(int count);

  /// Due cards split by kind
  ///
  /// In en, this message translates to:
  /// **'{reviews} due and {newCards} new'**
  String postponeSplit(int reviews, int newCards);

  /// Shown in the postpone prompt while a tag filter is on
  ///
  /// In en, this message translates to:
  /// **'This changes the whole deck, not just {tag}.'**
  String postponeWholeDeck(String tag);

  /// Under the postpone slider: reviewing only a few cards is fine
  ///
  /// In en, this message translates to:
  /// **'Start small and keep going.'**
  String get postponeEncouragement;

  /// Applies the postpone, leaving this many cards for today
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Move all to later} =1{Review 1 card} other{Review {count} cards}}'**
  String postponeApply(int count);

  /// Error after a failed postpone request
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t move your cards. Try again.'**
  String get postponeFailed;

  /// Shown when the downloaded cards could not be updated after skipping time
  ///
  /// In en, this message translates to:
  /// **'Connect to the internet to update this deck\'s schedule'**
  String get offlineCardsOutdated;

  /// Title when no card is due; name of the tag or deck
  ///
  /// In en, this message translates to:
  /// **'No due cards left in {name}'**
  String studyDoneTitle(String name);

  /// Replaces studyDoneTitle once a card is due again; name of the tag or deck
  ///
  /// In en, this message translates to:
  /// **'A card is due in {name}'**
  String studyDoneCardDue(String name);

  /// Shown once a day after the last due card
  ///
  /// In en, this message translates to:
  /// **'Nice work!'**
  String get studyDoneGoal;

  /// Shown when no unseen card is left; name of the tag or deck
  ///
  /// In en, this message translates to:
  /// **'You\'ve seen every card in {name}'**
  String studyDoneAllSeen(String name);

  /// Time until the next card is due, e.g. 8 min
  ///
  /// In en, this message translates to:
  /// **'Next due card in {duration}'**
  String studyDoneNextCard(String duration);

  /// Button once a card is due again
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get studyContinue;

  /// Review seen cards before they are due
  ///
  /// In en, this message translates to:
  /// **'Keep reviewing'**
  String get studyKeepReviewing;

  /// Go through the seen cards again
  ///
  /// In en, this message translates to:
  /// **'Review again'**
  String get studyAgain;

  /// Replaces studyAgain once every card has come up; the cards keep repeating
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{You\'ve been through the only card} other{You\'ve been through all {count} cards}}'**
  String studyAgainAllReviewed(int count);

  /// Different cards that came up since Review again was chosen, out of all cards studied before
  ///
  /// In en, this message translates to:
  /// **'{total, plural, =1{{count} of 1 card seen} other{{count} of {total} cards seen}}'**
  String studyAgainProgress(int count, int total);

  /// Name of the slider for how many unseen cards to learn now
  ///
  /// In en, this message translates to:
  /// **'Learn new cards'**
  String get studyLearnTitle;

  /// Starts learning this many unseen cards
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Learn 1 new card} other{Learn {count} new cards}}'**
  String studyLearnButton(int count);

  /// Unseen cards learned out of the number chosen
  ///
  /// In en, this message translates to:
  /// **'{count} of {total}'**
  String studyBatchProgress(int count, int total);

  /// Ends studying extra cards
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get studyStop;

  /// Leaves the tag to study the whole deck
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 card is due in the rest of the deck} other{{count} cards are due in the rest of the deck}}'**
  String studyRestDue(int count);

  /// Leaves the tag to study the whole deck
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new card in the rest of the deck} other{{count} new cards in the rest of the deck}}'**
  String studyRestUnseen(int count);

  /// Time until the next card, inserted in studyDoneNextCard
  ///
  /// In en, this message translates to:
  /// **'{count} sec'**
  String countdownSeconds(int count);

  /// Time until the next card, inserted in studyDoneNextCard
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String countdownMinutes(int count);

  /// Time until the next card, inserted in studyDoneNextCard
  ///
  /// In en, this message translates to:
  /// **'{count} hr'**
  String countdownHours(int count);

  /// Time until the next card, inserted in studyDoneNextCard
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String countdownDays(int count);

  /// Body of the dialog to hide the current card
  ///
  /// In en, this message translates to:
  /// **'This card won\'t show up in your review queue anymore. You can unhide it from the deck menu.'**
  String get hideCardConfirm;

  /// Deck menu item and sheet title
  ///
  /// In en, this message translates to:
  /// **'Hidden cards'**
  String get hiddenCards;

  /// Above the list of hidden cards
  ///
  /// In en, this message translates to:
  /// **'These cards are not scheduled.'**
  String get hiddenCardsHint;

  /// Shown when the deck has no hidden cards
  ///
  /// In en, this message translates to:
  /// **'No hidden cards'**
  String get hiddenCardsEmpty;

  /// Button that puts a hidden card back into study
  ///
  /// In en, this message translates to:
  /// **'Unhide'**
  String get unhideCard;

  /// Deck menu item and sheet title
  ///
  /// In en, this message translates to:
  /// **'Recent reviews'**
  String get recentReviews;

  /// Above the list of recent reviews
  ///
  /// In en, this message translates to:
  /// **'Tap a card to change your answer.'**
  String get recentReviewsHint;

  /// Shown when no review can be listed
  ///
  /// In en, this message translates to:
  /// **'No recent reviews on this device'**
  String get recentReviewsEmpty;

  /// Time since a review, such as '8 min'
  ///
  /// In en, this message translates to:
  /// **'{ago} ago'**
  String recentReviewAgo(String ago);

  /// Time since a review and its interval, both such as '8 min'
  ///
  /// In en, this message translates to:
  /// **'{ago} ago · next after {interval}'**
  String recentReviewSummary(String ago, String interval);

  /// A review that can no longer be corrected
  ///
  /// In en, this message translates to:
  /// **'{ago} ago · changed since'**
  String recentReviewChanged(String ago);

  /// Shown with a retry button
  ///
  /// In en, this message translates to:
  /// **'Could not load the cards'**
  String get cardListLoadFailed;

  /// A card was not unhidden or its review not corrected
  ///
  /// In en, this message translates to:
  /// **'Could not save the change. Please try again.'**
  String get cardListSaveFailed;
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
      <String>['en', 'ja', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
