import 'package:material_ui/material_ui.dart';

/// Acilista cihazdaki oturum okunurken gosterilir (kisa surer).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(
          child: CircularProgressIndicator(semanticsLabel: 'Yükleniyor'),
        ),
      );
}
