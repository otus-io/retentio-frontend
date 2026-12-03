import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/l10n/app_localizations.dart';

void main() {
  late AppLocalizations en;
  late AppLocalizations zh;

  setUp(() {
    en = lookupAppLocalizations(const Locale('en'));
    zh = lookupAppLocalizations(const Locale('zh'));
  });

  group('ApiErrorMessages.resolve', () {
    test('every network error resolves to noNetworkConnection', () {
      for (final raw in ApiErrorMessages.networkErrors) {
        expect(ApiErrorMessages.isNetworkError(' $raw '), isTrue);
        expect(ApiErrorMessages.resolve(raw, en), en.noNetworkConnection);
        expect(ApiErrorMessages.resolve(raw, zh), zh.noNetworkConnection);
      }
    });

    test('offline overrides only network errors', () {
      String offline(AppLocalizations l) => l.discoveryOffline;

      expect(
        ApiErrorMessages.resolve('Connect error', zh, offline: offline),
        zh.discoveryOffline,
      );
      expect(
        ApiErrorMessages.resolve('Deck not found', en, offline: offline),
        en.apiDeckNotFound,
      );
      expect(ApiErrorMessages.isNetworkError('Deck not found'), isFalse);
      expect(ApiErrorMessages.isNetworkError(null), isFalse);
    });

    test('empty msg returns errorUnknown', () {
      expect(ApiErrorMessages.resolve(null, en), en.errorUnknown);
      expect(ApiErrorMessages.resolve('  ', zh), zh.errorUnknown);
    });

    test('maps QA review request errors', () {
      expect(
        ApiErrorMessages.resolve('nothing to review', en),
        en.qaReviewNothingToSend,
      );
      expect(
        ApiErrorMessages.resolve('cannot request review of your own deck', zh),
        zh.qaReviewOwnDeck,
      );
    });

    test('a broken schedule names the entry to remove', () {
      expect(
        ApiErrorMessages.resolve(
          'something went wrong, interval is 0 or negative, try delete fact id: f123',
          en,
        ),
        'Something went wrong with this card. Try removing entry f123.',
      );
    });

    test('maps display name errors', () {
      expect(
        ApiErrorMessages.resolve('Display name is already taken', en),
        en.apiDisplayNameTaken,
      );
      expect(
        ApiErrorMessages.resolve(
          'Display name must be between 2 and 32 characters',
          zh,
        ),
        zh.apiDisplayNameLength,
      );
      expect(
        ApiErrorMessages.resolve(
          'Display name contains characters that are not allowed',
          en,
        ),
        en.apiDisplayNameInvalid,
      );
      expect(
        ApiErrorMessages.resolve(
          'Display name can be changed once every 7 days',
          zh,
        ),
        zh.apiDisplayNameWait,
      );
    });

    test('maps known auth errors', () {
      expect(
        ApiErrorMessages.resolve('Invalid credentials', en),
        en.authInvalidCredentials,
      );
      expect(
        ApiErrorMessages.resolve('Password is required', zh),
        zh.apiPasswordRequired,
      );
      expect(
        ApiErrorMessages.resolve(
          'Too many delete attempts. Try again later.',
          en,
        ),
        en.apiTooManyDeleteAttempts,
      );
      expect(
        ApiErrorMessages.resolve('Username already exists', zh),
        zh.authUsernameAlreadyExists,
      );
      expect(
        ApiErrorMessages.resolve('Username must not contain @', en),
        en.usernameContainsAt,
      );
      expect(
        ApiErrorMessages.resolve(
          'Username already exists; sign up again with another username',
          zh,
        ),
        zh.verifyEmailUsernameTaken,
      );
      expect(
        ApiErrorMessages.resolve(
          'An account with this email already exists',
          en,
        ),
        en.verifyEmailAccountExists,
      );
      expect(
        ApiErrorMessages.resolve(
          'Username must be between 2 and 32 characters',
          en,
        ),
        en.usernameLengthInvalid,
      );
      expect(
        ApiErrorMessages.resolve('Username must not contain whitespace', zh),
        zh.usernameContainsSpaces,
      );
      expect(
        ApiErrorMessages.resolve('Username must not contain spaces', zh),
        zh.usernameContainsSpaces,
      );
      expect(
        ApiErrorMessages.resolve('Password must be at least 8 characters', zh),
        zh.passwordTooShort,
      );
      expect(
        ApiErrorMessages.resolve('Password must not contain whitespace', en),
        en.passwordContainsSpaces,
      );
      expect(
        ApiErrorMessages.resolve('Password must be at most 64 characters', en),
        en.passwordTooLong,
      );
      expect(
        ApiErrorMessages.resolve(
          'Password is too long when encoded (contains too many multi-byte characters)',
          zh,
        ),
        zh.passwordTooManyBytes,
      );
      expect(
        ApiErrorMessages.resolve('Password must be at most 72 bytes', en),
        en.passwordTooManyBytes,
      );
    });

    test('whitespace errors say whitespace in every locale', () {
      final ja = lookupAppLocalizations(const Locale('ja'));
      expect(en.usernameContainsSpaces, 'Username must not contain whitespace');
      expect(en.passwordContainsSpaces, 'Password must not contain whitespace');
      expect(zh.usernameContainsSpaces, '用户名不能包含空白字符');
      expect(zh.passwordContainsSpaces, '密码不能包含空白字符');
      expect(ja.usernameContainsSpaces, 'ユーザー名に空白文字は使えません');
      expect(ja.passwordContainsSpaces, 'パスワードに空白文字は使えません');
    });

    test('maps deck sharing errors', () {
      expect(
        ApiErrorMessages.resolve('cannot import your own deck', en),
        en.discoveryImportSelf,
      );
      expect(
        ApiErrorMessages.resolve('no changes to publish', zh),
        zh.errorNoChangesToPublish,
      );
    });

    test('maps parameterized fact validation errors', () {
      expect(
        ApiErrorMessages.resolve('fact 2: at least one entry is required', en),
        en.apiFactEntryRequired(2),
      );
      expect(
        ApiErrorMessages.resolve(
          'fact 0: at least one entry must have text, audio, image, video, or json',
          zh,
        ),
        zh.apiFactEntryContent(0),
      );
    });

    test('maps media mime pattern', () {
      expect(
        ApiErrorMessages.resolve('unsupported media type: image/bmp', en),
        en.apiUnsupportedMediaMime('image/bmp'),
      );
    });

    test('maps unlisted server errors to errorServerError', () {
      expect(
        ApiErrorMessages.resolve('Error retrieving/updating/deleting tag', en),
        en.errorServerError,
      );
      expect(
        ApiErrorMessages.resolve('Failed to do something new', zh),
        zh.errorServerError,
      );
    });

    test('falls back to raw message for unknown non-server errors', () {
      const raw = 'some new backend message';
      expect(ApiErrorMessages.resolve(raw, en), raw);
    });

    test('maps deck study sentinel errors', () {
      expect(
        ApiErrorMessages.resolve('submit_card_failed', en),
        en.errorSubmitCardFailed,
      );
      expect(
        ApiErrorMessages.resolve('delete_card_failed', zh),
        zh.deleteCardFailed,
      );
    });

    test('maps email verification and change-email errors', () {
      expect(
        ApiErrorMessages.resolve('Email verification required', en),
        en.emailVerificationRequired,
      );
      expect(
        ApiErrorMessages.resolve('Invalid email address', zh),
        zh.invalidEmailAddress,
      );
      expect(
        ApiErrorMessages.resolve('New email matches current email', en),
        en.changeEmailSame,
      );
      expect(
        ApiErrorMessages.resolve('Email and password are required', zh),
        zh.apiEmailPasswordRequired,
      );
      expect(
        ApiErrorMessages.resolve('Too many attempts. Try again later.', en),
        en.apiTooManyAttempts,
      );
    });

    test('maps tag client fallbacks', () {
      expect(
        ApiErrorMessages.resolve('Could not create tag', en),
        en.tagCreateFailed,
      );
    });
  });
}
