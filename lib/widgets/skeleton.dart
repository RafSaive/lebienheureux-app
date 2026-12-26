import 'package:flutter/material.dart';

import '../theme.dart';
import 'mise_en_page.dart';

/// Silhouette de la une pendant le premier chargement, qui « respire » doucement.
class UneSkeleton extends StatefulWidget {
  const UneSkeleton({super.key});

  @override
  State<UneSkeleton> createState() => _UneSkeletonState();
}

class _UneSkeletonState extends State<UneSkeleton>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ouvert = deuxPages(context) != null;
    return Semantics(
      label: 'Chargement du journal',
      child: FadeTransition(
        opacity: Tween(
          begin: 0.45,
          end: 1.0,
        ).animate(CurvedAnimation(parent: _pulse, curve: Curves.easeInOut)),
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.symmetric(
            horizontal: margeDePage(context),
            vertical: 16,
          ),
          children: [
            EnDeux(
              debut: const [
                AspectRatio(aspectRatio: 3 / 2, child: _Block()),
                SizedBox(height: 16),
                _Line(widthFactor: 0.95, height: 22),
                _Line(widthFactor: 0.7, height: 22),
                SizedBox(height: 10),
                _Line(widthFactor: 0.45, height: 12),
                SizedBox(height: 14),
              ],
              suite: [
                for (var i = 0; i < (ouvert ? 6 : 3); i++) ...const [
                  _Line(widthFactor: 1, height: 13),
                  _Line(widthFactor: 0.9, height: 13),
                  SizedBox(height: 22),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block();

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: context.encres.papierCreux);
}

class _Line extends StatelessWidget {
  const _Line({required this.widthFactor, required this.height});

  final double widthFactor;
  final double height;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: widthFactor,
      child: SizedBox(height: height, child: const _Block()),
    ),
  );
}
