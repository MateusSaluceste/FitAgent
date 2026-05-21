import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../core/theme/app_colors.dart';
import '../core/widgets/fit_agent_scaffold.dart';
import '../features/chat/presentation/chat_screen.dart';
import '../features/diet/presentation/diet_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/workout/presentation/workout_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  late final List<Widget> _screens = const [
    HomeScreen(),
    ChatScreen(),
    WorkoutScreen(),
    DietScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return FitAgentScaffold(
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.36),
                blurRadius: 32,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            backgroundColor: Colors.transparent,
            onTap: (value) => setState(() => _currentIndex = value),
            items: [
              BottomNavigationBarItem(
                icon: Icon(PhosphorIcons.house(PhosphorIconsStyle.regular)),
                activeIcon: Icon(PhosphorIcons.house(PhosphorIconsStyle.fill)),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(
                  PhosphorIcons.chatCenteredText(PhosphorIconsStyle.regular),
                ),
                activeIcon: Icon(
                  PhosphorIcons.chatCenteredText(PhosphorIconsStyle.fill),
                ),
                label: 'Chat',
              ),
              BottomNavigationBarItem(
                icon: Icon(PhosphorIcons.barbell(PhosphorIconsStyle.regular)),
                activeIcon: Icon(PhosphorIcons.barbell(PhosphorIconsStyle.fill)),
                label: 'Treino',
              ),
              BottomNavigationBarItem(
                icon: Icon(PhosphorIcons.bowlFood(PhosphorIconsStyle.regular)),
                activeIcon: Icon(PhosphorIcons.bowlFood(PhosphorIconsStyle.fill)),
                label: 'Dieta',
              ),
              BottomNavigationBarItem(
                icon: Icon(PhosphorIcons.user(PhosphorIconsStyle.regular)),
                activeIcon: Icon(PhosphorIcons.user(PhosphorIconsStyle.fill)),
                label: 'Perfil',
              ),
            ],
          ),
        ),
      ),
      child: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
    );
  }
}
