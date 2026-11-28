import 'package:afyakit/features/records/health_profiles/widgets/representative_governance_screen.dart';
import 'identity_claim_step.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
// lib/core/auth/auth_session/widgets/login_screen.dart

import 'package:afyakit/core/auth/auth_session/controllers/login_controller.dart';
import 'package:afyakit/app/providers/app_profile_providers.dart';
import 'package:afyakit/core/auth/auth_session/models/otp_login_copy.dart';
import 'package:afyakit/features/home/enums/entry_mode.dart';
import 'package:afyakit/features/home/widgets/shared/home_dashboard/home_header.dart';
import 'package:afyakit/shared/layout/app_layout.dart';
import 'package:afyakit/shared/layout/app_page.dart';
import 'package:afyakit/shared/theme/app_shape.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    required this.copy,
    this.backgroundColor = const Color(0xFFFDF8FF),
  });

  final OtpLoginCopy copy;
  final Color backgroundColor;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  final _emailCtrl = TextEditingController();
  bool _useEmailOtp = false;
  final _emailOtpCtrl = TextEditingController();

  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _companyCtrl = TextEditingController();
  final _idCtrl = TextEditingController();
  final _contactEmailCtrl = TextEditingController();
  bool _isCompany = false;

  final _recoverAccountCtrl = TextEditingController();

  ProviderSubscription<LoginState>? _sub;

  LoginController get _ctrl => ref.read(loginControllerProvider.notifier);

  @override
  void initState() {
    super.initState();

    _sub = ref.listenManual<LoginState>(loginControllerProvider, (prev, next) {
      final prevStep = prev?.step;
      final nextStep = next.step;

      if (prevStep != nextStep) {
        switch (nextStep) {
          case LoginStep.chooseIdentity:
            break;
          case LoginStep.phone:
            _otpCtrl.clear();
            _emailOtpCtrl.clear();
            _recoverAccountCtrl.clear();
            break;
          case LoginStep.otp:
            _otpCtrl.clear();
            break;
          case LoginStep.emailEntry:
            _emailOtpCtrl.clear();
            break;
          case LoginStep.emailOtp:
            _emailOtpCtrl.clear();
            break;
          case LoginStep.nameEntry:
            break;
          case LoginStep.recoverAccount:
            _recoverAccountCtrl.clear();
            break;
        }
      }

      if (next.closeScreen) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).maybePop(true);
        });
      }
    });
  }

  @override
  void dispose() {
    _sub?.close();
    _sub = null;

    _phoneCtrl.dispose();
    _otpCtrl.dispose();

    _emailCtrl.dispose();
    _emailOtpCtrl.dispose();

    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _companyCtrl.dispose();
    _idCtrl.dispose();
    _contactEmailCtrl.dispose();

    _recoverAccountCtrl.dispose();

    super.dispose();
  }

  void _close() {
    _ctrl.reset();
    Navigator.of(context).maybePop(false);
  }

  String _modeLabel(LoginState state) {
    final ch = (state.channel ?? '').trim().toLowerCase();
    if (ch == 'sms') return 'SMS';
    if (ch == 'email') return 'email';
    return 'code';
  }

  bool _looksLikeEmail(String v) {
    final s = v.trim();
    return s.isNotEmpty && s.contains('@') && s.contains('.');
  }

  Widget _primaryButton({
    required bool enabled,
    required VoidCallback? onPressed,
    required bool busy,
    required String label,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        child: busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(label),
      ),
    );
  }

  TextField _textField({
    required TextEditingController controller,
    required bool enabled,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    bool autofocus = false,
    List<TextInputFormatter>? inputFormatters,
    Iterable<String>? autofillHints,
    required InputDecoration decoration,
    ValueChanged<String>? onSubmitted,
  }) {
    return TextField(
      controller: controller,
      enabled: enabled,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofocus: autofocus,
      inputFormatters: inputFormatters,
      autofillHints: autofillHints,
      onSubmitted: onSubmitted,
      autocorrect: false,
      enableSuggestions: autofillHints != null,
      decoration: decoration,
    );
  }

  Widget _identityStep() => StreamBuilder<fb.User?>(
    stream: fb.FirebaseAuth.instance.authStateChanges(),
    initialData: fb.FirebaseAuth.instance.currentUser,
    builder: (_, snapshot) {
      if (snapshot.data == null) {
        return const Text('Sign in by phone to continue.');
      }
      return IdentityClaimStep(
        key: ValueKey((_ctrl, ref.watch(appIdProvider), snapshot.data!.uid)),
        request: _ctrl.identityClaim,
        registerNew: _ctrl.registerNewPerson,
        reauthenticate: _ctrl.reset,
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(loginControllerProvider);

    return Stack(
      children: [
        AppPage(
          scrollable: true,
          maxWidth: AppLayout.contentMaxWidth,
          padding: AppLayout.pagePadding,
          backgroundColor: widget.backgroundColor,
          header: const HomeHeader(
            entry: EntryMode.guest,
            showDeliveryBanner: false,
            showHomeButton: false,
            showIdentityActions: false,
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: _LoginCard(
                onClose: _close,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context),
                    StreamBuilder<fb.User?>(
                      stream: fb.FirebaseAuth.instance.authStateChanges(),
                      initialData: fb.FirebaseAuth.instance.currentUser,
                      builder: (_, snapshot) => snapshot.data == null ? const SizedBox.shrink() : TextButton(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RepresentativeGovernanceScreen())),
                        child: const Text('Manage representative authority'),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _StepHint(text: state.stepHint),
                    const SizedBox(height: 16),
                    switch (state.step) {
                      LoginStep.chooseIdentity => _identityStep(),
                      LoginStep.phone => _phoneStep(state),
                      LoginStep.otp => _otpStep(state),
                      LoginStep.emailEntry => _emailEntryStep(state),
                      LoginStep.emailOtp => _emailOtpStep(state),
                      LoginStep.nameEntry => _nameStep(state),
                      LoginStep.recoverAccount => _recoverAccountStep(state),
                    },
                  ],
                ),
              ),
            ),
          ),
        ),

        // Full-screen loading overlay.
        if (state.savingProfile)
          Container(
            color: Colors.black.withValues(alpha: 0.4),
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text(
                    'Creating your account...',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.lock_outline_rounded, size: 34, color: scheme.primary),
        const SizedBox(height: AppShape.gap8),
        Text(
          widget.copy.headerTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
            color: scheme.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          widget.copy.headerSubtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: scheme.primary.withValues(alpha: 0.86),
          ),
        ),
        const SizedBox(height: AppShape.gap10),
        Text(
          widget.copy.description,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.3,
          ),
        ),
      ],
    );
  }

  Widget _phoneStep(LoginState state) {
    void submit() {
      final phone = _phoneCtrl.text.trim();
      if (_useEmailOtp) {
        _ctrl.startEmailLogin(phoneE164: phone);
      } else {
        _ctrl.sendCode(phoneE164: phone);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _textField(
          controller: _phoneCtrl,
          enabled: !state.busy,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Verified phone number',
            hintText: '+2547...',
            border: OutlineInputBorder(),
            isDense: true,
          ),
        ),
        const SizedBox(height: 12),
        const Text('Receive your login code by:'),
        RadioListTile<bool>(
          title: const Text('SMS'),
          subtitle: const Text('Available with every verified phone'),
          value: false,
          groupValue: _useEmailOtp,
          onChanged: state.busy
              ? null
              : (v) => setState(() => _useEmailOtp = v ?? false),
          dense: true,
        ),
        RadioListTile<bool>(
          title: const Text('Email'),
          subtitle: const Text(
            'Send to your verified email (no email entry needed)',
          ),
          value: true,
          groupValue: _useEmailOtp,
          onChanged: state.busy
              ? null
              : (v) => setState(() => _useEmailOtp = v ?? false),
          dense: true,
        ),
        if (_useEmailOtp)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Code sent to your verified email.'),
          ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: _phoneCtrl,
          builder: (context, _) {
            final validPhone = RegExp(
              r'^\+[1-9]\d{6,14}$',
            ).hasMatch(_phoneCtrl.text.trim());
            return _primaryButton(
              enabled: validPhone && !state.busy,
              onPressed: submit,
              busy: state.sending,
              label: _useEmailOtp ? 'Send email code' : 'Send SMS code',
            );
          },
        ),
      ],
    );
  }

  Widget _otpStep(LoginState state) {
    final modeLabel = _modeLabel(state);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: state.busy
              ? null
              : () {
                  _otpCtrl.clear();
                  _ctrl.backToPhone();
                },
          child: const Text('Change phone number'),
        ),
        const SizedBox(height: 8),
        _textField(
          controller: _otpCtrl,
          enabled: !state.busy,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: InputDecoration(
            labelText: 'Enter 6-digit $modeLabel code',
            border: const OutlineInputBorder(),
            isDense: true,
            counterText: '',
          ),
          onSubmitted: (_) {
            final code = _otpCtrl.text.trim();
            final can = code.length == 6 && !state.busy;
            if (can) _ctrl.verifyCode(code: code);
          },
        ),
        const SizedBox(height: 14),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _otpCtrl,
          builder: (context, value, _) {
            final code = value.text.trim();
            final canVerify = code.length == 6 && !state.busy;

            return _primaryButton(
              enabled: canVerify,
              onPressed: () => _ctrl.verifyCode(code: _otpCtrl.text),
              busy: state.verifying,
              label: 'Verify',
            );
          },
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: state.busy ? null : () => _ctrl.resendLoginOtp(),
          child: const Text('Resend code'),
        ),
      ],
    );
  }

  Widget _emailEntryStep(LoginState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: state.busy
              ? null
              : () {
                  _emailOtpCtrl.clear();
                  _ctrl.backToPhone();
                },
          child: const Text('Back'),
        ),
        const SizedBox(height: 8),
        _textField(
          controller: _emailCtrl,
          enabled: !state.busy,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Email address',
            hintText: 'name@company.com',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onSubmitted: (_) {
            final email = _emailCtrl.text.trim();
            final can = _looksLikeEmail(email) && !state.busy;
            if (can) _ctrl.startEmailVerify(email: email);
          },
        ),
        const SizedBox(height: 12),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _emailCtrl,
          builder: (context, value, _) {
            final email = value.text.trim();
            final canSend = _looksLikeEmail(email) && !state.busy;

            return _primaryButton(
              enabled: canSend,
              onPressed: () {
                _ctrl.setPhoneNumber(_phoneCtrl.text);
                _ctrl.startEmailVerify(email: _emailCtrl.text);
              },
              busy: state.sending,
              label: 'Send email code',
            );
          },
        ),
      ],
    );
  }

  Widget _emailOtpStep(LoginState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: state.busy
              ? null
              : () {
                  _emailOtpCtrl.clear();
                  _ctrl.backToEmailEntry();
                },
          child: const Text('Back'),
        ),
        const SizedBox(height: 8),
        _textField(
          controller: _emailOtpCtrl,
          enabled: !state.busy,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          decoration: const InputDecoration(
            labelText: 'Enter 6-digit email code',
            border: OutlineInputBorder(),
            isDense: true,
            counterText: '',
          ),
          onSubmitted: (_) {
            final code = _emailOtpCtrl.text.trim();
            final can = code.length == 6 && !state.busy;
            if (can) _ctrl.verifyEmailCode(code: code);
          },
        ),
        const SizedBox(height: 14),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _emailOtpCtrl,
          builder: (context, value, _) {
            final code = value.text.trim();
            final canVerify = code.length == 6 && !state.busy;

            return _primaryButton(
              enabled: canVerify,
              onPressed: () => _ctrl.verifyEmailCode(code: _emailOtpCtrl.text),
              busy: state.verifying,
              label: 'Verify email',
            );
          },
        ),
      ],
    );
  }

  Widget _nameStep(LoginState state) {
    final appId = ref.watch(appIdProvider).trim().toLowerCase();
    final occupationalHealth = appId == 'occuwell';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: state.busy ? null : () => _ctrl.backToPhone(),
          child: const Text('Back'),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Registering as a company'),
          subtitle: const Text('Otherwise register as an individual'),
          value: _isCompany,
          onChanged: state.busy
              ? null
              : (value) => setState(() => _isCompany = value ?? false),
          controlAffinity: ListTileControlAffinity.leading,
        ),
        const SizedBox(height: 10),
        if (_isCompany)
          _textField(
            controller: _companyCtrl,
            enabled: !state.busy,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Company name *',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          )
        else ...[
          _textField(
            controller: _firstNameCtrl,
            enabled: !state.busy,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'First name *',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 10),
          _textField(
            controller: _lastNameCtrl,
            enabled: !state.busy,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Last name *',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
        if (occupationalHealth) ...[
          const SizedBox(height: 10),
          _textField(
            controller: _idCtrl,
            enabled: !state.busy,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: _isCompany
                  ? 'Company registration / ID number *'
                  : 'National ID / passport number *',
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ],
        const SizedBox(height: 10),
        _textField(
          controller: _contactEmailCtrl,
          enabled: !state.busy,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Email (optional)',
            helperText: 'For contact only; verify later to enable email login.',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onSubmitted: (_) => _tryFinish(state),
        ),
        const SizedBox(height: 12),
        ListenableBuilder(
          listenable: Listenable.merge([
            _firstNameCtrl,
            _lastNameCtrl,
            _companyCtrl,
            _idCtrl,
            _contactEmailCtrl,
          ]),
          builder: (context, _) {
            final nameValid = _isCompany
                ? _companyCtrl.text.trim().isNotEmpty
                : _firstNameCtrl.text.trim().isNotEmpty &&
                      _lastNameCtrl.text.trim().isNotEmpty;
            final idValid =
                !occupationalHealth || _idCtrl.text.trim().isNotEmpty;
            final email = _contactEmailCtrl.text.trim();
            final emailValid =
                email.isEmpty ||
                RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);
            final canFinish = nameValid && idValid && emailValid && !state.busy;
            return _primaryButton(
              enabled: canFinish,
              onPressed: () => _tryFinish(state),
              busy: state.savingProfile,
              label: 'Complete registration',
            );
          },
        ),
      ],
    );
  }

  Widget _recoverAccountStep(LoginState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(
          onPressed: state.busy ? null : () => _ctrl.backToPhone(),
          child: const Text('Back'),
        ),
        const SizedBox(height: 8),
        _textField(
          controller: _recoverAccountCtrl,
          enabled: !state.busy,
          autofocus: true,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.done,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
            LengthLimitingTextInputFormatter(20),
          ],
          decoration: const InputDecoration(
            labelText: 'Old account number',
            hintText: 'e.g. 26020003',
            border: OutlineInputBorder(),
            isDense: true,
            helperText: 'Enter the account number from your previous account.',
          ),
          onSubmitted: (_) {
            final acc = _recoverAccountCtrl.text.trim();
            final can = acc.isNotEmpty && !state.busy;
            if (can) {
              _ctrl.submitRecoveryAccountNumber(
                accountNumber: _recoverAccountCtrl.text,
              );
            }
          },
        ),
        const SizedBox(height: 12),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _recoverAccountCtrl,
          builder: (context, value, _) {
            final acc = value.text.trim();
            final canSubmit = acc.isNotEmpty && !state.busy;

            return _primaryButton(
              enabled: canSubmit,
              onPressed: () {
                _ctrl.submitRecoveryAccountNumber(
                  accountNumber: _recoverAccountCtrl.text,
                );
              },
              busy: state.verifying || state.savingProfile || state.sending,
              label: 'Recover account',
            );
          },
        ),
      ],
    );
  }

  void _tryFinish(LoginState state) {
    if (state.busy) return;
    final appId = ref.read(appIdProvider).trim().toLowerCase();
    if (_isCompany) {
      if (_companyCtrl.text.trim().isEmpty) return;
    } else if (_firstNameCtrl.text.trim().isEmpty ||
        _lastNameCtrl.text.trim().isEmpty) {
      return;
    }
    if (appId == 'occuwell' && _idCtrl.text.trim().isEmpty) return;
    final email = _contactEmailCtrl.text.trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return;
    }
    _ctrl.finishOnboardingAfterName(
      isCompany: _isCompany,
      firstName: _isCompany ? null : _firstNameCtrl.text,
      lastName: _isCompany ? null : _lastNameCtrl.text,
      companyName: _isCompany ? _companyCtrl.text : null,
      idNumber: appId == 'occuwell' ? _idCtrl.text : null,
      email: email.isEmpty ? null : email,
    );
  }
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({required this.child, required this.onClose});

  final Widget child;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(top: AppShape.gap16),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton.filledTonal(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: onClose,
              ),
            ),
            const SizedBox(height: AppShape.gap4),
            child,
          ],
        ),
      ),
    );
  }
}

class _StepHint extends StatelessWidget {
  const _StepHint({required this.text});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final t = (text ?? '').trim();
    if (t.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);

    return Text(
      t,
      textAlign: TextAlign.center,
      style: theme.textTheme.bodyMedium?.copyWith(height: 1.25),
    );
  }
}
