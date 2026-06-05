import 'package:hive/hive.dart';
 
part 'transaction_model.g.dart';
 
@HiveType(typeId: 1)
class TransactionModel extends HiveObject {
  @HiveField(0)
  double amount;
 
  @HiveField(1)
  String category;
 
  @HiveField(2)
  String note;
 
  @HiveField(3)
  DateTime date;
 
  // Field 4: whether this was added manually (vs auto-parsed)
  // Defaults to false so existing Hive data is not broken.
  @HiveField(4, defaultValue: false)
  bool isManual;
 
  TransactionModel({
    required this.amount,
    required this.category,
    required this.note,
    required this.date,
    this.isManual = false,
  });
}