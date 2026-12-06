import 'package:flutter/material.dart';
import '../utils/app_theme.dart';

class SortOption {
  final String value;
  final String label;

  const SortOption({required this.value, required this.label});
}

class SortPillToggle extends StatelessWidget {
  final String selectedValue;
  final List<SortOption> options;
  final ValueChanged<String> onChanged;

  const SortPillToggle({
    Key? key,
    required this.selectedValue,
    required this.options,
    required this.onChanged,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.08)
            : AppTheme.zecBlue.withOpacity(0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((opt) {
          final isSelected = selectedValue == opt.value;

          return GestureDetector(
            onTap: () {
              if (!isSelected) onChanged(opt.value);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: isSelected ? AppTheme.zecBlue : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: AppTheme.zecBlue.withOpacity(0.22),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                opt.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? Colors.white70 : AppTheme.zecBlue.withOpacity(0.75)),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}