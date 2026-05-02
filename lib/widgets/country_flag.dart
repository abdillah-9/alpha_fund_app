import 'package:flutter/material.dart';

class CountryFlag extends StatelessWidget {
  final String countryCode;
  final double height;
  final double width;
  
  const CountryFlag({
    super.key,
    required this.countryCode,
    this.height = 20,
    this.width = 28,
  });
  
  @override
  Widget build(BuildContext context) {
    // Simple colored boxes with country codes as fallback
    // You can replace these with actual flag images later
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: _getFlagColor(countryCode),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Center(
        child: Text(
          countryCode,
          style: TextStyle(
            fontSize: height * 0.5,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
  
  Color _getFlagColor(String code) {
    switch (code) {
      case 'US': return Colors.blue;
      case 'GB': return Colors.red;
      case 'IN': return Colors.orange;
      case 'KE': return Colors.green;
      case 'TZ': return Colors.green;
      case 'NG': return Colors.green;
      case 'ZA': return Colors.yellow;
      case 'GH': return Colors.red;
      default: return Colors.grey;
    }
  }
}