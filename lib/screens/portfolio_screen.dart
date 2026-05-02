import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/micro_interactions.dart';
import '../services/api_service.dart';
import 'fund_details_screen.dart';
import 'deposit_fund_screen.dart';

class PortfolioScreen extends StatefulWidget {
  const PortfolioScreen({super.key});

  @override
  State<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  bool _isRefreshing = false;

  bool _isLoading = true;

  int? _selectedFundId;
  List<dynamic> _availableFunds = [];
  List<dynamic> _allHoldings = [];
  List<dynamic> _allNavHistory = [];

  Map<String, dynamic>? _holdingsData;
  List<dynamic> _transactions = [];
  List<dynamic> _funds = [];

  List<ChartDataPoint> _chartDataPoints = [];
  List<AllocationItem> _allocationItems = [];

  String _totalValue = '0';
  String _totalUnits = '0';
  String _profitLoss = '0';
  String _fundName = 'All Funds';
  String _navPrice = '0';
  String _totalSubscriptions = '0';
  String _profitLossAmount = '0';
  bool _isProfitPositive = true;

  String _fullName = '';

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
    ApiService.addListener(_onAutoRefresh);
  }

  @override
  void dispose() {
    ApiService.removeListener(_onAutoRefresh);
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _onAutoRefresh() async {
    try {
      _allHoldings = await ApiService.getHoldings();
      _allNavHistory = await ApiService.getNavPriceHistory(days: 365);
      if (mounted) {
        setState(() {
          _loadFilteredData();
          _updateChartAndAllocation();
        });
      }
      //await _fetchLatestNav();
    } catch (e) {
      print('Auto-refresh portfolio error: $e');
    }
  }

  Future<void> _loadData() async {
    print('========== LOADING PORTFOLIO DATA ==========');
    setState(() => _isLoading = true);

    try {
      final userData = await ApiService.getCurrentUser();
      _fullName = userData?['fullName'] ?? userData?['full_name'] ?? '';

      _allHoldings = await ApiService.getHoldings();
      print('Holdings list length: ${_allHoldings.length}');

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

      _allNavHistory = await ApiService.getNavPriceHistory(days: 365);
      print('NAV history length: ${_allNavHistory.length}');

      final portfolioPositions = await ApiService.getPortfolioPositions();
      print('Portfolio positions: ${portfolioPositions.length}');

      _loadFilteredData();
      _updateChartAndAllocation();

      _transactions = await ApiService.getUnitLedger(limit: 3);
      _funds = await ApiService.getFunds();

      await _fetchLatestNav();

      print('✅ Portfolio data loaded successfully!');
    } catch (e) {
      print('❌ Error loading portfolio data: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _fetchLatestNav() async {
    if (_selectedFundId == null) return;
    try {
      final navPrices = await ApiService.getNavPrices();
      for (var nav in navPrices) {
        if (nav['fund']?['id'] == _selectedFundId) {
          final latestNav = (nav['navPerUnit'] ?? nav['nav'] ?? 0).toDouble();
          final formattedNav = _formatNumber(latestNav);
          // ✅ Only update if actually different
          if (latestNav > 0 && formattedNav != _navPrice && mounted) {
            setState(() {
              _navPrice = formattedNav;
            });
          }
          break;
        }
      }
    } catch (e) {
      print('Failed to fetch latest NAV: $e');
    }
  }

  void _loadFilteredData() {
    final filteredHoldings = _selectedFundId == null
        ? _allHoldings
        : _allHoldings
              .where((h) => h['fund']?['id'] == _selectedFundId)
              .toList();

    double totalMarketValue = 0;
    double totalUnitsValue = 0;
    double totalCostBasis = 0;
    double totalSubscriptionsValue = 0;
    double currentNavPrice = 0;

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
      double units = (holding['totalUnits'] ?? 0).toDouble();
      double avgCost = (holding['averageCost'] ?? 0).toDouble();
      double marketValue = (holding['marketValue'] ?? 0).toDouble();

      totalMarketValue += marketValue;
      totalUnitsValue += units;
      totalCostBasis += avgCost * units;
      totalSubscriptionsValue += totalCostBasis;

      if (holding['fund'] != null && _selectedFundId != null) {
        currentNavPrice = (holding['navPrice'] ?? 0).toDouble();
      }
    }

    // if (_selectedFundId != null && filteredHoldings.isNotEmpty) {
    //   _navPrice = _formatNumber(filteredHoldings[0]['navPrice'] ?? 0);
    // } else {
    //   _navPrice = 'N/A';
    // }
    // ✅ Only set N/A if no fund selected
    if (_selectedFundId == null) {
      _navPrice = 'N/A';
    }

    _totalValue = _formatCurrency(totalMarketValue);
    _totalUnits = _formatNumber(totalUnitsValue);
    _totalSubscriptions = _formatCurrency(totalCostBasis);

    double profitLossAmount = totalMarketValue - totalCostBasis;
    _profitLossAmount = _formatCurrency(profitLossAmount.abs());
    _isProfitPositive = profitLossAmount >= 0;

    if (totalCostBasis > 0) {
      double profitLossPercent = (profitLossAmount / totalCostBasis) * 100;
      _profitLoss =
          '${profitLossAmount >= 0 ? '+' : ''}${profitLossPercent.toStringAsFixed(1)}%';
    } else {
      _profitLoss = '0%';
    }
  }

  void _updateChartAndAllocation() {
    if (_selectedFundId == null) {
      _chartDataPoints = [];
    } else {
      final filteredNavHistory = _allNavHistory.where((nav) {
        return nav['fund']?['id'] == _selectedFundId;
      }).toList();

      _chartDataPoints = PortfolioDataHelper.extractChartData(
        filteredNavHistory,
      );
    }

    _allocationItems = PortfolioDataHelper.getDefaultAllocation();
  }

  Future<void> _handleRefresh() async {
    setState(() => _isRefreshing = true);
    await _loadData();
    setState(() => _isRefreshing = false);
  }

  String _formatCurrency(dynamic value) {
    double num = value?.toDouble() ?? 0;
    return 'TZS ${num.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  String _formatNumber(dynamic value) {
    double num = value?.toDouble() ?? 0;
    String formatted = num.toStringAsFixed(6);
    // ✅ Remove trailing zeros after decimal, but keep at least one digit after decimal
    formatted = formatted.replaceAll(
      RegExp(r'0+$'),
      '',
    ); // Remove trailing zeros
    formatted = formatted.replaceAll(RegExp(r'\.$'), ''); // Remove trailing dot
    return formatted;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryPurple,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _handleRefresh,
          color: AppTheme.accentRed,
          backgroundColor: AppTheme.darkPurple,
          child: FadeTransition(
            opacity: _fadeAnimation,
            child: SlideTransition(
              position: _slideAnimation,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildPremiumHeader(),
                      const SizedBox(height: 16),
                      _buildFundSelector(),
                      const SizedBox(height: 20),
                      _buildAnimatedDivider(),
                      const SizedBox(height: 20),
                      _buildPremiumFundCard(),
                      const SizedBox(height: 24),
                      _buildAnimatedStatsGrid(),
                      const SizedBox(height: 24),
                      _buildPremiumChartCard(),
                      const SizedBox(height: 24),
                      _buildPremiumAllocationCard(),
                      const SizedBox(height: 24),
                      _buildPremiumGoalsSection(),
                      const SizedBox(height: 40),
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

  Widget _buildFundSelector() {
    if (_isLoading || _availableFunds.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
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
                _updateChartAndAllocation();
              });
              _fetchLatestNav();
            },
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
          Row(
            children: [
              MicroInteractions.pulseIndicator(
                pulseColor: AppTheme.accentRed.withOpacity(0.3),
                isPulsing: true,
                child: Container(
                  width: 60,
                  height: 60,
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
                      Center(
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withOpacity(0.15),
                              width: 1,
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: Text(
                          _isLoading
                              ? '?'
                              : (_fullName.isNotEmpty
                                    ? _fullName[0].toUpperCase()
                                    : 'A'),
                          style: TextStyle(
                            color: AppTheme.textWhite,
                            fontSize: 28,
                            fontWeight: FontWeight.w600,
                            shadows: [
                              Shadow(
                                color: Colors.black.withOpacity(0.5),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                              Shadow(
                                color: const Color(0xFFD4AF37).withOpacity(0.8),
                                blurRadius: 12,
                              ),
                            ],
                            letterSpacing: -0.5,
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
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MicroInteractions.floatingAnimation(
                    amplitude: 2,
                    duration: const Duration(milliseconds: 2500),
                    child: const Text(
                      'EXECUTIVE PORTFOLIO',
                      style: TextStyle(
                        color: AppTheme.textWhite,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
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
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          size: 12,
                          color: AppTheme.accentRed,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Alpha Capital Member',
                          style: TextStyle(
                            color: AppTheme.accentRed,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          MicroInteractions.hoverGlow(
            glowColor: AppTheme.accentRed,
            onTap: () {
              MicroInteractions.showPremiumSnackbar(
                context: context,
                message: 'No new notifications',
                backgroundColor: AppTheme.darkPurple,
                icon: Icons.notifications_none_rounded,
              );
            },
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.darkPurple,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withOpacity(0.1),
                  width: 1,
                ),
              ),
              child: Stack(
                children: [
                  const Icon(
                    Icons.notifications_none_rounded,
                    size: 22,
                    color: AppTheme.textWhite,
                  ),
                  Positioned(
                    right: 2,
                    top: 2,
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
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedDivider() {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 800),
      builder: (context, value, child) {
        return Container(
          height: 1,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Colors.transparent,
                AppTheme.accentRed.withOpacity(0.5 * value),
                AppTheme.accentRed.withOpacity(0.3 * value),
                Colors.transparent,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPremiumFundCard() {
    String displayValue = _totalValue;
    if (displayValue.contains('TZS ')) {
      displayValue = displayValue.substring(4);
    }

    final isAllFundsSelected = _selectedFundId == null;
    final selectedFundIdForDetails = _selectedFundId ?? 1;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1a237e),
            const Color(0xFF0d47a1).withOpacity(0.8),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1a237e).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: Colors.white.withOpacity(0.1), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                  _fundName.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              MicroInteractions.pulseIndicator(
                pulseColor: Colors.green.shade300,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.green.shade300,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  _isLoading ? 'Loading...' : displayValue,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: -0.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'TZS',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withOpacity(0.7),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  (_isProfitPositive ? Colors.green : Colors.red).shade300
                      .withOpacity(0.2),
                  Colors.transparent,
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (_isProfitPositive ? Colors.green : Colors.red).shade300
                    .withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _isProfitPositive
                      ? Icons.trending_up_rounded
                      : Icons.trending_down_rounded,
                  size: 16,
                  color: _isProfitPositive ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 6),
                Text(
                  _profitLoss,
                  style: TextStyle(
                    fontSize: 13,
                    color: _isProfitPositive
                        ? Colors.green.shade300
                        : Colors.red.shade300,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '($_profitLossAmount)',
                  style: TextStyle(
                    fontSize: 11,
                    color: _isProfitPositive
                        ? Colors.green.shade300
                        : Colors.red.shade300,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Opacity(
                  opacity: isAllFundsSelected ? 0.5 : 1.0,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: isAllFundsSelected
                          ? null
                          : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => FundDetailsScreen(
                                    fundId: selectedFundIdForDetails,
                                  ),
                                ),
                              );
                            },
                      borderRadius: BorderRadius.circular(12),
                      child: Ink(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.white.withOpacity(
                              isAllFundsSelected ? 0.1 : 0.3,
                            ),
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Center(
                            child: Text(
                              'Details',
                              style: TextStyle(
                                color: isAllFundsSelected
                                    ? Colors.white.withOpacity(0.4)
                                    : Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const DepositFundScreen(),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.accentRed, Colors.orange],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.accentRed.withOpacity(0.4),
                            blurRadius: 15,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Text(
                          'Invest Now',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (isAllFundsSelected)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 14,
                      color: Colors.orange.shade300,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Select a specific fund to view detailed information',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.orange.shade300,
                        ),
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

  Widget _buildAnimatedStatsGrid() {
    final stats = [
      _StatItem(
        'TOTAL UNITS',
        _totalUnits,
        Icons.pie_chart_rounded,
        Colors.blue,
      ),
      _StatItem(
        'NAV PRICE',
        _navPrice == 'N/A' ? 'N/A' : '$_navPrice TZS',
        Icons.trending_up_rounded,
        Colors.green,
      ),
      _StatItem(
        'TOTAL\nINVESTED',
        _totalSubscriptions,
        Icons.savings_rounded,
        Colors.orange,
      ),
      _StatItem(
        'PROFIT/LOSS',
        _profitLoss,
        _isProfitPositive
            ? Icons.arrow_upward_rounded
            : Icons.arrow_downward_rounded,
        _isProfitPositive ? Colors.green : Colors.red,
        valueColor: _isProfitPositive ? Colors.green : Colors.red,
      ),
    ];

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _buildStatCard(stats[0])),
            const SizedBox(width: 12),
            Expanded(child: _buildStatCard(stats[1])),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _buildStatCard(stats[2])),
            const SizedBox(width: 12),
            Expanded(child: _buildStatCard(stats[3])),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard(_StatItem stat) {
    return MicroInteractions.hoverGlow(
      glowColor: stat.color.withOpacity(0.2),
      onTap: () {},
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.darkPurple, AppTheme.darkPurple.withOpacity(0.7)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: stat.color.withOpacity(0.2), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: stat.color.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(stat.icon, size: 14, color: stat.color),
                ),
                const SizedBox(width: 8),
                Text(
                  stat.title,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withOpacity(0.6),
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              _isLoading ? 'Loading...' : stat.value,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: stat.valueColor ?? Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPremiumChartCard() {
    final hasValidData =
        _chartDataPoints.isNotEmpty &&
        _chartDataPoints.any((point) => point.value > 0);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.darkPurple, AppTheme.darkPurple.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'NAV Performance',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.accentRed.withOpacity(0.2),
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
                  children: [
                    Icon(
                      Icons.circle_rounded,
                      size: 8,
                      color: AppTheme.accentRed,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _fundName,
                      style: TextStyle(
                        fontSize: 10,
                        color: AppTheme.accentRed,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Net Asset Value (NAV) per unit over time',
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            height: 200,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.03),
              borderRadius: BorderRadius.circular(16),
            ),
            child: !hasValidData
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.show_chart_rounded,
                            size: 48,
                            color: Colors.white.withOpacity(0.3),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No NAV Data Available',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _selectedFundId == null
                              ? 'Select a specific fund to view NAV performance'
                              : 'NAV data for ${_fundName} is not yet available\nCheck back later',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withOpacity(0.4),
                          ),
                        ),
                      ],
                    ),
                  )
                : _buildAnimatedChart(),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedChart() {
    if (_chartDataPoints.isEmpty) return const SizedBox.shrink();
    final displayPoints = _chartDataPoints.length > 12
        ? _chartDataPoints.sublist(_chartDataPoints.length - 12)
        : _chartDataPoints;
    List<double> dataPoints = [];
    List<String> months = [];
    for (var point in displayPoints) {
      dataPoints.add(point.value);
      months.add(point.month);
    }
    double minValue = dataPoints.reduce((a, b) => a < b ? a : b);
    double maxValue = dataPoints.reduce((a, b) => a > b ? a : b);
    double range = maxValue - minValue;
    if (range == 0) range = 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Max: ${_formatNumber(maxValue)}',
                  style: TextStyle(
                    fontSize: 9,
                    color: Colors.white.withOpacity(0.4),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Min: ${_formatNumber(minValue)}',
                  style: TextStyle(
                    fontSize: 9,
                    color: Colors.white.withOpacity(0.4),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 1500),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => CustomPaint(
              painter: AnimatedLineChartPainter(
                dataPoints: dataPoints,
                animationValue: value,
                minValue: minValue,
                maxValue: maxValue,
              ),
              size: Size.infinite,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: months.asMap().entries.map((entry) {
            final shouldShow =
                entry.key % 2 == 0 || entry.key == months.length - 1;
            return Expanded(
              child: Text(
                shouldShow ? entry.value : '',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 9,
                  color: Colors.white.withOpacity(0.4),
                  fontWeight: FontWeight.w500,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildPremiumAllocationCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.darkPurple, AppTheme.darkPurple.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Fund Asset Allocation',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Fund Level',
                  style: TextStyle(
                    fontSize: 9,
                    color: Colors.blue.shade300,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'How the fund\'s assets are allocated across different asset classes',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withOpacity(0.5),
            ),
          ),
          const SizedBox(height: 20),
          ..._allocationItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _buildAnimatedAllocationItem(
                item.name,
                '${item.percentage.toStringAsFixed(1)}%',
                item.percentage / 100,
                item.color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedAllocationItem(
    String label,
    String percentage,
    double progress,
    Color color,
  ) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.8),
                  ),
                ),
              ],
            ),
            Text(
              percentage,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: progress),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) => ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: value,
              backgroundColor: Colors.white.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation<Color>(color),
              minHeight: 8,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPremiumGoalsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Financial Goals',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            MicroInteractions.hoverGlow(
              glowColor: AppTheme.accentRed,
              onTap: () {},
              child: MicroInteractions.rippleButton(
                borderRadius: BorderRadius.circular(20),
                onPressed: () {},
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: AppTheme.accentRed.withOpacity(0.3),
                      width: 1,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: AppTheme.accentRed,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'ADD',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTheme.accentRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildAnimatedGoalCard(
          title: 'Retirement Fund',
          target: '500,000,000 TZS',
          current: '210,000,000 TZS',
          percentage: 0.42,
          color: Colors.blue,
        ),
        const SizedBox(height: 12),
        _buildAnimatedGoalCard(
          title: 'Emergency Fund',
          target: '50,000,000 TZS',
          current: '39,000,000 TZS',
          percentage: 0.78,
          color: Colors.orange,
        ),
      ],
    );
  }

  Widget _buildAnimatedGoalCard({
    required String title,
    required String target,
    required String current,
    required double percentage,
    required Color color,
  }) {
    return MicroInteractions.hoverGlow(
      glowColor: color.withOpacity(0.15),
      onTap: () {},
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.darkPurple, AppTheme.darkPurple.withOpacity(0.7)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withOpacity(0.2), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.flag_rounded, size: 14, color: color),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                Text(
                  'Target: $target',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withOpacity(0.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${(percentage * 100).toInt()}% Complete',
                  style: TextStyle(
                    fontSize: 13,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  current,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: percentage),
              duration: const Duration(milliseconds: 1200),
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: value,
                  backgroundColor: Colors.white.withOpacity(0.1),
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                  minHeight: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatItem {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final Color? valueColor;
  _StatItem(this.title, this.value, this.icon, this.color, {this.valueColor});
}

class ChartDataPoint {
  final String date;
  final double value;
  ChartDataPoint({required this.date, required this.value});

  String get month {
    try {
      final dateObj = DateTime.parse(date);
      const months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return months[dateObj.month - 1];
    } catch (e) {
      return date.substring(0, 3);
    }
  }
}

class AllocationItem {
  final String name;
  final double percentage;
  final double value;
  AllocationItem({
    required this.name,
    required this.percentage,
    required this.value,
  });

  Color get color {
    switch (name) {
      case 'CASH':
        return Colors.blue;
      case 'EQUITY':
        return Colors.green;
      case 'BONDS':
        return Colors.orange;
      case 'REAL ESTATE':
        return Colors.purple;
      case 'COMMODITIES':
        return Colors.amber;
      default:
        return Colors.grey;
    }
  }
}

class PortfolioDataHelper {
  static List<ChartDataPoint> extractChartData(List<dynamic> navHistory) {
    List<ChartDataPoint> points = [];
    for (var nav in navHistory) {
      double value = (nav['navPerUnit'] ?? 0).toDouble();
      if (value > 0) {
        points.add(
          ChartDataPoint(
            date: nav['navDate'] ?? nav['priceDate'] ?? '',
            value: value,
          ),
        );
      }
    }
    points.sort((a, b) => a.date.compareTo(b.date));
    return points;
  }

  static List<AllocationItem> getDefaultAllocation() {
    return [
      AllocationItem(name: 'EQUITY', percentage: 45.0, value: 0),
      AllocationItem(name: 'BONDS', percentage: 30.0, value: 0),
      AllocationItem(name: 'CASH', percentage: 15.0, value: 0),
      AllocationItem(name: 'REAL ESTATE', percentage: 10.0, value: 0),
    ];
  }
}

class AnimatedLineChartPainter extends CustomPainter {
  final List<double> dataPoints;
  final double animationValue;
  final double minValue;
  final double maxValue;

  AnimatedLineChartPainter({
    required this.dataPoints,
    required this.animationValue,
    required this.minValue,
    required this.maxValue,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (dataPoints.isEmpty) return;
    final paint = Paint()
      ..color = AppTheme.accentRed
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          AppTheme.accentRed.withOpacity(0.3),
          AppTheme.accentRed.withOpacity(0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;
    final dotPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final dotStrokePaint = Paint()
      ..color = AppTheme.accentRed
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    double stepX = size.width / (dataPoints.length - 1);
    double range = maxValue - minValue;
    if (range == 0) range = 1;

    List<Offset> points = [];
    for (int i = 0; i < dataPoints.length; i++) {
      double x = i * stepX;
      double targetY =
          size.height - ((dataPoints[i] - minValue) / range) * size.height;
      targetY = targetY.clamp(0.0, size.height);
      double startY = size.height;
      double y = startY + (targetY - startY) * animationValue;
      points.add(Offset(x, y));
    }

    Path fillPath = Path();
    fillPath.moveTo(points.first.dx, size.height);
    for (var point in points) {
      fillPath.lineTo(point.dx, point.dy);
    }
    fillPath.lineTo(points.last.dx, size.height);
    fillPath.close();
    canvas.drawPath(fillPath, fillPaint);

    Path linePath = Path();
    linePath.moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(linePath, paint);

    if (animationValue > 0.95) {
      for (var point in points) {
        canvas.drawCircle(point, 4, dotStrokePaint);
        canvas.drawCircle(point, 2.5, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
