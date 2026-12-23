import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web_only;

/// Web-only official Google Identity Services (GIS) iframe button (`renderButton`),
/// which opens Google's OAuth account chooser reliably on Chrome/Edge/Safari
/// and delivers signed ID tokens via `GoogleSignIn.instance.authenticationEvents`.
Widget? buildWebGoogleRenderButton({
  required bool isDark,
  required double width,
}) {
  return web_only.renderButton(
    configuration: web_only.GSIButtonConfiguration(
      type: web_only.GSIButtonType.standard,
      theme: isDark
          ? web_only.GSIButtonTheme.filledBlack
          : web_only.GSIButtonTheme.outline,
      text: web_only.GSIButtonText.continueWith,
      size: web_only.GSIButtonSize.large,
      shape: web_only.GSIButtonShape.rectangular,
      logoAlignment: web_only.GSIButtonLogoAlignment.left,
      minimumWidth: width.clamp(220, 400).toDouble(),
    ),
  );
}
