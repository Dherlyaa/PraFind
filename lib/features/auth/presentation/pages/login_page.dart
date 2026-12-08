import 'package:flutter/material.dart';
import '../../../reports/presentation/pages/report_list_page.dart';
import '../../data/auth_session_service.dart';

class LoginPage extends StatefulWidget {
  final bool autoRedirect;
  final AuthSessionService? sessionService;

  const LoginPage({
    super.key,
    this.autoRedirect = true,
    this.sessionService,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late final AuthSessionService _authService;
  bool _obscurePassword = true;
  bool _enableFingerprint = true;
  bool _isLoading = false;
  int _selectedDurationMinutes = AuthSessionService.defaultSessionMinutes;
  String? _enrolledFingerprintEmail;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _authService = widget.sessionService ?? AuthSessionService();
    _initSessionState();
  }

  Future<void> _initSessionState() async {
    final preferredMinutes = await _authService.getPreferredSessionMinutes();
    final enrolledEmail = await _authService.getEnrolledFingerprintEmail();
    final hasSession =
        widget.autoRedirect ? await _authService.hasValidSession() : false;

    if (!mounted) return;

    if (hasSession) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ReportListPage()),
      );
      return;
    }

    setState(() {
      _selectedDurationMinutes = preferredMinutes;
      _enrolledFingerprintEmail = enrolledEmail;
      if (enrolledEmail != null && _emailController.text.isEmpty) {
        _emailController.text = enrolledEmail;
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleEmailPasswordLogin() async {
    setState(() => _errorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    final error = await _authService.loginWithEmailPassword(
      email: _emailController.text,
      password: _passwordController.text,
      sessionMinutes: _selectedDurationMinutes,
      enableFingerprint: _enableFingerprint,
    );

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error != null) {
      setState(() => _errorMessage = error);
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const ReportListPage()),
    );
  }

  Future<void> _handleFingerprintLogin() async {
    if (_enrolledFingerprintEmail == null) return;
    setState(() {
      _errorMessage = null;
      _isLoading = true;
    });

    final checkResult = await _authService.verifyFingerprintHardware();
    if (!mounted) return;

    bool verified = false;
    if (checkResult == FingerprintCheckResult.authenticated) {
      verified = true;
    } else if (checkResult == FingerprintCheckResult.needsFallbackDialog) {
      setState(() => _isLoading = false);
      verified = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              key: const Key('fingerprint_prompt_dialog'),
              title: const Row(
                children: [
                  Icon(Icons.fingerprint, color: Colors.blue, size: 28),
                  SizedBox(width: 8),
                  Expanded(child: Text('Verifikasi Fingerprint')),
                ],
              ),
              content: Text(
                'Tempelkan sidik jari atau konfirmasi untuk masuk cepat sebagai $_enrolledFingerprintEmail.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Batal'),
                ),
                ElevatedButton.icon(
                  key: const Key('confirm_fingerprint_button'),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('Konfirmasi Fingerprint'),
                ),
              ],
            ),
          ) ??
          false;
      if (!mounted) return;
      if (verified) {
        setState(() => _isLoading = true);
      }
    }

    if (!verified) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Verifikasi fingerprint dibatalkan atau gagal.';
      });
      return;
    }

    final success = await _authService.completeFingerprintLogin(
      sessionMinutes: _selectedDurationMinutes,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (success) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ReportListPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasFingerprintEnrolled = _enrolledFingerprintEmail != null;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(
                        Icons.manage_search_rounded,
                        size: 56,
                        color: Colors.blue,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Pradita Find',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Masuk menggunakan Email Pradita & Password',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 20),
                      if (_errorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: TextStyle(color: Colors.red.shade800),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        key: const Key('email_input'),
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email Pradita',
                          hintText: 'nama@student.pradita.ac.id',
                          prefixIcon: Icon(Icons.school_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final text = value?.trim() ?? '';
                          if (text.isEmpty) {
                            return 'Email Pradita wajib diisi';
                          }
                          if (!AuthSessionService.isValidPraditaEmail(text)) {
                            return 'Gunakan email resmi Pradita (@student.pradita.ac.id atau @pradita.ac.id)';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const Key('password_input'),
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            key: const Key('toggle_password_visibility'),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () {
                              setState(
                                () => _obscurePassword = !_obscurePassword,
                              );
                            },
                          ),
                        ),
                        validator: (value) {
                          if ((value ?? '').trim().length < 6) {
                            return 'Password minimal 6 karakter';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<int>(
                        key: const Key('session_duration_dropdown'),
                        initialValue: _selectedDurationMinutes,
                        decoration: const InputDecoration(
                          labelText: 'Durasi Auto-Login',
                          prefixIcon: Icon(Icons.timer_outlined),
                          border: OutlineInputBorder(),
                        ),
                        items: AuthSessionService.availableDurationsMinutes
                            .map(
                              (minutes) => DropdownMenuItem<int>(
                                value: minutes,
                                child: Text('$minutes Menit'),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _selectedDurationMinutes = val);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile(
                        key: const Key('enable_fingerprint_switch'),
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Simpan Login Cepat Fingerprint',
                          style: TextStyle(fontSize: 14),
                        ),
                        subtitle: const Text(
                          'Masuk langsung pakai sidik jari setelah login pertama',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: _enableFingerprint,
                        onChanged: (val) =>
                            setState(() => _enableFingerprint = val),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        key: const Key('login_submit_button'),
                        onPressed:
                            _isLoading ? null : _handleEmailPasswordLogin,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Masuk ke PraFind'),
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 8),
                      if (hasFingerprintEnrolled) ...[
                        OutlinedButton.icon(
                          key: const Key('fingerprint_login_button'),
                          onPressed:
                              _isLoading ? null : _handleFingerprintLogin,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          icon: const Icon(Icons.fingerprint, size: 24),
                          label: Text(
                            'Login Cepat Fingerprint (${_enrolledFingerprintEmail!})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          key: const Key('reset_fingerprint_button'),
                          onPressed: () async {
                            await _authService.clearFingerprintEnrollment();
                            if (!mounted) return;
                            setState(() => _enrolledFingerprintEmail = null);
                          },
                          child: const Text(
                            'Hapus data Fingerprint tersimpan',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ] else
                        Text(
                          'Login dengan Email Pradita & Password terlebih dahulu untuk mengaktifkan Fingerprint.',
                          key: const Key('fingerprint_hint_text'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                    ],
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
