import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../services/api_service.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Data state
  bool _isLoading = true;
  Map<String, dynamic>? _userData;
  List<dynamic>? _userSessions;

  // User display values
  String _fullName = 'Loading...';
  String _userEmail = 'Loading...';
  String _userRole = 'Loading...';

  // Settings state (would be saved to backend - needs API)
  bool _pushNotifications = true;
  bool _emailNotifications = true;
  bool _darkMode = true;
  String _selectedLanguage = 'English (US)';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    print('========== LOADING SETTINGS DATA ==========');
    setState(() {
      _isLoading = true;
    });

    try {
      // Get user data from login
      _userData = await ApiService.getCurrentUser();
      _fullName = _userData?['fullName'] ?? _userData?['full_name'] ?? 'User';
      _userEmail = _userData?['email'] ?? 'No email';
      _userRole = _userData?['roleName'] ?? _userData?['roleCode'] ?? 'Member';

      // Get user sessions (available API)
      // _userSessions = await ApiService.getUserSessions();

      // Load saved settings from SharedPreferences
      await _loadSavedSettings();

      print('✅ Settings data loaded successfully!');
      print('User: $_fullName');
      print('Email: $_userEmail');
      print('Role: $_userRole');
    } catch (e) {
      print('❌ Error loading settings data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadSavedSettings() async {
    // Load from SharedPreferences
    // For now, using defaults
  }

  Future<void> _saveSettings() async {
    // Save to SharedPreferences
    // TODO: Add API call when available: PUT /api/user/preferences
    print(
      'Settings saved: Push=$_pushNotifications, Email=$_emailNotifications, DarkMode=$_darkMode, Language=$_selectedLanguage',
    );
  }

  void _updatePushNotifications(bool value) {
    setState(() {
      _pushNotifications = value;
    });
    _saveSettings();
  }

  void _updateEmailNotifications(bool value) {
    setState(() {
      _emailNotifications = value;
    });
    _saveSettings();
  }

  void _updateDarkMode(bool value) {
    setState(() {
      _darkMode = value;
    });
    _saveSettings();
    // TODO: Implement app-wide theme change
  }

  void _showLanguageSelector() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.darkPurple,
        title: const Text(
          'Select Language',
          style: TextStyle(color: AppTheme.textWhite),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLanguageOption('English (US)'),
            _buildLanguageOption('Swahili (Tanzania)'),
            _buildLanguageOption('French'),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption(String language) {
    return ListTile(
      title: Text(
        language,
        style: TextStyle(
          color: _selectedLanguage == language
              ? AppTheme.accentRed
              : AppTheme.textWhite,
        ),
      ),
      trailing: _selectedLanguage == language
          ? Icon(Icons.check_circle, color: AppTheme.accentRed, size: 20)
          : null,
      onTap: () {
        setState(() {
          _selectedLanguage = language;
        });
        Navigator.pop(context);
        _saveSettings();
      },
    );
  }

  void _handleSignOut() async {
    try {
      await ApiService.logout();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    } catch (e) {
      print('Error signing out: $e');
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  void _showComingSoon(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature coming soon'),
        backgroundColor: AppTheme.darkPurple,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryPurple,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                const Text(
                  'Executive Settings',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textWhite,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Alpha Capital',
                  style: TextStyle(fontSize: 14, color: AppTheme.hintText),
                ),
                const SizedBox(height: 24),

                // Divider
                Container(
                  height: 1,
                  color: AppTheme.hintText.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 24),

                // Profile Section
                // Profile Section
                Row(
                  children: [
                    // Premium circular avatar with first letter
                    // Premium circular avatar with first letter
                    Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFD4AF37),
                            Color(0xFFAA7700),
                          ], // Gold gradient
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFD4AF37).withOpacity(0.4),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                          BoxShadow(
                            color: Colors.black.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                        border: Border.all(
                          color: const Color(0xFFFFDF00).withOpacity(0.3),
                          width: 1.5,
                        ),
                      ),
                      child: Stack(
                        children: [
                          // Inner glow ring
                          Center(
                            child: Container(
                              width: 60,
                              height: 60,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.15),
                                  width: 1,
                                ),
                              ),
                            ),
                          ),
                          // First letter
                          Center(
                            child: Text(
                              _isLoading
                                  ? '?'
                                  : (_fullName.isNotEmpty
                                        ? _fullName[0].toUpperCase()
                                        : '?'),
                              style: TextStyle(
                                color: AppTheme.textWhite,
                                fontSize: 32,
                                fontWeight: FontWeight.w600,
                                shadows: [
                                  Shadow(
                                    color: Colors.black.withOpacity(0.5),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                  Shadow(
                                    color: const Color(
                                      0xFFD4AF37,
                                    ).withOpacity(0.8),
                                    blurRadius: 12,
                                  ),
                                ],
                                letterSpacing: -0.5,
                              ),
                            ),
                          ),
                          // Subtle shine overlay
                          Positioned.fill(
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: RadialGradient(
                                  colors: [
                                    Colors.white.withOpacity(0.15),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.3, 0.8],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isLoading ? 'Loading...' : _fullName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.textWhite,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentRed.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _isLoading
                                      ? 'Loading...'
                                      : '${_userRole.toUpperCase()} TIER',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.accentRed,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _isLoading ? '...' : _userEmail,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.hintText,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 32),

                // Notifications Section
                _buildSectionHeader('Notifications'),
                const SizedBox(height: 12),
                _buildSettingsTile(
                  title: 'Push Alerts',
                  icon: Icons.notifications_none,
                  trailing: Switch(
                    value: _pushNotifications,
                    onChanged: _updatePushNotifications,
                    activeColor: AppTheme.accentRed,
                  ),
                ),
                _buildSettingsTile(
                  title: 'Email Notifications',
                  icon: Icons.email_outlined,
                  trailing: Switch(
                    value: _emailNotifications,
                    onChanged: _updateEmailNotifications,
                    activeColor: AppTheme.accentRed,
                  ),
                ),

                const SizedBox(height: 24),

                // Preferences Section
                _buildSectionHeader('Preferences'),
                const SizedBox(height: 12),
                _buildSettingsTile(
                  title: 'Dark Mode',
                  icon: Icons.dark_mode_outlined,
                  trailing: Switch(
                    value: _darkMode,
                    onChanged: _updateDarkMode,
                    activeColor: AppTheme.accentRed,
                  ),
                ),
                _buildSettingsTile(
                  title: 'Language',
                  icon: Icons.language_outlined,
                  subtitle: _selectedLanguage,
                  onTap: _showLanguageSelector,
                ),

                const SizedBox(height: 24),

                // Security & Authentication Section
                _buildSectionHeader('Security & Authentication'),
                const SizedBox(height: 12),
                _buildSettingsTile(
                  title: 'Bio-metric Login',
                  icon: Icons.fingerprint,
                  subtitle: 'Use FaceID or Fingerprint',
                  actionText: 'UPDATE',
                  onTap: () => _showComingSoon('Bio-metric login'),
                ),
                _buildSettingsTile(
                  title: 'Reset PIN',
                  icon: Icons.lock_outline,
                  subtitle: 'Change your account access PIN',
                  actionText: 'UPDATE',
                  onTap: () => _showComingSoon('PIN reset'),
                ),
                _buildSettingsTile(
                  title: 'Withdrawal PIN',
                  icon: Icons.security_outlined,
                  subtitle: 'Secondary layer for transfers',
                  actionText: 'MANAGE',
                  onTap: () => _showComingSoon('Withdrawal PIN'),
                ),

                const SizedBox(height: 24),

                // Support Center Section
                _buildSectionHeader('Support Center'),
                const SizedBox(height: 12),
                _buildSettingsTile(
                  title: 'Contact Us',
                  icon: Icons.contact_support_outlined,
                  subtitle: 'Get help from support team',
                  actionText: 'CONTACT',
                  onTap: () => _showComingSoon('Contact support'),
                ),
                _buildSettingsTile(
                  title: 'FAQ',
                  icon: Icons.help_outline,
                  subtitle: 'View knowledge base',
                  actionText: 'FAQ',
                  onTap: () => _showComingSoon('FAQ'),
                ),

                const SizedBox(height: 32),

                // Sign Out Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      _showSignOutDialog(context);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: AppTheme.accentRed,
                      side: BorderSide(color: AppTheme.accentRed),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Sign Out',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppTheme.hintText,
      ),
    );
  }

  Widget _buildSettingsTile({
    required String title,
    required IconData icon,
    String? subtitle,
    Widget? trailing,
    String? actionText,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.darkPurple,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            // Icon
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.primaryPurple,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppTheme.textWhite, size: 20),
            ),
            const SizedBox(width: 12),

            // Title and Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppTheme.textWhite,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: AppTheme.hintText),
                    ),
                  ],
                ],
              ),
            ),

            // Trailing (Switch or Action Button)
            if (trailing != null)
              trailing
            else if (actionText != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.accentRed.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  actionText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.accentRed,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showSignOutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.darkPurple,
        title: const Text(
          'Sign Out',
          style: TextStyle(color: AppTheme.textWhite),
        ),
        content: const Text(
          'Are you sure you want to sign out?',
          style: TextStyle(color: AppTheme.textLight),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppTheme.hintText),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _handleSignOut();
            },
            child: const Text(
              'Sign Out',
              style: TextStyle(color: AppTheme.accentRed),
            ),
          ),
        ],
      ),
    );
  }
}
