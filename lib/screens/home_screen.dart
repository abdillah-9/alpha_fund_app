import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/micro_interactions.dart';
import '../services/api_service.dart';
import 'portfolio_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'deposit_fund_screen.dart';
import 'unit_price_screen.dart';
import 'withdrawal_screen.dart';
import 'transfer_fund_screen.dart';
import 'all_transactions_screen.dart';
import 'dart:convert';

// =============================================
// HOME SCREEN
// =============================================
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  int _selectedIndex = 0;
  late AnimationController _listAnimationController;

  final List<Widget> _screens = [
    const HomeContent(),
    const PortfolioScreen(),
    const ProfileScreen(),
    const SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _listAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
  }

  @override
  void dispose() {
    _listAnimationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryPurple,
      body: _screens[_selectedIndex],
      bottomNavigationBar: _buildPremiumBottomNav(),
    );
  }

  Widget _buildPremiumBottomNav() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppTheme.primaryPurple.withOpacity(0.8),
            AppTheme.primaryPurple,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.home_rounded, 'Home', 0),
              _buildNavItem(Icons.pie_chart_rounded, 'Portfolio', 1),
              _buildNavItem(Icons.person_rounded, 'Profile', 2),
              _buildNavItem(Icons.settings_rounded, 'Settings', 3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    final isSelected = _selectedIndex == index;

    return MicroInteractions.rippleButton(
      borderRadius: BorderRadius.circular(30),
      splashColor: AppTheme.accentRed.withOpacity(0.2),
      onPressed: () {
        setState(() {
          _selectedIndex = index;
        });
        _listAnimationController.reset();
        _listAnimationController.forward();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  colors: [
                    AppTheme.accentRed.withOpacity(0.2),
                    Colors.transparent,
                  ],
                )
              : null,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppTheme.accentRed.withOpacity(0.4),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                icon,
                color: isSelected
                    ? AppTheme.accentRed
                    : AppTheme.textWhite.withOpacity(0.6),
                size: 24,
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                color: isSelected
                    ? AppTheme.accentRed
                    : AppTheme.textWhite.withOpacity(0.6),
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                letterSpacing: 0.5,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================
// HOME CONTENT WITH API INTEGRATION
// =============================================

class HomeContent extends StatefulWidget {
  const HomeContent({super.key});

  @override
  State<HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<HomeContent>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  // Data state
  bool _isLoading = true;

  // Fund selector
  int? _selectedFundId;
  List<dynamic> _availableFunds = [];
  List<dynamic> _allHoldings = [];
  List<dynamic> _allTransactions = [];

  // Display values
  String _userName = 'Loading...';
  String _totalBalance = '0';
  String _totalUnits = '0';
  String _capitalGain = '0';
  String _fundName = 'All Funds';
  List<dynamic> _transactions = [];

  // @override
  // void initState() {
  //   super.initState();
  //   _animationController = AnimationController(
  //     duration: const Duration(milliseconds: 1000),
  //     vsync: this,
  //   );

  //   _fadeAnimation = CurvedAnimation(
  //     parent: _animationController,
  //     curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
  //   );

  //   _slideAnimation =
  //       Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
  //         CurvedAnimation(
  //           parent: _animationController,
  //           curve: const Interval(0.0, 0.8, curve: Curves.easeOutCubic),
  //         ),
  //       );

  //   _animationController.forward();
  //   _loadData();
  // }

  // @override
  // void dispose() {
  //   _animationController.dispose();
  //   super.dispose();
  // }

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
        Tween<Offset>(begin: const Offset(0, 0.1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: const Interval(0.0, 0.8, curve: Curves.easeOutCubic),
          ),
        );

    _animationController.forward();
    _loadData();

    // ✅ Subscribe to auto-refresh - HERE in _HomeContentState
    ApiService.addListener(_onAutoRefresh);
  }

  @override
  void dispose() {
    // ✅ Unsubscribe - HERE in _HomeContentState
    ApiService.removeListener(_onAutoRefresh);
    _animationController.dispose();
    super.dispose();
  }

  // ✅ This goes inside _HomeContentState
  Future<void> _onAutoRefresh() async {
    try {
      _allHoldings = await ApiService.getHoldings();
      _allTransactions = await ApiService.getUnitLedger(limit: 100);
      if (mounted) {
        setState(() {
          _loadFilteredData();
          _filterTransactions();
        });
      }
    } catch (e) {
      print('Auto-refresh error: $e');
    }
  }

  Future<void> _loadData() async {
    print('========== LOADING HOME SCREEN DATA ==========');
    setState(() {
      _isLoading = true;
    });

    try {
      final userData = await ApiService.getCurrentUser();
      _userName = userData['fullName'] ?? userData['full_name'] ?? 'User';
      print('User name: $_userName');

      _allHoldings = await ApiService.getHoldings();
      print('Holdings list length: ${_allHoldings.length}');
      // ✅ DEBUG: See holding data structure
      if (_allHoldings.isNotEmpty) {
        print('🔍 DEBUG: First holding raw data:');
        print(jsonEncode(_allHoldings[0]));
        final h = _allHoldings[0];
        print('   All holding keys: ${h.keys.toList()}');
        print('   marketValue: ${h['marketValue']}');
        print('   averageCost: ${h['averageCost']}');
        print('   totalCost: ${h['totalCost']}');
        print('   bookCost: ${h['bookCost']}');
        print('   costBasis: ${h['costBasis']}');
        print('   totalUnits: ${h['totalUnits']}');
        print('   navPerUnit: ${h['navPerUnit']}');
        print('   navPrice: ${h['navPrice']}');
        print('   currentPrice: ${h['currentPrice']}');
      }

      final allFunds = await ApiService.getFunds();
      print('All funds from API: ${allFunds.length}');

      _availableFunds = [];
      _availableFunds.add({'id': null, 'fundName': 'All Funds'});

      for (var fund in allFunds) {
        final fundStatus = fund['fundStatus'] ?? '';
        final isActive = fundStatus.toString().toUpperCase() == 'ACTIVE';
        if (isActive) {
          _availableFunds.add({
            'id': fund['id'],
            'fundName': fund['fundName'] ?? 'Fund ${fund['id']}',
          });
        }
      }

      if (_availableFunds.isNotEmpty && _selectedFundId == null) {
        _selectedFundId = _availableFunds[0]['id'];
      }

      // _allTransactions = await ApiService.getUnitLedger(limit: 100);
      // print('All Transactions: ${_allTransactions.length}');

      _allTransactions = await ApiService.getUnitLedger(limit: 100);
      print('All Transactions: ${_allTransactions.length}');

      // ✅ DEBUG: See what fields backend returns
      if (_allTransactions.isNotEmpty) {
        print('🔍 DEBUG: First transaction raw data:');
        print(jsonEncode(_allTransactions[0]));
        final t = _allTransactions[0];
        print('   transactionDate: ${t['transactionDate']}');
        print('   createdAt: ${t['createdAt']}');
        print('   createdDate: ${t['createdDate']}');
        print('   processedAt: ${t['processedAt']}');
        print('   subscriptionDate: ${t['subscription']?['subscriptionDate']}');
        print('   redemptionDate: ${t['redemption']?['redemptionDate']}');
        print('   transferDate: ${t['transferDate']}');
        print('   tradeDate: ${t['tradeDate']}');
        print('   dealingDate: ${t['dealingDate']}');
        print('   All keys: ${t.keys.toList()}');
      }

      _loadFilteredData();
      _filterTransactions();

      print('✅ Home screen data loaded successfully!');
    } catch (e) {
      print('❌ Error loading home screen data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _loadFilteredData() {
    final filteredHoldings = _selectedFundId == null
        ? _allHoldings
        : _allHoldings
              .where((h) => h['fund']?['id'] == _selectedFundId)
              .toList();

    double totalBalance = 0;
    double totalUnits = 0;
    double totalMarketValue = 0;
    double totalCostBasis = 0;

    if (_selectedFundId == null) {
      _fundName = 'All Funds';
    } else {
      final selectedFund = _availableFunds.firstWhere(
        (f) => f['id'] == _selectedFundId,
        orElse: () => null,
      );
      _fundName = selectedFund?['fundName'] ?? 'Selected Fund';
    }

    for (var holding in filteredHoldings) {
      double marketValue = (holding['marketValue'] ?? 0).toDouble();
      double units = (holding['totalUnits'] ?? 0).toDouble();
      double avgCost = (holding['averageCost'] ?? 0).toDouble();

      totalBalance += marketValue;
      totalUnits += units;
      totalMarketValue += marketValue;
      totalCostBasis += (avgCost * units);
    }

    _totalBalance = _formatCurrency(totalBalance);
    _totalUnits = _formatNumber(totalUnits);

    if (totalCostBasis > 0) {
      double capitalGainPercent =
          ((totalMarketValue - totalCostBasis) / totalCostBasis) * 100;
      _capitalGain = _formatPercentage(capitalGainPercent);
    } else {
      _capitalGain = _formatPercentage(0);
    }
  }

  void _filterTransactions() {
    print('Filtering transactions for fund ID: $_selectedFundId');
    print('Total transactions: ${_allTransactions.length}');

    if (_selectedFundId == null) {
      _transactions = _allTransactions.take(5).toList();
      print('Showing all transactions: ${_transactions.length}');
    } else {
      // Filter by fund ID from account.fund.id
      final filtered = _allTransactions.where((t) {
        // Try multiple possible locations for fund ID
        final fundId =
            t['account']?['fund']?['id'] ??
            t['subscription']?['fund']?['id'] ??
            t['redemption']?['fund']?['id'];

        print(
          'Transaction fund ID: $fundId, Selected: $_selectedFundId, Match: ${fundId == _selectedFundId}',
        );
        return fundId == _selectedFundId;
      }).toList();

      print(
        'Filtered transactions for fund $_selectedFundId: ${filtered.length}',
      );
      _transactions = filtered.take(5).toList();
    }
    if (mounted) setState(() {});
  }

  String _formatCurrency(dynamic value) {
    double num = value?.toDouble() ?? 0;
    return 'TZS ${num.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  String _formatNumber(dynamic value) {
    double num = value?.toDouble() ?? 0;
    return num.toStringAsFixed(2);
  }

  String _formatPercentage(dynamic value) {
    double num = value?.toDouble() ?? 0;
    return '${num > 0 ? '+' : ''}${num.toStringAsFixed(1)}%';
  }

  String _formatTransactionType(String? type) {
    switch (type) {
      case 'SUBSCRIPTION':
        return 'Deposit';
      case 'REDEMPTION':
        return 'Withdrawal';
      default:
        return type ?? 'Transaction';
    }
  }

  String _formatTransactionAmount(Map<String, dynamic> transaction) {
    double amount = (transaction['amount'] ?? 0).toDouble();
    String type = transaction['type'] ?? '';
    if (type == 'SUBSCRIPTION') {
      return '+ ${_formatCurrency(amount)}';
    } else if (type == 'REDEMPTION') {
      return '- ${_formatCurrency(amount)}';
    }
    return _formatCurrency(amount);
  }

  Color _getTransactionColor(Map<String, dynamic> transaction) {
    String type = transaction['type'] ?? '';
    if (type == 'SUBSCRIPTION') return Colors.green;
    if (type == 'REDEMPTION') return Colors.red;
    return Colors.blue;
  }

  IconData _getTransactionIcon(Map<String, dynamic> transaction) {
    String type = transaction['type'] ?? '';
    if (type == 'SUBSCRIPTION') return Icons.arrow_downward_rounded;
    if (type == 'REDEMPTION') return Icons.arrow_upward_rounded;
    return Icons.trending_up_rounded;
  }

  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'Unknown';
    try {
      final date = DateTime.parse(dateString);
      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays == 0) {
        return 'Today, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
      } else if (difference.inDays == 1) {
        return 'Yesterday, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
      } else {
        return '${date.day}/${date.month}/${date.year}, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
      }
    } catch (e) {
      return dateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: SlideTransition(
          position: _slideAnimation,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 16),
                _buildFundSelector(),
                const SizedBox(height: 16),
                _buildPremiumBalanceCard(),
                const SizedBox(height: 24),
                _buildActionButtons(),
                const SizedBox(height: 32),
                _buildRecentTransactionsHeader(),
                _buildTransactionsList(),
                const SizedBox(height: 24),
                _buildMarketInsights(),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFundSelector() {
    if (_isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.darkPurple,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: const Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: AppTheme.accentRed,
                  strokeWidth: 2,
                ),
              ),
              SizedBox(width: 12),
              Text('Loading funds...', style: TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      );
    }

    if (_availableFunds.isEmpty || _availableFunds.length == 1) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.darkPurple,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withOpacity(0.1)),
          ),
          child: const Row(
            children: [
              Icon(Icons.info_outline, color: Colors.orange, size: 20),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No active funds available',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: AppTheme.darkPurple,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<int?>(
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
              final fundName = fund['fundName'] ?? 'Unknown Fund';
              return DropdownMenuItem<int?>(
                value: fundId,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: fundId == null
                            ? Colors.purple.withOpacity(0.1)
                            : Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        fundId == null
                            ? Icons.percent_rounded
                            : Icons.trending_up_rounded,
                        size: 14,
                        color: fundId == null
                            ? Colors.purple.shade300
                            : Colors.green.shade300,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(fundName, overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (value) {
              setState(() {
                _selectedFundId = value;
                _loadFilteredData();
                _filterTransactions();
              });
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MicroInteractions.floatingAnimation(
            amplitude: 3,
            duration: const Duration(milliseconds: 3000),
            child: const Text(
              'WELCOME BACK,',
              style: TextStyle(
                fontSize: 13,
                color: AppTheme.textLight,
                letterSpacing: 2,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _userName,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textWhite,
                    letterSpacing: -0.5,
                  ),
                ),
                MicroInteractions.hoverGlow(
                  glowColor: AppTheme.accentRed,
                  onTap: () {},
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppTheme.darkPurple,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.notifications_outlined,
                      color: AppTheme.textWhite,
                      size: 22,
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

  Widget _buildPremiumBalanceCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: MicroInteractions.glassShimmerCard(
        borderRadius: 24,
        baseColor: const Color(0xFF1a237e),
        context: context,
        child: MicroInteractions.breathingContainer(
          duration: const Duration(milliseconds: 4000),
          child: Container(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.2),
                            width: 1,
                          ),
                        ),
                        child: Text(
                          _fundName,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      MicroInteractions.pulseIndicator(
                        pulseColor: AppTheme.accentRed,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppTheme.accentRed,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'TOTAL BALANCE',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _isLoading ? 'Loading...' : _totalBalance,
                  style: const TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      _buildBalanceDetail(
                        label: 'CAPITAL GAIN',
                        value: _isLoading ? '...' : _capitalGain,
                        icon: Icons.trending_up_rounded,
                        color: _capitalGain.startsWith('+')
                            ? Colors.green.shade300
                            : Colors.red.shade300,
                      ),
                      Container(
                        width: 1,
                        height: 40,
                        color: Colors.white.withOpacity(0.2),
                      ),
                      _buildBalanceDetail(
                        label: 'UNITS HELD',
                        value: _isLoading ? '...' : _totalUnits,
                        icon: Icons.pie_chart_outline_rounded,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBalanceDetail({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Flexible(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: [
              Icon(icon, size: 14, color: color.withOpacity(0.8)),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withOpacity(0.7),
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    final actions = [
      _ActionItem(
        icon: Icons.add_circle_outline_rounded,
        label: 'Deposit',
        subtitle: 'Add funds',
        color: Colors.green,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => DepositFundScreen()),
        ),
      ),
      _ActionItem(
        icon: Icons.trending_up_rounded,
        label: 'Unit Prices',
        subtitle: 'Market valuations',
        color: Colors.blue,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const UnitPricesScreen()),
        ),
      ),
      _ActionItem(
        icon: Icons.swap_horiz_rounded,
        label: 'Transfers',
        subtitle: 'Move assets',
        color: Colors.orange,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const TransferFundScreen()),
        ),
      ),
      _ActionItem(
        icon: Icons.logout_rounded,
        label: 'Withdrawal',
        subtitle: 'Payout to bank',
        color: Colors.red,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const WithdrawalScreen()),
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: actions.map((action) {
              return SizedBox(
                width: (constraints.maxWidth - 36) / 2,
                child: _buildActionButton(action),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  Widget _buildActionButton(_ActionItem action) {
    return MicroInteractions.hoverGlow(
      glowColor: action.color,
      onTap: action.onTap,
      child: MicroInteractions.rippleButton(
        borderRadius: BorderRadius.circular(20),
        splashColor: action.color.withOpacity(0.2),
        onPressed: action.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppTheme.darkPurple,
                AppTheme.darkPurple.withOpacity(0.7),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
          ),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      action.color.withOpacity(0.2),
                      action.color.withOpacity(0.05),
                    ],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: action.color.withOpacity(0.3),
                    width: 1.5,
                  ),
                ),
                child: Icon(action.icon, size: 28, color: action.color),
              ),
              const SizedBox(height: 12),
              Text(
                action.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                action.subtitle,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade400),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentTransactionsHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 8,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Recent Transactions',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  height: 3,
                  width: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.accentRed,
                        AppTheme.accentRed.withOpacity(0.3),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
            MicroInteractions.rippleButton(
              borderRadius: BorderRadius.circular(20),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AllTransactionsScreen(
                      selectedFundId: _selectedFundId,
                      selectedFundName: _fundName,
                    ),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.white.withOpacity(0.2),
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'VIEW ALL',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionsList() {
    if (_isLoading) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppTheme.darkPurple,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Center(
          child: Column(
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 12),
              Text(
                'Loading transactions...',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
      );
    }

    if (_transactions.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppTheme.darkPurple,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Center(
          child: Text(
            'No transactions yet',
            style: TextStyle(color: Colors.white70),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: AppTheme.darkPurple,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
      ),
      child: Column(
        children: _transactions.asMap().entries.map((entry) {
          final transaction = entry.value;
          final type = _formatTransactionType(transaction['type']);
          final amount = _formatTransactionAmount(transaction);
          final color = _getTransactionColor(transaction);
          final icon = _getTransactionIcon(transaction);
          String dateStr =
              transaction['createdAt'] ?? transaction['transactionDate'] ?? '';
          final time = _formatDate(dateStr);

          return Column(
            children: [
              if (entry.key > 0)
                Divider(
                  height: 1,
                  color: Colors.white.withOpacity(0.05),
                  indent: 70,
                ),
              _buildTransactionItem(
                icon: icon,
                title: type,
                time: time,
                amount: amount,
                status: transaction['status'] ?? 'COMPLETED',
                color: color,
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTransactionItem({
    required IconData icon,
    required String title,
    required String time,
    required String amount,
    required String status,
    required Color color,
  }) {
    return MicroInteractions.rippleButton(
      borderRadius: BorderRadius.circular(0),
      onPressed: () {},
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 8,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 16,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          color.withOpacity(0.2),
                          color.withOpacity(0.05),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: color.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        time,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    amount,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      status,
                      style: TextStyle(
                        fontSize: 9,
                        color: color,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMarketInsights() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Market Insights',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          MicroInteractions.animatedGradientBorder(
            colors: const [
              Color(0xFF4A90E2),
              Color(0xFF50E3C2),
              Color(0xFF4A90E2),
            ],
            borderWidth: 2,
            borderRadius: 20,
            duration: const Duration(milliseconds: 4000),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.darkPurple,
                    AppTheme.primaryPurple.withOpacity(0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Container(
                        width: 3,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF4A90E2), Color(0xFF50E3C2)],
                          ),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alpha High-Growth Sector',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Q3 2024 Projections',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Economic stabilization in regional markets suggests a 4.2% uplift in bond yields over the next quarter.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionItem {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  _ActionItem({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });
}

// class _ActionItem {
//   final IconData icon;
//   final String label;
//   final String subtitle;
//   final Color color;
//   final VoidCallback onTap;

//   _ActionItem({
//     required this.icon,
//     required this.label,
//     required this.subtitle,
//     required this.color,
//     required this.onTap,
//   });
// }
