import '../features/common.dart' show tr, LanguageButton;
import 'package:chat_app/services/chat_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

final _firebase = FirebaseAuth.instance;
final registering = ValueNotifier(false);
bool validEmail(String value) =>
    RegExp(r'^[^\s@/]+@[^\s@/]+\.[^\s@/]+$').hasMatch(value.trim());

enum AuthMode { login, signup }

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() {
    return _AuthScreenState();
  }
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  var _authMode = AuthMode.login;
  var _enteredEmail = '';
  var _enteredPassword = '';
  var _enteredUsername = '';
  var _isAuthenticating = false;

  bool get _isLogin => _authMode == AuthMode.login;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final isValid = _form.currentState!.validate();

    if (!isValid) {
      return;
    }

    _form.currentState!.save();

    try {
      setState(() {
        _isAuthenticating = true;
      });
      if (_isLogin) {
        await _firebase.signInWithEmailAndPassword(
          email: _enteredEmail,
          password: _enteredPassword,
        );
      } else {
        registering.value = true;
        final userCredentials = await _firebase.createUserWithEmailAndPassword(
          email: _enteredEmail,
          password: _enteredPassword,
        );

        await userCredentials.user!.updateDisplayName(_enteredUsername);

        final db = FirebaseFirestore.instance;
        final batch = db.batch();
        batch.set(db.collection('users').doc(userCredentials.user!.uid), {
          'username': _enteredUsername,
          'email': _enteredEmail,
          'emailLowercase': ChatService.normalizeEmail(_enteredEmail),
          'avatarSeed': userCredentials.user!.uid,
          'createdAt': FieldValue.serverTimestamp(),
        });
        batch.set(
          db
              .collection('userEmails')
              .doc(ChatService.normalizeEmail(_enteredEmail)),
          {
            'uid': userCredentials.user!.uid,
            'username': _enteredUsername,
            'avatarSeed': userCredentials.user!.uid,
            'createdAt': FieldValue.serverTimestamp(),
          },
        );
        await batch.commit();

        if (mounted) {
          setState(() {
            _authMode = AuthMode.login;
          });
          _showMessage('Account created. Please login to continue.');
        }
      }
    } on FirebaseAuthException catch (error) {
      _showError(switch (error.code) {
        'wrong-password' ||
        'invalid-credential' ||
        'user-not-found' => 'Email or password is incorrect.',
        'email-already-in-use' =>
          'This email already has an account. Try logging in.',
        'too-many-requests' => 'Too many attempts. Please try again later.',
        _ => error.message ?? 'Authentication failed.',
      });
    } on FirebaseException catch (error) {
      _showError(error.message ?? 'Something went wrong.');
    } finally {
      if (registering.value) {
        try {
          await _firebase.signOut();
        } finally {
          registering.value = false;
        }
      }
      if (mounted) {
        setState(() {
          _isAuthenticating = false;
        });
      }
    }
  }

  void _showError(String message) {
    _showMessage(message);
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr(context, message))));
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailController.text.trim();

    if (!validEmail(email)) {
      _showError('Enter your account email first.');
      return;
    }

    try {
      await _firebase.sendPasswordResetEmail(email: email);
      _showMessage('Password reset email sent.');
    } on FirebaseAuthException catch (error) {
      _showError(error.message ?? 'Could not send password reset email.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(actions: const [LanguageButton()]),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0C524F), Color(0xFF16776F), Color(0xFFE4F1EB)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 128,
                      height: 128,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(235),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(45),
                              blurRadius: 24,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Image.asset('assets/images/chat.png'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Form(
                          key: _form,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'FlutterChat',
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFF14213D),
                                ),
                              ),
                              const SizedBox(height: 18),
                              SegmentedButton<AuthMode>(
                                segments: [
                                  ButtonSegment(
                                    value: AuthMode.login,
                                    label: Text(tr(context, 'Login')),
                                    icon: Icon(Icons.lock_open_rounded),
                                  ),
                                  ButtonSegment(
                                    value: AuthMode.signup,
                                    label: Text(tr(context, 'Signup')),
                                    icon: Icon(Icons.person_add_alt_rounded),
                                  ),
                                ],
                                selected: {_authMode},
                                onSelectionChanged: _isAuthenticating
                                    ? null
                                    : (selection) {
                                        setState(() {
                                          _authMode = selection.first;
                                        });
                                      },
                              ),
                              const SizedBox(height: 20),
                              if (!_isLogin) const _DefaultAvatarNotice(),
                              if (!_isLogin) const SizedBox(height: 14),
                              TextFormField(
                                controller: _emailController,
                                decoration: InputDecoration(
                                  labelText: tr(context, 'Email Address'),
                                  prefixIcon: Icon(
                                    Icons.alternate_email_rounded,
                                  ),
                                ),
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                textCapitalization: TextCapitalization.none,
                                validator: (value) {
                                  if (value == null ||
                                      value.trim().isEmpty ||
                                      !validEmail(value)) {
                                    return tr(
                                      context,
                                      'Please enter a valid email address.',
                                    );
                                  }

                                  return null;
                                },
                                onSaved: (value) {
                                  _enteredEmail = value!.trim();
                                },
                              ),
                              const SizedBox(height: 12),
                              if (!_isLogin)
                                TextFormField(
                                  decoration: InputDecoration(
                                    labelText: tr(context, 'Username'),
                                    prefixIcon: Icon(
                                      Icons.account_circle_rounded,
                                    ),
                                  ),
                                  enableSuggestions: false,
                                  validator: (value) {
                                    if (value == null ||
                                        value.isEmpty ||
                                        value.trim().length < 4) {
                                      return tr(context,'Please enter at least 4 characters.');
                                    }
                                    return null;
                                  },
                                  onSaved: (value) {
                                    _enteredUsername = value!.trim();
                                  },
                                ),
                              if (!_isLogin) const SizedBox(height: 12),
                              TextFormField(
                                decoration: InputDecoration(
                                  labelText: tr(context, 'Password'),
                                  prefixIcon: Icon(Icons.key_rounded),
                                ),
                                obscureText: true,
                                validator: (value) {
                                  if (value == null ||
                                      value.trim().length < 6) {
                                    return tr(
                                      context,
                                      'Password must be at least 6 characters long.',
                                    );
                                  }
                                  return null;
                                },
                                onSaved: (value) {
                                  _enteredPassword = value!;
                                },
                              ),
                              const SizedBox(height: 20),
                              if (_isAuthenticating)
                                const SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                  ),
                                ),
                              if (!_isAuthenticating)
                                ElevatedButton.icon(
                                  onPressed: _submit,
                                  icon: Icon(
                                    _isLogin
                                        ? Icons.login_rounded
                                        : Icons.person_add_alt_1_rounded,
                                  ),
                                  label: Text(
                                    tr(context, _isLogin ? 'Login' : 'Signup'),
                                  ),
                                ),
                              if (!_isAuthenticating && _isLogin)
                                TextButton(
                                  onPressed: _sendPasswordReset,
                                  child: Text(tr(context, 'Forgot password?')),
                                ),
                            ],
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
    );
  }
}

class _DefaultAvatarNotice extends StatelessWidget {
  const _DefaultAvatarNotice();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withAlpha(120),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: theme.colorScheme.primary,
            child: Icon(
              Icons.person_rounded,
              color: theme.colorScheme.onPrimary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr(context,'Profile photos are optional. A default avatar will be used.'),
            ),
          ),
        ],
      ),
    );
  }
}
