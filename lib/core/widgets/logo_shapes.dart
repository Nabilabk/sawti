// Fichier généré par tool/logo/generate_logo.py : ne pas modifier à la
// main. Relancer le script après un changement du logo.

/// Une forme du logo, dans un carré de 1000 × 1000.
class LogoShape {
  const LogoShape(this.role, this.group, this.kind, this.data);

  /// Rôle de la couleur (voir [logoPalettes]).
  final String role;

  /// Partie qui bouge : arm, eyes, mouth, dot1…3 (ou null).
  final String? group;

  /// circle, ellipse, mouth, polygon, rect, arc ou capsule.
  final String kind;
  final List<double> data;
}

/// Durée d'un cycle de l'animation, en millisecondes.
const int logoPeriodMs = 3200;

const double logoArmPivotX = 195;
const double logoArmPivotY = 865;
const double logoEyesY = 595;
const double logoDotJump = 30;

/// Couleurs de chaque rôle : light (fond clair), dark (thème sombre).
const Map<String, Map<String, int>> logoPalettes = {
  'light': {
    'hair': 0xFF4A3328,
    'skin': 0xFFF2C29B,
    'cheek': 0xFFF2A493,
    'face': 0xFF2E3A46,
    'shirt': 0xFF3E6F96,
    'star': 0xFFF2A93B,
    'bubble': 0xFFF2A93B,
    'dot': 0xFFFFFFFF,
  },
  'dark': {
    'hair': 0xFF9A6A50,
    'skin': 0xFFF2C29B,
    'cheek': 0xFFF2A493,
    'face': 0xFF2E3A46,
    'shirt': 0xFF7FA7C9,
    'star': 0xFFF2A93B,
    'bubble': 0xFFF2A93B,
    'dot': 0xFFFFFFFF,
  },
};

const List<LogoShape> logoShapes = [
  LogoShape('bubble', null, 'rect', [715.0, 285.0, 450.0, 330.0, 140.0]),
  LogoShape('bubble', null, 'polygon', [548.0, 392.0, 640.0, 436.0, 500.0, 520.0]),
  LogoShape('dot', 'dot1', 'circle', [612.0, 290.0, 34.0]),
  LogoShape('dot', 'dot2', 'circle', [715.0, 290.0, 34.0]),
  LogoShape('dot', 'dot3', 'circle', [818.0, 290.0, 34.0]),
  LogoShape('shirt', null, 'polygon', [125.0, 995.0, 125.0, 905.0, 125.9, 891.9, 128.6, 879.0, 133.0, 866.2, 139.2, 853.7, 147.0, 841.6, 156.5, 830.0, 167.5, 819.0, 180.0, 808.6, 193.8, 798.9, 208.9, 790.1, 225.2, 782.1, 242.5, 775.1, 260.7, 769.1, 279.6, 764.0, 299.2, 760.1, 319.2, 757.3, 339.5, 755.6, 360.0, 755.0, 380.5, 755.6, 400.8, 757.3, 420.8, 760.1, 440.4, 764.0, 459.3, 769.1, 477.5, 775.1, 494.8, 782.1, 511.1, 790.1, 526.2, 798.9, 540.0, 808.6, 552.5, 819.0, 563.5, 830.0, 573.0, 841.6, 580.8, 853.7, 587.0, 866.2, 591.4, 879.0, 594.1, 891.9, 595.0, 905.0, 595.0, 995.0]),
  LogoShape('star', null, 'polygon', [351.8, 854.8, 353.2, 852.6, 355.1, 850.9, 357.4, 849.8, 360.0, 849.4, 362.6, 849.8, 364.9, 850.9, 366.8, 852.6, 368.2, 854.8, 373.9, 867.9, 374.3, 868.6, 374.7, 869.2, 375.2, 869.7, 375.8, 870.2, 376.5, 870.6, 377.1, 870.9, 377.9, 871.2, 378.6, 871.3, 392.9, 872.7, 395.4, 873.3, 397.6, 874.6, 399.4, 876.5, 400.5, 878.8, 400.9, 881.4, 400.6, 884.0, 399.6, 886.3, 397.9, 888.3, 387.2, 897.8, 386.7, 898.3, 386.2, 899.0, 385.9, 899.6, 385.6, 900.3, 385.4, 901.1, 385.3, 901.8, 385.3, 902.6, 385.4, 903.3, 388.5, 917.3, 388.7, 919.9, 388.1, 922.4, 386.9, 924.6, 385.0, 926.5, 382.7, 927.7, 380.2, 928.2, 377.6, 927.9, 375.2, 926.9, 362.9, 919.7, 362.2, 919.4, 361.5, 919.1, 360.8, 919.0, 360.0, 918.9, 359.2, 919.0, 358.5, 919.1, 357.8, 919.4, 357.1, 919.7, 344.8, 926.9, 342.4, 927.9, 339.8, 928.2, 337.3, 927.7, 335.0, 926.5, 333.1, 924.6, 331.9, 922.4, 331.3, 919.9, 331.5, 917.3, 334.6, 903.3, 334.7, 902.6, 334.7, 901.8, 334.6, 901.1, 334.4, 900.3, 334.1, 899.6, 333.8, 899.0, 333.3, 898.3, 332.8, 897.8, 322.1, 888.3, 320.4, 886.3, 319.4, 884.0, 319.1, 881.4, 319.5, 878.8, 320.6, 876.5, 322.4, 874.6, 324.6, 873.3, 327.1, 872.7, 341.4, 871.3, 342.1, 871.2, 342.9, 870.9, 343.5, 870.6, 344.2, 870.2, 344.8, 869.7, 345.3, 869.2, 345.7, 868.6, 346.1, 867.9]),
  LogoShape('hair', null, 'circle', [360.0, 548.0, 190.0]),
  LogoShape('hair', null, 'circle', [285.0, 382.0, 52.0]),
  LogoShape('hair', null, 'circle', [372.0, 360.0, 50.0]),
  LogoShape('hair', null, 'circle', [452.0, 392.0, 44.0]),
  LogoShape('hair', null, 'circle', [222.0, 440.0, 40.0]),
  LogoShape('skin', null, 'circle', [190.0, 605.0, 38.0]),
  LogoShape('skin', null, 'circle', [530.0, 605.0, 38.0]),
  LogoShape('skin', null, 'circle', [360.0, 588.0, 170.0]),
  LogoShape('hair', null, 'ellipse', [318.0, 448.0, 88.0, 46.0]),
  LogoShape('cheek', null, 'circle', [262.0, 655.0, 27.0]),
  LogoShape('cheek', null, 'circle', [458.0, 655.0, 27.0]),
  LogoShape('face', 'eyes', 'ellipse', [302.0, 595.0, 21.0, 28.0]),
  LogoShape('face', 'eyes', 'ellipse', [418.0, 595.0, 21.0, 28.0]),
  LogoShape('face', 'mouth', 'mouth', [360.0, 668.0, 40.0, 30.0]),
  LogoShape('shirt', 'arm', 'capsule', [195.0, 865.0, 118.0, 712.0, 74.0]),
  LogoShape('skin', 'arm', 'circle', [104.0, 684.0, 46.0]),
];
