/**
 * One-time Cloud Firestore seeding script for JKtiles (`jktiles-app-2026`).
 *
 * Usage (requires a Firebase Admin service account key JSON file):
 *   1. Download a service account key from:
 *      https://console.firebase.google.com/project/jktiles-app-2026/settings/serviceaccounts/adminsdk
 *   2. Run in PowerShell:
 *      $env:GOOGLE_APPLICATION_CREDENTIALS="C:\path\to\serviceAccountKey.json"
 *      npx -y -p firebase-admin node tool/seed_firestore.cjs
 */

const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

initializeApp({
  credential: applicationDefault(),
  projectId: 'jktiles-app-2026',
});

const db = getFirestore();

const seedTiles = [
  {
    id: 'jk-001',
    name: 'Calacatta Aurelia Gold',
    sku: 'JK-CAL-1200',
    category: 'floor',
    rooms: ['livingRoom', 'commercial'],
    sizeLabel: '600x1200 mm',
    widthMm: 600,
    heightMm: 1200,
    tilesPerBox: 2,
    coverageSqFtPerBox: 15.5,
    finish: 'glossy',
    colorName: 'Ivory Gold',
    customerPricePerSqFt: 145,
    dealerPricePerSqFt: 118,
    inStock: true,
    primaryColorHex: 0xFFF3EFE6,
    veinColorHex: 0xFFC59B27,
    description:
      'Italian-inspired porcelain slab with warm gold veining for luxury living areas and hotel lobbies.',
  },
  {
    id: 'jk-002',
    name: 'Nero Marquina Royale',
    sku: 'JK-NER-1200',
    category: 'floor',
    rooms: ['livingRoom', 'bathroom', 'commercial'],
    sizeLabel: '600x1200 mm',
    widthMm: 600,
    heightMm: 1200,
    tilesPerBox: 2,
    coverageSqFtPerBox: 15.5,
    finish: 'satin',
    colorName: 'Charcoal',
    customerPricePerSqFt: 158,
    dealerPricePerSqFt: 129,
    inStock: true,
    primaryColorHex: 0xFF1E1F24,
    veinColorHex: 0xFFD4AF37,
    description:
      'Deep charcoal vitrified stone tile with fine champagne-gold mineral veins and silky satin touch.',
  },
  {
    id: 'jk-003',
    name: 'Travertino Sand Carving',
    sku: 'JK-TRV-800',
    category: 'floor',
    rooms: ['livingRoom', 'kitchen'],
    sizeLabel: '800x1600 mm',
    widthMm: 800,
    heightMm: 1600,
    tilesPerBox: 2,
    coverageSqFtPerBox: 27.55,
    finish: 'carving',
    colorName: 'Warm Beige',
    customerPricePerSqFt: 185,
    dealerPricePerSqFt: 152,
    inStock: true,
    primaryColorHex: 0xFFD8CAB4,
    veinColorHex: 0xFFA68B67,
    description:
      'Large-format carving-finish travertine look with subtle tactile reliefs for seamless open-plan floors.',
  },
  {
    id: 'jk-004',
    name: 'Pietra Grey Matte',
    sku: 'JK-PGR-600',
    category: 'floor',
    rooms: ['bathroom', 'kitchen', 'livingRoom'],
    sizeLabel: '600x600 mm',
    widthMm: 600,
    heightMm: 600,
    tilesPerBox: 4,
    coverageSqFtPerBox: 15.5,
    finish: 'matte',
    colorName: 'Slate Grey',
    customerPricePerSqFt: 88,
    dealerPricePerSqFt: 71,
    inStock: true,
    primaryColorHex: 0xFF5D6168,
    veinColorHex: 0xFFD5D7DB,
    description:
      'Slip-resistant matte slate porcelain suited for modern bathrooms, kitchens, and high-traffic corridors.',
  },
  {
    id: 'jk-005',
    name: 'Statuario Pearl Gloss',
    sku: 'JK-STA-600',
    category: 'wall',
    rooms: ['bathroom', 'kitchen'],
    sizeLabel: '300x600 mm',
    widthMm: 300,
    heightMm: 600,
    tilesPerBox: 6,
    coverageSqFtPerBox: 11.62,
    finish: 'glossy',
    colorName: 'Pearl White',
    customerPricePerSqFt: 72,
    dealerPricePerSqFt: 58,
    inStock: true,
    primaryColorHex: 0xFFEDEAE4,
    veinColorHex: 0xFF8A8E94,
    description:
      'Bright glossy ceramic wall tile designed for easy-clean kitchen backsplashes and shower walls.',
  },
  {
    id: 'jk-006',
    name: 'Basaltina Outdoor Grip',
    sku: 'JK-BAS-600',
    category: 'outdoor',
    rooms: ['outdoor', 'commercial'],
    sizeLabel: '600x600 mm',
    widthMm: 600,
    heightMm: 600,
    tilesPerBox: 4,
    coverageSqFtPerBox: 15.5,
    finish: 'rustic',
    colorName: 'Basalt Dark',
    customerPricePerSqFt: 110,
    dealerPricePerSqFt: 89,
    inStock: true,
    primaryColorHex: 0xFF34373D,
    veinColorHex: 0xFF666A73,
    description:
      'Heavy-duty R11 anti-skid exterior stone tile engineered for terraces, driveways, and patio decks.',
  },
  {
    id: 'jk-007',
    name: 'Terracotta Corten Elevation',
    sku: 'JK-TER-300',
    category: 'elevation',
    rooms: ['outdoor', 'livingRoom'],
    sizeLabel: '300x600 mm',
    widthMm: 300,
    heightMm: 600,
    tilesPerBox: 5,
    coverageSqFtPerBox: 9.69,
    finish: 'rustic',
    colorName: 'Terracotta',
    customerPricePerSqFt: 96,
    dealerPricePerSqFt: 78,
    inStock: true,
    primaryColorHex: 0xFF9C543E,
    veinColorHex: 0xFF5A2E22,
    description:
      'Architectural textured facade and feature-wall tile with warm weathered bronze undertones.',
  },
  {
    id: 'jk-008',
    name: 'Onyx Emerald Luxe',
    sku: 'JK-ONX-1200',
    category: 'wall',
    rooms: ['livingRoom', 'bathroom', 'commercial'],
    sizeLabel: '600x1200 mm',
    widthMm: 600,
    heightMm: 1200,
    tilesPerBox: 2,
    coverageSqFtPerBox: 15.5,
    finish: 'glossy',
    colorName: 'Emerald',
    customerPricePerSqFt: 172,
    dealerPricePerSqFt: 140,
    inStock: false,
    primaryColorHex: 0xFF1E483E,
    veinColorHex: 0xFFD4AF37,
    description:
      'Statement translucent-effect onyx slab with emerald depth and golden crystalline highlights.',
  },
  {
    id: 'jk-009',
    name: 'Alabaster Satin Subway',
    sku: 'JK-ALA-300',
    category: 'wall',
    rooms: ['kitchen', 'bathroom'],
    sizeLabel: '300x600 mm',
    widthMm: 300,
    heightMm: 600,
    tilesPerBox: 6,
    coverageSqFtPerBox: 11.62,
    finish: 'satin',
    colorName: 'Ivory',
    customerPricePerSqFt: 68,
    dealerPricePerSqFt: 54,
    inStock: true,
    primaryColorHex: 0xFFEAE2D3,
    veinColorHex: 0xFFC8BEAC,
    description:
      'Soft satin ceramic wall tile offering low-glare warmth for contemporary kitchens and vanity walls.',
  },
  {
    id: 'jk-010',
    name: 'Bottega Limestone',
    sku: 'JK-BOT-800',
    category: 'floor',
    rooms: ['livingRoom', 'kitchen', 'commercial'],
    sizeLabel: '800x1600 mm',
    widthMm: 800,
    heightMm: 1600,
    tilesPerBox: 2,
    coverageSqFtPerBox: 27.55,
    finish: 'matte',
    colorName: 'Warm Grey',
    customerPricePerSqFt: 165,
    dealerPricePerSqFt: 135,
    inStock: true,
    primaryColorHex: 0xFF9C968D,
    veinColorHex: 0xFF6B665F,
    description:
      'Full-body rectified limestone porcelain combining subtle stone grain with minimal grout lines.',
  },
];

async function run() {
  const batch = db.batch();
  for (const tile of seedTiles) {
    const { id, dealerPricePerSqFt, ...publicData } = tile;
    batch.set(db.collection('tiles').doc(id), publicData);
    batch.set(db.collection('dealer_prices').doc(id), {
      dealerPricePerSqFt,
    });
  }
  await batch.commit();

  const tilesSnap = await db.collection('tiles').get();
  const dealerSnap = await db.collection('dealer_prices').get();
  console.log(
    `Verified in Firestore: ${tilesSnap.size} tiles, ${dealerSnap.size} dealer_prices.`,
  );
}

run().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
