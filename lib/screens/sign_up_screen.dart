import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../utils/app_theme.dart';
import '../widgets/country_code_picker.dart';
import 'login_screen.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen>
    with SingleTickerProviderStateMixin {
  // Controllers
  final _fullNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailOtpController = TextEditingController();
  final _phoneOtpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String _selectedCountryCode = 'TZ';
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreeToTerms = false;
  bool _isLoading = false;
  bool _isOtpSent = false;
  int _otpTimer = 59;

  // Email is optional, phone is ALWAYS required
  bool _useEmailVerification = false;

  final String _baseUrl = 'http://209.74.88.70:8080';

  static String? _registrationCookie;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: const Interval(0.2, 0.8, curve: Curves.easeOutCubic),
          ),
        );

    _animationController.forward();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _mobileController.dispose();
    _emailOtpController.dispose();
    _phoneOtpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  String _getDialCode() {
    const dialCodes = {
      'TZ': '+255',
      'KE': '+254',
      'UG': '+256',
      'RW': '+250',
      'US': '+1',
      'UK': '+44',
    };
    return dialCodes[_selectedCountryCode] ?? '';
  }

  String _getFullPhoneNumber() {
    final phoneNumber = _mobileController.text.trim();
    if (phoneNumber.isEmpty) return '';
    final cleanedNumber = phoneNumber.replaceAll(RegExp(r'^0+'), '');
    return '${_getDialCode()}$cleanedNumber';
  }

  void _captureCookie(http.Response response) {
    final setCookie = response.headers['set-cookie'];
    if (setCookie != null) {
      final match = RegExp(r'JSESSIONID=[^;]+').firstMatch(setCookie);
      if (match != null) {
        _registrationCookie = match.group(0);
        print('✅ Registration cookie captured: $_registrationCookie');
      }
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppTheme.accentRed),
    );
  }

  void _showSnackbar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _startTimer() {
    Future.delayed(const Duration(seconds: 1), () {
      if (_otpTimer > 0 && mounted) {
        setState(() => _otpTimer--);
        _startTimer();
      }
    });
  }

  bool get _hasEmailProvider {
    return _emailController.text.trim().isNotEmpty && _useEmailVerification;
  }

  Future<void> _sendCodes() async {
    // Validate full name
    if (_fullNameController.text.trim().isEmpty) {
      _showError('Please enter your full name');
      return;
    }
    if (_fullNameController.text.trim().split(' ').length < 2) {
      _showError('Please enter your full name (first and last name)');
      return;
    }

    // Validate username
    if (_usernameController.text.trim().isEmpty) {
      _showError('Please choose a username');
      return;
    }
    if (_usernameController.text.trim().length < 3) {
      _showError('Username must be at least 3 characters');
      return;
    }

    // Validate phone number (ALWAYS required to send codes)
    if (_mobileController.text.trim().isEmpty) {
      _showError('Please enter your mobile number');
      return;
    }
    if (_mobileController.text.trim().length < 9) {
      _showError('Please enter a valid mobile number');
      return;
    }

    // Validate email format if provided
    if (_useEmailVerification && _emailController.text.trim().isEmpty) {
      _showError(
        'Please enter your email address or uncheck email verification',
      );
      return;
    }
    if (_useEmailVerification && !_emailController.text.contains('@')) {
      _showError('Please enter a valid email address');
      return;
    }

    // Validate password
    if (_passwordController.text.length < 6) {
      _showError('Password must be at least 6 characters');
      return;
    }
    if (_passwordController.text != _confirmPasswordController.text) {
      _showError('Passwords do not match');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final url = Uri.parse('$_baseUrl/api/auth/register/send-codes');

      final email = _useEmailVerification ? _emailController.text.trim() : '';
      final username = _usernameController.text.trim();
      final fullName = _fullNameController.text.trim();
      final phoneNumber = _getFullPhoneNumber();

      final body = {
        'username': username,
        'fullName': fullName,
        'email': email,
        'phoneNumber': phoneNumber,
        'password': _passwordController.text,
        'confirmPassword': _confirmPasswordController.text,
      };

      print('📡 POST $url');
      print('📡 Body: ${jsonEncode(body)}');
      print('📡 Full phone number being sent: $phoneNumber');

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );

      print('📡 Response: ${response.statusCode}');
      print('📡 Body: ${response.body}');

      _captureCookie(response);

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() {
          _isOtpSent = true;
          _otpTimer = 59;
          _startTimer();
        });

        if (_useEmailVerification) {
          _showSnackbar(
            'Verification codes sent to your email and phone. You can verify using either code.',
            Colors.green.shade600,
          );
        } else {
          _showSnackbar(
            'Verification code sent to ${_getFullPhoneNumber()}',
            Colors.green.shade600,
          );
        }
      } else {
        String errorMessage = 'Failed to send verification codes';
        try {
          final error = jsonDecode(response.body);
          errorMessage = error['message'] ?? error['error'] ?? errorMessage;
        } catch (_) {}
        _showError(errorMessage);
      }
    } catch (e) {
      print('❌ Error sending codes: $e');
      _showError('Connection error. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resendCodes() async {
    setState(() => _isLoading = true);

    try {
      final url = Uri.parse('$_baseUrl/api/auth/register/resend-codes');
      final body = {
        'email': _useEmailVerification ? _emailController.text.trim() : '',
        'phoneNumber': _getFullPhoneNumber(),
      };

      print('📡 POST $url');
      print('📡 Body: ${jsonEncode(body)}');

      final headers = {'Content-Type': 'application/json'};
      if (_registrationCookie != null) {
        headers['Cookie'] = _registrationCookie!;
      }

      final response = await http.post(
        url,
        headers: headers,
        body: jsonEncode(body),
      );

      print('📡 Response: ${response.statusCode}');
      print('📡 Body: ${response.body}');

      _captureCookie(response);

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        setState(() {
          _emailOtpController.clear();
          _phoneOtpController.clear();
          _otpTimer = 59;
          _startTimer();
        });
        _showSnackbar('Verification codes resent', Colors.green.shade600);
      } else {
        String errorMessage = 'Failed to resend codes';
        try {
          final error = jsonDecode(response.body);
          errorMessage = error['message'] ?? error['error'] ?? errorMessage;
        } catch (_) {}
        _showError(errorMessage);
      }
    } catch (e) {
      print('❌ Error resending codes: $e');
      _showError('Connection error. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyAndComplete() async {
    // Check if at least ONE code is provided
    final phoneCode = _phoneOtpController.text.trim();
    final emailCode = _emailOtpController.text.trim();

    final hasPhoneCode = phoneCode.isNotEmpty && phoneCode.length == 6;
    final hasEmailCode = emailCode.isNotEmpty && emailCode.length == 6;

    if (!hasPhoneCode && !hasEmailCode) {
      _showError(
        'Please enter at least one verification code (phone or email)',
      );
      return;
    }

    if (phoneCode.isNotEmpty && phoneCode.length != 6) {
      _showError('Phone verification code must be 6 digits');
      return;
    }

    if (emailCode.isNotEmpty && emailCode.length != 6) {
      _showError('Email verification code must be 6 digits');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final url = Uri.parse('$_baseUrl/api/auth/register/verify-codes');

      final verificationData = <String, String>{};

      // Send whichever codes were entered
      if (hasPhoneCode) {
        verificationData['phoneOtp'] = phoneCode;
      }
      if (hasEmailCode) {
        verificationData['emailCode'] = emailCode;
      }

      print('📡 POST $url');
      print('📡 Body: ${jsonEncode(verificationData)}');

      final headers = {'Content-Type': 'application/json'};
      if (_registrationCookie != null) {
        headers['Cookie'] = _registrationCookie!;
      }

      final response = await http.post(
        url,
        headers: headers,
        body: jsonEncode(verificationData),
      );

      print('📡 Response: ${response.statusCode}');
      print('📡 Body: ${response.body}');

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        _registrationCookie = null;

        _showSnackbar('Account created successfully!', Colors.green.shade600);

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      } else {
        String errorMessage = 'Invalid verification codes';
        try {
          final error = jsonDecode(response.body);
          errorMessage = error['message'] ?? error['error'] ?? errorMessage;
        } catch (_) {}
        _showError(errorMessage);
      }
    } catch (e) {
      print('❌ Error verifying codes: $e');
      _showError('Connection error. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.primaryPurple,
              AppTheme.darkPurple,
              AppTheme.primaryPurple,
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppTheme.darkPurple,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.1),
                          width: 1,
                        ),
                      ),
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: AppTheme.textWhite,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.accentRed.withOpacity(0.3),
                                blurRadius: 30,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: Hero(
                            tag: 'logo',
                            child: Image.asset(
                              'assets/images/logo2.png',
                              height: 80,
                              errorBuilder: (_, __, ___) => Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      AppTheme.accentRed,
                                      AppTheme.primaryPurple,
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Icon(
                                  Icons.person_add_rounded,
                                  color: Colors.white,
                                  size: 40,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [
                              AppTheme.accentRed,
                              AppTheme.primaryPurple,
                            ],
                          ).createShader(bounds),
                          child: const Text(
                            'Open an Account',
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'SECURING YOUR FINANCIAL FUTURE WITH ALPHA CAPITAL',
                          style: AppTheme.subheadingStyle.copyWith(
                            fontSize: 12,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 40),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('PERSONAL DETAILS', style: AppTheme.labelStyle),
                        const SizedBox(height: 16),
                        _buildInputField(
                          label: 'Full Name',
                          hint: 'John Doe',
                          controller: _fullNameController,
                          icon: Icons.person_outline_rounded,
                        ),
                        const SizedBox(height: 16),
                        _buildInputField(
                          label: 'Username',
                          hint: 'johndoe123',
                          controller: _usernameController,
                          icon: Icons.alternate_email_rounded,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('CONTACT INFORMATION', style: AppTheme.labelStyle),
                        const SizedBox(height: 8),
                        Text(
                          'Phone is required. Email is optional. Verify with either code.',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.hintText,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Phone Number (ALWAYS required - no checkbox)
                        Text(
                          'Mobile Number (Required)',
                          style: AppTheme.labelStyle.copyWith(fontSize: 11),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                height: 56,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.05),
                                  borderRadius: const BorderRadius.only(
                                    topLeft: Radius.circular(16),
                                    bottomLeft: Radius.circular(16),
                                  ),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.1),
                                    width: 1,
                                  ),
                                ),
                                child: CountryCodePicker(
                                  selectedCode: _selectedCountryCode,
                                  onChanged: (code) {
                                    setState(() => _selectedCountryCode = code);
                                  },
                                ),
                              ),
                              Expanded(
                                child: Container(
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.05),
                                    borderRadius: const BorderRadius.only(
                                      topRight: Radius.circular(16),
                                      bottomRight: Radius.circular(16),
                                    ),
                                    border: Border.all(
                                      color: Colors.white.withOpacity(0.1),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          left: 12,
                                        ),
                                        child: Text(
                                          _getDialCode(),
                                          style: const TextStyle(
                                            color: AppTheme.textWhite,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: TextField(
                                          controller: _mobileController,
                                          keyboardType: TextInputType.number,
                                          maxLength: 9,
                                          style: const TextStyle(
                                            color: AppTheme.textWhite,
                                            fontSize: 16,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: 'XXX XXX XXX',
                                            hintStyle: TextStyle(
                                              color: Colors.white.withOpacity(
                                                0.4,
                                              ),
                                            ),
                                            counterText: '',
                                            border: InputBorder.none,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 16,
                                                ),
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

                        const SizedBox(height: 20),

                        // Email (Optional - with checkbox)
                        Row(
                          children: [
                            Checkbox(
                              value: _useEmailVerification,
                              onChanged: (bool? val) {
                                setState(
                                  () => _useEmailVerification = val ?? false,
                                );
                              },
                              activeColor: AppTheme.accentRed,
                              checkColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () {
                                  setState(
                                    () => _useEmailVerification =
                                        !_useEmailVerification,
                                  );
                                },
                                child: Text(
                                  'Add Email Verification (Optional)',
                                  style: TextStyle(
                                    color: _useEmailVerification
                                        ? AppTheme.textWhite
                                        : AppTheme.hintText,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_useEmailVerification) ...[
                          const SizedBox(height: 8),
                          _buildInputField(
                            label: 'Email Address',
                            hint: 'john.doe@example.com',
                            controller: _emailController,
                            icon: Icons.email_rounded,
                            keyboardType: TextInputType.emailAddress,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('SECURITY', style: AppTheme.labelStyle),
                        const SizedBox(height: 16),
                        _buildPasswordField(
                          label: 'Password',
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          onToggle: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildPasswordField(
                          label: 'Confirm Password',
                          controller: _confirmPasswordController,
                          obscureText: _obscureConfirmPassword,
                          onToggle: () => setState(
                            () => _obscureConfirmPassword =
                                !_obscureConfirmPassword,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (!_isOtpSent) ...[
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: Container(
                        width: double.infinity,
                        height: 48,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppTheme.accentRed,
                            width: 1.5,
                          ),
                        ),
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _sendCodes,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: AppTheme.accentRed,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  'Send Verification Codes',
                                  style: TextStyle(
                                    color: AppTheme.accentRed,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                  if (_isOtpSent) ...[
                    const SizedBox(height: 16),
                    FadeTransition(
                      opacity: _fadeAnimation,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Hint that user only needs ONE code
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.blue.withOpacity(0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.blue.shade300,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Enter either the phone code or email code to verify',
                                    style: TextStyle(
                                      color: Colors.blue.shade300,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Phone OTP (ALWAYS shown)
                          Text(
                            'Phone Verification Code',
                            style: AppTheme.labelStyle.copyWith(fontSize: 11),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.2),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: TextField(
                              controller: _phoneOtpController,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              style: const TextStyle(
                                color: AppTheme.textWhite,
                                fontSize: 20,
                                letterSpacing: 8,
                              ),
                              textAlign: TextAlign.center,
                              decoration: InputDecoration(
                                hintText: '000000',
                                hintStyle: TextStyle(
                                  color: Colors.white.withOpacity(0.4),
                                  letterSpacing: 8,
                                ),
                                filled: true,
                                fillColor: Colors.white.withOpacity(0.05),
                                counterText: '',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  borderSide: BorderSide.none,
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 16,
                                ),
                              ),
                            ),
                          ),

                          // "OR" divider
                          if (_useEmailVerification) ...[
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    height: 1,
                                    color: Colors.white.withOpacity(0.1),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Text(
                                    'OR',
                                    style: TextStyle(
                                      color: AppTheme.hintText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    height: 1,
                                    color: Colors.white.withOpacity(0.1),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Email OTP (only if email checkbox is on)
                            Text(
                              'Email Verification Code',
                              style: AppTheme.labelStyle.copyWith(fontSize: 11),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: TextField(
                                controller: _emailOtpController,
                                keyboardType: TextInputType.number,
                                maxLength: 6,
                                style: const TextStyle(
                                  color: AppTheme.textWhite,
                                  fontSize: 20,
                                  letterSpacing: 8,
                                ),
                                textAlign: TextAlign.center,
                                decoration: InputDecoration(
                                  hintText: '000000',
                                  hintStyle: TextStyle(
                                    color: Colors.white.withOpacity(0.4),
                                    letterSpacing: 8,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white.withOpacity(0.05),
                                  counterText: '',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    borderSide: BorderSide.none,
                                  ),
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 16,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: (_otpTimer == 0 && !_isLoading)
                                    ? _resendCodes
                                    : null,
                                child: Text(
                                  _otpTimer > 0
                                      ? 'Resend in 0:${_otpTimer.toString().padLeft(2, '0')}'
                                      : 'Resend Codes',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _otpTimer > 0
                                        ? AppTheme.hintText
                                        : AppTheme.accentRed,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Row(
                      children: [
                        Checkbox(
                          value: _agreeToTerms,
                          onChanged: (bool? value) {
                            setState(() => _agreeToTerms = value ?? false);
                          },
                          activeColor: AppTheme.accentRed,
                          checkColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _agreeToTerms = !_agreeToTerms),
                            child: Text(
                              'I agree to the Terms & Privacy Policy',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.textLight,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Opacity(
                      opacity: _agreeToTerms ? 1.0 : 0.5,
                      child: Container(
                        width: double.infinity,
                        height: 56,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              AppTheme.accentRed,
                              AppTheme.primaryPurple,
                            ],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: _agreeToTerms
                              ? [
                                  BoxShadow(
                                    color: AppTheme.accentRed.withOpacity(0.4),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                  ),
                                ]
                              : null,
                        ),
                        child: ElevatedButton(
                          onPressed: (_agreeToTerms && !_isLoading)
                              ? (_isOtpSent ? _verifyAndComplete : _sendCodes)
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            disabledBackgroundColor: Colors.transparent,
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _isOtpSent
                                          ? 'VERIFY & COMPLETE'
                                          : 'SEND CODES',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1.5,
                                        color: Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: Center(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                        ),
                        child: Text(
                          'Already have an account? Sign In',
                          style: TextStyle(
                            color: AppTheme.accentRed,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool isEnabled = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.labelStyle.copyWith(
            fontSize: 11,
            color: isEnabled ? AppTheme.textWhite : AppTheme.hintText,
          ),
        ),
        const SizedBox(height: 8),
        IgnorePointer(
          ignoring: !isEnabled,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              style: TextStyle(
                color: isEnabled ? AppTheme.textWhite : AppTheme.hintText,
                fontSize: 16,
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(
                  color: Colors.white.withOpacity(isEnabled ? 0.4 : 0.2),
                ),
                filled: true,
                fillColor: Colors.white.withOpacity(0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                prefixIcon: Container(
                  margin: const EdgeInsets.all(8),
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppTheme.accentRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    color: isEnabled ? AppTheme.accentRed : AppTheme.hintText,
                    size: 18,
                  ),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPasswordField({
    required String label,
    required TextEditingController controller,
    required bool obscureText,
    required VoidCallback onToggle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTheme.labelStyle.copyWith(fontSize: 11)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: TextField(
            controller: controller,
            obscureText: obscureText,
            style: const TextStyle(color: AppTheme.textWhite, fontSize: 16),
            decoration: InputDecoration(
              hintText: '********',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.4)),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              prefixIcon: Container(
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.accentRed.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.lock_rounded,
                  color: AppTheme.accentRed,
                  size: 18,
                ),
              ),
              suffixIcon: IconButton(
                icon: Icon(
                  obscureText
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: Colors.white.withOpacity(0.6),
                ),
                onPressed: onToggle,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
