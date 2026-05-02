import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/micro_interactions.dart';
import '../services/api_service.dart';

class DepositFundScreen extends StatefulWidget {
  const DepositFundScreen({super.key});

  @override
  State<DepositFundScreen> createState() => _DepositFundScreenState();
}

class _DepositFundScreenState extends State<DepositFundScreen> {
  int? _selectedFundId;
  int? _selectedAccountId;
  String _verificationMethod = 'BIOMETRIC PIN';

  final _amountController = TextEditingController();
  bool _isLoading = false;
  bool _isDataLoading = true;

  Map<String, dynamic>? _userData;
  Map<String, dynamic>? _investorData;
  List<dynamic> _holdings = [];
  List<dynamic> _availableFunds = [];
  List<dynamic> _investorAccounts = [];
  List<dynamic> _filteredAccounts = []; // Accounts filtered by selected fund

  String _userName = 'Not available';
  String _availableBalance = '0';
  String _phoneNumber = 'Not available';
  String _accountNumber = 'N/A';

  double _currentMinAmount = 50000;

  final List<String> _verificationMethods = ['BIOMETRIC PIN', 'SMS OTP'];

  @override
  void initState() {
    super.initState();
    _loadData();
    // ✅ Subscribe to auto-refresh
    ApiService.addListener(_onAutoRefresh);
  }

  @override
  void dispose() {
    // ✅ Unsubscribe
    ApiService.removeListener(_onAutoRefresh);
    _amountController.dispose();
    super.dispose();
  }

  // ✅ Add this method anywhere in the class
  Future<void> _onAutoRefresh() async {
    try {
      _holdings = await ApiService.getHoldings();
      double totalBalance = 0;
      for (var holding in _holdings) {
        totalBalance += (holding['marketValue'] ?? 0).toDouble();
      }
      final allFunds = await ApiService.getFunds();
      _availableFunds = allFunds.where((fund) {
        final fundStatus = fund['fundStatus'] ?? '';
        return fundStatus.toString().toUpperCase() == 'ACTIVE';
      }).toList();
      _investorAccounts = await ApiService.getInvestorAccounts();
      if (mounted) {
        setState(() {
          _availableBalance = _formatCurrency(totalBalance);
          _updateMinimumAmount();
          _filterAccountsByFund();
          _selectDefaultAccount();
        });
      }
    } catch (e) {
      print('Auto-refresh deposit error: $e');
    }
  }

  Future<void> _loadData() async {
    setState(() => _isDataLoading = true);

    try {
      _userData = await ApiService.getCurrentUser();
      _userName = _userData?['fullName'] ?? _userData?['full_name'] ?? 'User';

      _holdings = await ApiService.getHoldings();
      double totalBalance = 0;
      for (var holding in _holdings) {
        totalBalance += (holding['marketValue'] ?? 0).toDouble();
      }
      _availableBalance = _formatCurrency(totalBalance);

      // Fetch all available funds
      final allFunds = await ApiService.getFunds();
      print('📊 Total funds fetched from API: ${allFunds.length}');

      _availableFunds = allFunds.where((fund) {
        final fundStatus = fund['fundStatus'] ?? '';
        final isActive = fundStatus.toString().toUpperCase() == 'ACTIVE';
        if (!isActive) {
          print(
            '   Filtering out fund: ${fund['fundName']} (Status: $fundStatus)',
          );
        }
        return isActive;
      }).toList();

      print('📊 Available ACTIVE funds for deposit: ${_availableFunds.length}');

      for (var fund in _availableFunds) {
        print(
          '   ✅ Fund ID: ${fund['id']}, Name: ${fund['fundName']}, Min: ${fund['minimumSubscriptionAmount']}',
        );
      }

      // Fetch ALL investor accounts
      _investorAccounts = await ApiService.getInvestorAccounts();
      print('📊 Investor accounts: ${_investorAccounts.length}');

      // Select first ACTIVE fund by default
      if (_availableFunds.isNotEmpty && _selectedFundId == null) {
        _selectedFundId = _availableFunds[0]['id'];
      }

      // Filter accounts based on selected fund
      _filterAccountsByFund();

      // Pick first matching account
      _selectDefaultAccount();

      print('✅ Deposit screen data loaded');
      print('✅ Selected Fund ID: $_selectedFundId');
      print('✅ Selected Account ID: $_selectedAccountId');
      print('✅ Current Minimum Amount: ${_formatCurrency(_currentMinAmount)}');
    } catch (e) {
      print('❌ Error loading deposit data: $e');
    } finally {
      if (mounted) setState(() => _isDataLoading = false);
    }
  }

