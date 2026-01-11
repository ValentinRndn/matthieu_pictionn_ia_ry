import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Carte avec effet glassmorphism
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? borderColor;
  final double? borderRadius;
  final bool hasGlow;

  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderColor,
    this.borderRadius,
    this.hasGlow = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? AppRadius.lg;
    final border = borderColor ?? AppColors.neonPurple.withOpacity(0.3);

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: AppColors.darkCard.withOpacity(0.7),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: 1),
        boxShadow: hasGlow
            ? [
                BoxShadow(
                  color: (borderColor ?? AppColors.neonPurple).withOpacity(0.2),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(AppSpacing.md),
          child: child,
        ),
      ),
    );
  }
}

/// Container avec fond gradient sombre
class DarkGradientContainer extends StatelessWidget {
  final Widget child;
  final List<Color>? colors;

  const DarkGradientContainer({
    super.key,
    required this.child,
    this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors ??
              [
                AppColors.darkBackground,
                AppColors.darkSurface,
                AppColors.darkCard,
              ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: child,
    );
  }
}

/// Badge d'equipe avec couleur neon
class TeamBadge extends StatelessWidget {
  final String label;
  final bool isCyan;
  final bool isCompact;

  const TeamBadge({
    super.key,
    required this.label,
    this.isCyan = true,
    this.isCompact = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isCyan ? AppColors.teamCyan : AppColors.teamMagenta;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? AppSpacing.sm : AppSpacing.md,
        vertical: isCompact ? AppSpacing.xs : AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        gradient: isCyan
            ? AppColors.teamCyanGradient
            : AppColors.teamMagentaGradient,
        borderRadius: BorderRadius.circular(AppRadius.full),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.4),
            blurRadius: 12,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.darkBackground,
          fontWeight: FontWeight.w600,
          fontSize: isCompact ? 12 : 14,
        ),
      ),
    );
  }
}

/// Indicateur de score stylise
class ScoreIndicator extends StatelessWidget {
  final int score;
  final bool isCyan;
  final bool isLarge;

  const ScoreIndicator({
    super.key,
    required this.score,
    this.isCyan = true,
    this.isLarge = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = isCyan ? AppColors.teamCyan : AppColors.teamMagenta;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isLarge ? AppSpacing.lg : AppSpacing.md,
        vertical: isLarge ? AppSpacing.md : AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withOpacity(0.5), width: 2),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.3),
            blurRadius: 15,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Text(
        score.toString(),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: isLarge ? 48 : 24,
          fontFamily: 'Poppins',
        ),
      ),
    );
  }
}
