import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';

/// The only email domain allowed to use CampusFind.
const campusEmailDomain = 'wmsu.edu.ph';

/// True for an address that belongs to the WMSU domain, such as
/// `student@wmsu.edu.ph`. Sub-domains and look-alike domains are rejected.
bool isCampusEmail(String? email) {
  final value = (email ?? '').trim().toLowerCase();
  const suffix = '@$campusEmailDomain';
  if (!value.endsWith(suffix)) return false;
  final local = value.substring(0, value.length - suffix.length);
  return local.isNotEmpty && !local.contains('@') && !local.contains(' ');
}

const _ink = Color(0xff351e23);
const _muted = Color(0xff705c57);
const _crimson = Color(0xffb01035);
const _ivory = Color(0xfffffcf6);
const _beigeWhite = Color(0xfffbf6ed);
const _line = Color(0xffe8dccc);
const _sand = Color(0xfff6e6d5);
const _font = 'Plus Jakarta Sans';

TextStyle _type(
  double size, [
  FontWeight weight = FontWeight.w600,
  Color color = _ink,
]) => TextStyle(
  fontFamily: _font,
  fontSize: size,
  fontWeight: weight,
  fontVariations: [FontVariation.weight(weight.value.toDouble())],
  color: color,
  letterSpacing: -.2,
);

/// Wraps the app and only shows [builder] to a verified @wmsu.edu.ph account.
class CampusAuthGate extends StatefulWidget {
  const CampusAuthGate({super.key, required this.builder});
  final Widget Function(
    BuildContext context,
    String email,
    VoidCallback signOut,
  )
  builder;
  @override
  State<CampusAuthGate> createState() => _CampusAuthGateState();
}

class _CampusAuthGateState extends State<CampusAuthGate> {
  FirebaseAuth? _auth;
  Stream<User?>? _changes;
  String? _configError;
  String _notice = '';
  bool _local = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      if (Firebase.apps.isEmpty) {
        final options = CampusFirebaseOptions.current;
        if (options == null) {
          // No Firebase project values in this build. Keep the WMSU-only rule
          // with a device-local email check instead of locking the app.
          if (mounted) setState(() => _local = true);
          return;
        }
        await Firebase.initializeApp(options: options);
      }
      final auth = FirebaseAuth.instance;
      if (!mounted) return;
      setState(() {
        _auth = auth;
        _changes = auth.authStateChanges().asyncMap((user) async {
          if (user != null && !isCampusEmail(user.email)) {
            await auth.signOut();
            _notice = 'Only @wmsu.edu.ph accounts can use CampusFind.';
            if (mounted) setState(() {});
            return null;
          }
          return user;
        });
      });
    } catch (error) {
      if (mounted) setState(() => _configError = '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = _auth;
    if (_configError != null) {
      return _AuthScaffold(child: _SetupCard(problem: _configError!));
    }
    if (_local) return _LocalGate(builder: widget.builder);
    if (auth == null || _changes == null) {
      return const _AuthScaffold(child: _LoadingCard());
    }
    return StreamBuilder<User?>(
      stream: _changes,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _AuthScaffold(child: _LoadingCard());
        }
        if (snapshot.hasError) {
          return _AuthScaffold(child: _SetupCard(problem: '${snapshot.error}'));
        }
        final user = auth.currentUser;
        if (user == null) {
          return _AuthScaffold(child: _SignInCard(auth: auth, notice: _notice));
        }
        if (!user.emailVerified) {
          return _AuthScaffold(
            child: _VerifyCard(
              auth: auth,
              user: user,
              onVerified: () => setState(() {}),
            ),
          );
        }
        return widget.builder(context, user.email ?? '', () => auth.signOut());
      },
    );
  }
}

