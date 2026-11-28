import '../constants/app_assets.dart';

abstract final class BrandingMediaConfig {
  static const useLocalPreview = true;
  static const localPreviewAsset = AppAssets.homePreviewVideo;
  // Placeholder only; production must supply a real HTTPS preview asset.
  static const remotePreviewUrl = 'https://media.example.com/chbp-preview.mp4';
}
