import 'package:flutter/material.dart';
import '../utils/app_theme.dart';
import '../utils/micro_interactions.dart';
import '../services/api_service.dart';
import 'deposit_fund_screen.dart';

class FundDetailsScreen extends StatefulWidget {
  final int fundId;
  const FundDetailsScreen({super.key, required this.fundId});

  @override
  State<FundDetailsScreen> createState() => _FundDetailsScreenState();
}

class _FundDetailsScreenState extends State<FundDetailsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  bool _isLoading = true;
  Map<String, dynamic>? _fundData;
  List<dynamic>? _navPrices;

  String _fundName = 'Loading...';
  String _fundCode = '...';
  String _navPrice = '...';
  String _minInvestment = '...';
  String _inceptionDate = '...';
  String _fundType = '...';
  String _managementFee = '...';
  String _performanceFee = '...';
  String _fundStatus = '...';
  bool _isShariahCompliant = false;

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
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);

    try {
      _fundData = await ApiService.getFund(widget.fundId);
      _fundName = _fundData?['fundName'] ?? 'Unknown Fund';
      _fundCode = _fundData?['fundCode'] ?? 'N/A';

      final minAmount = (_fundData?['minimumSubscriptionAmount'] ?? 0)
          .toDouble();
      _minInvestment = _formatCurrency(minAmount);
      _inceptionDate = _fundData?['inceptionDate'] ?? 'N/A';
      _fundType = _fundData?['fundType'] ?? 'N/A';

      final mgmtFee = (_fundData?['managementFeeRate'] ?? 0).toDouble();
      _managementFee = '${mgmtFee.toStringAsFixed(2)}%';

      final perfFee = (_fundData?['performanceFeeRate'] ?? 0).toDouble();
      _performanceFee = '${perfFee.toStringAsFixed(2)}%';

      _fundStatus = _fundData?['fundStatus'] ?? 'UNKNOWN';
      _isShariahCompliant = _fundData?['isShariahCompliant'] ?? false;

      // Get NAV prices for this specific fund
      final allNavPrices = await ApiService.getNavPrices();
      if (allNavPrices != null && allNavPrices.isNotEmpty) {
        final fundNavPrices = allNavPrices.where((nav) {
          return nav['fund']?['id'] == widget.fundId;
        }).toList();

        if (fundNavPrices.isNotEmpty) {
          // ✅ Sort by navDate descending - newest first
          fundNavPrices.sort((a, b) {
            final dateA =
                DateTime.tryParse(a['navDate'] ?? '') ?? DateTime(2000);
            final dateB =
                DateTime.tryParse(b['navDate'] ?? '') ?? DateTime(2000);
            return dateB.compareTo(dateA);
          });

          // ✅ Get first non-zero NAV value
          double latestNav = 0;
          for (var nav in fundNavPrices) {
            double val = (nav['navPerUnit'] ?? nav['nav'] ?? 0).toDouble();
            if (val > 0) {
              latestNav = val;
              break;
            }
          }
          _navPrice = latestNav > 0 ? _formatNumber(latestNav) : 'N/A';
        } else {
          _navPrice = 'N/A';
        }
      } else {
        _navPrice = 'N/A';
      }

      setState(() => _isLoading = false);
    } catch (e) {
      print('Error loading fund details: $e');
      setState(() => _isLoading = false);
    }
  }

  String _formatCurrency(double value) {
    return 'TZS ${value.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}';
  }

  String _formatNumber(double value) {
    String formatted = value.toStringAsFixed(6);
    formatted = formatted.replaceAll(RegExp(r'0+$'), '');
    formatted = formatted.replaceAll(RegExp(r'\.$'), '');
    return formatted;
  }

  Color _getStatusColor() {
    switch (_fundStatus.toUpperCase()) {
      case 'ACTIVE':
        return Colors.green;
      case 'DRAFT':
        return Colors.orange;
      case 'CLOSED':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryPurple,
      appBar: AppBar(
        backgroundColor: AppTheme.primaryPurple,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppTheme.textWhite),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Fund Details',
          style: TextStyle(
            color: AppTheme.textWhite,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.white))
          : FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildFundHeaderCard(),
                        const SizedBox(height: 20),
                        _buildStatsRow(),
                        const SizedBox(height: 20),
                        _buildFundInfoCard(),
                        const SizedBox(height: 24),
                        _buildInvestButton(),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildFundHeaderCard() {
    return MicroInteractions.glassShimmerCard(
      borderRadius: 24,
      baseColor: const Color(0xFF1a237e),
      context: context,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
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
                    color: _getStatusColor().withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _getStatusColor().withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: _getStatusColor(),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _fundStatus,
                        style: TextStyle(
                          fontSize: 10,
                          color: _getStatusColor(),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isShariahCompliant)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Shariah Compliant',
                      style: TextStyle(
                        fontSize: 9,
                        color: Colors.green,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              _fundName,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: AppTheme.textWhite,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.code_rounded, size: 14, color: AppTheme.hintText),
                const SizedBox(width: 6),
                Text(
                  _fundCode,
                  style: TextStyle(fontSize: 13, color: AppTheme.hintText),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow() {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.darkPurple,
                  AppTheme.darkPurple.withOpacity(0.7),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.blue.withOpacity(0.2)),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.trending_up_rounded,
                    size: 16,
                    color: Colors.blue,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'NAV Price',
                  style: TextStyle(fontSize: 11, color: AppTheme.hintText),
                ),
                const SizedBox(height: 4),
                Text(
                  _navPrice == 'N/A' ? 'N/A' : _navPrice,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue,
                  ),
                ),
                if (_navPrice != 'N/A')
                  Text(
                    'TZS',
                    style: TextStyle(fontSize: 10, color: AppTheme.hintText),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.darkPurple,
                  AppTheme.darkPurple.withOpacity(0.7),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.orange.withOpacity(0.2)),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.attach_money_rounded,
                    size: 16,
                    color: Colors.orange,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Min Investment',
                  style: TextStyle(fontSize: 11, color: AppTheme.hintText),
                ),
                const SizedBox(height: 4),
                Text(
                  _minInvestment,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFundInfoCard() {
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
        border: Border.all(color: Colors.white.withOpacity(0.05), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fund Information',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.textWhite,
            ),
          ),
          const SizedBox(height: 16),
          _buildAnimatedInfoRow(
            'Inception Date',
            _inceptionDate,
            Icons.calendar_today_rounded,
          ),
          _buildDivider(),
          _buildAnimatedInfoRow('Fund Type', _fundType, Icons.category_rounded),
          _buildDivider(),
          _buildAnimatedInfoRow(
            'Management Fee',
            _managementFee,
            Icons.percent_rounded,
          ),
          _buildDivider(),
          _buildAnimatedInfoRow(
            'Performance Fee',
            _performanceFee,
            Icons.trending_up_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedInfoRow(String label, String value, IconData icon) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 500),
      builder: (context, opacity, child) => Opacity(
        opacity: opacity,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.accentRed.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 14, color: AppTheme.accentRed),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 14, color: AppTheme.hintText),
                ),
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textWhite,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(color: Colors.white.withOpacity(0.05), height: 1);
  }

  Widget _buildInvestButton() {
    return Container(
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
      child: ElevatedButton(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const DepositFundScreen()),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'INVEST NOW',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 1,
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
          ],
        ),
      ),
    );
  }
}
