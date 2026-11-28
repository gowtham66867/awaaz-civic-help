import 'package:flutter/material.dart';

class WellnessDestination {
  const WellnessDestination(this.label, this.icon);
  final String label;
  final IconData icon;
}

const wellnessDestinations = [
  WellnessDestination('Home', Icons.dashboard_rounded),
  WellnessDestination('Aayu', Icons.eco_rounded),
  WellnessDestination('Focus', Icons.timer_rounded),
  WellnessDestination('Food', Icons.restaurant_rounded),
  WellnessDestination('Exercise', Icons.fitness_center_rounded),
  WellnessDestination('Sleep', Icons.bedtime_rounded),
  WellnessDestination('Screen', Icons.phone_android_rounded),
  WellnessDestination('Stress', Icons.psychology_rounded),
  WellnessDestination('Health', Icons.favorite_rounded),
];

class WellnessShell extends StatelessWidget {
  const WellnessShell({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.child,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Widget child;

  static const _mobileDestinations = [0, 1, 3, 4];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final desktop = constraints.maxWidth >= 720;
      final theme = Theme.of(context);
      return Scaffold(
        body: desktop
            ? Row(children: [
                SizedBox(
                  width: 224,
                  child: ColoredBox(
                    color: theme.colorScheme.surfaceContainerLow,
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 24, 18, 20),
                        child: Row(children: [
                          Icon(Icons.spa_rounded,
                              size: 30, color: theme.colorScheme.primary),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text('Holistic Wellness',
                                style: TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w600)),
                          ),
                        ]),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          child: IntrinsicHeight(
                            child: NavigationRail(
                              backgroundColor: Colors.transparent,
                              extended: true,
                              minExtendedWidth: 224,
                              selectedIndex: selectedIndex,
                              onDestinationSelected: onSelected,
                              destinations: [
                                for (final destination in wellnessDestinations)
                                  NavigationRailDestination(
                                    icon: Icon(destination.icon),
                                    label: Text(destination.label,
                                        maxLines: 1, softWrap: false),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
                const VerticalDivider(width: 1, thickness: 1),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1120),
                        child: child),
                  ),
                ),
              ])
            : child,
        bottomNavigationBar: desktop
            ? null
            : SafeArea(
                top: false,
                child: NavigationBar(
                  height: 68,
                  selectedIndex: _mobileDestinations.contains(selectedIndex)
                      ? _mobileDestinations.indexOf(selectedIndex)
                      : _mobileDestinations.length,
                  onDestinationSelected: (index) {
                    if (index < _mobileDestinations.length) {
                      onSelected(_mobileDestinations[index]);
                    } else {
                      showModalBottomSheet<void>(
                        context: context,
                        showDragHandle: true,
                        builder: (context) => SafeArea(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0;
                                  i < wellnessDestinations.length;
                                  i++)
                                if (!_mobileDestinations.contains(i))
                                  ListTile(
                                    leading: Icon(wellnessDestinations[i].icon),
                                    title: Text(wellnessDestinations[i].label),
                                    selected: selectedIndex == i,
                                    onTap: () {
                                      Navigator.pop(context);
                                      onSelected(i);
                                    },
                                  ),
                              const SizedBox(height: 8),
                            ],
                          ),
                        ),
                      );
                    }
                  },
                  destinations: [
                    for (final index in _mobileDestinations)
                      NavigationDestination(
                        icon: Icon(wellnessDestinations[index].icon),
                        label: wellnessDestinations[index].label,
                      ),
                    const NavigationDestination(
                      icon: Icon(Icons.more_horiz_rounded),
                      label: 'More',
                    ),
                  ],
                ),
              ),
      );
    });
  }
}
