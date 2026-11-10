import 'dart:convert';

import 'package:flutter/material.dart';

/// La photo de profil d'un enfant, ou l'initiale de son prénom.
class ChildAvatar extends StatelessWidget {
  const ChildAvatar({
    super.key,
    required this.firstName,
    required this.photo,
    this.radius = 24,
  });

  final String firstName;

  /// `data:image/...;base64,...` ou vide.
  final String photo;
  final double radius;

  static ImageProvider? imageOf(String photo) {
    if (!photo.startsWith('data:')) return null;
    try {
      return MemoryImage(base64Decode(photo.substring(photo.indexOf(',') + 1)));
    } on FormatException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final image = imageOf(photo);
    final initial = firstName.trim().isEmpty
        ? '?'
        : firstName.trim().characters.first.toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: colorScheme.primaryContainer,
      foregroundImage: image,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: radius * 0.9,
          color: colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}
