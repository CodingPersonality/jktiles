import 'package:flutter_riverpod/misc.dart';

import 'package:jktiles/features/auth/data/auth_repository.dart';
import 'package:jktiles/features/auth/domain/app_user.dart';
import 'package:jktiles/features/auth/presentation/auth_providers.dart';
import 'package:jktiles/features/catalog/data/tile_catalog_repository.dart';
import 'package:jktiles/features/catalog/domain/tile_product.dart';
import 'package:jktiles/features/catalog/presentation/catalog_providers.dart';
import 'package:jktiles/features/salesmen/data/salesmen_repository.dart';
import 'package:jktiles/features/salesmen/domain/salesman_models.dart';
import 'package:jktiles/features/salesmen/presentation/salesmen_providers.dart';

/// Isolated test-only data fixtures so `lib/` stays 100% free of dummy data.
class TestFixtures {
  const TestFixtures._();

  static final List<TileProduct> tiles = [
    const TileProduct(
      id: 'jk-001',
      name: 'Calacatta Aurelia Gold',
      sku: 'JK-CAL-1200',
      category: TileCategory.floor,
      rooms: [TileRoom.livingRoom, TileRoom.commercial],
      sizeLabel: '600x1200 mm',
      widthMm: 600,
      heightMm: 1200,
      tilesPerBox: 2,
      coverageSqFtPerBox: 15.5,
      finish: TileFinish.glossy,
      colorName: 'Ivory Gold',
      ratePerSqFt: 145,
      inStock: true,
      primaryColorHex: 0xFFF3EFE6,
      veinColorHex: 0xFFC59B27,
      description: 'Test porcelain floor slab.',
    ),
    const TileProduct(
      id: 'jk-002',
      name: 'Nero Marquina Royale',
      sku: 'JK-NER-1200',
      category: TileCategory.floor,
      rooms: [TileRoom.livingRoom, TileRoom.bathroom, TileRoom.commercial],
      sizeLabel: '600x1200 mm',
      widthMm: 600,
      heightMm: 1200,
      tilesPerBox: 2,
      coverageSqFtPerBox: 15.5,
      finish: TileFinish.glossy,
      colorName: 'Obsidian Black',
      ratePerSqFt: 162,
      inStock: true,
      primaryColorHex: 0xFF1E1F24,
      veinColorHex: 0xFFD9C398,
      description: 'Test obsidian floor slab.',
    ),
    const TileProduct(
      id: 'jk-003',
      name: 'Travertino Sand Carving',
      sku: 'JK-TRV-600',
      category: TileCategory.floor,
      rooms: [TileRoom.livingRoom, TileRoom.outdoor],
      sizeLabel: '600x600 mm',
      widthMm: 600,
      heightMm: 600,
      tilesPerBox: 4,
      coverageSqFtPerBox: 15.5,
      finish: TileFinish.matte,
      colorName: 'Warm Sand',
      ratePerSqFt: 68,
      inStock: true,
      primaryColorHex: 0xFFD8CCB8,
      veinColorHex: 0xFFB8A68E,
      description: 'Test travertine tile.',
    ),
  ];

  static final List<SalesmanProfile> salesmen = [
    SalesmanProfile(
      id: 'slm-arjun',
      name: 'Arjun Rao',
      code: 'JK-SLM-01',
      companyName: 'JK Trading Co. · Indiranagar',
      phone: '9845011223',
      territory: 'East Bengaluru',
      email: 'arjun.rao@jktiles.co',
      monthlyTargetInr: 450000,
      isActive: true,
      updatedAt: DateTime(2026, 12, 9, 10, 0),
    ),
    SalesmanProfile(
      id: 'slm-vikram',
      name: 'Vikram Nair',
      code: 'JK-SLM-02',
      companyName: 'JK Trading Co. · Whitefield',
      phone: '9880233445',
      territory: 'Whitefield & ITPL',
      email: 'vikram.nair@jktiles.co',
      monthlyTargetInr: 600000,
      isActive: true,
      updatedAt: DateTime(2026, 12, 9, 8, 0),
    ),
  ];

  static final Map<String, List<SalesmanLedgerEntry>> ledgers = {
    'slm-arjun': [
      SalesmanLedgerEntry(
        id: 'led-arjun-1',
        salesmanId: 'slm-arjun',
        entryType: LedgerEntryType.sale,
        referenceNo: 'INV-2026-412',
        customerName: 'Mercury Residency',
        tileSummary: 'Calacatta Aurelia Gold · 600×1200 mm',
        totalBoxes: 42,
        totalSqFt: 651.00,
        amountInr: 94395.00,
        paymentMode: 'Credit 15d',
        notes: 'Test delivery',
        createdByUid: 'test-admin',
        entryDate: DateTime(2026, 12, 3),
        createdAt: DateTime(2026, 12, 3, 11, 20),
      ),
      SalesmanLedgerEntry(
        id: 'led-arjun-2',
        salesmanId: 'slm-arjun',
        entryType: LedgerEntryType.payment,
        referenceNo: 'RCP-2026-109',
        customerName: 'Mercury Residency',
        tileSummary: 'NEFT Receipt Against INV-412',
        totalBoxes: 0,
        totalSqFt: 0,
        amountInr: 60000.00,
        paymentMode: 'NEFT',
        notes: 'Part settlement',
        createdByUid: 'test-admin',
        entryDate: DateTime(2026, 12, 5),
        createdAt: DateTime(2026, 12, 5, 16, 10),
      ),
    ],
  };

  static const List<AppUser> teamAccounts = [
    AppUser(
      id: 'slm-arjun',
      name: 'Arjun Rao',
      email: 'arjun.rao@jktiles.co',
      role: UserRole.salesman,
      companyName: 'JK Trading Co. · Indiranagar',
      salesmanCode: 'JK-SLM-01',
      territory: 'East Bengaluru',
      phone: '9845011223',
      isPreviewSession: true,
      isActive: true,
    ),
  ];

  static List<Override> providerOverrides({
    bool? authGateEnabled,
    List<TileProduct>? customTiles,
    AppUser? initialUser,
  }) {
    return [
      tileCatalogRepositoryProvider.overrideWithValue(
        LocalTileCatalogRepository(initialTiles: customTiles ?? tiles),
      ),
      salesmenRepositoryProvider.overrideWithValue(
        LocalSalesmenRepository(
          initialSalesmen: salesmen,
          initialLedgers: ledgers,
        ),
      ),
      authRepositoryProvider.overrideWithValue(
        PreviewAuthRepository(
          initialUser: initialUser,
          initialTeamAccounts: teamAccounts,
        ),
      ),
      if (authGateEnabled != null)
        authGateEnabledProvider.overrideWithValue(authGateEnabled),
    ];
  }
}
