import 'dart:convert';

import 'package:flutter/material.dart';
import '../../data/child_profile.dart';

/// La photo de profil d'un enfant, ou l'initiale de son prénom.
class ChildAvatar extends StatelessWidget {
  const ChildAvatar({
    super.key,
    required this.firstName,
    required this.photo,
    this.radius = 24,
    this.avatar = '',
  });

  final String firstName;

  /// `data:image/...;base64,...` ou vide.
  final String photo;
  final double radius;
  
  /// Id d'un avatar (par exemple `chat`). S'il est choisi, il passe avant
  /// la photo et l'initiale.
  final String avatar;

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
    if (isAvatar(avatar)) {
      return CircleAvatar(
        radius: radius,
        // Fond blanc : les pictogrammes ont des contours noirs.
        backgroundColor: Colors.white,
        child: Padding(
          padding: EdgeInsets.all(radius * 0.18),
          child: Image.asset(avatarAsset(avatar), fit: BoxFit.contain),
        ),
      );
    }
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
