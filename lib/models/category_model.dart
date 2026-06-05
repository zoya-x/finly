import 'package:hive/hive.dart';

part 'category_model.g.dart';

@HiveType(typeId: 0)
class CategoryModel extends HiveObject {

  @HiveField(0)
  String title;

  @HiveField(1)
  int color;

  @HiveField(2)
  String emoji;

  @HiveField(3)
  double budget;

  @HiveField(4)
  double totalSpent; // 👈 THIS MUST EXIST

  CategoryModel({
    required this.title,
    required this.color,
    required this.emoji,
    required this.budget,
    this.totalSpent = 0, // 👈 IMPORTANT (prevents crash)
  });
}