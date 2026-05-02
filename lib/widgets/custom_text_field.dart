// import 'package:flutter/material.dart';
// import '../utils/constants.dart';
// import '../utils/app_theme.dart';

// class CustomTextField extends StatelessWidget {
//   final String label;
//   final String hint;
//   final bool obscureText;
//   final TextInputType keyboardType;
//   final Widget? prefixIcon;
//   final Widget? suffixIcon;
//   final String? errorText;
//   final ValueChanged<String>? onChanged;
  
//   const CustomTextField({
//     super.key,
//     required this.label,
//     required this.hint,
//     this.obscureText = false,
//     this.keyboardType = TextInputType.text,
//     this.prefixIcon,
//     this.suffixIcon,
//     this.errorText,
//     this.onChanged,
//   });
  
//   @override
//   Widget build(BuildContext context) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           label,
//           style: TextStyle(
//             fontSize: 14,
//             fontWeight: FontWeight.w500,
//             color: AppTheme.textPrimary,
//           ),
//         ),
//         const SizedBox(height: AppConstants.paddingSmall),
//         TextField(
//           obscureText: obscureText,
//           keyboardType: keyboardType,
//           onChanged: onChanged,
//           decoration: InputDecoration(
//             hintText: hint,
//             hintStyle: TextStyle(color: AppTheme.textHint),
//             prefixIcon: prefixIcon,
//             suffixIcon: suffixIcon,
//             errorText: errorText,
//             border: OutlineInputBorder(
//               borderRadius: BorderRadius.circular(AppConstants.borderRadiusMedium),
//               borderSide: BorderSide(color: AppTheme.borderColor),
//             ),
//             enabledBorder: OutlineInputBorder(
//               borderRadius: BorderRadius.circular(AppConstants.borderRadiusMedium),
//               borderSide: BorderSide(color: AppTheme.borderColor),
//             ),
//             focusedBorder: OutlineInputBorder(
//               borderRadius: BorderRadius.circular(AppConstants.borderRadiusMedium),
//               borderSide: BorderSide(color: AppTheme.primaryColor, width: 2),
//             ),
//             contentPadding: const EdgeInsets.symmetric(
//               horizontal: AppConstants.paddingMedium,
//               vertical: AppConstants.paddingMedium,
//             ),
//           ),
//         ),
//       ],
//     );
//   }
// }