  /// Filter investor accounts to only show those linked to the selected fund
  void _filterAccountsByFund() {
    if (_selectedFundId == null || _investorAccounts.isEmpty) {
      _filteredAccounts = [];
      return;
    }

    _filteredAccounts = _investorAccounts.where((account) {
      // Check if account has a 'fund' field matching selected fund
      if (account is Map<String, dynamic>) {
        final accountFund = account['fund'];
        if (accountFund != null && accountFund is Map<String, dynamic>) {
          return accountFund['id'] == _selectedFundId;
        }
        // Also check if there's a fundId directly on the account
        final fundId = account['fundId'];
        if (fundId != null) {
          return fundId == _selectedFundId;
        }
      }
      return false;
    }).toList();

    print(
      '📊 Filtered accounts for fund $_selectedFundId: ${_filteredAccounts.length}',
    );

    // If no fund-specific filtering found, fall back to all accounts
    if (_filteredAccounts.isEmpty) {
      print('⚠️ No fund-specific accounts found, showing all accounts');
      _filteredAccounts = List.from(_investorAccounts);
    }
  }

  void _selectDefaultAccount() {
    _selectedAccountId = null;
    _accountNumber = 'N/A';

    if (_filteredAccounts.isEmpty) return;

    // Try to find account linked to current user
    for (var account in _filteredAccounts) {
      if (account is Map<String, dynamic>) {
        int linkedUserId = account['investor']?['linkedUser']?['id'] ?? -1;
        if (linkedUserId == _userData?['id']) {
          _selectedAccountId = account['id'];
          _accountNumber = account['accountNumber'] ?? 'N/A';

          int investorId = account['investor']?['id'];
          if (investorId != null) {
            _fetchInvestorDetails(investorId);
          }
          return;
        }
      }
    }

    // Fallback: pick first account
    if (_filteredAccounts.isNotEmpty &&
        _filteredAccounts[0] is Map<String, dynamic>) {
      _selectedAccountId = _filteredAccounts[0]['id'];
      _accountNumber = _filteredAccounts[0]['accountNumber'] ?? 'N/A';

      int investorId = _filteredAccounts[0]['investor']?['id'];
      if (investorId != null) {
        _fetchInvestorDetails(investorId);
      }
    }
  }

  Future<void> _fetchInvestorDetails(int investorId) async {
    try {
      _investorData = await ApiService.getInvestor(investorId);
      _phoneNumber =
          _investorData?['mobileNumber'] ??
          _investorData?['phoneNumber'] ??
          'Not provided';
    } catch (e) {
      print('❌ Error fetching investor details: $e');
    }
  }

  void _updateMinimumAmount() {
    if (_selectedFundId != null && _availableFunds.isNotEmpty) {
      final selectedFund = _availableFunds.firstWhere(
        (fund) => fund['id'] == _selectedFundId,
        orElse: () => null,
      );
      if (selectedFund != null) {
        _currentMinAmount = (selectedFund['minimumSubscriptionAmount'] ?? 50000)
            .toDouble();
        print(
          '📊 Updated minimum amount: ${_formatCurrency(_currentMinAmount)}',
        );
      }
    }
  }

  void _onFundChanged(int? newFundId) {
    setState(() {
      _selectedFundId = newFundId;
      _updateMinimumAmount();
      _filterAccountsByFund();
      _selectDefaultAccount();
    });
  }

  String _formatCurrency(dynamic value) {
    double num = value?.toDouble() ?? 0;
    return 'TZS ${num.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  String _getLastFourDigits(String accountNumber) {
    if (accountNumber.length >= 4)
      return accountNumber.substring(accountNumber.length - 4);
    return accountNumber;
  }

