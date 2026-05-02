import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/micro_interactions.dart';
import '../services/api_service.dart';

class WithdrawalScreen extends StatefulWidget {
  const WithdrawalScreen({super.key});

  @override
  State<WithdrawalScreen> createState() => _WithdrawalScreenState();
}

class _WithdrawalScreenState extends State<WithdrawalScreen> {
  int? _selectedFundId;
  int? _selectedAccountId;
  int? _selectedBankAccountId;

  final _amountController = TextEditingController();
  bool _isLoading = false;
  bool _isDataLoading = true;

  Map<String, dynamic>? _userData;
  Map<String, dynamic>? _investorData;
  List<dynamic> _holdings = [];
  List<dynamic> _availableFunds = [];
  List<dynamic> _investorAccounts = [];
  List<dynamic> _filteredAccounts = []; // ✅ Filtered by fund
  List<dynamic> _bankAccounts = [];
  List<dynamic> _navPrices = [];

  Map<int, double> _navMap = {};

  String _userName = 'Loading...';
  double _availableBalance = 0;
  double _unitPrice = 0;
  String _formattedBalance = '0';
  String _phoneNumber = 'Loading...';
  String _accountNumber = 'Loading...';
  String _bankName = 'Loading...';
  String _bankAccountNumber = 'Loading...';

  double _currentMinUnits = 1000;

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

      // Rebuild holdings map for available funds
      final Map<int, Map<String, dynamic>> userHoldingsMap = {};
      for (var holding in _holdings) {
        final fundId = holding['fund']?['id'];
        if (fundId != null) {
          userHoldingsMap[fundId] = {
            'units': (holding['totalUnits'] ?? 0).toDouble(),
            'marketValue': (holding['marketValue'] ?? 0).toDouble(),
            'fundName': holding['fund']?['fundName'] ?? 'Unknown',
          };
        }
      }

      // Refresh NAV prices
      _navPrices = await ApiService.getNavPrices();
      _navMap = {};
      for (var nav in _navPrices) {
        final fundId = nav['fund']?['id'];
        final controlStatus = nav['controlStatus'] ?? '';
        if (fundId != null && controlStatus == 'PUBLISHED') {
          final currentNav = (nav['navPerUnit'] ?? nav['nav'] ?? 0).toDouble();
          if (!_navMap.containsKey(fundId)) {
            _navMap[fundId] = currentNav;
          }
        }
      }

      // Update available funds
      final allFunds = await ApiService.getFunds();
      _availableFunds = [];
      for (var fund in allFunds) {
        final fundStatus = fund['fundStatus'] ?? '';
        final isActive = fundStatus.toString().toUpperCase() == 'ACTIVE';
        final fundId = fund['id'];
        final userHolding = userHoldingsMap[fundId];
        if (isActive && userHolding != null && userHolding['units'] > 0) {
          _availableFunds.add({
            'id': fundId,
            'fundName': fund['fundName'] ?? 'Fund $fundId',
            'minimumRedemptionUnits': fund['minimumRedemptionUnits'] ?? 1000,
            'units': userHolding['units'],
            'marketValue': userHolding['marketValue'],
          });
        }
      }

      _investorAccounts = await ApiService.getInvestorAccounts();

