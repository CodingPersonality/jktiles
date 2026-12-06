import '../domain/tile_product.dart';

/// Catalog data contract (Cloud Firestore in live app, local seed fallback).
abstract interface class TileCatalogRepository {
  Future<List<TileProduct>> fetchTiles({bool includeDealerPrices = false});
  Future<void> saveTile(TileProduct tile);
  Future<void> deleteTile(String tileId);
}

/// Curated sample catalog for JKtiles offline preview and testing.
class LocalSeedTileCatalogRepository implements TileCatalogRepository {
  LocalSeedTileCatalogRepository();

  static const List<TileProduct> seedTiles = [
    TileProduct(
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
      customerPricePerSqFt: 145,
      dealerPricePerSqFt: 118,
      inStock: true,
      primaryColorHex: 0xFFF3EFE6,
      veinColorHex: 0xFFC59B27,
      description:
          'Italian-inspired porcelain slab with warm gold veining for luxury living areas and hotel lobbies.',
    ),
    TileProduct(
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
      finish: TileFinish.satin,
      colorName: 'Charcoal',
      customerPricePerSqFt: 158,
      dealerPricePerSqFt: 129,
      inStock: true,
      primaryColorHex: 0xFF1E1F24,
      veinColorHex: 0xFFD4AF37,
      description:
          'Deep charcoal vitrified stone tile with fine champagne-gold mineral veins and silky satin touch.',
    ),
    TileProduct(
      id: 'jk-003',
      name: 'Travertino Sand Carving',
      sku: 'JK-TRV-800',
      category: TileCategory.floor,
      rooms: [TileRoom.livingRoom, TileRoom.kitchen],
      sizeLabel: '800x1600 mm',
      widthMm: 800,
      heightMm: 1600,
      tilesPerBox: 2,
      coverageSqFtPerBox: 27.55,
      finish: TileFinish.carving,
      colorName: 'Warm Beige',
      customerPricePerSqFt: 185,
      dealerPricePerSqFt: 152,
      inStock: true,
      primaryColorHex: 0xFFD8CAB4,
      veinColorHex: 0xFFA68B67,
      description:
          'Large-format carving-finish travertine look with subtle tactile reliefs for seamless open-plan floors.',
    ),
    TileProduct(
      id: 'jk-004',
      name: 'Pietra Grey Matte',
      sku: 'JK-PGR-600',
      category: TileCategory.floor,
      rooms: [TileRoom.bathroom, TileRoom.kitchen, TileRoom.livingRoom],
      sizeLabel: '600x600 mm',
      widthMm: 600,
      heightMm: 600,
      tilesPerBox: 4,
      coverageSqFtPerBox: 15.5,
      finish: TileFinish.matte,
      colorName: 'Slate Grey',
      customerPricePerSqFt: 88,
      dealerPricePerSqFt: 71,
      inStock: true,
      primaryColorHex: 0xFF5D6168,
      veinColorHex: 0xFFD5D7DB,
      description:
          'Slip-resistant matte slate porcelain suited for modern bathrooms, kitchens, and high-traffic corridors.',
    ),
    TileProduct(
      id: 'jk-005',
      name: 'Statuario Pearl Gloss',
      sku: 'JK-STA-600',
      category: TileCategory.wall,
      rooms: [TileRoom.bathroom, TileRoom.kitchen],
      sizeLabel: '300x600 mm',
      widthMm: 300,
      heightMm: 600,
      tilesPerBox: 6,
      coverageSqFtPerBox: 11.62,
      finish: TileFinish.glossy,
      colorName: 'Pearl White',
      customerPricePerSqFt: 72,
      dealerPricePerSqFt: 58,
      inStock: true,
      primaryColorHex: 0xFFEDEAE4,
      veinColorHex: 0xFF8A8E94,
      description:
          'Bright glossy ceramic wall tile designed for easy-clean kitchen backsplashes and shower walls.',
    ),
    TileProduct(
      id: 'jk-006',
      name: 'Basaltina Outdoor Grip',
      sku: 'JK-BAS-600',
      category: TileCategory.outdoor,
      rooms: [TileRoom.outdoor, TileRoom.commercial],
      sizeLabel: '600x600 mm',
      widthMm: 600,
      heightMm: 600,
      tilesPerBox: 4,
      coverageSqFtPerBox: 15.5,
      finish: TileFinish.rustic,
      colorName: 'Basalt Dark',
      customerPricePerSqFt: 110,
      dealerPricePerSqFt: 89,
      inStock: true,
      primaryColorHex: 0xFF34373D,
      veinColorHex: 0xFF666A73,
      description:
          'Heavy-duty R11 anti-skid exterior stone tile engineered for terraces, driveways, and patio decks.',
    ),
    TileProduct(
      id: 'jk-007',
      name: 'Terracotta Corten Elevation',
      sku: 'JK-TER-300',
      category: TileCategory.elevation,
      rooms: [TileRoom.outdoor, TileRoom.livingRoom],
      sizeLabel: '300x600 mm',
      widthMm: 300,
      heightMm: 600,
      tilesPerBox: 5,
      coverageSqFtPerBox: 9.69,
      finish: TileFinish.rustic,
      colorName: 'Terracotta',
      customerPricePerSqFt: 96,
      dealerPricePerSqFt: 78,
      inStock: true,
      primaryColorHex: 0xFF9C543E,
      veinColorHex: 0xFF5A2E22,
      description:
          'Architectural textured facade and feature-wall tile with warm weathered bronze undertones.',
    ),
    TileProduct(
      id: 'jk-008',
      name: 'Onyx Emerald Luxe',
      sku: 'JK-ONX-1200',
      category: TileCategory.wall,
      rooms: [TileRoom.livingRoom, TileRoom.bathroom, TileRoom.commercial],
      sizeLabel: '600x1200 mm',
      widthMm: 600,
      heightMm: 1200,
      tilesPerBox: 2,
      coverageSqFtPerBox: 15.5,
      finish: TileFinish.glossy,
      colorName: 'Emerald',
      customerPricePerSqFt: 172,
      dealerPricePerSqFt: 140,
      inStock: false,
      primaryColorHex: 0xFF1E483E,
      veinColorHex: 0xFFD4AF37,
      description:
          'Statement translucent-effect onyx slab with emerald depth and golden crystalline highlights.',
    ),
    TileProduct(
      id: 'jk-009',
      name: 'Alabaster Satin Subway',
      sku: 'JK-ALA-300',
      category: TileCategory.wall,
      rooms: [TileRoom.kitchen, TileRoom.bathroom],
      sizeLabel: '300x600 mm',
      widthMm: 300,
      heightMm: 600,
      tilesPerBox: 6,
      coverageSqFtPerBox: 11.62,
      finish: TileFinish.satin,
      colorName: 'Ivory',
      customerPricePerSqFt: 68,
      dealerPricePerSqFt: 54,
      inStock: true,
      primaryColorHex: 0xFFEAE2D3,
      veinColorHex: 0xFFC8BEAC,
      description:
          'Soft satin ceramic wall tile offering low-glare warmth for contemporary kitchens and vanity walls.',
    ),
    TileProduct(
      id: 'jk-010',
      name: 'Bottega Limestone',
      sku: 'JK-BOT-800',
      category: TileCategory.floor,
      rooms: [TileRoom.livingRoom, TileRoom.kitchen, TileRoom.commercial],
      sizeLabel: '800x1600 mm',
      widthMm: 800,
      heightMm: 1600,
      tilesPerBox: 2,
      coverageSqFtPerBox: 27.55,
      finish: TileFinish.matte,
      colorName: 'Warm Grey',
      customerPricePerSqFt: 165,
      dealerPricePerSqFt: 135,
      inStock: true,
      primaryColorHex: 0xFF9C968D,
      veinColorHex: 0xFF6B665F,
      description:
          'Full-body rectified limestone porcelain combining subtle stone grain with minimal grout lines.',
    ),
  ];

  final List<TileProduct> _tiles = List<TileProduct>.of(seedTiles);

  @override
  Future<List<TileProduct>> fetchTiles({bool includeDealerPrices = false}) async =>
      List.unmodifiable(_tiles);

  @override
  Future<void> saveTile(TileProduct tile) async {
    final index = _tiles.indexWhere((t) => t.id == tile.id);
    if (index == -1) {
      _tiles.insert(0, tile);
    } else {
      _tiles[index] = tile;
    }
  }

  @override
  Future<void> deleteTile(String tileId) async {
    _tiles.removeWhere((t) => t.id == tileId);
  }
}
