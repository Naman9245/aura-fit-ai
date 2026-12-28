import 'dart:async';

import 'package:aurafit/core/links.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/features/account/account_messages.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/features/account/code_screen.dart';
import 'package:aurafit/features/account/finish_sign_in.dart';
import 'package:aurafit/features/account/ledged_page.dart';
import 'package:aurafit/features/account/not_now.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Why the sign-in screen is showing, which sets what it says first.
enum SignInReason {
  /// After the targets: keep the plan made on this phone.
  savePlan,

  /// "I already have an account", on a phone with no plan yet.
  returning,

  /// The session ended on a phone whose plan belongs to an account.
  expired,

  /// The same, after the account was asked to be deleted and no answer came.
  deleting,

  /// Signed in, or just tried to, on a phone whose plan belongs to a
  /// different account. There's no way past the page but signing in.
  otherAccount,
}

@immutable
class SignInArgs {
  const SignInArgs({this.reason = SignInReason.savePlan, this.email});

  final SignInReason reason;

  /// Filled in for the person, when the phone knows it.
  final String? email;
}

/// Consent, under India's DPDP Act, before any account holds health data.
/// The box starts unticked and every way of signing in waits for it. Only a
/// forgotten password can be reset without it: then it's asked before
/// anything is kept in the account ([agreesToKeepInAccount]).
///
/// It names everything that goes there, and `test/core/privacy_words_test.dart`
/// holds it to that. The mic works without an account, so it says for itself
/// who hears it (`widgets/speak_button.dart`). What Google may do with a
/// meal's words goes by the Gemini key, which is on the free service for now
/// (`docs/data-map.md`).
const consentText =
    'I agree that AURA FIT AI keeps my profile, targets and weigh-ins, the '
    'food, water and steps I log, and my workouts and training plan in my '
    'account, to work out my targets and keep my phones in sync.\n\n'
    'When I have AI read a meal, the words go to Google’s Gemini, and Google '
    'may use them to improve its products.\n\n'
    'AURA never sells my data, and I can delete my account and everything '
    'in it at any time.';

