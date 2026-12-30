class SlideItem {
  final String id;
  final String imagePath;
  double durationSeconds;

  SlideItem({
    required this.id,
    required this.imagePath,
    this.durationSeconds = 3.0,
  });
}
