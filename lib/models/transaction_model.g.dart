// GENERATED CODE - DO NOT MODIFY BY HAND
 
part of 'transaction_model.dart';
 
// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************
 
class TransactionModelAdapter extends TypeAdapter<TransactionModel> {
  @override
  final int typeId = 1;
 
  @override
  TransactionModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TransactionModel(
      amount:   fields[0] as double,
      category: fields[1] as String,
      note:     fields[2] as String,
      date:     fields[3] as DateTime,
      // Field 4 may not exist in old Hive data �" default to false safely
      isManual: fields[4] as bool? ?? false,
    );
  }
 
  @override
  void write(BinaryWriter writer, TransactionModel obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.amount)
      ..writeByte(1)
      ..write(obj.category)
      ..writeByte(2)
      ..write(obj.note)
      ..writeByte(3)
      ..write(obj.date)
      ..writeByte(4)
      ..write(obj.isManual);
  }
 
  @override
  int get hashCode => typeId.hashCode;
 
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransactionModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}