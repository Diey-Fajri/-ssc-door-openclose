import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import 'app_theme.dart';
import 'firebase_options.dart';
import 'user_profile.dart';
import 'screens/app_shell.dart';
import 'screens/windows/windows_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    runApp(const MyApp());
  } catch (error) {
    runApp(FirebaseErrorApp(error: error));
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SSC DoorGuard',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasData) {
          return ProfileGate(user: snapshot.data!);
        }

        return const LoginPage();
      },
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _authErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Format email tidak sah.';
      case 'user-disabled':
        return 'Akaun pengguna telah dinyahaktifkan.';
      case 'user-not-found':
      case 'invalid-credential':
      case 'wrong-password':
        return 'Email atau password salah.';
      case 'too-many-requests':
        return 'Terlalu banyak percubaan. Sila cuba lagi kemudian.';
      case 'network-request-failed':
        return 'Tiada sambungan rangkaian.';
      default:
        return 'Login gagal. ${error.message ?? error.code}';
    }
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final isWindows =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (isWindows) {
        final email = mapWindowsLoginUsername(_usernameController.text);
        if (email == null) {
          if (mounted) {
            setState(() {
              _errorMessage = 'Invalid Windows username.';
              _isLoading = false;
            });
          }
          return;
        }
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: _passwordController.text,
        );
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        setState(() {
          final isWindows =
              !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
          _errorMessage = isWindows
              ? windowsLoginAuthErrorMessage(error)
              : _authErrorMessage(error);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage =
              (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows)
              ? 'Windows login failed due to an unexpected error.'
              : 'Login gagal kerana ralat yang tidak dijangka.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows) {
      return _buildWindowsLogin(context);
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF07162E), Color(0xFF10264D), Color(0xFF17113D)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 48,
                    maxWidth: 420,
                  ),
                  child: Center(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            width: 136,
                            height: 136,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFF394D80), Color(0xFF172A57)],
                              ),
                              border: Border.all(
                                color: const Color(0xFF7878F4),
                                width: 2,
                              ),
                            ),
                            child: Container(
                              width: 74,
                              height: 74,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFF4E67A2),
                              ),
                              child: const Icon(
                                Icons.shield_rounded,
                                color: Colors.white,
                                size: 48,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'SUNSHINE CENTRAL PENANG',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              height: 1,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          RichText(
                            textAlign: TextAlign.center,
                            text: const TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Door ',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                TextSpan(
                                  text: 'OpenClose',
                                  style: TextStyle(
                                    color: Color(0xFFDDA8F4),
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Monitor   Ã¢â‚¬Â¢   Scan   Ã¢â‚¬Â¢   Track',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFBCC7DB),
                              fontSize: 16,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: 34),
                          TextFormField(
                            controller: _emailController,
                            enabled: !_isLoading,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            style: const TextStyle(color: Colors.white),
                            decoration: _loginFieldDecoration(
                              'Email Address',
                              Icons.person_rounded,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty)
                                return 'Enter your email.';
                              if (!value.contains('@'))
                                return 'Invalid email format.';
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            enabled: !_isLoading,
                            obscureText: _obscurePassword,
                            autofillHints: const [AutofillHints.password],
                            style: const TextStyle(color: Colors.white),
                            decoration: _loginFieldDecoration(
                              'Password',
                              Icons.lock_rounded,
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: const Color(0xFFBCC7DB),
                                ),
                              ),
                            ),
                            validator: (value) => value == null || value.isEmpty
                                ? 'Enter your password.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Checkbox(
                                value: _rememberMe,
                                onChanged: _isLoading
                                    ? null
                                    : (value) {
                                        setState(() {
                                          _rememberMe = value ?? false;
                                        });
                                      },
                                activeColor: const Color(0xFF5E32D8),
                                checkColor: Colors.white,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Remember Me',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              TextButton(
                                onPressed: () {},
                                child: const Text(
                                  'Forgot Password?',
                                  style: TextStyle(
                                    color: Color(0xFFB487F3),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFFF9DAA),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 58,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF5E32D8),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              onPressed: _isLoading ? null : _login,
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.login_rounded, size: 26),
                              label: Text(
                                _isLoading ? 'Signing in...' : 'Login',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWindowsLogin(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF07162E), Color(0xFF10264D), Color(0xFF17113D)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(32),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            width: 112,
                            height: 112,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                colors: [Color(0xFF394D80), Color(0xFF172A57)],
                              ),
                              border: Border.all(
                                color: const Color(0xFF7878F4),
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.shield_rounded,
                              color: Colors.white,
                              size: 54,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'SSC DoorGuard',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Windows PC Administrator',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFFBCC7DB),
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 34),
                          TextFormField(
                            controller: _usernameController,
                            enabled: !_isLoading,
                            keyboardType: TextInputType.text,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.username],
                            style: const TextStyle(color: Colors.white),
                            decoration: _loginFieldDecoration(
                              'Username',
                              Icons.person_rounded,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Enter the Windows username.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _passwordController,
                            enabled: !_isLoading,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) {
                              if (!_isLoading) _login();
                            },
                            autofillHints: const [AutofillHints.password],
                            style: const TextStyle(color: Colors.white),
                            decoration: _loginFieldDecoration(
                              'Password',
                              Icons.lock_rounded,
                              suffixIcon: IconButton(
                                onPressed: () => setState(() {
                                  _obscurePassword = !_obscurePassword;
                                }),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_off_rounded
                                      : Icons.visibility_rounded,
                                  color: const Color(0xFFBCC7DB),
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Enter the Windows password.';
                              }
                              return null;
                            },
                          ),
                          if (_errorMessage != null) ...[
                            const SizedBox(height: 14),
                            Text(
                              _errorMessage!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Color(0xFFFF9DAA),
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            height: 58,
                            child: FilledButton.icon(
                              onPressed: _isLoading ? null : _login,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF2867DC),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              icon: _isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.login_rounded, size: 26),
                              label: Text(
                                _isLoading ? 'Signing in...' : 'Login',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  InputDecoration _loginFieldDecoration(
    String label,
    IconData icon, {
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF9EA9C2)),
      filled: true,
      fillColor: const Color(0xFF18335C).withValues(alpha: 0.78),
      prefixIcon: Icon(icon, color: Colors.white),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Color(0xFF8A6CF4), width: 1.5),
      ),
    );
  }
}

