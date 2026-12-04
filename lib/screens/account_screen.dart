import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/local/tailorgo_database.dart';
import '../main.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static final Future<void> _googleInitialization = GoogleSignIn.instance
      .initialize();

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isRegistering = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _isCheckingGuestData = false;
  bool _guestTransferDialogOpen = false;
  bool _isClaimingGuestData = false;
  bool _hasReceivedInitialAuthState = false;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  late final StreamSubscription<User?> _authSubscription;
  final Set<String> _promptedGuestTransferUids = <String>{};
  String? _checkingGuestDataUid;
  Map<String, int> _guestRecordCounts = const {
    'customers': 0,
    'measurements': 0,
    'orders': 0,
  };

  int get _unassignedRecordTotal =>
      _guestRecordCounts.values.fold<int>(0, (total, count) => total + count);

  @override
  void initState() {
    super.initState();
    _authSubscription = _auth.authStateChanges().listen((user) {
      final isInitialAuthState = !_hasReceivedInitialAuthState;
      _hasReceivedInitialAuthState = true;

      if (user == null) {
        if (mounted) {
          setState(() {
            _guestRecordCounts = const {
              'customers': 0,
              'measurements': 0,
              'orders': 0,
            };
            _isCheckingGuestData = false;
            _checkingGuestDataUid = null;
          });
          unawaited(_loadGuestDataForGuest());
        }
      } else {
        _loadGuestDataForUser(user, showTransferPrompt: !isInitialAuthState);
      }
    });
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _loadGuestDataForUser(
    User user, {
    required bool showTransferPrompt,
  }) async {
    if (_checkingGuestDataUid == user.uid) return;

    _checkingGuestDataUid = user.uid;
    if (mounted) {
      setState(() => _isCheckingGuestData = true);
    }

    try {
      final counts = await TailorGoDatabase.instance
          .getUnassignedRecordCounts();

      if (!mounted || _auth.currentUser?.uid != user.uid) return;

      setState(() {
        _guestRecordCounts = counts;
        _isCheckingGuestData = false;
      });

      if (showTransferPrompt &&
          counts.values.fold<int>(0, (total, count) => total + count) > 0 &&
          _promptedGuestTransferUids.add(user.uid)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _auth.currentUser?.uid == user.uid) {
            _showGuestDataTransferDialog(user, counts);
          }
        });
      }
    } catch (error) {
      if (mounted && _auth.currentUser?.uid == user.uid) {
        setState(() => _isCheckingGuestData = false);
        _showMessage(
          'We could not check for existing guest records. '
          'You can try again from Guest Data in Account Settings.',
        );
      }
      debugPrint('Unable to check TailorGo guest records: $error');
    } finally {
      if (_checkingGuestDataUid == user.uid) {
        _checkingGuestDataUid = null;
      }
    }
  }

  Future<void> _loadGuestDataForGuest({bool showDetails = false}) async {
    if (_auth.currentUser != null || _isCheckingGuestData) return;

    setState(() => _isCheckingGuestData = true);

    try {
      final counts = await TailorGoDatabase.instance
          .getUnassignedRecordCounts();

      if (!mounted || _auth.currentUser != null) return;

      setState(() {
        _guestRecordCounts = counts;
        _isCheckingGuestData = false;
      });

      if (showDetails) {
        final total = counts.values.fold<int>(0, (sum, count) => sum + count);

        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Your Guest Data'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('These records are saved locally on this device:'),
                const SizedBox(height: 14),
                _guestCountRow('Customers', counts['customers'] ?? 0),
                _guestCountRow('Measurement sets', counts['measurements'] ?? 0),
                _guestCountRow('Orders', counts['orders'] ?? 0),
                const SizedBox(height: 14),
                Text(
                  total == 0
                      ? 'No guest records were found.'
                      : 'Your records remain on this device. Sign in when '
                            'you are ready to transfer them to your account.',
                  style: const TextStyle(height: 1.4),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      }
    } catch (error) {
      if (mounted && _auth.currentUser == null) {
        setState(() => _isCheckingGuestData = false);
        _showMessage(
          'We could not check your guest records. Please try again.',
        );
      }
      debugPrint('Unable to load TailorGo guest records: $error');
    } finally {
      if (mounted && _isCheckingGuestData && _auth.currentUser == null) {
        setState(() => _isCheckingGuestData = false);
      }
    }
  }

  Future<void> _reviewGuestDataAsGuest() async {
    await _loadGuestDataForGuest(showDetails: true);
  }

  Future<void> _reviewGuestData(User user) async {
    if (_isLoading || _isClaimingGuestData || _isCheckingGuestData) return;

    setState(() => _isCheckingGuestData = true);

    try {
      final counts = await TailorGoDatabase.instance
          .getUnassignedRecordCounts();

      if (!mounted || _auth.currentUser?.uid != user.uid) return;

      setState(() {
        _guestRecordCounts = counts;
        _isCheckingGuestData = false;
      });

      final total = counts.values.fold<int>(0, (sum, count) => sum + count);
      if (total == 0) {
        _showMessage('There are no guest records to transfer.');
        return;
      }

      await _showGuestDataTransferDialog(user, counts);
    } catch (error) {
      if (mounted) {
        _showMessage(
          'We could not check your guest records. Please try again.',
        );
      }
      debugPrint('Unable to review TailorGo guest records: $error');
    } finally {
      if (mounted && _isCheckingGuestData) {
        setState(() => _isCheckingGuestData = false);
      }
    }
  }

  Future<void> _showGuestDataTransferDialog(
    User user,
    Map<String, int> counts,
  ) async {
    if (!mounted ||
        _guestTransferDialogOpen ||
        _auth.currentUser?.uid != user.uid) {
      return;
    }

    final total = counts.values.fold<int>(0, (sum, count) => sum + count);
    if (total == 0) return;

    _guestTransferDialogOpen = true;
    final shouldTransfer = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Guest data found'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('This device has records saved before you signed in:'),
              const SizedBox(height: 14),
              _guestCountRow('Customers', counts['customers'] ?? 0),
              _guestCountRow('Measurement sets', counts['measurements'] ?? 0),
              _guestCountRow('Orders', counts['orders'] ?? 0),
              const SizedBox(height: 14),
              const Text(
                'Would you like to move these records into the account '
                'you are currently signed in with? They will no longer '
                'appear in Guest Mode on this device.',
                style: TextStyle(height: 1.4),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Not now'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: TailorGoColors.navy,
                foregroundColor: Colors.white,
              ),
              child: const Text('Transfer my records'),
            ),
          ],
        );
      },
    );
    _guestTransferDialogOpen = false;

    if (shouldTransfer == true && mounted) {
      await _claimGuestData(user);
    }
  }

  Widget _guestCountRow(String label, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            count.toString(),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Future<void> _claimGuestData(User user) async {
    if (_auth.currentUser?.uid != user.uid || _isClaimingGuestData) return;

    setState(() => _isClaimingGuestData = true);

    try {
      final claimed = await TailorGoDatabase.instance
          .claimUnassignedRecordsForOwner(user.uid);

      if (!mounted || _auth.currentUser?.uid != user.uid) return;

      try {
        final remaining = await TailorGoDatabase.instance
            .getUnassignedRecordCounts();
        if (mounted && _auth.currentUser?.uid == user.uid) {
          setState(() => _guestRecordCounts = remaining);
        }
      } catch (refreshError) {
        debugPrint('Unable to refresh guest record counts: $refreshError');
      }

      final customerCount = claimed['customers'] ?? 0;
      final measurementCount = claimed['measurements'] ?? 0;
      final orderCount = claimed['orders'] ?? 0;
      _showMessage(
        'Transferred $customerCount customers, $measurementCount '
        'measurement sets and $orderCount orders to your account.',
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          error is StateError
              ? error.message.toString()
              : 'We could not transfer the guest records. '
                    'Your existing data has not been intentionally changed.',
        );
      }
      debugPrint('Unable to claim TailorGo guest records: $error');
    } finally {
      if (mounted) {
        setState(() => _isClaimingGuestData = false);
      }
    }
  }

  String _friendlyError(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return 'This email already has an account.';
        case 'invalid-email':
          return 'Please enter a valid email address.';
        case 'weak-password':
          return 'Please choose a stronger password.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Email or password is incorrect.';
        case 'network-request-failed':
          return 'Please check your internet connection.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again later.';
        case 'operation-not-allowed':
          return 'This sign-in method is not enabled in Firebase.';
        default:
          return error.message ?? 'Something went wrong.';
      }
    }

    return 'Unable to complete the request. Please try again.';
  }

  Future<void> _submitEmailForm() async {
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() => _isLoading = true);

    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();

      if (_isRegistering) {
        final credential = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        final name = _nameController.text.trim();

        if (name.isNotEmpty) {
          await credential.user?.updateDisplayName(name);
          await credential.user?.reload();
        }

        _showMessage('Your TailorGo account has been created.');
      } else {
        await _auth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        _showMessage('Welcome back to TailorGo.');
      }
    } catch (error) {
      _showMessage(_friendlyError(error));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);

    try {
      await _googleInitialization;

      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        _showMessage('Google sign-in is not supported on this device.');
        return;
      }

      final googleUser = await GoogleSignIn.instance.authenticate();

      final googleAuthentication = googleUser.authentication;

      final idToken = googleAuthentication.idToken;

      if (idToken == null) {
        _showMessage('Google sign-in could not retrieve your account token.');
        return;
      }

      final credential = GoogleAuthProvider.credential(idToken: idToken);

      await _auth.signInWithCredential(credential);

      _showMessage('You have signed in with Google.');
    } catch (error) {
      _showMessage(_friendlyError(error));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      _showMessage('Enter your email address first.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _auth.sendPasswordResetEmail(email: email);
      _showMessage('Password reset email sent. Check your inbox.');
    } catch (error) {
      _showMessage(_friendlyError(error));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signOut() async {
    setState(() => _isLoading = true);

    try {
      await _auth.signOut();
      await GoogleSignIn.instance.signOut();
      _showMessage('You have signed out.');
    } catch (error) {
      _showMessage(_friendlyError(error));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TailorGoColors.page,
      appBar: AppBar(
        backgroundColor: TailorGoColors.page,
        elevation: 0,
        title: const Text(
          'My Account',
          style: TextStyle(
            color: TailorGoColors.text,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: false,
      ),
      body: StreamBuilder<User?>(
        stream: _auth.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final user = snapshot.data;

          if (user != null) {
            return _buildSignedInView(user);
          }

          return _buildWelcomeView();
        },
      ),
    );
  }

  Widget _buildWelcomeView() {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [TailorGoColors.navy, Color(0xFF2453B5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 38,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Your TailorGo Account',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'Create an account to set up your personal '
                    'profile and tailoring studio.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFD9E5FF),
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 25),
            Row(
              children: [
                Expanded(
                  child: _modeButton(
                    label: 'Sign In',
                    selected: !_isRegistering,
                    onTap: () {
                      setState(() => _isRegistering = false);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _modeButton(
                    label: 'Create Account',
                    selected: _isRegistering,
                    onTap: () {
                      setState(() => _isRegistering = true);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_isRegistering) ...[
                    _fieldLabel('Full Name'),
                    const SizedBox(height: 7),
                    TextFormField(
                      controller: _nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: _inputDecoration(
                        'Enter your full name',
                        Icons.person_outline_rounded,
                      ),
                      validator: (value) {
                        if (_isRegistering &&
                            (value == null || value.trim().isEmpty)) {
                          return 'Please enter your name.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 17),
                  ],
                  _fieldLabel('Email Address'),
                  const SizedBox(height: 7),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: _inputDecoration(
                      'Enter your email',
                      Icons.email_outlined,
                    ),
                    validator: (value) {
                      if (value == null ||
                          !RegExp(r'^[^@]+@[^@]+\.[^@]+$')
                              .hasMatch(value.trim())) {
                        return 'Enter a valid email address.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 17),
                  _fieldLabel('Password'),
                  const SizedBox(height: 7),
                  TextFormField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration:
                        _inputDecoration(
                          'Enter your password',
                          Icons.lock_outline_rounded,
                        ).copyWith(
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: TailorGoColors.muted,
                            ),
                          ),
                        ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Please enter your password.';
                      }
                      if (_isRegistering && value.length < 6) {
                        return 'Password must be at least 6 characters.';
                      }
                      return null;
                    },
                  ),
                  if (!_isRegistering) ...[
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _isLoading ? null : _resetPassword,
                        child: const Text('Forgot password?'),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 53,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submitEmailForm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: TailorGoColors.navy,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _isRegistering ? 'Create My Account' : 'Sign In',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Row(
              children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'OR',
                    style: TextStyle(
                      color: TailorGoColors.muted,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _signInWithGoogle,
              icon: const Icon(Icons.g_mobiledata_rounded, size: 30),
              label: const Text(
                'Continue with Google',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: TailorGoColors.text,
                backgroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 52),
                side: const BorderSide(color: TailorGoColors.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _settingsTile(
              icon: Icons.folder_shared_outlined,
              title: 'Guest Data',
              subtitle: _isCheckingGuestData
                  ? 'Checking records saved on this device...'
                  : '$_unassignedRecordTotal local records '
                        '(${_guestRecordCounts['customers']} customers, '
                        '${_guestRecordCounts['measurements']} measurements, '
                        '${_guestRecordCounts['orders']} orders)',
              onTap: _isCheckingGuestData ? () {} : _reviewGuestDataAsGuest,
            ),
            const SizedBox(height: 18),
            const Text(
              'You can continue using TailorGo without signing in. '
              'Your customers, measurements and orders remain '
              'available on this device.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: TailorGoColors.muted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignedInView(User user) {
    final displayName = user.displayName?.trim().isNotEmpty == true
        ? user.displayName!.trim()
        : 'TailorGo User';

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [TailorGoColors.navy, Color(0xFF2453B5)],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 38,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    backgroundImage: user.photoURL != null
                        ? NetworkImage(user.photoURL!)
                        : null,
                    child: user.photoURL == null
                        ? const Icon(
                            Icons.person_rounded,
                            color: Colors.white,
                            size: 42,
                          )
                        : null,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    user.email ?? '',
                    style: const TextStyle(
                      color: Color(0xFFD9E5FF),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Signed in',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Account Settings',
              style: TextStyle(
                color: TailorGoColors.text,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 12),
            _settingsTile(
              icon: Icons.folder_shared_outlined,
              title: 'Guest Data',
              subtitle: _isClaimingGuestData
                  ? 'Transferring guest records...'
                  : _isCheckingGuestData
                  ? 'Checking for records saved before sign-in...'
                  : _unassignedRecordTotal == 0
                  ? 'No unassigned guest records found'
                  : '$_unassignedRecordTotal records are available to transfer',
              onTap: () => _reviewGuestData(user),
            ),
            const SizedBox(height: 10),
            _settingsTile(
              icon: Icons.storefront_outlined,
              title: 'Personal & Studio Profile',
              subtitle: 'Your details and tailoring shop information',
              onTap: () {
                _showMessage('Studio profile setup is coming next.');
              },
            ),
            const SizedBox(height: 10),
            _settingsTile(
              icon: Icons.security_rounded,
              title: 'Sign-in Details',
              subtitle: 'Your email and account security',
              onTap: () {
                _showMessage('Account security settings will be added next.');
              },
            ),
            const SizedBox(height: 10),
            _settingsTile(
              icon: Icons.tune_rounded,
              title: 'App Preferences',
              subtitle: 'Customize your TailorGo experience',
              onTap: () {
                _showMessage('App preferences are coming soon.');
              },
            ),
            const SizedBox(height: 10),
            _settingsTile(
              icon: Icons.info_outline_rounded,
              title: 'About TailorGo',
              subtitle: 'Your tailor’s friend',
              onTap: () {
                showAboutDialog(
                  context: context,
                  applicationName: 'TailorGo',
                  applicationVersion: '1.0.0',
                  applicationLegalese: 'Your tailor’s friend.',
                );
              },
            ),
            const SizedBox(height: 25),
            OutlinedButton.icon(
              onPressed: _isLoading || _isClaimingGuestData ? null : _signOut,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign Out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                minimumSize: const Size(double.infinity, 52),
                side: BorderSide(color: Colors.red.shade200),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeButton({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: _isLoading ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: BoxDecoration(
          color: selected ? TailorGoColors.navy : Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: selected ? TailorGoColors.navy : TailorGoColors.border,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected ? Colors.white : TailorGoColors.muted,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _fieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        color: TailorGoColors.text,
        fontSize: 13,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  InputDecoration _inputDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: TailorGoColors.muted, size: 20),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: TailorGoColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: TailorGoColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: TailorGoColors.blue, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }

  Widget _settingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: TailorGoColors.blueLight,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: TailorGoColors.blue, size: 22),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: TailorGoColors.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: TailorGoColors.muted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: TailorGoColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