  Future<void> _handleDeposit() async {
    if (_amountController.text.isEmpty) {
      _showError('Please enter amount to deposit');
      return;
    }
    double amount = double.tryParse(_amountController.text) ?? 0;

    if (amount < _currentMinAmount) {
      _showError(
        'Minimum deposit amount for this fund is ${_formatCurrency(_currentMinAmount)}',
      );
      return;
    }
    if (_selectedFundId == null) {
      _showError('Please select a fund');
      return;
    }
    if (_selectedAccountId == null) {
      _showError('Please select an account');
      return;
    }

    final depositAmount = _amountController.text; // ✅ Save before clearing

    setState(() => _isLoading = true);
    try {
      final subscription = await ApiService.depositFunds(
        fundId: _selectedFundId!,
        investorAccountId: _selectedAccountId!,
        amount: amount,
      );
      print('✅ Deposit successful! ID: ${subscription['id']}');
      if (mounted) {
        _amountController.clear();
        _showSuccessDialog(depositAmount);
      }
    } catch (e) {
      _handleDepositError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSuccessDialog(String depositAmount) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.darkPurple,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Colors.green.shade300, Colors.green.shade600],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.green.withOpacity(0.3),
                blurRadius: 20,
                spreadRadius: 5,
              ),
            ],
          ),
          child: const Icon(Icons.check_rounded, color: Colors.white, size: 40),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Deposit Successful!',
              style: TextStyle(
                color: AppTheme.textWhite,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.accentRed.withOpacity(0.15),
                    Colors.transparent,
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.accentRed.withOpacity(0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    'Amount Deposited',
                    style: TextStyle(fontSize: 11, color: AppTheme.hintText),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'TZS $depositAmount',
                    style: const TextStyle(
                      color: AppTheme.accentRed,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Transaction processed successfully',
              style: TextStyle(color: AppTheme.hintText, fontSize: 12),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentRed,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _handleDepositError(String errorMessage) {
    print('❌ Deposit error: $errorMessage');
    if (errorMessage.contains('HARD_CLOSED') ||
        errorMessage.contains('CLOSED')) {
      _showFundClosedDialog();
    } else if (errorMessage.contains('KYC')) {
      _showKycRequiredDialog();
    } else {
      _showError('Deposit failed. Please try again or contact support.');
    }
  }

  void _showError(String message) {
    MicroInteractions.showPremiumSnackbar(
      context: context,
      message: message,
      backgroundColor: AppTheme.darkPurple,
      icon: Icons.error_rounded,
    );
  }

  void _showFundClosedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.darkPurple,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Colors.orange.shade300, Colors.orange.shade600],
            ),
          ),
          child: const Icon(
            Icons.lock_clock_rounded,
            color: Colors.white,
            size: 40,
          ),
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Fund Closed',
              style: TextStyle(
                color: AppTheme.textWhite,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12),
            Text(
              'This fund is currently closed for new investments.',
              style: TextStyle(color: AppTheme.hintText, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentRed,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showKycRequiredDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.darkPurple,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Colors.orange.shade300, Colors.orange.shade600],
            ),
          ),
          child: const Icon(
            Icons.verified_user_rounded,
            color: Colors.white,
            size: 40,
          ),
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'KYC Required',
              style: TextStyle(
                color: AppTheme.textWhite,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 12),
            Text(
              'Please complete your profile verification before making deposits.',
              style: TextStyle(color: AppTheme.hintText, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentRed,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryPurple,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryPurple,
        elevation: 0,
        leading: MicroInteractions.hoverGlow(
          glowColor: AppTheme.accentRed.withOpacity(0.2),
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.darkPurple,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              color: AppTheme.textWhite,
            ),
          ),
        ),
        title: const Text(
          'Deposit Funds',
          style: TextStyle(
            color: AppTheme.textWhite,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User Info Card
              _buildUserInfoCard(),
              const SizedBox(height: 24),

              // SELECT FUND FIRST
              _buildSectionLabel('SELECT FUND'),
              const SizedBox(height: 8),
              _buildFundSelector(),
              const SizedBox(height: 20),

              // Select Account (filtered by fund)
              _buildSectionHeader('Select Account', isActive: true),
              const SizedBox(height: 8),
              _buildAccountDropdown(),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Text(
                  _isDataLoading
                      ? 'Loading...'
                      : '****** ${_getLastFourDigits(_accountNumber)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.hintText,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Available Balance
              _buildBalanceCard(),
              const SizedBox(height: 20),

              // Phone Number
              _buildSectionLabel('PHONE NUMBER'),
              const SizedBox(height: 8),
              _buildPhoneDisplay(),
              const SizedBox(height: 20),

              // Amount Input
              _buildSectionLabel('ENTER AMOUNT (TZS)'),
              const SizedBox(height: 8),
              _buildAmountInput(),
              if (_selectedFundId != null) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(
                    'Minimum: ${_formatCurrency(_currentMinAmount)}',
                    style: TextStyle(fontSize: 11, color: AppTheme.hintText),
                  ),
                ),
              ],
              const SizedBox(height: 32),

              // Deposit Button
              _buildDepositButton(),
              const SizedBox(height: 16),

              // Security Text
              _buildSecurityBadge(),
              const SizedBox(height: 32),

              // Verification Method
              _buildVerificationSelector(),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  // ============ BUILD METHODS (Fixed - no Flexible/Expanded inside Wrap) ============

  Widget _buildUserInfoCard() {
    return MicroInteractions.glassShimmerCard(
      borderRadius: 20,
      baseColor: AppTheme.darkPurple,
      context: context,
      child: Container(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            MicroInteractions.pulseIndicator(
              pulseColor: AppTheme.accentRed.withOpacity(0.3),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.accentRed.withOpacity(0.15),
                      Colors.transparent,
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.accentRed.withOpacity(0.3),
                  ),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: AppTheme.accentRed,
                  size: 28,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _isDataLoading ? 'Loading...' : _userName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textWhite,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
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
                      ),
                    ),
                    child: const Text(
                      'INSTITUTIONAL ACCOUNT',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppTheme.accentRed,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String label, {bool isActive = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildSectionLabel(label),
        if (isActive)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.green.withOpacity(0.15), Colors.transparent],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.green.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                MicroInteractions.pulseIndicator(
                  pulseColor: Colors.green.withOpacity(0.3),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Text(
                  'Active',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.green,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildBalanceCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.darkPurple, AppTheme.darkPurple.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 8,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.accentRed.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.wallet_rounded,
                  color: AppTheme.accentRed,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'AVAILABLE BALANCE',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.hintText,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          Text(
            _isDataLoading ? 'Loading...' : _availableBalance,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppTheme.textWhite,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneDisplay() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.accentRed.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.phone_rounded,
              color: AppTheme.accentRed,
              size: 18,
            ),
          ),
          const SizedBox(width: 16),
          Text(
            _isDataLoading ? 'Loading...' : _phoneNumber,
            style: const TextStyle(
              fontSize: 16,
              color: AppTheme.textWhite,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityBadge() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.green.withOpacity(0.1), Colors.transparent],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.green.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.security_rounded,
              size: 14,
              color: Colors.green.shade300,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Secure institutional-grade encrypted transaction',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.green.shade300,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.3,
                ),
                softWrap: true,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFundSelector() {
    if (_isDataLoading) return _buildLoadingPlaceholder('Loading funds...');
    if (_availableFunds.isEmpty)
      return _buildEmptyState(
        'No Funds Available',
        'There are no open funds available for deposit at this time.',
      );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _selectedFundId,
          isExpanded: true,
          hint: const Text(
            'Select a fund',
            style: TextStyle(color: AppTheme.hintText),
          ),
          icon: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.accentRed.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppTheme.accentRed,
            ),
          ),
          dropdownColor: AppTheme.darkPurple,
          style: const TextStyle(
            color: AppTheme.textWhite,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
          items: _availableFunds.map((fund) {
            final fundId = fund['id'];
            final fundName = fund['fundName'] ?? 'Fund $fundId';
            final fundCurrency = fund['baseCurrency']?['currencyCode'] ?? 'TZS';
            final minAmount = fund['minimumSubscriptionAmount'] ?? 50000;
            return DropdownMenuItem<int>(
              value: fundId,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.trending_up_rounded,
                      size: 14,
                      color: Colors.green,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fundName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Min: ${_formatCurrency(minAmount)}',
                          style: TextStyle(
                            fontSize: 10,
                            color: AppTheme.hintText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      fundCurrency,
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.green.shade300,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: _onFundChanged,
        ),
      ),
    );
  }

  Widget _buildAccountDropdown() {
    if (_isDataLoading) return _buildLoadingPlaceholder('Loading accounts...');
    if (_filteredAccounts.isEmpty)
      return _buildEmptyState(
        'No accounts for this fund',
        'Select a different fund or contact support.',
      );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: _selectedAccountId,
          isExpanded: true,
          icon: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppTheme.accentRed.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: AppTheme.accentRed,
            ),
          ),
          dropdownColor: AppTheme.darkPurple,
          style: const TextStyle(
            color: AppTheme.textWhite,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
          items: _filteredAccounts.map((account) {
            if (account is Map<String, dynamic>) {
              return DropdownMenuItem<int>(
                value: account['id'],
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.accentRed.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.account_balance_rounded,
                        size: 14,
                        color: AppTheme.accentRed,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        account['accountNumber'] ?? 'Account ${account['id']}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }
            return DropdownMenuItem<int>(
              value: _filteredAccounts.indexOf(account),
              child: Text(account.toString()),
            );
          }).toList(),
          onChanged: (value) {
            setState(() {
              _selectedAccountId = value;
              for (var account in _filteredAccounts) {
                if (account is Map<String, dynamic> && account['id'] == value) {
                  _accountNumber = account['accountNumber'] ?? 'N/A';
                  int investorId = account['investor']?['id'];
                  if (investorId != null) _fetchInvestorDetails(investorId);
                  break;
                }
              }
            });
          },
        ),
      ),
    );
  }

  Widget _buildAmountInput() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accentRed.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _amountController,
        keyboardType: TextInputType.number,
        style: const TextStyle(
          color: AppTheme.textWhite,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          hintText: 'Enter Amount',
          hintStyle: TextStyle(color: AppTheme.hintText, fontSize: 16),
          filled: true,
          fillColor: AppTheme.darkPurple,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppTheme.accentRed, width: 2),
          ),
          prefixIcon: Container(
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.accentRed.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.payments_rounded,
              color: AppTheme.accentRed,
              size: 20,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 18,
          ),
        ),
      ),
    );
  }

  Widget _buildDepositButton() {
    return MicroInteractions.hoverGlow(
      glowColor: AppTheme.accentRed,
      onTap: _isLoading || _isDataLoading ? () {} : _handleDeposit,
      child: MicroInteractions.rippleButton(
        borderRadius: BorderRadius.circular(16),
        onPressed: (_isLoading || _isDataLoading) ? null : _handleDeposit,
        child: Container(
          width: double.infinity,
          height: 56,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppTheme.accentRed, Colors.orange],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppTheme.accentRed.withOpacity(0.4),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Center(
            child: _isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'DEPOSIT FUNDS NOW',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),
                      SizedBox(width: 8),
                      Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildVerificationSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('VERIFICATION METHOD'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _verificationMethods.map((method) {
            final isSelected = _verificationMethod == method;
            return MicroInteractions.hoverGlow(
              glowColor: isSelected
                  ? AppTheme.accentRed.withOpacity(0.2)
                  : Colors.white.withOpacity(0.05),
              onTap: () => setState(() => _verificationMethod = method),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 24,
                ),
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? LinearGradient(
                          colors: [
                            AppTheme.accentRed.withOpacity(0.15),
                            Colors.transparent,
                          ],
                        )
                      : null,
                  color: isSelected ? null : AppTheme.darkPurple,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.accentRed
                        : Colors.white.withOpacity(0.1),
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSelected)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: AppTheme.accentRed,
                          shape: BoxShape.circle,
                        ),
                      ),
                    Text(
                      method,
                      style: TextStyle(
                        color: isSelected
                            ? AppTheme.accentRed
                            : AppTheme.hintText,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildLoadingPlaceholder(String message) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              color: AppTheme.accentRed,
              strokeWidth: 2,
            ),
          ),
          const SizedBox(width: 16),
          Text(
            message,
            style: const TextStyle(color: AppTheme.hintText, fontSize: 15),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        children: [
          Icon(Icons.inbox_rounded, color: AppTheme.hintText, size: 40),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: AppTheme.textWhite,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(color: AppTheme.hintText, fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppTheme.hintText,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}
