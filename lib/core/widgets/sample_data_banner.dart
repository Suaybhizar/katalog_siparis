import 'package:material_ui/material_ui.dart';

import '../config/env.dart';

/// Sahte modda (USE_FAKE_API=true) ekranin kosesine "ORNEK VERI" yazar:
/// girilen siparisler sunucuya gitmez, uygulama kapaninca silinir.
/// Dokunmayi engellemez, yerlesimi degistirmez.
class SampleDataBanner extends StatelessWidget {
  const SampleDataBanner({
    super.key,
    required this.child,
    this.visible = Env.useFakeApi,
  });

  final Widget child;
  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return child;
    return Banner(
      message: 'ÖRNEK VERİ',
      location: BannerLocation.topEnd,
      child: child,
    );
  }
}