class LoggedInPage extends StatelessWidget {
  const LoggedInPage({super.key, required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('SSC DoorGuard')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_circle_outline, size: 64),
              const SizedBox(height: 16),
              const Text(
                'Pengguna sudah login',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SelectableText(user?.email ?? 'Tiada email'),
              const SizedBox(height: 16),
              if (profile.name.isNotEmpty)
                Text('Nama: ${profile.name}', textAlign: TextAlign.center),
              if (profile.badge.isNotEmpty)
                Text('Badge: ${profile.badge}', textAlign: TextAlign.center),
              Text('Role: ${profile.role}', textAlign: TextAlign.center),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                },
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class UserSetupPage extends StatefulWidget {
  const UserSetupPage({super.key, required this.user, required this.profile});

  final User user;
  final UserProfile profile;

  @override
  State<UserSetupPage> createState() => _UserSetupPageState();
}

class _UserSetupPageState extends State<UserSetupPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _badgeController;
  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.profile.name);
    _badgeController = TextEditingController(text: widget.profile.badge);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _badgeController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _saving = true;
      _errorMessage = null;
    });

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .update({
            'name': _nameController.text.trim(),
            'badge': _badgeController.text.trim(),
          });
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage =
              'Unable to save profile: ${error.message ?? error.code}';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Unable to save profile.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF07162E), Color(0xFF10264D), Color(0xFF17113D)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 136,
                        height: 136,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF8A6CF4,
                          ).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: const Color(
                              0xFF8A6CF4,
                            ).withValues(alpha: 0.32),
                          ),
                        ),
                        child: const Icon(
                          Icons.lock_rounded,
                          color: Color(0xFF8A6CF4),
                          size: 76,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'USER SETUP',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Complete your security profile',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFADB9D5),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 32),
                      TextFormField(
                        controller: _nameController,
                        enabled: !_saving,
                        textCapitalization: TextCapitalization.words,
                        style: const TextStyle(color: Colors.white),
                        decoration: _setupFieldDecoration(
                          'Full Name',
                          Icons.person_outline_rounded,
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Enter your full name.'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _badgeController,
                        enabled: !_saving,
                        textCapitalization: TextCapitalization.characters,
                        style: const TextStyle(color: Colors.white),
                        decoration: _setupFieldDecoration(
                          'Badge ID',
                          Icons.badge_outlined,
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Enter your badge ID.'
                            : null,
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          _errorMessage!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFFF9DAA),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      SizedBox(
                        height: 56,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF5E32D8),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          onPressed: _saving ? null : _save,
                          child: _saving
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'SAVE & CONTINUE',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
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

  InputDecoration _setupFieldDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Color(0xFF9EA9C2)),
      filled: true,
      fillColor: const Color(0xFF18335C).withValues(alpha: 0.78),
      prefixIcon: Icon(icon, color: Colors.white),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Color(0xFF8A6CF4), width: 1.5),
      ),
    );
  }
}

