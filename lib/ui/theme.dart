import 'package:material_ui/material_ui.dart';

/// Unified Phase 1 visual design tokens for APEX.io.
/// Matches the approved Master Game Design Document & 8-screen visual kit.
class ApexColors {
  static const cream = Color(0xFFFFF8EE);
  static const creamDeep = Color(0xFFF3E6D3);
  static const ivory = Color(0xFFFFFCF7);
  static const navy = Color(0xFF1F2436);
  static const navySoft = Color(0xFF333B54);
  static const muted = Color(0xFF6B7280);

  static const skyBlue = Color(0xFF2E9BFF);
  static const skyBlueLight = Color(0xFF6CC0FF);
  static const skyBlueDeep = Color(0xFF1B6EC2);

  static const coral = Color(0xFFFF5A5F);
  static const coralLight = Color(0xFFFF8F92);
  static const coralDeep = Color(0xFFC9383D);

  static const mint = Color(0xFF2CE59B);
  static const mintLight = Color(0xFF6BF0BB);
  static const mintDeep = Color(0xFF18A86F);

  static const gold = Color(0xFFFFD13B);
  static const goldLight = Color(0xFFFFE47A);
  static const goldDeep = Color(0xFFD99B16);

  static const amber = Color(0xFFFF9F43);
  static const amberDeep = Color(0xFFC96F1A);

  static const neutralGrass = Color(0xFF8FD175);
  static const neutralGrassLight = Color(0xFFAADF93);
  static const neutralGrassDeep = Color(0xFF68A653);
  static const sand = Color(0xFFEAD7B7);
  static const oceanTop = Color(0xFF42C5DC);
  static const oceanBottom = Color(0xFF2294B8);
  static const coastalFoam = Color(0xFFB5EEF5);
}

BoxDecoration apexCardDecoration({
  Color color = ApexColors.cream,
  double radius = 24,
  double borderWidth = 3.0,
  double ledgeOffset = 5.0,
  Color borderColor = ApexColors.navy,
}) {
  return BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor, width: borderWidth),
    boxShadow: [
      BoxShadow(
        color: borderColor,
        offset: Offset(0, ledgeOffset),
        blurRadius: 0,
      ),
      const BoxShadow(
        color: Color(0x281F2436),
        offset: Offset(0, 12),
        blurRadius: 18,
      ),
    ],
  );
}