      if (mounted) {
        setState(() {
          _availableBalance = totalBalance; // ✅ double
          _formattedBalance = _formatCurrency(totalBalance); // ✅ String
          if (_selectedFundId != null) {
            _unitPrice = _navMap[_selectedFundId] ?? _unitPrice;
          }
          _updateMinUnits();
          _filterAccountsByFund();
          _selectDefaultAccount();
        });
      }
    } catch (e) {
      print('Auto-refresh withdrawal error: $e');
    }
  }

  Future<void> _loadData() async {
    print('========== LOADING WITHDRAWAL DATA ==========');
    setState(() => _isDataLoading = true);

    try {
      _userData = await ApiService.getCurrentUser();
      _userName = _userData?['fullName'] ?? _userData?['full_name'] ?? 'User';

      _holdings = await ApiService.getHoldings();
      print('Holdings: ${_holdings.length}');

      final Map<int, Map<String, dynamic>> userHoldingsMap = {};
      for (var holding in _holdings) {
        final fundId = holding['fund']?['id'];
        if (fundId != null) {
          userHoldingsMap[fundId] = {
            'units': (holding['totalUnits'] ?? 0).toDouble(),
            'marketValue': (holding['marketValue'] ?? 0).toDouble(),
            'fundName': holding['fund']?['fundName'] ?? 'Unknown',
          };
        }
      }

      _navPrices = await ApiService.getNavPrices();

      // ✅ BUILD NAV MAP
      _navMap = {};
      for (var nav in _navPrices) {
        final fundId = nav['fund']?['id'];
        final controlStatus = nav['controlStatus'] ?? '';
        final navDate = nav['navDate'] ?? '';

        if (fundId != null && controlStatus == 'PUBLISHED') {
          final currentNav = (nav['navPerUnit'] ?? nav['nav'] ?? 0).toDouble();
          if (!_navMap.containsKey(fundId)) {
            _navMap[fundId] = currentNav;
            print(
              '📊 Added PUBLISHED NAV for fund $fundId: $currentNav on $navDate',
            );
          }
        }
      }

      // Fallback
      if (_navMap.isEmpty) {
        for (var nav in _navPrices) {
          final fundId = nav['fund']?['id'];
          final navValue = (nav['navPerUnit'] ?? nav['nav'] ?? 0).toDouble();
          if (fundId != null && navValue > 0) {
            _navMap[fundId] = navValue;
            print('📊 Fallback NAV for fund $fundId: $navValue');
          }
        }
      }

      final allFunds = await ApiService.getFunds();

      _availableFunds = [];
      for (var fund in allFunds) {
        final fundStatus = fund['fundStatus'] ?? '';
        final isActive = fundStatus.toString().toUpperCase() == 'ACTIVE';
        final fundId = fund['id'];
        final userHolding = userHoldingsMap[fundId];

        if (isActive && userHolding != null && userHolding['units'] > 0) {
          _availableFunds.add({
            'id': fundId,
            'fundName': fund['fundName'] ?? 'Fund $fundId',
            'minimumRedemptionUnits': fund['minimumRedemptionUnits'] ?? 1000,
            'units': userHolding['units'],
            'marketValue': userHolding['marketValue'],
          });
        }
      }

      // Fetch ALL investor accounts
      _investorAccounts = await ApiService.getInvestorAccounts();
      print('Investor accounts: ${_investorAccounts.length}');

      // Select first available fund
      if (_availableFunds.isNotEmpty && _selectedFundId == null) {
        _selectedFundId = _availableFunds[0]['id'];
        _currentMinUnits = _availableFunds[0]['minimumRedemptionUnits'] ?? 1000;
        _unitPrice = _navMap[_selectedFundId] ?? 0;
      }

      // ✅ Filter accounts by selected fund
      _filterAccountsByFund();

      // Select default account and fetch bank accounts
      _selectDefaultAccount();

      print('✅ Withdrawal data loaded');
      print('   Available funds: ${_availableFunds.length}');
      print('   Filtered accounts: ${_filteredAccounts.length}');
      print('   Bank accounts: ${_bankAccounts.length}');
      print('   NAV Price: $_unitPrice');
    } catch (e) {
      print('❌ Error loading withdrawal data: $e');
    } finally {
      if (mounted) setState(() => _isDataLoading = false);
    }
  }

  // ✅ Filter accounts by selected fund
  void _filterAccountsByFund() {
    if (_selectedFundId == null || _investorAccounts.isEmpty) {
      _filteredAccounts = [];
      return;
    }

    _filteredAccounts = _investorAccounts.where((account) {
      if (account is Map<String, dynamic>) {
        final accountFund = account['fund'];
        if (accountFund != null && accountFund is Map<String, dynamic>) {
          return accountFund['id'] == _selectedFundId;
        }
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

    if (_filteredAccounts.isEmpty) {
      print('⚠️ No fund-specific accounts, showing all');
      _filteredAccounts = List.from(_investorAccounts);
    }
  }

  // ✅ Select default account and fetch bank accounts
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
          _fetchBankAccounts(account);
          return;
        }
      }
    }

    // Fallback: first account
    if (_filteredAccounts.isNotEmpty &&
        _filteredAccounts[0] is Map<String, dynamic>) {
      _selectedAccountId = _filteredAccounts[0]['id'];
      _accountNumber = _filteredAccounts[0]['accountNumber'] ?? 'N/A';
      _fetchBankAccounts(_filteredAccounts[0]);
    }
  }

  Future<void> _fetchBankAccounts(Map<String, dynamic> account) async {
    int investorId = account['investor']?['id'];
    if (investorId == null) return;

    try {
      _investorData = await ApiService.getInvestor(investorId);
      _phoneNumber =
          _investorData?['mobileNumber'] ??
          _investorData?['phoneNumber'] ??
          'Not provided';

      _bankAccounts = await ApiService.getInvestorBankAccounts(investorId);
      if (_bankAccounts.isNotEmpty) {
        _selectedBankAccountId = _bankAccounts[0]['id'];
        _bankName = _bankAccounts[0]['bankName'] ?? 'Bank Account';
        _bankAccountNumber = _bankAccounts[0]['accountNumber'] ?? 'N/A';
      } else {
        _bankName = 'No bank account linked';
        _bankAccountNumber = 'Please add bank account';
      }
    } catch (e) {
      print('❌ Error fetching bank accounts: $e');
    }
  }

  void _onFundChanged(int? fundId) {
    if (fundId == null) return;

    setState(() {
      _selectedFundId = fundId;
      _updateMinUnits();
      _unitPrice = _navMap[fundId] ?? 0;

      final selectedFund = _availableFunds.firstWhere(
        (f) => f['id'] == fundId,
        orElse: () => null,
      );
      if (selectedFund != null) {
        _availableBalance = (selectedFund['marketValue'] ?? 0).toDouble();
        _formattedBalance = _formatCurrency(_availableBalance);
      }

      // ✅ Re-filter accounts when fund changes
      _filterAccountsByFund();
      _selectDefaultAccount();
    });
  }

  void _updateMinUnits() {
    if (_selectedFundId != null && _availableFunds.isNotEmpty) {
      final selectedFund = _availableFunds.firstWhere(
        (fund) => fund['id'] == _selectedFundId,
        orElse: () => null,
      );
      if (selectedFund != null) {
        _currentMinUnits = (selectedFund['minimumRedemptionUnits'] ?? 1000)
            .toDouble();
      }
    }
  }

  String _formatCurrency(dynamic value) {
    double num = value?.toDouble() ?? 0;
    return 'TZS ${num.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'GOOD MORNING';
    if (hour < 17) return 'GOOD AFTERNOON';
    return 'GOOD EVENING';
  }

  Future<void> _handleWithdrawal() async {
    if (_amountController.text.isEmpty) {
      _showError('Please enter withdrawal amount');
      return;
    }

    double amount = double.tryParse(_amountController.text) ?? 0;
    double minAmount = _currentMinUnits * _unitPrice;

    if (amount < minAmount) {
      _showError(
        'Minimum withdrawal is ${_formatCurrency(minAmount)} (${_currentMinUnits.toStringAsFixed(0)} units)',
      );
      return;
    }

    if (amount > _availableBalance) {
      _showError('Insufficient balance. Available: $_formattedBalance');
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

    // ✅ Check for incomplete investor details BEFORE submitting
    if (_bankName == 'No bank account linked' || _bankAccounts.isEmpty) {
      _showIncompleteProfileDialog(
        'Bank Account Required',
        'Please add a bank account to receive withdrawal funds.',
        Icons.account_balance_rounded,
      );
      return;
    }

    // Check for documents
    try {
      int investorId = _investorData?['id'] ?? 0;
      if (investorId > 0) {
        final documents = await ApiService.getInvestorDocuments(investorId);
        if (documents.isEmpty) {
          _showIncompleteProfileDialog(
            'KYC Documents Required',
            'Please upload required documents before making a withdrawal.',
            Icons.description_rounded,
          );
          return;
        }
      }
    } catch (e) {
      print('Could not verify documents: $e');
    }

    final withdrawalAmount = _amountController.text; // ✅ Save before clearing

    setState(() => _isLoading = true);

    try {
      final redemption = await ApiService.createRedemption(
        fundId: _selectedFundId!,
        investorAccountId: _selectedAccountId!,
        amount: amount,
        bankAccountId: _selectedBankAccountId,
      );

      print('✅ Redemption created: ID = ${redemption['id']}');

      try {
        await ApiService.approveRedemption(redemption['id']);
        print('✅ Redemption approved');
      } catch (e) {
        print('⚠️ Could not approve (might be auto-approved): $e');
      }

      if (mounted) {
        _amountController.clear();
        _showSuccessDialog(withdrawalAmount);
      }
    } catch (e) {
      _handleWithdrawalError(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showIncompleteProfileDialog(
    String title,
    String message,
    IconData icon,
  ) {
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
          child: Icon(icon, color: Colors.white, size: 40),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppTheme.textWhite,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(color: AppTheme.hintText, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: Colors.orange.shade300,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Go to Profile to complete your details',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange.shade300,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: AppTheme.hintText),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: AppTheme.hintText),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      // Navigate to profile
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.accentRed,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Go to Profile',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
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

  void _showSuccessDialog(String withdrawalAmount) {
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
              'Withdrawal Request Submitted',
              style: TextStyle(
                color: AppTheme.textWhite,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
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
                    'Amount',
                    style: TextStyle(fontSize: 11, color: AppTheme.hintText),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'TZS $withdrawalAmount',
                    style: const TextStyle(
                      color: AppTheme.accentRed,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Transaction may take up to 48 hours to process',
              style: TextStyle(color: AppTheme.hintText, fontSize: 12),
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

  void _handleWithdrawalError(String errorMessage) {
    print('❌ Withdrawal error: $errorMessage');
    if (errorMessage.contains('minimum') || errorMessage.contains('units')) {
      _showError(
        'Minimum withdrawal is ${_formatCurrency(_currentMinUnits * _unitPrice)}',
      );
    } else if (errorMessage.contains('exceed') ||
        errorMessage.contains('insufficient')) {
      _showError('Insufficient balance');
    } else if (errorMessage.contains('KYC')) {
      _showError('KYC verification required');
    } else {
      _showError('Withdrawal failed. Please try again.');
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
          'Withdrawal',
          style: TextStyle(
            color: AppTheme.textWhite,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: AppTheme.accentRed,
        backgroundColor: AppTheme.darkPurple,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGreetingCard(),
                const SizedBox(height: 24),
                _buildSectionLabel('SELECT FUND'),
                const SizedBox(height: 8),
                _buildFundSelector(),
                const SizedBox(height: 20),
                _buildSectionLabel('SELECT ACCOUNT'),
                const SizedBox(height: 8),
                _buildAccountDropdown(),
                const SizedBox(height: 24),
                _buildBalanceAndUnitPriceRow(),
                const SizedBox(height: 24),
                _buildSectionLabel('WITHDRAWAL AMOUNT (TZS)'),
                const SizedBox(height: 8),
                _buildAmountInput(),
                const SizedBox(height: 8),
                _buildMinMaxHint(),
                const SizedBox(height: 24),
                _buildReceiveMoneyCard(),
                const SizedBox(height: 32),
                _buildWithdrawButton(),
                const SizedBox(height: 16),
                _buildInfoText(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============ UI BUILDERS (unchanged except account dropdown uses _filteredAccounts) ============

  Widget _buildGreetingCard() {
    return MicroInteractions.glassShimmerCard(
      borderRadius: 20,
      baseColor: AppTheme.darkPurple,
      context: context,
      child: Container(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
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
              child: const Icon(
                Icons.account_balance_wallet_rounded,
                color: AppTheme.accentRed,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getGreeting(),
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.hintText,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _isDataLoading ? 'Loading...' : _userName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textWhite,
                      letterSpacing: -0.2,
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

  Widget _buildBalanceAndUnitPriceRow() {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.darkPurple,
                  AppTheme.darkPurple.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.05)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.accentRed.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.wallet_rounded,
                        color: AppTheme.accentRed,
                        size: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'AVAILABLE',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppTheme.hintText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _isDataLoading ? 'Loading...' : _formattedBalance,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textWhite,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.darkPurple,
                  AppTheme.darkPurple.withOpacity(0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withOpacity(0.05)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.show_chart_rounded,
                        color: Colors.blue,
                        size: 14,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'UNIT PRICE',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppTheme.hintText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  _isDataLoading
                      ? 'Loading...'
                      : 'TZS ${_unitPrice.toStringAsFixed(4)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textWhite,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Enter Amount in TZS',
          hintStyle: TextStyle(color: AppTheme.hintText, fontSize: 16),
          filled: true,
          fillColor: AppTheme.darkPurple,
          border: OutlineInputBorder(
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
          suffixIcon: _amountController.text.isNotEmpty && _unitPrice > 0
              ? Container(
                  margin: const EdgeInsets.all(8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.accentRed.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '≈ ${((double.tryParse(_amountController.text) ?? 0) / _unitPrice).toStringAsFixed(2)} units',
                    style: const TextStyle(
                      color: AppTheme.accentRed,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 18,
          ),
        ),
      ),
    );
  }

  Widget _buildMinMaxHint() {
    double minAmount = _currentMinUnits * _unitPrice;
    double maxUnits = _unitPrice > 0 ? _availableBalance / _unitPrice : 0;
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_rounded,
                size: 14,
                color: AppTheme.hintText,
              ),
              const SizedBox(width: 6),
              Text(
                'Min: ${_formatCurrency(minAmount)} • Max: ${_formatCurrency(_availableBalance)}',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.hintText,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 20),
            child: Text(
              '${_currentMinUnits.toStringAsFixed(0)} units min • ${maxUnits.toStringAsFixed(2)} units max',
              style: TextStyle(
                fontSize: 10,
                color: AppTheme.hintText.withOpacity(0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiveMoneyCard() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('RECEIVE MONEY THROUGH'),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppTheme.darkPurple,
                AppTheme.darkPurple.withOpacity(0.8),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.blue.withOpacity(0.15), Colors.transparent],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                ),
                child: const Icon(
                  Icons.account_balance_rounded,
                  color: Colors.blue,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isDataLoading
                          ? 'Loading...'
                          : (_bankAccountNumber != 'Please add bank account'
                                ? 'Bank - $_bankAccountNumber'
                                : 'No Bank Account Linked'),
                      style: const TextStyle(
                        color: AppTheme.textWhite,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isDataLoading ? 'Loading...' : _bankName,
                      style: TextStyle(
                        fontSize: 12,
                        color: _bankName == 'No bank account linked'
                            ? Colors.orange.shade300
                            : AppTheme.hintText,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWithdrawButton() {
    return MicroInteractions.hoverGlow(
      glowColor: AppTheme.accentRed,
      onTap: _isLoading ? () {} : _handleWithdrawal,
      child: MicroInteractions.rippleButton(
        borderRadius: BorderRadius.circular(16),
        onPressed: (_isLoading || _isDataLoading) ? null : _handleWithdrawal,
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
                        'WITHDRAW',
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

  Widget _buildInfoText() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.orange.withOpacity(0.1), Colors.transparent],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.orange.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.access_time_rounded,
              size: 14,
              color: Colors.orange.shade300,
            ),
            const SizedBox(width: 8),
            Text(
              'TRANSACTION MAY TAKE UP TO 48 HOURS',
              style: TextStyle(
                fontSize: 11,
                color: Colors.orange.shade300,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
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

  Widget _buildFundSelector() {
    if (_isDataLoading) return _buildLoadingPlaceholder('Loading funds...');
    if (_availableFunds.isEmpty)
      return _buildEmptyState(
        'No Funds Available',
        'You have no holdings to withdraw from.',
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
          items: _availableFunds
              .map(
                (fund) => DropdownMenuItem<int>(
                  value: fund['id'],
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.logout_rounded,
                          size: 14,
                          color: Colors.red,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fund['fundName'],
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Min: ${(fund['minimumRedemptionUnits'] ?? 1000).toStringAsFixed(0)} units',
                              style: TextStyle(
                                fontSize: 10,
                                color: AppTheme.hintText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
          onChanged: _onFundChanged,
        ),
      ),
    );
  }

  // ✅ Account dropdown now uses _filteredAccounts
  Widget _buildAccountDropdown() {
    if (_isDataLoading) return _buildLoadingPlaceholder('Loading accounts...');
    if (_filteredAccounts.isEmpty)
      return _buildEmptyState(
        'No accounts for this fund',
        'Select a different fund.',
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
          items: _filteredAccounts
              .map(
                (account) => DropdownMenuItem<int>(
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
                          account['accountNumber'] ??
                              'Account ${account['id']}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
          onChanged: (value) {
            setState(() {
              _selectedAccountId = value;
              final selectedAccount = _filteredAccounts.firstWhere(
                (acc) => acc['id'] == value,
                orElse: () => null,
              );
              if (selectedAccount != null) {
                _accountNumber = selectedAccount['accountNumber'] ?? 'N/A';
                _fetchBankAccounts(selectedAccount);
              }
            });
          },
        ),
      ),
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
}