class ProfileGate extends StatelessWidget {
  const ProfileGate({super.key, required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final isWindows =
            !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
        final isAndroid =
            !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

        if (snapshot.hasError) {
          return ProfileErrorPage(
            error: snapshot.error!,
            windowsMode: isWindows,
          );
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return ProfileErrorPage(
            windowsMode: isWindows,
            error: UserProfileException(
              isWindows
                  ? 'This Windows account has no registered user profile. Please contact the administrator.'
                  : 'Profil pengguna belum didaftarkan. Sila hubungi administrator.',
            ),
          );
        }

        final profile = UserProfile.fromFirestore(
          user.uid,
          snapshot.data!.data()!,
        );

        if (!profile.active) {
          return ProfileErrorPage(
            windowsMode: isWindows,
            error: UserProfileException(
              isWindows
                  ? 'This Windows account is inactive. Access has been denied.'
                  : isAndroid
                  ? 'This account is inactive. Access has been denied.'
                  : 'Akaun pengguna tidak aktif. Akses disekat.',
            ),
          );
        }

        if (isAndroid && isPcAdminProfile(profile)) {
          return const ProfileErrorPage(
            windowsMode: false,
            error: UserProfileException(
              'PC administrator accounts are not allowed to access SSC DoorGuard on Android. Access has been denied.',
            ),
          );
        }

        if (isWindows) {
          if (profile.name.trim().isEmpty || profile.badge.trim().isEmpty) {
            return const ProfileErrorPage(
              windowsMode: true,
              error: UserProfileException(
                'The Windows PC administrator profile is incomplete. Please contact the administrator.'
              ),
            );
          }
          if (!isWindowsPcAdminProfile(profile)) {
            return const ProfileErrorPage(
              windowsMode: true,
              error: UserProfileException(
                'Windows access is restricted to active accounts with the pc_admin role.',
              ),
            );
          }
          return WindowsShell(profile: profile);
        }

        if (profile.name.trim().isEmpty || profile.badge.trim().isEmpty) {
          return UserSetupPage(user: user, profile: profile);
        }

        return AppShell(profile: profile);
      },
    );
  }
}

class UserProfileException implements Exception {
  const UserProfileException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ProfileErrorPage extends StatelessWidget {
  const ProfileErrorPage({
    super.key,
    required this.error,
    this.windowsMode = false,
  });

  final Object error;
  final bool windowsMode;

  @override
  Widget build(BuildContext context) {
    var denied = false;
    if (error is FirebaseException) {
      final firebaseError = error as FirebaseException;
      denied =
          firebaseError.code == 'permission-denied' ||
          firebaseError.code == 'PERMISSION_DENIED';
    }

    var message = windowsMode
        ? 'Unable to load the Windows user profile.'
        : 'Gagal memuatkan profil pengguna.';
    if (denied) {
      message = windowsMode
          ? 'Firestore Security Rules denied access to the Windows user profile.'
          : 'Firestore Security Rules menghalang bacaan profil pengguna.';
    } else if (error is UserProfileException) {
      message = (error as UserProfileException).message;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('SSC DoorGuard')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.block_outlined, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                if (!denied && error is! UserProfileException) ...[
                  const SizedBox(height: 8),
                  SelectableText(error.toString(), textAlign: TextAlign.center),
                ],
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  onPressed: () async {
                    await FirebaseAuth.instance.signOut();
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FirebaseErrorApp extends StatelessWidget {
  const FirebaseErrorApp({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final isWindows =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    return MaterialApp(
      title: 'Firebase Initialization Error',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.red),
      ),
      home: Scaffold(
        appBar: AppBar(title: const Text('SSC DoorGuard')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 16),
                Text(
                  isWindows
                      ? 'Firebase initialization failed.'
                      : 'Firebase gagal diinisialisasikan.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                SelectableText(error.toString(), textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const windowsPcAdminUsername = 'system';
const windowsPcAdminEmail = 'system@sscdoorguard.local';

String? mapWindowsLoginUsername(String username) {
  final normalized = username.trim();
  if (normalized != windowsPcAdminUsername) return null;
  return windowsPcAdminEmail;
}

String windowsLoginAuthErrorMessage(FirebaseAuthException error) {
  switch (error.code) {
    case 'user-disabled':
      return 'This Windows account has been disabled.';
    case 'user-not-found':
    case 'invalid-credential':
    case 'wrong-password':
      return 'Invalid username or password.';
    case 'too-many-requests':
      return 'Too many login attempts. Please try again later.';
    case 'network-request-failed':
      return 'Network connection failed. Please check your internet connection.';
    default:
      return 'Windows login failed. ${error.message ?? error.code}';
  }
}

bool isPcAdminProfile(UserProfile profile) {
  return profile.role.trim().toLowerCase() == 'pc_admin';
}

bool isAndroidAppShellProfile(UserProfile profile) {
  return profile.active && !isPcAdminProfile(profile);
}

bool isWindowsPcAdminProfile(UserProfile profile) {
  return profile.active && isPcAdminProfile(profile);
}

bool isUserProfileAuthorized(UserProfile profile) {
  return isAndroidAppShellProfile(profile);
}

bool isWindowsUserProfileAuthorized(UserProfile profile) {
  return isWindowsPcAdminProfile(profile);
}

bool isAndroidUserProfileAuthorized(UserProfile profile) {
  return isAndroidAppShellProfile(profile);
}
