import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../utils/app_theme.dart';
import '../utils/micro_interactions.dart';
import '../services/api_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  // Data state
  bool _isLoading = true;
  Map<String, dynamic>? _userData;
  Map<String, dynamic>? _investorData;
  Map<String, dynamic>? _investorAccount;
  List<dynamic>? _investorDocuments;
  List<dynamic>? _documentTypes;
  List<dynamic>? _investorBankAccounts;
  List<dynamic>? _investorNominees;
  List<dynamic>? _investorIdentifications;
  List<dynamic>? _investorContacts;
  Map<String, dynamic>? _kycProgress;

  // Display values
  String _fullName = 'Loading...';
  String _investorId = 'Loading...';
  String _email = 'Loading...';
  String _phoneNumber = 'Loading...';
  String _address = 'Loading...';
  String _kycStatus = 'Loading...';
  bool _isKycApproved = false;
  double _kycProgressPercent = 0;

  // Investor details completion status
  bool _hasBankAccount = false;
  bool _hasNominees = false;
  bool _hasIdentifications = false;
  bool _hasContacts = false;
  bool _hasDocuments = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
    );

    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.15), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: const Interval(0.0, 0.8, curve: Curves.easeOutCubic),
          ),
        );

    _animationController.forward();
    _loadData();
    // ✅ Subscribe to auto-refresh
    ApiService.addListener(_onAutoRefresh);
  }

  @override
  void dispose() {
    // ✅ Unsubscribe
    ApiService.removeListener(_onAutoRefresh);
    _animationController.dispose();
    super.dispose();
  }

  // ✅ Add this method anywhere in the class
  Future<void> _onAutoRefresh() async {
    try {
      final allAccounts = await ApiService.getInvestorAccounts();
      for (var account in allAccounts) {
        int linkedUserId = account['investor']?['linkedUser']?['id'] ?? -1;
        if (linkedUserId == _userData?['id']) {
          int investorId = account['investor']?['id'] ?? 1;
          _kycProgress = await ApiService.getKycProgress(investorId);
          if (mounted) {
            setState(() {
              _kycProgressPercent = (_kycProgress?['completionPercent'] ?? 0)
                  .toDouble();
            });
          }
          break;
        }
      }
    } catch (e) {
      print('Auto-refresh profile error: $e');
    }
  }

  Future<void> _loadData() async {
    print('========== LOADING PROFILE DATA ==========');
    setState(() {
      _isLoading = true;
    });

    try {
      _userData = await ApiService.getCurrentUser();
      _fullName = _userData?['fullName'] ?? _userData?['full_name'] ?? 'User';
      _email = _userData?['email'] ?? 'No email';
      _investorId = _userData?['username'] ?? 'N/A';

      print('User data loaded: $_userData');
      print('User ID: ${_userData?['id']}');

      try {
        final allAccounts = await ApiService.getInvestorAccounts();
        print('All accounts: ${allAccounts.length}');

        Map<String, dynamic>? matchingAccount;
        for (var account in allAccounts) {
          int linkedUserId = account['investor']?['linkedUser']?['id'] ?? -1;
          if (linkedUserId == _userData?['id']) {
            matchingAccount = account;
            break;
          }
        }

        if (matchingAccount != null) {
          _investorAccount = matchingAccount;
          print('Found matching account: $_investorAccount');

          int investorId = _investorAccount?['investor']?['id'] ?? 1;
          print('Found investor ID: $investorId');

          _investorData = await ApiService.getInvestor(investorId);
          print('Investor data: $_investorData');

          _phoneNumber =
              _investorData?['mobileNumber'] ??
              _investorData?['phoneNumber'] ??
              'Not provided';
          _address = _investorData?['physicalAddress'] ?? 'Not provided';

          // ✅ GET ALL REQUIRED DATA FROM APIs
          _documentTypes = await ApiService.getDocumentTypes();
          _investorDocuments = await ApiService.getInvestorDocuments(
            investorId,
          );
          _investorBankAccounts = await ApiService.getInvestorBankAccounts(
            investorId,
          );
          _investorNominees = await ApiService.getInvestorNominees(investorId);
          _investorIdentifications =
              await ApiService.getInvestorIdentifications(investorId);
          _investorContacts = await ApiService.getInvestorContacts(investorId);

          // ✅ SET COMPLETION STATUS BASED ON API RESPONSES
          _hasDocuments =
              _investorDocuments != null && _investorDocuments!.isNotEmpty;
          _hasBankAccount =
              _investorBankAccounts != null &&
              _investorBankAccounts!.isNotEmpty;
          _hasNominees =
              _investorNominees != null && _investorNominees!.isNotEmpty;
          _hasIdentifications =
              _investorIdentifications != null &&
              _investorIdentifications!.isNotEmpty;
          _hasContacts =
              _investorContacts != null && _investorContacts!.isNotEmpty;

          print('📊 INVESTOR DETAILS STATUS:');
          print('   Documents: ${_investorDocuments?.length ?? 0}');
          print('   Bank Accounts: ${_investorBankAccounts?.length ?? 0}');
          print('   Nominees: ${_investorNominees?.length ?? 0}');
          print('   Identifications: ${_investorIdentifications?.length ?? 0}');
          print('   Contacts: ${_investorContacts?.length ?? 0}');

          _kycProgress = await ApiService.getKycProgress(investorId);

          _kycProgressPercent =
              (_kycProgress?['completionPercent'] ??
                      _kycProgress?['completedPercent'] ??
                      0)
                  .toDouble();
          _isKycApproved =
              _kycProgress?['kycCompleted'] ??
              _kycProgress?['isApproved'] ??
              (_kycProgressPercent >= 100);

          final kycStatusObj = _investorData?['kycStatus'];
          if (kycStatusObj != null && kycStatusObj is Map) {
            _kycStatus =
                kycStatusObj['statusName'] ??
                kycStatusObj['name'] ??
                (_isKycApproved ? 'APPROVED' : 'PENDING');
          } else {
            _kycStatus = _isKycApproved ? 'APPROVED' : 'PENDING';
          }

          print('📊 BACKEND KYC STATUS:');
          print('   Completion: $_kycProgressPercent%');
          print('   Is Approved: $_isKycApproved');
          print('   Status: $_kycStatus');
        } else {
          print('No account found for user ${_userData?['id']}');
        }
      } catch (e) {
        print('Could not fetch investor data: $e');
      }

      print('✅ Profile data loaded successfully!');
    } catch (e) {
      print('❌ Error loading profile data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // =============================================
  // EDIT PROFILE METHODS
  // =============================================

  void _showEditProfileDialog() {
    final phoneController = TextEditingController(text: _phoneNumber);
    final addressController = TextEditingController(text: _address);
    final cityController = TextEditingController(
      text: _investorData?['city'] ?? '',
    );
    final postalController = TextEditingController(
      text: _investorData?['postalCode'] ?? '',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.darkPurple,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Edit Profile',
          style: TextStyle(color: AppTheme.textWhite),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: phoneController,
                style: const TextStyle(color: AppTheme.textWhite),
                decoration: InputDecoration(
                  labelText: 'Phone Number',
                  labelStyle: const TextStyle(color: AppTheme.hintText),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppTheme.hintText),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppTheme.accentRed),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: addressController,
                style: const TextStyle(color: AppTheme.textWhite),
                decoration: InputDecoration(
                  labelText: 'Physical Address',
                  labelStyle: const TextStyle(color: AppTheme.hintText),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppTheme.hintText),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppTheme.accentRed),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: cityController,
                style: const TextStyle(color: AppTheme.textWhite),
                decoration: InputDecoration(
                  labelText: 'City',
                  labelStyle: const TextStyle(color: AppTheme.hintText),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppTheme.hintText),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppTheme.accentRed),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: postalController,
                style: const TextStyle(color: AppTheme.textWhite),
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Postal Code',
                  labelStyle: const TextStyle(color: AppTheme.hintText),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppTheme.hintText),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppTheme.accentRed),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppTheme.hintText),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _updateProfile(
                phone: phoneController.text.trim(),
                address: addressController.text.trim(),
                city: cityController.text.trim(),
                postalCode: postalController.text.trim(),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentRed,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateProfile({
    required String phone,
    required String address,
    required String city,
    required String postalCode,
  }) async {
    setState(() => _isLoading = true);

    try {
      int investorId = _investorAccount?['investor']?['id'] ?? 1;
      final currentInvestor = _investorData;

      final updatedData = {
        'investorType': {'id': currentInvestor?['investorType']?['id'] ?? 1},
        'investorCode': currentInvestor?['investorCode'] ?? 'INVESTOR-00010',
        'firstName': currentInvestor?['firstName'] ?? '',
        'middleName': currentInvestor?['middleName'] ?? '',
        'lastName': currentInvestor?['lastName'] ?? '',
        'displayName': currentInvestor?['displayName'] ?? '',
        'gender': currentInvestor?['gender'] ?? 'Male',
        'dateOfBirth': currentInvestor?['dateOfBirth'] ?? '2026-03-29',
        'countryOfResidence': {
          'id': currentInvestor?['countryOfResidence']?['id'] ?? 1,
        },
        'nationality': {'id': currentInvestor?['nationality']?['id'] ?? 1},
        'taxIdentificationNo': currentInvestor?['taxIdentificationNo'] ?? '',
        'mobileNumber': phone,
        'email': currentInvestor?['email'] ?? '',
        'physicalAddress': address,
        'city': city,
        'postalCode': postalCode,
        'kycStatus': {'id': currentInvestor?['kycStatus']?['id'] ?? 2},
        'investorStatus': {
          'id': currentInvestor?['investorStatus']?['id'] ?? 1,
        },
        'isPep': currentInvestor?['isPep'] ?? false,
        'isSanctioned': currentInvestor?['isSanctioned'] ?? false,
        'sourceOfFunds': currentInvestor?['sourceOfFunds'] ?? '',
        'occupation': currentInvestor?['occupation'] ?? '',
        'employerName': currentInvestor?['employerName'] ?? '',
      };

      final updatedInvestor = await ApiService.updateInvestor(
        investorId,
        updatedData,
      );

      setState(() {
        _phoneNumber = updatedInvestor['mobileNumber'] ?? _phoneNumber;
        _address = updatedInvestor['physicalAddress'] ?? _address;
        _investorData = updatedInvestor;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error updating profile: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // =============================================
  // KYC STATUS BADGE
  // =============================================

  Widget _buildKYCStatusBadge() {
    Color statusColor;
    IconData statusIcon;

    if (_isKycApproved) {
      statusColor = Colors.green;
      statusIcon = Icons.check_circle_rounded;
    } else if (_kycProgressPercent > 0) {
      statusColor = Colors.orange;
      statusIcon = Icons.warning_rounded;
    } else {
      statusColor = AppTheme.accentRed;
      statusIcon = Icons.error_outline_rounded;
    }

    return MicroInteractions.pulseIndicator(
      pulseColor: statusColor.withOpacity(0.3),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [statusColor.withOpacity(0.15), Colors.transparent],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: statusColor.withOpacity(0.3), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(statusIcon, size: 14, color: statusColor),
            const SizedBox(width: 6),
            Text(
              _isLoading ? 'Loading...' : _kycStatus,
              style: TextStyle(
                color: statusColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =============================================
  // DOCUMENT UPLOAD METHODS (Kept for future use, but not used in UI)
  // =============================================

  Future<void> _uploadDocumentForType(
    int documentTypeId,
    String documentName,
  ) async {
    final existingDoc = _investorDocuments?.firstWhere(
      (doc) => doc['documentType']?['id'] == documentTypeId,
      orElse: () => null,
    );

    if (existingDoc != null) {
      await _deleteDocument(existingDoc['id'], documentName, skipConfirm: true);
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );

    if (result == null) return;

    final file = File(result.files.single.path!);

    setState(() => _isLoading = true);

    try {
      int investorId = _investorAccount?['investor']?['id'] ?? 1;

      await ApiService.uploadDocument(
        investorId: investorId,
        documentTypeId: documentTypeId,
        filePath: file.path,
        documentName: documentName,
      );

      await _loadData();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$documentName uploaded successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error uploading: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteDocument(
    int documentId,
    String documentName, {
    bool skipConfirm = false,
  }) async {
    if (!skipConfirm) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: AppTheme.darkPurple,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Delete Document',
            style: TextStyle(color: AppTheme.textWhite),
          ),
          content: Text(
            'Are you sure you want to delete "$documentName"?',
            style: const TextStyle(color: AppTheme.textLight),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppTheme.hintText),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        ),
      );

      if (confirm != true) return;
    }

    setState(() => _isLoading = true);

    try {
      await ApiService.deleteDocument(documentId);
      await _loadData();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Document deleted successfully'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error deleting document: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  IconData _getIconForDocumentType(String docName) {
    if (docName.contains('BIRTH')) return Icons.perm_identity_rounded;
    if (docName.contains('CERTIFICATE')) return Icons.business;
    return Icons.description;
  }

  IconData _getIconForRequirement(String requirement) {
    switch (requirement) {
      case 'Bank Account':
        return Icons.account_balance_rounded;
      case 'Documents':
        return Icons.description_rounded;
      case 'Nominees':
        return Icons.people_rounded;
      case 'Identification':
        return Icons.badge_rounded;
      case 'Contacts':
        return Icons.contact_phone_rounded;
      default:
        return Icons.checklist_rounded;
    }
  }

  // =============================================
  // UI BUILD METHODS
  // =============================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryPurple,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    _buildPremiumHeader(),
                    const SizedBox(height: 30),
                    _buildPremiumProfileCard(),
                    const SizedBox(height: 30),
                    _buildPremiumPersonalInfo(),
                    const SizedBox(height: 30),
                    _buildInvestorDetailsSection(),
                    // KYC Documents section is HIDDEN - uncomment if needed
                    // const SizedBox(height: 30),
                    // _buildPremiumKYCSection(),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPremiumHeader() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          MicroInteractions.floatingAnimation(
            amplitude: 2,
            duration: const Duration(milliseconds: 2500),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.accentRed.withOpacity(0.2),
                        Colors.transparent,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.accentRed.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    Icons.attach_money_rounded,
                    color: AppTheme.accentRed,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Alpha Capital',
                  style: TextStyle(
                    fontSize: 18,
                    color: AppTheme.textWhite,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          MicroInteractions.hoverGlow(
            glowColor: AppTheme.accentRed,
            onTap: () {
              MicroInteractions.showPremiumSnackbar(
                context: context,
                message: 'Profile settings',
                backgroundColor: AppTheme.darkPurple,
                icon: Icons.settings_rounded,
              );
            },
            child: Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.darkPurple,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.1),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.notifications_none_rounded,
                    size: 22,
                    color: AppTheme.textWhite,
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: MicroInteractions.pulseIndicator(
                    pulseColor: AppTheme.accentRed.withOpacity(0.5),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: AppTheme.accentRed,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumProfileCard() {
    return MicroInteractions.glassShimmerCard(
      borderRadius: 24,
      baseColor: AppTheme.darkPurple,
      context: context,
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            // Premium avatar
            MicroInteractions.pulseIndicator(
              pulseColor: AppTheme.accentRed.withOpacity(0.3),
              isPulsing: true,
              child: Center(
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFD4AF37), Color(0xFFAA7700)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFD4AF37).withOpacity(0.4),
                        blurRadius: 20,
                        spreadRadius: 3,
                      ),
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    border: Border.all(
                      color: const Color(0xFFFFDF00).withOpacity(0.3),
                      width: 2,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Center(
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.15),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            _isLoading
                                ? '?'
                                : (_fullName.isNotEmpty
                                      ? _fullName[0].toUpperCase()
                                      : 'A'),
                            style: TextStyle(
                              color: AppTheme.textWhite,
                              fontSize: 48,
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
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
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
              ),
            ),
            const SizedBox(height: 16),
            MicroInteractions.floatingAnimation(
              amplitude: 2,
              duration: const Duration(milliseconds: 2000),
              child: Text(
                _isLoading ? 'Loading...' : _fullName,
                style: const TextStyle(
                  color: AppTheme.textWhite,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.accentRed.withOpacity(0.15),
                    Colors.transparent,
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: AppTheme.accentRed.withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.fingerprint_rounded,
                    size: 14,
                    color: AppTheme.accentRed,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _isLoading ? 'Loading...' : 'ID: $_investorId',
                    style: TextStyle(
                      color: AppTheme.accentRed,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Only verified badge
            _buildProfileBadge(
              Icons.verified_rounded,
              'Verified Investor',
              Colors.green,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileBadge(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumPersonalInfo() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.darkPurple, AppTheme.darkPurple.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Text(
                    'Personal Information',
                    style: TextStyle(
                      color: AppTheme.textWhite,
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              MicroInteractions.hoverGlow(
                glowColor: AppTheme.accentRed,
                onTap: _showEditProfileDialog,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryPurple.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppTheme.accentRed.withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    Icons.edit_rounded,
                    size: 18,
                    color: AppTheme.accentRed,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _buildInfoRow(
            'Full Name',
            _isLoading ? 'Loading...' : _fullName,
            Icons.person_rounded,
          ),
          _buildDivider(),
          _buildInfoRow(
            'Email',
            _isLoading ? 'Loading...' : _email,
            Icons.email_rounded,
          ),
          _buildDivider(),
          _buildInfoRow(
            'Username',
            _isLoading ? 'Loading...' : _investorId,
            Icons.alternate_email_rounded,
          ),
          _buildDivider(),
          _buildInfoRow(
            'Phone Number',
            _isLoading ? 'Loading...' : _phoneNumber,
            Icons.phone_rounded,
          ),
          _buildDivider(),
          _buildInfoRow(
            'Physical Address',
            _isLoading ? 'Loading...' : _address,
            Icons.location_on_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.accentRed.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 18,
              color: AppTheme.accentRed.withOpacity(0.8),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: AppTheme.hintText,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    color: AppTheme.textWhite,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Divider(color: Colors.white.withOpacity(0.05), height: 1),
    );
  }

  // Investor Details Section
  Widget _buildInvestorDetailsSection() {
    final requirements = [
      {'name': 'Bank Account', 'completed': _hasBankAccount, 'required': true},
      {'name': 'Documents', 'completed': _hasDocuments, 'required': true},
      {'name': 'Nominees', 'completed': _hasNominees, 'required': false},
      {
        'name': 'Identification',
        'completed': _hasIdentifications,
        'required': true,
      },
      {'name': 'Contacts', 'completed': _hasContacts, 'required': false},
    ];

    int completedCount = requirements
        .where((r) => r['completed'] as bool)
        .length;
    int totalCount = requirements.length;
    double completionPercent = totalCount > 0
        ? (completedCount / totalCount) * 100
        : 0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.darkPurple, AppTheme.darkPurple.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Investor Details',
                style: TextStyle(
                  color: AppTheme.textWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: completionPercent >= 100
                      ? Colors.green.withOpacity(0.15)
                      : Colors.orange.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: completionPercent >= 100
                        ? Colors.green.withOpacity(0.3)
                        : Colors.orange.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  '$completedCount/$totalCount Complete',
                  style: TextStyle(
                    fontSize: 10,
                    color: completionPercent >= 100
                        ? Colors.green
                        : Colors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (completionPercent > 0)
            LinearProgressIndicator(
              value: completionPercent / 100,
              backgroundColor: Colors.white.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation<Color>(
                completionPercent >= 100 ? Colors.green : AppTheme.accentRed,
              ),
              minHeight: 6,
            ),
          const SizedBox(height: 16),
          ...requirements.map(
            (req) => _buildRequirementItem(
              name: req['name'] as String,
              completed: req['completed'] as bool,
              required: req['required'] as bool,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequirementItem({
    required String name,
    required bool completed,
    required bool required,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: completed
                  ? Colors.green.withOpacity(0.1)
                  : AppTheme.accentRed.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _getIconForRequirement(name),
              size: 18,
              color: completed ? Colors.green : AppTheme.accentRed,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: AppTheme.textWhite,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (required && !completed) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'Required',
                          style: TextStyle(
                            fontSize: 9,
                            color: Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  completed ? 'Completed' : 'Pending',
                  style: TextStyle(
                    fontSize: 11,
                    color: completed ? Colors.green : AppTheme.accentRed,
                  ),
                ),
              ],
            ),
          ),
          if (completed)
            const Icon(Icons.check_circle, size: 20, color: Colors.green),
        ],
      ),
    );
  }

  // =============================================
  // KYC DOCUMENTS SECTION - HIDDEN (commented out)
  // Uncomment if needed in the future
  // =============================================

  /* 
  Widget _buildPremiumKYCSection() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.darkPurple, AppTheme.darkPurple.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'KYC Documents',
                style: TextStyle(
                  color: AppTheme.textWhite,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _buildKYCStatusBadge(),
            ],
          ),
          const SizedBox(height: 16),
          if (_kycProgressPercent > 0) ...[
            LinearProgressIndicator(
              value: _kycProgressPercent / 100,
              backgroundColor: Colors.white.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation<Color>(
                _isKycApproved ? Colors.green : AppTheme.accentRed,
              ),
              minHeight: 6,
            ),
            const SizedBox(height: 8),
            Text(
              '${_kycProgressPercent.toInt()}% Complete',
              style: TextStyle(
                fontSize: 12,
                color: _isKycApproved ? Colors.green : AppTheme.accentRed,
              ),
            ),
            const SizedBox(height: 16),
          ],
          FutureBuilder<List<dynamic>>(
            future: ApiService.getDocumentTypes(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                );
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No document types configured',
                    style: TextStyle(color: AppTheme.hintText),
                  ),
                );
              }
              final documentTypes = snapshot.data!;
              return Column(
                children: documentTypes.map((docType) {
                  final docId = docType['id'];
                  final docName = docType['documentName'] ?? 'Unknown';
                  final isMandatory = docType['isMandatory'] ?? false;
                  final existingDoc = _investorDocuments?.firstWhere(
                    (doc) =>
                        doc['documentType']?['id'] == docId ||
                        doc['documentTypeId'] == docId,
                    orElse: () => null,
                  );
                  return _buildKYCItem(
                    label: docName,
                    status: existingDoc != null ? 'Uploaded' : 'Not uploaded',
                    icon: _getIconForDocumentType(docName),
                    isUploaded: existingDoc != null,
                    isMandatory: isMandatory,
                    documentId: existingDoc?['id'],
                    documentTypeId: docId,
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildKYCItem({
    required String label,
    required String status,
    required IconData icon,
    required bool isUploaded,
    required bool isMandatory,
    int? documentId,
    int? documentTypeId,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.primaryPurple.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUploaded
              ? Colors.green.withOpacity(0.3)
              : AppTheme.accentRed.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 500) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isUploaded
                            ? Colors.green.withOpacity(0.1)
                            : AppTheme.accentRed.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        icon,
                        size: 20,
                        color: isUploaded
                            ? Colors.green.shade300
                            : AppTheme.accentRed,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  label,
                                  style: const TextStyle(
                                    color: AppTheme.textWhite,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  overflow: TextOverflow.visible,
                                  softWrap: true,
                                ),
                              ),
                              if (isMandatory && !isUploaded) ...[
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'Required',
                                    style: TextStyle(
                                      fontSize: 9,
                                      color: Colors.red,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                              if (isUploaded) ...[
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.check_circle,
                                  size: 14,
                                  color: Colors.green,
                                ),
                              ],
                            ],
                          ),
                          Text(
                            status,
                            style: TextStyle(
                              fontSize: 12,
                              color: isUploaded
                                  ? Colors.green.shade300
                                  : AppTheme.accentRed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (isUploaded && documentId != null)
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.red,
                          size: 20,
                        ),
                        onPressed: () => _deleteDocument(documentId, label),
                      ),
                    ElevatedButton(
                      onPressed: () =>
                          _uploadDocumentForType(documentTypeId!, label),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isUploaded
                            ? Colors.transparent
                            : AppTheme.accentRed,
                        foregroundColor: isUploaded
                            ? AppTheme.accentRed
                            : Colors.white,
                        side: isUploaded
                            ? BorderSide(color: AppTheme.accentRed)
                            : null,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                      ),
                      child: Text(isUploaded ? 'Replace' : 'Upload'),
                    ),
                  ],
                ),
              ],
            );
          } else {
            return Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isUploaded
                        ? Colors.green.withOpacity(0.1)
                        : AppTheme.accentRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    size: 20,
                    color: isUploaded
                        ? Colors.green.shade300
                        : AppTheme.accentRed,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              style: const TextStyle(
                                color: AppTheme.textWhite,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.visible,
                              softWrap: true,
                            ),
                          ),
                          if (isMandatory && !isUploaded) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Required',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: Colors.red,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          if (isUploaded) ...[
                            const SizedBox(width: 8),
                            const Icon(
                              Icons.check_circle,
                              size: 14,
                              color: Colors.green,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        status,
                        style: TextStyle(
                          fontSize: 12,
                          color: isUploaded
                              ? Colors.green.shade300
                              : AppTheme.accentRed,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isUploaded && documentId != null)
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                      size: 20,
                    ),
                    onPressed: () => _deleteDocument(documentId, label),
                  ),
                ElevatedButton(
                  onPressed: () =>
                      _uploadDocumentForType(documentTypeId!, label),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isUploaded
                        ? Colors.transparent
                        : AppTheme.accentRed,
                    foregroundColor: isUploaded
                        ? AppTheme.accentRed
                        : Colors.white,
                    side: isUploaded
                        ? BorderSide(color: AppTheme.accentRed)
                        : null,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                  ),
                  child: Text(isUploaded ? 'Replace' : 'Upload'),
                ),
              ],
            );
          }
        },
      ),
    );
  }
  */
}
