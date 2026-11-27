class MachineProfile {
  String name;
  double bedWidth;
  double bedHeight;
  double margin;
  double spacing;

  MachineProfile({
    this.name = 'GRAVORA 150×150',
    this.bedWidth = 150.0,
    this.bedHeight = 150.0,
    this.margin = 3.0,
    this.spacing = 2.5,
  });

  double get usableWidth => bedWidth - 2 * margin;
  double get usableHeight => bedHeight - 2 * margin;

  factory MachineProfile.fromJson(Map<String, dynamic> json) {
    return MachineProfile(
      name: json['name'] ?? 'GRAVORA 150×150',
      bedWidth: (json['bed_width'] as num? ?? 150.0).toDouble(),
      bedHeight: (json['bed_height'] as num? ?? 150.0).toDouble(),
      margin: (json['margin'] as num? ?? 3.0).toDouble(),
      spacing: (json['spacing'] as num? ?? 2.5).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'bed_width': bedWidth,
        'bed_height': bedHeight,
        'margin': margin,
        'spacing': spacing,
      };
}

