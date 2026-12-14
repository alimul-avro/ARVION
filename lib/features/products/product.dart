import 'package:flutter/foundation.dart';

import '../../core/utils/formatters.dart';

@immutable
class Category {
  const Category({this.id, required this.name});

  final int? id;
  final String name;

  factory Category.fromMap(Map<String, Object?> map) =>
      Category(id: map.intOrNull('id'), name: map.stringOf('name'));
}

@immutable
class Unit {
  const Unit({this.id, required this.name, required this.shortName});

  final int? id;
  final String name;
  final String shortName;

  factory Unit.fromMap(Map<String, Object?> map) => Unit(
        id: map.intOrNull('id'),
        name: map.stringOf('name'),
        shortName: map.stringOf('short_name'),
      );
}

@immutable
class Product {
  const Product({
    this.id,
    required this.name,
    this.sku = '',
    this.barcode = '',
    this.categoryId,
    this.unitId,
    this.description = '',
    this.purchasePriceMinor = 0,
    this.salePriceMinor = 0,
    this.openingStock = 0,
    this.minStock = 0,
    this.isService = false,
    this.imagePath,
    this.isActive = true,
    this.currentStock = 0,
    this.categoryName,
    this.unitShortName,
  });

  final int? id;
  final String name;
  final String sku;
  final String barcode;
  final int? categoryId;
  final int? unitId;
  final String description;
  final int purchasePriceMinor;
  final int salePriceMinor;
  final double openingStock;
  final double minStock;
  final bool isService;
  final String? imagePath;
  final bool isActive;

  /// Derived from the stock ledger (sum of movements); 0 for services.
  final double currentStock;
  final String? categoryName;
  final String? unitShortName;

  bool get isLowStock =>
      !isService && currentStock <= minStock && currentStock > 0;

  bool get isOutOfStock => !isService && currentStock <= 0;

  double get stockValueMajor => currentStock * purchasePriceMinor;

  int get stockValueMinor => (currentStock * purchasePriceMinor).round();

  Product copyWith({
    int? id,
    String? name,
    String? sku,
    String? barcode,
    int? categoryId,
    int? unitId,
    String? description,
    int? purchasePriceMinor,
    int? salePriceMinor,
    double? openingStock,
    double? minStock,
    bool? isService,
    String? imagePath,
    bool? isActive,
    double? currentStock,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      sku: sku ?? this.sku,
      barcode: barcode ?? this.barcode,
      categoryId: categoryId ?? this.categoryId,
      unitId: unitId ?? this.unitId,
      description: description ?? this.description,
      purchasePriceMinor: purchasePriceMinor ?? this.purchasePriceMinor,
      salePriceMinor: salePriceMinor ?? this.salePriceMinor,
      openingStock: openingStock ?? this.openingStock,
      minStock: minStock ?? this.minStock,
      isService: isService ?? this.isService,
      imagePath: imagePath ?? this.imagePath,
      isActive: isActive ?? this.isActive,
      currentStock: currentStock ?? this.currentStock,
      categoryName: categoryName,
      unitShortName: unitShortName,
    );
  }

  factory Product.fromMap(Map<String, Object?> map) {
    return Product(
      id: map.intOrNull('id'),
      name: map.stringOf('name'),
      sku: map.stringOf('sku'),
      barcode: map.stringOf('barcode'),
      categoryId: map.intOrNull('category_id'),
      unitId: map.intOrNull('unit_id'),
      description: map.stringOf('description'),
      purchasePriceMinor: map.intOf('purchase_price_minor'),
      salePriceMinor: map.intOf('sale_price_minor'),
      openingStock: map.doubleOf('opening_stock'),
      minStock: map.doubleOf('min_stock'),
      isService: map.boolOf('is_service'),
      imagePath: map.stringOrNull('image_path'),
      isActive: map.boolOf('is_active'),
      currentStock: map.doubleOf('current_stock'),
      categoryName: map.stringOrNull('category_name'),
      unitShortName: map.stringOrNull('unit_short_name'),
    );
  }
}
