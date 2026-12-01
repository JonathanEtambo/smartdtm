import 'package:flutter/material.dart';
import '../config/tenant_branding_config.dart';

/// Historical widget name retained for callers; displays the official mark.
class ChbpLogo extends StatelessWidget {
  const ChbpLogo({
    super.key,
    this.size = 48,
    this.showPlatformName = false,
    this.showConnectLabel = false,
  });

  final double size;
  final bool showPlatformName, showConnectLabel;

  @override
  Widget build(BuildContext context) {
    final fullLogo = showPlatformName || showConnectLabel;
    return Semantics(
      label: TenantBrandingConfig.chbp.appName,
      image: true,
      child: fullLogo
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  TenantBrandingConfig.chbp.logoAsset,
                  width: size,
                  height: size,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 9),
                Text(
                  TenantBrandingConfig.chbp.appName,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: size * .48,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            )
          : Image.asset(
              TenantBrandingConfig.chbp.iconAsset,
              width: size,
              height: size,
              fit: BoxFit.contain,
            ),
    );
  }
}
