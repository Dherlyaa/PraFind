import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../reports/presentation/pages/report_list_page.dart';
import '../../data/auth_session_service.dart';
import '../../domain/auth_session.dart';

class LoginPage extends StatefulWidget {
  final bool autoRedirect;
  final AuthSessionService? sessionService;

  const LoginPage({super.key, this.autoRedirect = true, this.sessionService});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late final AuthSessionService _authService;
  bool _isRegisterMode = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _enableFingerprint = true;
  bool _isLoading = false;
  bool _showRegisterAction = false;
  String? _enrolledFingerprintEmail;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _authService = widget.sessionService ?? AuthSessionService();
    _initSessionState();
  }

  Future<void> _initSessionState() async {
    final enrolledEmail = await _authService.getEnrolledFingerprintEmail();
    final hasSession = widget.autoRedirect
        ? await _authService.hasValidSession()
        : false;

    if (!mounted) return;

    if (hasSession) {
      final userId =
          await _authService.getActiveUserId() ??
          await _authService.getActiveEmail() ??
          AuthSession.defaultUserId;
      final userName =
          await _authService.getActiveUserName() ?? AuthSession.defaultUserName;
      if (!mounted) return;
      AuthSession.login(userId: userId, userName: userName);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ReportListPage()),
      );
      return;
    }

    setState(() {
      _enrolledFingerprintEmail = enrolledEmail;
      if (enrolledEmail != null && _emailController.text.isEmpty) {
        _emailController.text = enrolledEmail;
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _switchMode({required bool registerMode, String? infoBanner}) {
    setState(() {
      _isRegisterMode = registerMode;
      _errorMessage = null;
      _successMessage = infoBanner;
      _showRegisterAction = false;
      if (registerMode && _nameController.text.trim().isEmpty) {
        final emailText = _emailController.text.trim();
        if (emailText.contains('@')) {
          _nameController.text = AuthSessionService.extractDisplayName(
            emailText,
          );
        }
      }
      if (!registerMode) {
        _confirmPasswordController.clear();
      }
    });
  }

  Future<void> _handleEmailPasswordLogin() async {
    setState(() {
      _errorMessage = null;
      _successMessage = null;
      _showRegisterAction = false;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    late final AuthValidationResult result;
    try {
      result = await _authService.loginWithEmailPassword(
        email: _emailController.text,
        password: _passwordController.text,
        sessionMinutes: AuthSessionService.defaultSessionMinutes,
        enableFingerprint: _enableFingerprint,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'Login gagal diproses. Periksa koneksi internet lalu coba lagi.';
        });
      }
      return;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }

    if (!mounted) return;

    if (!result.isSuccess) {
      setState(() {
        _errorMessage = result.message;
        _showRegisterAction =
            result.status == AuthValidationStatus.userNotFoundInDatabase;
      });
      return;
    }

    final user = result.user!;
    AuthSession.login(userId: user.id, userName: user.name);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const ReportListPage()),
    );
  }

  Future<void> _handleRegisterUser() async {
    setState(() {
      _errorMessage = null;
      _successMessage = null;
      _showRegisterAction = false;
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    late final AuthValidationResult result;
    try {
      result = await _authService.registerUser(
        fullName: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Pendaftaran gagal diproses. Periksa koneksi internet lalu coba lagi.';
        });
      }
      return;
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }

    if (!mounted) return;

    if (result.status == AuthValidationStatus.alreadyRegistered) {
      _switchMode(registerMode: false, infoBanner: result.message);
      return;
    }

    if (!result.isSuccess) {
      setState(() => _errorMessage = result.message);
      return;
    }

    // Simpan berhasil ke database -> wajib login & validasi ulang di database
    _passwordController.clear();
    _confirmPasswordController.clear();
    _switchMode(registerMode: false, infoBanner: result.message);
  }

  Future<void> _handleFingerprintLogin() async {
    if (_enrolledFingerprintEmail == null) return;
    setState(() {
      _errorMessage = null;
      _successMessage = null;
      _showRegisterAction = false;
      _isLoading = true;
    });

    try {
      final checkResult = await _authService.verifyFingerprintHardware();
      if (!mounted) return;

      final verified = checkResult == FingerprintCheckResult.authenticated;
      if (!verified) {
        setState(() {
          _errorMessage =
              checkResult == FingerprintCheckResult.needsFallbackDialog
              ? 'Biometrik tidak tersedia di perangkat ini. Gunakan email dan password.'
              : checkResult == FingerprintCheckResult.biometricNotEnrolled
              ? 'Sidik jari belum didaftarkan di perangkat. Atur sidik jari di Pengaturan Android, lalu coba lagi.'
              : 'Verifikasi fingerprint dibatalkan atau gagal.';
        });
        return;
      }

      final success = await _authService.completeFingerprintLogin(
        sessionMinutes: AuthSessionService.defaultSessionMinutes,
      );
      if (!mounted) return;

      if (success) {
        AuthSession.login(
          userId:
              await _authService.getActiveUserId() ?? AuthSession.defaultUserId,
          userName:
              await _authService.getActiveUserName() ??
              AuthSession.defaultUserName,
        );
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const ReportListPage()),
        );
      } else {
        final refreshedEnrolled = await _authService
            .getEnrolledFingerprintEmail();
        if (!mounted) return;
        setState(() {
          _enrolledFingerprintEmail = refreshedEnrolled;
          _errorMessage = 'Akun fingerprint tidak ditemukan di database. Silakan daftar atau login ulang.';
          _showRegisterAction = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Login biometrik gagal diproses. Coba gunakan email dan password.';
        });
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasFingerprintEnrolled = _enrolledFingerprintEmail != null;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              PraFindColors.ink,
              PraFindColors.blueDark,
              PraFindColors.blue,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -65,
              right: -45,
              child: Container(
                width: 210,
                height: 210,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: PraFindColors.amber.withValues(alpha: 0.14),
                ),
              ),
            ),
            Positioned(
              bottom: -90,
              left: -55,
              child: Container(
                width: 250,
                height: 250,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Card(
                    color: PraFindColors.surfaceOf(context),
                    elevation: 10,
                    shadowColor: Colors.black.withValues(alpha: 0.22),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28),
                      side: BorderSide(
                        color: PraFindColors.borderOf(context),
                        width: 1.2,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: PraFindColors.canvas,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: PraFindColors.amber.withValues(
                                      alpha: 0.55,
                                    ),
                                    width: 1.8,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: PraFindColors.blueDark.withValues(
                                        alpha: 0.10,
                                      ),
                                      blurRadius: 16,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Image.asset(
                                  'assets/images/logo_prafind.png',
                                  key: const Key('pradita_find_logo'),
                                  height: 82,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => const Icon(
                                    Icons.manage_search_rounded,
                                    size: 62,
                                    color: PraFindColors.blue,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'PraFind',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.6,
                                color: PraFindColors.primaryOf(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Center(
                              child: Container(
                                width: 58,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: PraFindColors.amber,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _isRegisterMode
                                  ? 'Buat akun PraFind dengan email Pradita'
                                  : 'Masuk menggunakan Email Pradita & Password',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: PraFindColors.mutedOf(context),
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (_successMessage != null) ...[
                              Container(
                                key: const Key('auth_success_banner'),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: PraFindColors.greenTintOf(context),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: PraFindColors.green.withValues(
                                      alpha: 0.38,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  _successMessage!,
                                  style: TextStyle(
                                    color: PraFindColors.isDark(context)
                                        ? const Color(0xFFA7F0C9)
                                        : Colors.green.shade800,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (_errorMessage != null) ...[
                              Container(
                                key: const Key('auth_error_banner'),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: PraFindColors.redTintOf(context),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: PraFindColors.red.withValues(
                                      alpha: 0.38,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      _errorMessage!,
                                      style: TextStyle(
                                        color: PraFindColors.isDark(context)
                                            ? const Color(0xFFFFB2AC)
                                            : Colors.red.shade800,
                                      ),
                                    ),
                                    if (_showRegisterAction) ...[
                                      const SizedBox(height: 8),
                                      OutlinedButton.icon(
                                        key: const Key('go_to_register_button'),
                                        onPressed: () =>
                                            _switchMode(registerMode: true),
                                        icon: const Icon(
                                          Icons.person_add_alt_1,
                                        ),
                                        label: const Text(
                                          'Daftar Akun Sekarang',
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            if (_isRegisterMode) ...[
                              TextFormField(
                                key: const Key('register_name_input'),
                                controller: _nameController,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Nama Lengkap Mahasiswa',
                                  hintText: 'Contoh: Dherlya Putri',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                validator: (value) {
                                  if ((value ?? '').trim().isEmpty) {
                                    return 'Nama lengkap wajib diisi';
                                  }
                                  return null;
                                },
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
                              ),
                              validator: (value) {
                                final text = value?.trim() ?? '';
                                if (text.isEmpty) {
                                  return 'Email Pradita wajib diisi';
                                }
                                if (!AuthSessionService.isValidPraditaEmail(
                                  text,
                                )) {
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
                                suffixIcon: IconButton(
                                  key: const Key('toggle_password_visibility'),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () {
                                    setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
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
                            if (_isRegisterMode) ...[
                              const SizedBox(height: 16),
                              TextFormField(
                                key: const Key(
                                  'register_confirm_password_input',
                                ),
                                controller: _confirmPasswordController,
                                obscureText: _obscureConfirmPassword,
                                decoration: InputDecoration(
                                  labelText: 'Konfirmasi Password',
                                  prefixIcon: const Icon(
                                    Icons.lock_reset_outlined,
                                  ),
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      _obscureConfirmPassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    onPressed: () {
                                      setState(
                                        () => _obscureConfirmPassword =
                                            !_obscureConfirmPassword,
                                      );
                                    },
                                  ),
                                ),
                                validator: (value) {
                                  if ((value ?? '') !=
                                      _passwordController.text) {
                                    return 'Konfirmasi password tidak cocok';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                key: const Key('register_submit_button'),
                                onPressed: _isLoading
                                    ? null
                                    : _handleRegisterUser,
                                style: ElevatedButton.styleFrom(
                                  disabledBackgroundColor: PraFindColors.blue
                                      .withValues(alpha: 0.72),
                                  disabledForegroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                ),
                                child: _isLoading
                                    ? const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            height: 18,
                                            width: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                              color: Colors.white,
                                            ),
                                          ),
                                          SizedBox(width: 10),
                                          Flexible(
                                            child: Text(
                                              'Menyimpan...',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      )
                                    : const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.save_outlined, size: 19),
                                          SizedBox(width: 8),
                                          Flexible(
                                            child: Text(
                                              'Daftar & Simpan ke Database',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                key: const Key('switch_to_login_button'),
                                onPressed: _isLoading
                                    ? null
                                    : () => _switchMode(registerMode: false),
                                child: const Text(
                                  'Sudah punya akun? Masuk di sini',
                                ),
                              ),
                            ] else ...[
                              const SizedBox(height: 12),
                              Material(
                                color: PraFindColors.canvas,
                                clipBehavior: Clip.antiAlias,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: const BorderSide(
                                    color: PraFindColors.border,
                                  ),
                                ),
                                child: SwitchListTile(
                                  key: const Key('enable_fingerprint_switch'),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 2,
                                  ),
                                  title: const Text(
                                    'Simpan Login Cepat Fingerprint',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: const Text(
                                    'Masuk langsung pakai sidik jari setelah login pertama',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: PraFindColors.muted,
                                    ),
                                  ),
                                  value: _enableFingerprint,
                                  onChanged: _isLoading
                                      ? null
                                      : (val) => setState(
                                          () => _enableFingerprint = val,
                                        ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                key: const Key('login_submit_button'),
                                onPressed: _isLoading
                                    ? null
                                    : _handleEmailPasswordLogin,
                                style: ElevatedButton.styleFrom(
                                  disabledBackgroundColor: PraFindColors.blue
                                      .withValues(alpha: 0.72),
                                  disabledForegroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                  ),
                                ),
                                child: _isLoading
                                    ? const Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            height: 18,
                                            width: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.2,
                                              color: Colors.white,
                                            ),
                                          ),
                                          SizedBox(width: 10),
                                          Flexible(
                                            child: Text(
                                              'Memproses...',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      )
                                    : const Text('Masuk ke PraFind'),
                              ),
                              const SizedBox(height: 8),
                              TextButton(
                                key: const Key('switch_to_register_button'),
                                onPressed: _isLoading
                                    ? null
                                    : () => _switchMode(registerMode: true),
                                child: const Text(
                                  'Pengguna baru? Buat akun PraFind',
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Divider(),
                              const SizedBox(height: 8),
                              if (hasFingerprintEnrolled) ...[
                                OutlinedButton.icon(
                                  key: const Key('fingerprint_login_button'),
                                  onPressed: _isLoading
                                      ? null
                                      : _handleFingerprintLogin,
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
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
                                    await _authService
                                        .clearFingerprintEnrollment();
                                    if (!mounted) return;
                                    setState(
                                      () => _enrolledFingerprintEmail = null,
                                    );
                                  },
                                  child: const Text(
                                    'Hapus data Fingerprint tersimpan',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ] else
                                Text(
                                  _enableFingerprint
                                      ? 'Login cepat Fingerprint akan aktif otomatis setelah Anda berhasil masuk pertama kali.'
                                      : 'Aktifkan sakelar di atas jika ingin menyimpan login cepat Fingerprint setelah masuk.',
                                  key: const Key('fingerprint_hint_text'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: PraFindColors.muted,
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