class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(
      useMaterial3: true,
      fontFamily: _font,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _crimson,
        primary: _crimson,
        onPrimary: _ivory,
        surface: _ivory,
        onSurface: _ink,
        onSurfaceVariant: _muted,
        outlineVariant: _line,
      ),
      scaffoldBackgroundColor: _beigeWhite,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _beigeWhite,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 16,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _line),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _crimson, width: 1.4),
        ),
      ),
    ),
    child: Scaffold(
      backgroundColor: _beigeWhite,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _BrandMark(),
                  const SizedBox(height: 22),
                  child,
                  const SizedBox(height: 18),
                  Text(
                    'Western Mindanao State University',
                    textAlign: TextAlign.center,
                    style: _type(12, FontWeight.w600, _muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _LocalGate extends StatefulWidget {
  const _LocalGate({required this.builder});
  final Widget Function(
    BuildContext context,
    String email,
    VoidCallback signOut,
  )
  builder;
  @override
  State<_LocalGate> createState() => _LocalGateState();
}

/// Keeps the WMSU-only rule without Firebase: the email is checked here and
/// remembered on this device. Used only when no Firebase project is configured.
class _LocalGateState extends State<_LocalGate> {
  static const _storageKey = 'campusfind:local-account';
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  String? _account;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_storageKey);
    if (!mounted) return;
    setState(() {
      _account = isCampusEmail(saved) ? saved : null;
      _loading = false;
    });
  }

  Future<void> _continue() async {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim().toLowerCase();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, email);
    if (mounted) setState(() => _account = email);
  }

  Future<void> _signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
    if (!mounted) return;
    setState(() {
      _account = null;
      _email.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _AuthScaffold(child: _LoadingCard());
    final account = _account;
    if (account != null) return widget.builder(context, account, _signOut);
    return _AuthScaffold(
      child: _Panel(
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'WMSU LOST & FOUND',
                style: _type(
                  11,
                  FontWeight.w800,
                  _crimson,
                ).copyWith(letterSpacing: 1.4),
              ),
              const SizedBox(height: 8),
              Text(
                'Continue with your WMSU email',
                style: _type(24, FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'The board is only open to @$campusEmailDomain accounts.',
                style: _type(13.5, FontWeight.w500, _muted),
              ),
              const SizedBox(height: 18),
              const _Notice(
                'Firebase is not configured in this build, so this device '
                'remembers your email. Configure Firebase for verified sign-in.',
              ),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                onFieldSubmitted: (_) => _continue(),
                decoration: InputDecoration(
                  labelText: 'WMSU email',
                  hintText: 'you@$campusEmailDomain',
                  prefixIcon: const Icon(
                    Icons.alternate_email_rounded,
                    size: 20,
                  ),
                  helperText: 'Only @$campusEmailDomain accounts are allowed.',
                ),
                validator: (value) {
                  final text = value?.trim().toLowerCase() ?? '';
                  if (text.isEmpty) return 'Required';
                  if (!isCampusEmail(text)) {
                    return 'Use your @$campusEmailDomain email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _continue,
                style: FilledButton.styleFrom(
                  backgroundColor: _crimson,
                  foregroundColor: _ivory,
                  minimumSize: const Size(44, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
                child: Text(
                  'Continue',
                  style: _type(14.5, FontWeight.w700, _ivory),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.location_on_rounded, size: 42, color: _crimson),
          Positioned(
            top: 8,
            child: Container(width: 13, height: 13, color: _crimson),
          ),
          const Positioned(
            top: 4,
            child: Icon(Icons.search_rounded, size: 21, color: _ivory),
          ),
        ],
      ),
      Text.rich(
        const TextSpan(
          text: 'Campus',
          children: [TextSpan(text: 'Find', style: TextStyle(color: _crimson))],
        ),
        style: _type(24, FontWeight.w800).copyWith(letterSpacing: -1),
      ),
    ],
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: _ivory,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: _line),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0d522515),
          offset: Offset(0, 6),
          blurRadius: 20,
        ),
      ],
    ),
    child: child,
  );
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) => const _Panel(
    child: Padding(
      padding: EdgeInsets.symmetric(vertical: 26),
      child: Center(child: CircularProgressIndicator(color: _crimson)),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
    decoration: BoxDecoration(
      color: error ? const Color(0xffffe1e4) : _sand,
      borderRadius: BorderRadius.circular(11),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          error ? Icons.error_outline_rounded : Icons.info_outline_rounded,
          size: 18,
          color: error ? _crimson : _ink,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: _type(12.5, FontWeight.w600, error ? _crimson : _ink),
          ),
        ),
      ],
    ),
  );
}

