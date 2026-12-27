import 'dart:async';

import 'package:aurafit/core/config.dart';
import 'package:aurafit/data/supabase_start.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The account this phone's data belongs to on AURA's server.
@immutable
class Account {
  const Account({required this.id, this.email});

  /// Its id on the server: whose rows they are.
  final String id;
  final String? email;

  @override
  bool operator ==(Object other) =>
      other is Account && other.id == id && other.email == email;

  @override
  int get hashCode => Object.hash(id, email);
}

/// Why an account step didn't work. The screens give each one message.
enum AccountFailure {
  /// No internet, or the server didn't answer.
  offline,

  /// The email and password don't match an account. An email with no
  /// account gets this too, so nobody can find out which emails have one.
  wrongDetails,

  /// The account exists, but its email isn't confirmed yet.
  notConfirmed,

  /// The code is wrong, or has run out.
  badCode,

  /// The password is too short or too easy to guess.
  weakPassword,

  /// Too many tries or emails for now.
  tooManyTries,

  /// It was asked for, and no answer came: it may have happened or not.
  unconfirmed,

  /// Anything else.
  failed,
}

class AccountException implements Exception {
  const AccountException(this.failure, [this.detail]);

  final AccountFailure failure;

  /// The server's error code, for logs; never shown.
  final String? detail;

  @override
  String toString() => 'AccountException(${failure.name}, $detail)';
}

/// What the server says of the signed-in account.
enum AccountFound {
  there,

  /// It was there, and has been deleted.
  gone,

  /// No answer, or none that settles it: there's no network, or the session
  /// has run out.
  unknown,
}

/// Signing in, with Google or an email and password, and out again.
abstract interface class AccountService {
  /// Whether this build knows AURA's server at all.
  bool get canSignIn;

  /// Whether this build can sign in with Google.
  bool get canUseGoogle;

  /// The signed-in account, as it changes; null when there isn't one.
  Stream<Account?> watch();

  /// Signs in through Google's account picker. Null when the person backs
  /// out of it.
  Future<Account?> signInWithGoogle();

  /// Creates an account. Null when the server sent a 6-digit code to
  /// [email] to confirm it first, which it does whether or not the email
  /// already has an account.
  Future<Account?> createAccount(String email, String password);

  /// Confirms a new account's email with the [code] sent to it.
  Future<Account> confirmEmail(String email, String code);

  /// Sends a new code to confirm [email].
  Future<void> sendNewCode(String email);

  Future<Account> signIn(String email, String password);

  /// Sends a code to reset [email]'s password. It says nothing about
  /// whether the email has an account.
  Future<void> sendResetCode(String email);

  /// Signs in with the reset [code] and sets [newPassword].
  Future<Account> resetPassword(String email, String code, String newPassword);

  Future<void> signOut();

  /// Deletes the signed-in account on the server, with everything it
  /// synced. The session stays until [signOut], so the phone's own copy
  /// can come off first.
  ///
  /// It returns once the account is known to be gone, and throws
  /// [AccountFailure.offline] when it was never asked for,
  /// [AccountFailure.failed] when the account is known to be there still, and
  /// [AccountFailure.unconfirmed] when nobody can say.
  Future<void> deleteAccount();

  /// Asks the server whether the signed-in account is still there.
  Future<AccountFound> look();
}

/// [AccountService] over Supabase Auth. Google's own sign-in on the phone
/// gives an ID token, which signs in to Supabase; email accounts confirm
/// with a code, so no link has to find its way back into the app.
class SupabaseAccountService implements AccountService {
  SupabaseAccountService({
    this.webClientId = SupabaseConfig.googleWebClientId,
    this._connect = startSupabase,
    this._answerWithin = const Duration(seconds: 20),
  });

  /// Google's id for Supabase's side of sign-in.
  final String webClientId;

  final Future<SupabaseClient> Function() _connect;

  /// How long deleting, or looking whether it's deleted, waits for an answer.
  final Duration _answerWithin;

  /// Google's sign-in, set up once, the first time it's needed.
  Future<void>? _google;

  @override
  bool get canSignIn => SupabaseConfig.isSet;

  @override
  bool get canUseGoogle => canSignIn && webClientId.isNotEmpty;

  @override
  Stream<Account?> watch() async* {
    if (!canSignIn) {
      yield null;
      return;
    }
    final client = await _connect();
    yield _accountOf(client.auth.currentUser);
    yield* client.auth.onAuthStateChange.map(
      (change) => _accountOf(change.session?.user),
    );
  }

  static Account? _accountOf(User? user) => user == null || user.isAnonymous
      ? null
      : Account(id: user.id, email: user.email);

