import '../widgets/grind_photo.dart';
import '../services/grind_haptics.dart';
import '../widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/grindx_widgets.dart';
import 'main_shell.dart';
import 'privacy_legal_screen.dart';

class AuthScreen extends StatefulWidget {
  final VoidCallback? onAuthenticated;

  const AuthScreen({super.key, this.onAuthenticated});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _offlineNameController = TextEditingController();

  bool _isRegister = false;
  bool _obscurePassword = true;
  bool _isLoadingCloud = false;
  bool _isLoadingOffline = false;
  bool _showOffline = false;

  bool get _isBusy => _isLoadingCloud || _isLoadingOffline;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _offlineNameController.dispose();
    super.dispose();
  }

  void _navigateOnSuccess() {
    if (!mounted) return;
    if (widget.onAuthenticated != null) {
      widget.onAuthenticated!();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const MainShell()),
    );
  }

  void _showErrorSnackBar(Object error) {
    if (!mounted) return;
    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    final message =
        raw.isEmpty ? 'Authentication failed. Please try again.' : raw;

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        GrindMessage(
          backgroundColor: GrindColors.redDark,
          content: Row(
            children: [
              const Icon(Icons.error_outline_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _submitCloudAuth() async {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final appState = context.read<AppState>();
    setState(() => _isLoadingCloud = true);
    try {
      if (_isRegister) {
        await appState.registerCloud(
          _nameController.text,
          _emailController.text,
          _passwordController.text,
        );
      } else {
        await appState.loginCloud(
          _emailController.text,
          _passwordController.text,
        );
      }
      _navigateOnSuccess();
    } catch (error) {
      _showErrorSnackBar(error);
    } finally {
      if (mounted) {
        setState(() => _isLoadingCloud = false);
      }
    }
  }

  Future<void> _continueOffline() async {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();

    final appState = context.read<AppState>();
    setState(() => _isLoadingOffline = true);
    try {
      await appState.continueOffline(name: _offlineNameController.text);
      _navigateOnSuccess();
    } catch (error) {
      _showErrorSnackBar(error);
    } finally {
      if (mounted) {
        setState(() => _isLoadingOffline = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final authTitle = _isRegister ? 'Create your account' : 'Welcome back';

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
              children: [
                Row(
                  children: [
                    if (_isRegister)
                      IconButton.filledTonal(
                        onPressed: _isBusy ? null : _switchMode,
                        tooltip: 'Back to sign in',
                        icon: const Icon(Icons.arrow_back_rounded, size: 19),
                      )
                    else
                      const GrindBrandLogo(height: 25, maxWidth: 112),
                    const Spacer(),
                    IconButton(
                      onPressed: () {
                        GrindHaptics.selection();
                        state.toggleTheme();
                      },
                      tooltip: 'Switch theme',
                      icon: Icon(state.isDark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GrindTrainingHero(
                  photo:
                      _isRegister ? GrindPhoto.overhead : GrindPhoto.pulldown,
                  minimumHeight: 188,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(authTitle,
                          style: GrindText.heroDisplay(context,
                              color: Colors.white)),
                      const SizedBox(height: 6),
                      Text(
                        _isRegister
                            ? 'Set up your training log.'
                            : 'Sign in to continue your training.',
                        style: GrindText.body(context,
                            color: const Color(0xFFE6E1DE)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                if (!state.isOnline) ...[
                  const GrindSurfaceCard(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child:
                        Text('You are offline. You can train on this device.'),
                  ),
                  const SizedBox(height: 12),
                ],
                AutofillGroup(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_isRegister) ...[
                          TextFormField(
                            controller: _nameController,
                            enabled: !_isBusy,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            autofillHints: const [AutofillHints.name],
                            decoration:
                                const InputDecoration(labelText: 'Name'),
                            validator: (value) =>
                                (value ?? '').trim().length < 2
                                    ? 'Enter at least 2 characters'
                                    : null,
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: _emailController,
                          enabled: !_isBusy,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon:
                                Icon(Icons.mail_outline_rounded, size: 19),
                          ),
                          validator: (value) {
                            final email = (value ?? '').trim();
                            return email.contains('@') && email.contains('.')
                                ? null
                                : 'Enter a valid email address';
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordController,
                          enabled: !_isBusy,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: [
                            _isRegister
                                ? AutofillHints.newPassword
                                : AutofillHints.password
                          ],
                          onFieldSubmitted: (_) => _submitCloudAuth(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            prefixIcon: const Icon(Icons.lock_outline_rounded,
                                size: 19),
                            suffixIcon: IconButton(
                              onPressed: _isBusy
                                  ? null
                                  : () {
                                      GrindHaptics.selection();
                                      setState(() =>
                                          _obscurePassword = !_obscurePassword);
                                    },
                              icon: Icon(_obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined),
                              tooltip: _obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                            ),
                          ),
                          validator: (value) => (value ?? '').length < 6
                              ? 'Enter at least 6 characters'
                              : null,
                        ),
                        const SizedBox(height: 22),
                        FilledButton(
                          onPressed: _isBusy ? null : _submitCloudAuth,
                          child: _isLoadingCloud
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : Text(_isRegister ? 'Create account' : 'Log in'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _isBusy ? null : _switchMode,
                  child: Text(_isRegister
                      ? 'Already have an account? Log in'
                      : 'New to GrindX? Create an account'),
                ),
                const SizedBox(height: 14),
                if (!_showOffline)
                  OutlinedButton(
                    onPressed: _isBusy
                        ? null
                        : () => setState(() => _showOffline = true),
                    child: const Text('Train offline'),
                  )
                else
                  GrindSurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const GrindSectionHeader(title: 'Train offline'),
                        TextField(
                          controller: _offlineNameController,
                          enabled: !_isBusy,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _continueOffline(),
                          decoration: const InputDecoration(
                              labelText: 'Name (optional)'),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _isBusy ? null : _continueOffline,
                          child: Text(_isLoadingOffline
                              ? 'Opening training log…'
                              : 'Continue offline'),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const PrivacyLegalScreen()),
                  ),
                  child: const Text('Privacy, safety and terms'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _switchMode() {
    _formKey.currentState?.reset();
    GrindHaptics.selection();
    setState(() => _isRegister = !_isRegister);
  }
}