class _SignInCard extends StatefulWidget {
  const _SignInCard({required this.auth, required this.notice});
  final FirebaseAuth auth;
  final String notice;
  @override
  State<_SignInCard> createState() => _SignInCardState();
}

class _SignInCardState extends State<_SignInCard> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false, _busy = false, _obscure = true;
  String _error = '';

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String _friendly(FirebaseAuthException error) => switch (error.code) {
    'invalid-email' => 'Enter a valid email address.',
    'user-disabled' => 'This account has been disabled.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => 'Email or password is incorrect.',
    'email-already-in-use' =>
      'That email already has an account. Sign in instead.',
    'weak-password' => 'Use at least 6 characters for your password.',
    'too-many-requests' => 'Too many attempts. Wait a moment and try again.',
    'network-request-failed' => 'Check your internet connection and try again.',
    'operation-not-allowed' =>
      'Email sign-in is not enabled for this Firebase project.',
    _ => error.message ?? 'Something went wrong. Try again.',
  };

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final email = _email.text.trim().toLowerCase();
    if (!isCampusEmail(email)) {
      setState(() => _error = 'Use your @$campusEmailDomain email.');
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      if (_register) {
        final result = await widget.auth.createUserWithEmailAndPassword(
          email: email,
          password: _password.text,
        );
        await result.user?.sendEmailVerification();
      } else {
        await widget.auth.signInWithEmailAndPassword(
          email: email,
          password: _password.text,
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not reach Firebase. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim().toLowerCase();
    if (!isCampusEmail(email)) {
      setState(
        () => _error = 'Type your @$campusEmailDomain email to reset it.',
      );
      return;
    }
    try {
      await widget.auth.sendPasswordResetEmail(email: email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password reset email sent.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    }
  }

  @override
  Widget build(BuildContext context) => _Panel(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'WMSU LOST & FOUND',
            style: _type(
              11,
              FontWeight.w800,
              _crimson,
            ).copyWith(letterSpacing: 1.4),
          ),
          const SizedBox(height: 8),
          Text(
            _register ? 'Create your account' : 'Welcome back',
            style: _type(26, FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Sign in with your WMSU email to report and claim items.',
            style: _type(13.5, FontWeight.w500, _muted),
          ),
          const SizedBox(height: 20),
          if (widget.notice.isNotEmpty) _Notice(widget.notice),
          if (_error.isNotEmpty) _Notice(_error, error: true),
          TextFormField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            decoration: InputDecoration(
              labelText: 'WMSU email',
              hintText: 'you@$campusEmailDomain',
              prefixIcon: const Icon(Icons.alternate_email_rounded, size: 20),
              helperText: 'Only @$campusEmailDomain accounts are allowed.',
            ),
            validator: (value) {
              final text = value?.trim().toLowerCase() ?? '';
              if (text.isEmpty) return 'Required';
              if (!isCampusEmail(text)) {
                return 'Use your @$campusEmailDomain email';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            enabled: !_busy,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            autofillHints: const [AutofillHints.password],
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
              suffixIcon: IconButton(
                tooltip: _obscure ? 'Show password' : 'Hide password',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
              ),
            ),
            validator:
                (value) =>
                    (value ?? '').length < 6 ? 'At least 6 characters' : null,
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: _crimson,
              foregroundColor: _ivory,
              minimumSize: const Size(44, 50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            child: Text(
              _busy
                  ? 'Please wait…'
                  : _register
                  ? 'Create account'
                  : 'Sign in',
              style: _type(14.5, FontWeight.w700, _ivory),
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 4,
            children: [
              TextButton(
                onPressed:
                    _busy
                        ? null
                        : () => setState(() {
                          _register = !_register;
                          _error = '';
                        }),
                child: Text(
                  _register ? 'I already have an account' : 'Create account',
                  style: _type(12.5, FontWeight.w700, _crimson),
                ),
              ),
              TextButton(
                onPressed: _busy ? null : _reset,
                child: Text(
                  'Forgot password?',
                  style: _type(12.5, FontWeight.w600, _muted),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _VerifyCard extends StatefulWidget {
  const _VerifyCard({
    required this.auth,
    required this.user,
    required this.onVerified,
  });
  final FirebaseAuth auth;
  final User user;
  final VoidCallback onVerified;
  @override
  State<_VerifyCard> createState() => _VerifyCardState();
}

class _VerifyCardState extends State<_VerifyCard> {
  bool _busy = false;
  String _message = '';

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      await action();
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _message = error.message ?? 'Try again.');
    } catch (_) {
      if (mounted) setState(() => _message = 'Could not reach Firebase.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.mark_email_unread_outlined, size: 42, color: _crimson),
        const SizedBox(height: 14),
        Text('Verify your WMSU email', style: _type(23, FontWeight.w800)),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            text: 'We sent a verification link to ',
            children: [
              TextSpan(
                text: widget.user.email ?? '',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const TextSpan(text: '. Open it, then come back here.'),
            ],
          ),
          style: _type(13.5, FontWeight.w500, _muted),
        ),
        if (_message.isNotEmpty) ...[
          const SizedBox(height: 14),
          _Notice(_message, error: true),
        ],
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed:
              _busy
                  ? null
                  : () => _run(() async {
                    await widget.user.reload();
                    if (widget.auth.currentUser?.emailVerified ?? false) {
                      widget.onVerified();
                    } else {
                      setState(
                        () =>
                            _message =
                                'Not verified yet. Check your inbox and try again.',
                      );
                    }
                  }),
          icon: const Icon(Icons.refresh_rounded, size: 19),
          label: const Text("I've verified my email"),
          style: FilledButton.styleFrom(
            backgroundColor: _crimson,
            foregroundColor: _ivory,
            minimumSize: const Size(44, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(13),
            ),
          ),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed:
              _busy
                  ? null
                  : () => _run(() => widget.user.sendEmailVerification()),
          child: const Text('Resend verification email'),
        ),
        TextButton(
          onPressed: _busy ? null : () => widget.auth.signOut(),
          child: Text(
            'Use another account',
            style: _type(12.5, FontWeight.w600, _muted),
          ),
        ),
      ],
    ),
  );
}

class _SetupCard extends StatelessWidget {
  const _SetupCard({required this.problem});
  final String problem;

  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.settings_suggest_outlined, size: 42, color: _crimson),
        const SizedBox(height: 14),
        Text('Firebase is not configured', style: _type(23, FontWeight.w800)),
        const SizedBox(height: 8),
        Text(
          problem == 'missing'
              ? 'CampusFind needs your Firebase project values to sign WMSU students in. Pass them when building:'
              : 'CampusFind could not start Firebase Auth: $problem',
          style: _type(13.5, FontWeight.w500, _muted),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: _sand,
            borderRadius: BorderRadius.circular(11),
          ),
          child: SelectableText(
            '--dart-define=FIREBASE_API_KEY=...\n'
            '--dart-define=FIREBASE_PROJECT_ID=...\n'
            '--dart-define=FIREBASE_MESSAGING_SENDER_ID=...\n'
            '--dart-define=FIREBASE_APP_ID=...',
            style: _type(12, FontWeight.w600).copyWith(height: 1.6),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Enable Email/Password sign-in in the Firebase console. See README.md for the full setup.',
          style: _type(12.5, FontWeight.w500, _muted),
        ),
      ],
    ),
  );
}