  @override
  Future<Account?> signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    await (_google ??= google.initialize(serverClientId: webClientId));
    final GoogleSignInAccount picked;
    try {
      picked = await google.authenticate();
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled ||
          error.code == GoogleSignInExceptionCode.interrupted) {
        return null;
      }
      throw AccountException(AccountFailure.failed, error.code.name);
    }
    final idToken = picked.authentication.idToken;
    if (idToken == null) {
      throw const AccountException(AccountFailure.failed, 'no ID token');
    }
    return _signedIn(
      (auth) => auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
      ),
    );
  }

  @override
  Future<Account?> createAccount(String email, String password) async {
    final client = await _connect();
    final AuthResponse response;
    try {
      response = await client.auth.signUp(email: email, password: password);
    } on AuthException catch (error) {
      throw _failureOf(error);
    }
    // With "Confirm email" on, there's no session until the code is in.
    return response.session == null ? null : _accountOf(response.user);
  }

  @override
  Future<Account> confirmEmail(String email, String code) => _signedIn(
    (auth) => auth.verifyOTP(type: OtpType.signup, email: email, token: code),
  );

  @override
  Future<void> sendNewCode(String email) =>
      _call((auth) => auth.resend(type: OtpType.signup, email: email));

  @override
  Future<Account> signIn(String email, String password) => _signedIn(
    (auth) => auth.signInWithPassword(email: email, password: password),
  );

  @override
  Future<void> sendResetCode(String email) =>
      _call((auth) => auth.resetPasswordForEmail(email));

  @override
  Future<Account> resetPassword(
    String email,
    String code,
    String newPassword,
  ) async {
    final account = await _signedIn(
      (auth) =>
          auth.verifyOTP(type: OtpType.recovery, email: email, token: code),
    );
    await _call(
      (auth) => auth.updateUser(UserAttributes(password: newPassword)),
    );
    return account;
  }

  @override
  Future<void> signOut() async {
    if (!canSignIn) return;
    final client = await _connect();
    try {
      await client.auth.signOut();
    } on AuthException {
      // Offline: the phone is signed out already, and the server lets the
      // session lapse on its own.
    }
    if (_google != null) {
      try {
        await GoogleSignIn.instance.signOut();
      } on Exception {
        // Google's own memory of the choice; nothing here depends on it.
      }
    }
  }

  @override
  Future<void> deleteAccount() async {
    // Without an answer here nothing has been asked for yet, so "nothing was
    // deleted" is a promise that can be kept. After it, it can't.
    switch (await look()) {
      case AccountFound.gone:
        return;
      case AccountFound.unknown:
        throw const AccountException(AccountFailure.offline, 'not asked');
      case AccountFound.there:
    }
    final client = await _connect();
    String? detail;
    // Once more if the answer got lost and the account is still there: the
    // first request may never have arrived. Asking twice deletes it once.
    for (var tries = 0; tries < 2; tries++) {
      var refused = false;
      try {
        await client.functions
            .invoke('delete-account', method: HttpMethod.post)
            .timeout(_answerWithin);
        return;
      } on FunctionException catch (error) {
        detail = '${error.status}';
        // The function's own no, or one from the door. Any other error can
        // come after the account went, and 0 is no answer at all.
        refused =
            (error.status >= 400 && error.status < 500) ||
            (error.details is Map &&
                (error.details as Map)['error'] == 'not_deleted');
      } on Exception catch (error) {
        detail = '${error.runtimeType}';
      }
      switch (await look()) {
        case AccountFound.gone:
          return;
        case AccountFound.there when refused:
          throw AccountException(AccountFailure.failed, detail);
        case AccountFound.there:
          continue;
        case AccountFound.unknown:
          throw AccountException(AccountFailure.unconfirmed, detail);
      }
    }
    throw AccountException(AccountFailure.unconfirmed, detail);
  }

  /// Auth looks the account up by the session's token, so only its own "no
  /// such user" counts as gone. A session that's run out proves nothing.
  @override
  Future<AccountFound> look() async {
    try {
      final client = await _connect();
      return await () async {
        // Renews the session first if it needs it.
        await client.auth.getSession();
        await client.auth.getUser();
        return AccountFound.there;
      }().timeout(_answerWithin);
    } on AuthException catch (error) {
      return error.code == 'user_not_found'
          ? AccountFound.gone
          : AccountFound.unknown;
    } on Exception {
      return AccountFound.unknown;
    }
  }

  /// Runs an auth call that should end signed in.
  Future<Account> _signedIn(
    Future<AuthResponse> Function(GoTrueClient auth) call,
  ) async {
    final client = await _connect();
    final AuthResponse response;
    try {
      response = await call(client.auth);
    } on AuthException catch (error) {
      throw _failureOf(error);
    }
    final account = _accountOf(response.user ?? response.session?.user);
    if (account == null) {
      throw const AccountException(AccountFailure.failed, 'no user');
    }
    return account;
  }

  Future<void> _call(Future<Object?> Function(GoTrueClient auth) call) async {
    final client = await _connect();
    try {
      await call(client.auth);
    } on AuthException catch (error) {
      throw _failureOf(error);
    }
  }

  static AccountException _failureOf(AuthException error) {
    final detail = error.code ?? error.statusCode;
    if (error is AuthRetryableFetchException) {
      return AccountException(AccountFailure.offline, detail);
    }
    if (error is AuthWeakPasswordException) {
      return AccountException(AccountFailure.weakPassword, detail);
    }
    final failure = switch (error.code) {
      'invalid_credentials' || 'user_not_found' => AccountFailure.wrongDetails,
      'email_not_confirmed' => AccountFailure.notConfirmed,
      'otp_expired' => AccountFailure.badCode,
      'weak_password' => AccountFailure.weakPassword,
      'over_email_send_rate_limit' ||
      'over_request_rate_limit' => AccountFailure.tooManyTries,
      // Older servers say only this.
      _ when error.message == 'Invalid login credentials' =>
        AccountFailure.wrongDetails,
      _ when error.statusCode == '429' => AccountFailure.tooManyTries,
      _ => AccountFailure.failed,
    };
    return AccountException(failure, detail);
  }
}

final accountServiceProvider = Provider<AccountService>(
  (ref) => SupabaseAccountService(),
);

/// The signed-in account, if any.
final accountProvider = StreamProvider<Account?>(
  (ref) => ref.watch(accountServiceProvider).watch().distinct(),
);
