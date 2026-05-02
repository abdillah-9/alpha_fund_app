import 'package:flutter/material.dart';

class CountryCodePicker extends StatelessWidget {
  final String selectedCode;
  final ValueChanged<String>? onChanged;

  const CountryCodePicker({
    super.key,
    required this.selectedCode,
    this.onChanged,
  });

  // Country data list
  static const List<Map<String, String>> _countries = [
    {'code': 'TZ', 'flag': '🇹🇿', 'dial': '+255', 'name': 'Tanzania'},
    {'code': 'KE', 'flag': '🇰🇪', 'dial': '+254', 'name': 'Kenya'},
    {'code': 'UG', 'flag': '🇺🇬', 'dial': '+256', 'name': 'Uganda'},
    {'code': 'RW', 'flag': '🇷🇼', 'dial': '+250', 'name': 'Rwanda'},
    {'code': 'BI', 'flag': '🇧🇮', 'dial': '+257', 'name': 'Burundi'},
    {'code': 'ZM', 'flag': '🇿🇲', 'dial': '+260', 'name': 'Zambia'},
    {'code': 'MW', 'flag': '🇲🇼', 'dial': '+265', 'name': 'Malawi'},
    {'code': 'MZ', 'flag': '🇲🇿', 'dial': '+258', 'name': 'Mozambique'},
    {'code': 'ZA', 'flag': '🇿🇦', 'dial': '+27', 'name': 'South Africa'},
    {'code': 'NG', 'flag': '🇳🇬', 'dial': '+234', 'name': 'Nigeria'},
    {'code': 'GH', 'flag': '🇬🇭', 'dial': '+233', 'name': 'Ghana'},
    {'code': 'ET', 'flag': '🇪🇹', 'dial': '+251', 'name': 'Ethiopia'},
    {'code': 'EG', 'flag': '🇪🇬', 'dial': '+20', 'name': 'Egypt'},
    {'code': 'US', 'flag': '🇺🇸', 'dial': '+1', 'name': 'United States'},
    {'code': 'UK', 'flag': '🇬🇧', 'dial': '+44', 'name': 'United Kingdom'},
    {'code': 'CA', 'flag': '🇨🇦', 'dial': '+1', 'name': 'Canada'},
    {'code': 'AU', 'flag': '🇦🇺', 'dial': '+61', 'name': 'Australia'},
    {'code': 'IN', 'flag': '🇮🇳', 'dial': '+91', 'name': 'India'},
    {'code': 'CN', 'flag': '🇨🇳', 'dial': '+86', 'name': 'China'},
    {'code': 'AE', 'flag': '🇦🇪', 'dial': '+971', 'name': 'UAE'},
  ];

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _showCountryPicker(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_getFlag(selectedCode), style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 6),
            Text(
              _getDialCode(selectedCode),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Colors.white70,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.arrow_drop_down_rounded,
              color: Colors.white54,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  void _showCountryPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return Container(
          height: 450,
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),

              // Title
              const Text(
                'Select Country',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),

              // Country list
              Expanded(
                child: ListView.builder(
                  itemCount: _countries.length,
                  itemBuilder: (context, index) {
                    final country = _countries[index];
                    final code = country['code']!;
                    final flag = country['flag']!;
                    final dial = country['dial']!;
                    final name = country['name']!;
                    final isSelected = selectedCode == code;

                    return ListTile(
                      leading: Text(flag, style: const TextStyle(fontSize: 28)),
                      title: Text(
                        name,
                        style: TextStyle(
                          color: isSelected
                              ? const Color(0xFFEF221A)
                              : Colors.white,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      trailing: Text(
                        dial,
                        style: TextStyle(
                          color: isSelected
                              ? const Color(0xFFEF221A)
                              : Colors.white54,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      tileColor: isSelected
                          ? const Color(0xFFEF221A).withOpacity(0.1)
                          : null,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      onTap: () {
                        onChanged?.call(code);
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _getFlag(String code) {
    for (var country in _countries) {
      if (country['code'] == code) {
        return country['flag']!;
      }
    }
    return '🌍';
  }

  String _getDialCode(String code) {
    for (var country in _countries) {
      if (country['code'] == code) {
        return country['dial']!;
      }
    }
    return '';
  }
}
