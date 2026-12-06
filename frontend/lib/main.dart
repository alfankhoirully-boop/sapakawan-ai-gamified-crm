import 'package:flutter/material.dart';
import 'core/theme/duo_theme.dart';
import 'features/onboarding/onboarding_swipe_screen.dart';

void main() {
  runApp(const HumanConnectCrmApp());
}

class HumanConnectCrmApp extends StatelessWidget {
  const HumanConnectCrmApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Connected — Social & Mental Wellness',
      debugShowCheckedModeBanner: false,
      theme: DuoPalette.buildTheme(),
      home: const OnboardingSwipeScreen(),
    );
  }
}


