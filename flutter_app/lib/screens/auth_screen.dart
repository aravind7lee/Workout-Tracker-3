import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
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
    final message = raw.isEmpty ? 'Authentication failed. Please try again.' : raw;

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          backgroundColor: GrindColors.redDark,
          content: Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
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
    final appState = context.watch<AppState>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? GrindColors.darkText : GrindColors.lightText;
    final mutedColor = isDark ? GrindColors.darkMuted : GrindColors.lightMuted;
    final borderColor = isDark ? GrindColors.darkBorder : GrindColors.lightBorder;
    final surfaceColor = isDark ? GrindColors.darkSurface : GrindColors.lightBg;

    return Scaffold(
      backgroundColor: isDark ? GrindColors.darkBg : GrindColors.lightBg,
      body: Container(
        decoration: isDark
            ? const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.7),
                  radius: 1.15,
                  colors: [
                    Color(0xFF1A060B),
                    GrindColors.darkBg,
                  ],
                ),
              )
            : null,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(isDark, textColor, mutedColor, borderColor, appState.isOnline),
                    const SizedBox(height: 22),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark ? GrindColors.darkBorderBright : borderColor,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildModeToggle(surfaceColor, borderColor, mutedColor),
                          const SizedBox(height: 18),
                          Form(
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
                                    decoration: const InputDecoration(
                                      labelText: 'Athlete Name',
                                      hintText: 'Alex Mercer',
                                      prefixIcon: Icon(Icons.person_outline_rounded),
                                    ),
                                    validator: (value) {
                                      if (!_isRegister) return null;
                                      final trimmed = (value ?? '').trim();
                                      if (trimmed.length < 2) {
                                        return 'Enter your athlete name (min 2 chars)';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                TextFormField(
                                  controller: _emailController,
                                  enabled: !_isBusy,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  decoration: const InputDecoration(
                                    labelText: 'Email Address',
                                    hintText: 'athlete@grindx.app',
                                    prefixIcon: Icon(Icons.email_outlined),
                                  ),
                                  validator: (value) {
                                    final trimmed = (value ?? '').trim();
                                    if (trimmed.isEmpty || !trimmed.contains('@') || !trimmed.contains('.')) {
                                      return 'Enter a valid email address';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _passwordController,
                                  enabled: !_isBusy,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submitCloudAuth(),
                                  decoration: InputDecoration(
                                    labelText: 'Password',
                                    hintText: '••••••••',
                                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                                    suffixIcon: IconButton(
                                      onPressed: _isBusy
                                          ? null
                                          : () => setState(() => _obscurePassword = !_obscurePassword),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                      tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                                    ),
                                  ),
                                  validator: (value) {
                                    final pwd = value ?? '';
                                    if (pwd.length < 6) {
                                      return 'Password must be at least 6 characters';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 18),
                                SizedBox(
                                  height: 50,
                                  child: FilledButton(
                                    onPressed: _isBusy ? null : _submitCloudAuth,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: GrindColors.red,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: _isLoadingCloud
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.4,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                _isRegister
                                                    ? Icons.person_add_alt_1_rounded
                                                    : Icons.cloud_done_outlined,
                                                size: 19,
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(
                                                  _isRegister ? 'Create Cloud Account' : 'Sign In with Cloud Sync',
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(child: Divider(color: borderColor)),
                      Flexible(
                        flex: 3,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'OR TRAIN OFFLINE',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: mutedColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: borderColor)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _buildOfflineCard(isDark, textColor, mutedColor),
                ],
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    bool isDark,
    Color textColor,
    Color mutedColor,
    Color borderColor,
    bool isOnline,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF21060B), GrindColors.darkCard]
              : [
                  GrindColors.red.withValues(alpha: 0.08),
                  GrindColors.lightCard,
                ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: GrindColors.red.withValues(alpha: isDark ? 0.42 : 0.25),
        ),
        boxShadow: [
          BoxShadow(
            color: GrindColors.red.withValues(alpha: isDark ? 0.20 : 0.06),
            blurRadius: 32,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 54, maxWidth: 210),
            child: Image.asset(
              'assets/images/logo.png',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.fitness_center_rounded,
                color: GrindColors.red,
                size: 40,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'TRAIN. TRACK. DOMINATE.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: textColor,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Strength Splits • GPS Cardio & Steps • Macros • Live Community',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: mutedColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (!isOnline) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: GrindColors.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: GrindColors.amber.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.wifi_off_rounded,
                      size: 14, color: GrindColors.amberTextOf(context)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'No Signal Detected — Offline Gym Mode Ready',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: GrindColors.amberTextOf(context),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModeToggle(
    Color surfaceColor,
    Color borderColor,
    Color mutedColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTabButton(
              label: 'Login',
              selected: !_isRegister,
              mutedColor: mutedColor,
              onTap: _isBusy
                  ? null
                  : () {
                      setState(() {
                        _isRegister = false;
                        _formKey.currentState?.reset();
                      });
                    },
            ),
          ),
          Expanded(
            child: _ModeTabButton(
              label: 'Register',
              selected: _isRegister,
              mutedColor: mutedColor,
              onTap: _isBusy
                  ? null
                  : () {
                      setState(() {
                        _isRegister = true;
                        _formKey.currentState?.reset();
                      });
                    },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOfflineCard(bool isDark, Color textColor, Color mutedColor) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? GrindColors.darkCard : GrindColors.lightCard,
        gradient: isDark
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF17130A), GrindColors.darkCard],
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: GrindColors.amber.withValues(alpha: isDark ? 0.42 : 0.6),
          width: 1.2,
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: GrindColors.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.offline_bolt_rounded,
                  color: GrindColors.amber,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Offline Gym Mode',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Log sets, PRs & meals locally on-device anytime.',
                      style: TextStyle(
                        color: mutedColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _offlineNameController,
            enabled: !_isBusy,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _continueOffline(),
            decoration: const InputDecoration(
              labelText: 'Athlete Name (Optional)',
              hintText: 'Gym Athlete',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
          ),
          const SizedBox(height: 14),
          Material(
            color: GrindColors.amber.withValues(alpha: isDark ? 0.18 : 0.15),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: _isBusy ? null : _continueOffline,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: GrindColors.amber.withValues(alpha: 0.55),
                  ),
                ),
                child: _isLoadingOffline
                    ? const Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: GrindColors.amber,
                          ),
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.fitness_center_rounded,
                            color: GrindColors.amber,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              'Continue Offline in Gym (No Internet Needed)',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isDark ? GrindColors.amber : GrindColors.amberDeep,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PrivacyLegalScreen(),
                ),
              ),
              icon: Icon(
                Icons.privacy_tip_outlined,
                size: 16,
                color: mutedColor,
              ),
              label: Text(
                'Privacy Policy, Community Safety & Health Notice',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: mutedColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color mutedColor;
  final VoidCallback? onTap;

  const _ModeTabButton({
    required this.label,
    required this.selected,
    required this.mutedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final duration = GrindLayout.motionDuration(
      context,
      const Duration(milliseconds: 180),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(9),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: AnimatedContainer(
              duration: duration,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: selected ? GrindColors.red : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
              ),
              child: ExcludeSemantics(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: selected ? Colors.white : mutedColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
