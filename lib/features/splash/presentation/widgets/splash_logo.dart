import 'package:flutter/material.dart';
import '../../../../core/constants/app_text_styles.dart';

/// Flowly mark + name + tagline, centred as one balanced group.
///
/// The logo PNG (assets/images/flowly-image-png.png) has a wide transparent
/// margin: the visible icon covers only ~25% of the file's width and height.
/// Sizing the *file* therefore made the icon look tiny and left a large empty
/// gap above the title. Here the layout is sized from the *visible icon*
/// ([_iconSize]) and the image is drawn larger inside it, so the artwork is
/// unchanged but the spacing is exact.
///
/// If the PNG is ever cropped or replaced, update [_artFraction] (or set it to
/// 1.0 for an image without a transparent margin).
class SplashLogo extends StatelessWidget {
  const SplashLogo({super.key});

  static const String _asset = 'assets/images/flowly-image-png.png';

  /// On-screen size of the visible icon, in logical pixels.
  static const double _iconSize = 96;

  /// Share of the PNG's width/height taken up by the visible icon.
  static const double _artFraction = 0.255;

  @override
  Widget build(BuildContext context) {
    // Size of the full PNG so that its icon ends up exactly [_iconSize] wide.
    const canvas = _iconSize / _artFraction;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: _iconSize,
          height: _iconSize,
          // Lets the PNG be larger than its layout slot; only its transparent
          // margin extends past the slot, so nothing visible is cut off.
          child: OverflowBox(
            maxWidth: canvas,
            maxHeight: canvas,
            child: Image.asset(
              _asset,
              width: canvas,
              height: canvas,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              semanticLabel: 'Flowly logo',
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Flowly',
          textAlign: TextAlign.center,
          style: AppTextStyles.heading,
        ),
        const SizedBox(height: 6),
        Text(
          'Simple. Secure. Reliable.',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodySecondary.copyWith(letterSpacing: 0.3),
        ),
      ],
    );
  }
}