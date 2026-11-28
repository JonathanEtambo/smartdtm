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
      child: Image.asset(
        fullLogo
            ? TenantBrandingConfig.chbp.logoAsset
            : TenantBrandingConfig.chbp.iconAsset,
        width: fullLogo ? (size > 0 ? size * 3.2 : 260) : size,
        height: fullLogo ? (size > 0 ? size * 1.3 : 106) : size,
        fit: BoxFit.contain,
      ),
    );
  }
}
