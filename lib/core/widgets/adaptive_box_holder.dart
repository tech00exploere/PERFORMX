import 'package:flutter/material.dart';

/// A dynamic box holder widget that automatically styles its container shape
/// as a CIRCLE when square (aspect ratio ~1:1) or as an ELLIPSE when rectangular,
/// directly adapting to the width and height dimensions of the component.
class AdaptiveBoxHolder extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Gradient? gradient;
  final Border? border;
  final List<BoxShadow>? boxShadow;
  final AlignmentGeometry? alignment;
  final double? width;
  final double? height;
  final VoidCallback? onTap;
  final Clip clipBehavior;

  const AdaptiveBoxHolder({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.color,
    this.gradient,
    this.border,
    this.boxShadow,
    this.alignment,
    this.width,
    this.height,
    this.onTap,
    this.clipBehavior = Clip.none,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final w = width ?? (constraints.hasBoundedWidth ? constraints.maxWidth : double.nan);
        final h = height ?? (constraints.hasBoundedHeight ? constraints.maxHeight : double.nan);

        // Check if component dimensions are square (circular) or rectangular (elliptical)
        final bool isFinite = w.isFinite && h.isFinite && w > 0 && h > 0;
        final bool isSquare = isFinite && ((w - h).abs() / (w > h ? w : h)) < 0.15;

        BoxDecoration decoration;
        if (isSquare) {
          // Circular form for square / compact components
          decoration = BoxDecoration(
            color: color,
            gradient: gradient,
            shape: BoxShape.circle,
            border: border,
            boxShadow: boxShadow,
          );
        } else if (isFinite) {
          // Elliptical form for rectangular / elongated components
          // Radius.elliptical scales proportionally to width and height
          final rx = w / 2;
          final ry = h / 2;
          decoration = BoxDecoration(
            color: color,
            gradient: gradient,
            borderRadius: BorderRadius.all(Radius.elliptical(rx, ry)),
            border: border,
            boxShadow: boxShadow,
          );
        } else {
          // Fallback capsule / stadium shape if unconstrained in one axis
          decoration = BoxDecoration(
            color: color,
            gradient: gradient,
            borderRadius: BorderRadius.circular(100),
            border: border,
            boxShadow: boxShadow,
          );
        }

        return Container(
          width: width,
          height: height,
          padding: padding,
          alignment: alignment,
          clipBehavior: clipBehavior,
          decoration: decoration,
          child: child,
        );
      },
    );

    if (margin != null) {
      content = Padding(padding: margin!, child: content);
    }

    if (onTap != null) {
      content = Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: content,
        ),
      );
    }

    return content;
  }
}