/// Signing in or creating an account, with Google or an email and password.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key, this.args = const SignInArgs()});

  final SignInArgs args;

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  late final _email = TextEditingController(text: widget.args.email);
  final _password = TextEditingController();
  late final _passwordFocus = FocusNode()..addListener(() => setState(() {}));
  late var _creating = widget.args.reason == SignInReason.savePlan;
  var _agreed = false;
  var _showPassword = false;
  var _busy = false;
  var _saving = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  AccountService get _service => ref.read(accountServiceProvider);

  /// Runs an account step, showing what went wrong in the screen's words.
  Future<void> _run(Future<void> Function() step) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await step();
    } on AccountException catch (error) {
      if (mounted) setState(() => _error = messageFor(error.failure));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish(Account account) async {
    setState(() => _saving = true);
    await finishSignIn(context, ref, account);
    if (mounted) setState(() => _saving = false);
  }

  void _google() => _run(() async {
    final account = await _service.signInWithGoogle();
    if (account != null && mounted) await _finish(account);
  });

  /// The email as typed, or null with the reason shown.
  String? _checkedEmail() {
    final email = tidyEmail(_email.text);
    if (looksLikeEmail(email)) return email;
    setState(() => _error = 'Enter your email address.');
    return null;
  }

  void _submit() {
    final email = _checkedEmail();
    if (email == null) return;
    final password = _password.text;
    if (_creating && password.length < minPasswordLength) {
      setState(() => _error = messageFor(AccountFailure.weakPassword));
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    final service = _service;
    _run(() async {
      if (_creating) {
        final account = await service.createAccount(email, password);
        if (!mounted) return;
        if (account != null) return _finish(account);
        _enterCode(email, CodePurpose.confirm);
        return;
      }
      try {
        final account = await service.signIn(email, password);
        if (mounted) await _finish(account);
      } on AccountException catch (error) {
        if (error.failure != AccountFailure.notConfirmed) rethrow;
        await service.sendNewCode(email);
        if (mounted) _enterCode(email, CodePurpose.confirm);
      }
    });
  }

  void _forgot() {
    final email = _checkedEmail();
    if (email == null) return;
    _run(() async {
      await _service.sendResetCode(email);
      if (mounted) _enterCode(email, CodePurpose.reset, agreed: _agreed);
    });
  }

  void _notNow() {
    // A session that ended is asked about every time: until then nothing
    // new reaches the account.
    if (widget.args.reason == SignInReason.savePlan) {
      unawaited(NotNow.remember());
    }
    context.go(Routes.today);
  }

  void _enterCode(String email, CodePurpose purpose, {bool agreed = true}) =>
      unawaited(
        context.push(
          Routes.code,
          extra: CodeArgs(email: email, purpose: purpose, agreed: agreed),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(accountServiceProvider);
    final (title, subtitle, says) = switch (widget.args.reason) {
      SignInReason.savePlan => (
        'Save your plan',
        'Create an account to keep your targets safe, and on every phone.',
        'Let’s keep it safe!',
      ),
      SignInReason.returning => (
        'Welcome back',
        'Sign in to bring your plan to this phone.',
        'I missed you!',
      ),
      SignInReason.expired => (
        'Sign in again',
        'Your session ended. Sign in to keep saving to your account.',
        'Just a quick one!',
      ),
      SignInReason.deleting => (
        'Is your account gone?',
        deletionNoAnswer,
        'Let’s find out!',
      ),
      SignInReason.otherAccount => (
        'Whose plan is this?',
        'The plan on this phone belongs to another account. Sign in with that '
            'one to open it, or with yours to start fresh here.',
        'Is that you?',
      ),
    };
    final idle = !_busy && !_saving;
    final ready = _agreed && idle;

    return LedgedPage(
      title: title,
      subtitle: subtitle,
      says: says,
      // He looks away from the password.
      shy: _passwordFocus.hasFocus && !_showPassword,
      // Opened as the first screen, with a plan already on the phone: the
      // app stays a tap away, unless that plan is someone else's.
      action:
          widget.args.reason == SignInReason.otherAccount ||
              GoRouter.of(context).canPop()
          ? null
          : TextButton(
              onPressed: idle ? _notNow : null,
              child: const Text('Not now'),
            ),
      // What the consent box agrees to, in full.
      after: const [LegalLinks()],
      children: !service.canSignIn
          ? const [
              FormProblem(
                'This build of AURA can’t sign in: it was built without the '
                'server’s address (env/supabase.json).',
              ),
            ]
          : [
              _Consent(
                agreed: _agreed,
                onChanged: idle
                    ? (value) => setState(() => _agreed = value)
                    : null,
              ),
              const SizedBox(height: 12),
              if (service.canUseGoogle) ...[
                AuraKey(
                  'Continue with Google',
                  tone: KeyTone.ice,
                  onPressed: ready ? _google : null,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'or',
                    textAlign: TextAlign.center,
                    style: AuraType.body(14, color: AuraColors.soft),
                  ),
                ),
              ],
              TextField(
                controller: _email,
                enabled: idle,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Email'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _password,
                focusNode: _passwordFocus,
                enabled: idle,
                obscureText: !_showPassword,
                autofillHints: [
                  _creating
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => ready ? _submit() : null,
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: _creating ? 'At least 8 characters' : null,
                  helperMaxLines: 3,
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                    tooltip: _showPassword ? 'Hide password' : 'Show password',
                    icon: AuraIcon(
                      _showPassword ? AuraIcons.eyeOff : AuraIcons.eye,
                      size: 22,
                    ),
                  ),
                ),
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 10),
                FormProblem(error),
              ],
              const SizedBox(height: 14),
              AuraKey(
                _saving
                    ? 'Saving your plan to your account…'
                    : _creating
                    ? 'Create account'
                    : 'Sign in',
                onPressed: ready ? _submit : null,
              ),
              const SizedBox(height: 4),
              if (!_creating)
                TextButton(
                  onPressed: idle ? _forgot : null,
                  child: const Text('Forgot password?'),
                ),
              TextButton(
                onPressed: idle
                    ? () => setState(() {
                        _creating = !_creating;
                        _error = null;
                      })
                    : null,
                child: Text(
                  _creating ? 'I already have an account' : 'I’m new here',
                ),
              ),
              if (widget.args.reason == SignInReason.deleting)
                TextButton(
                  onPressed: idle ? () => clearThisPhone(context, ref) : null,
                  child: const Text('Clear this phone'),
                ),
            ],
    );
  }
}

/// The consent box and its words, all one tap target.
class _Consent extends StatelessWidget {
  const _Consent({required this.agreed, required this.onChanged});

  final bool agreed;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return MergeSemantics(
      child: AuraCard(
        radius: 24,
        padding: const EdgeInsets.fromLTRB(4, 6, 14, 10),
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged(!agreed),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: agreed,
                onChanged: onChanged == null
                    ? null
                    : (value) => onChanged(value ?? false),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    consentText,
                    style: AuraType.body(
                      14,
                      height: 1.38,
                      color: AuraColors.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
