import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../constants/app_assets.dart';

class TenantBrandingConfig {
  const TenantBrandingConfig({
    required this.appName,
    required this.organizationName,
    required this.logoAsset,
    required this.iconAsset,
    this.previewVideoAsset,
    this.previewVideoUrl,
    required this.primaryColor,
    required this.secondaryColor,
    required this.accentColor,
  });
  final String appName, organizationName, logoAsset, iconAsset;
  final String? previewVideoAsset, previewVideoUrl;
  final Color primaryColor, secondaryColor, accentColor;
  static const chbp = TenantBrandingConfig(
    appName: 'SmartDTM',
    organizationName: 'SmartDTM',
    logoAsset: AppAssets.logo,
    iconAsset: AppAssets.appIcon,
    previewVideoAsset: AppAssets.homePreviewVideo,
    primaryColor: AppColors.deepNavy,
    secondaryColor: AppColors.royalBlue,
    accentColor: AppColors.electricCyan,
  );
}
