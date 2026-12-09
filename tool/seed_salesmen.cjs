/**
 * One-time Cloud Firestore seeding script for Salesmen + Live Ledgers
 * in JK Tiles Co. (`jktiles-app-2026`).
 *
 * Usage (requires a Firebase Admin service account key JSON file):
 *   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\path\to\serviceAccountKey.json"
 *   node tool/seed_salesmen.cjs
 */

const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');

initializeApp({
  credential: applicationDefault(),
  projectId: 'jktiles-app-2026',
});

const db = getFirestore();

const seedSalesmen = [
  {
    id: 'slm-arjun',
    name: 'Arjun Rao',
    code: 'JK-SLM-01',
    roleType: 'salesman',
    companyName: 'JK Tiles Co. · Indiranagar',
    phone: '9845011223',
    territory: 'East Bengaluru',
    email: 'arjun.rao@jktiles.example',
    monthlyTargetInr: 450000,
    isActive: true,
    updatedAt: Timestamp.fromDate(new Date('2026-12-09T10:00:00Z')),
  },
  {
    id: 'slm-vikram',
    name: 'Vikram Nair',
    code: 'JK-SLM-02',
    roleType: 'salesman',
    companyName: 'JK Tiles Co. · Whitefield',
    phone: '9880233445',
    territory: 'Whitefield & ITPL',
    email: 'vikram.nair@jktiles.example',
    monthlyTargetInr: 600000,
    isActive: true,
    updatedAt: Timestamp.fromDate(new Date('2026-12-09T08:00:00Z')),
  },
  {
    id: 'slm-rohit',
    name: 'Rohit Verma',
    code: 'JK-SLM-03',
    roleType: 'salesman',
    companyName: 'JK Tiles Co. · Kalyan Nagar',
    phone: '9740055667',
    territory: 'North Bengaluru',
    email: 'rohit.verma@jktiles.example',
    monthlyTargetInr: 350000,
    isActive: true,
    updatedAt: Timestamp.fromDate(new Date('2026-12-09T05:00:00Z')),
  },
  {
    id: 'slm-meera',
    name: 'Meera Kulkarni',
    code: 'JK-SLM-04',
    roleType: 'salesman',
    companyName: 'JK Tiles Co. · Electronic City',
    phone: '9900177889',
    territory: 'South Bengaluru',
    email: 'meera.kulkarni@jktiles.example',
    monthlyTargetInr: 500000,
    isActive: true,
    updatedAt: Timestamp.fromDate(new Date('2026-12-08T10:00:00Z')),
  },
];

const seedLedgers = [
  {
    id: 'led-arjun-1',
    salesmanId: 'slm-arjun',
    entryType: 'sale',
    referenceNo: 'INV-2026-841',
    customerName: 'Skyline Residency · Block B',
    tileSummary: 'Calacatta Aurelia Gold · 600×1200 mm',
    totalBoxes: 48,
    totalSqFt: 744.0,
    amountInr: 107880.0,
    paymentMode: 'Credit 15d',
    notes: 'Delivered to Indiranagar site Gate 2.',
    createdByUid: 'seed-admin',
    entryDate: Timestamp.fromDate(new Date('2026-12-02T11:30:00Z')),
    createdAt: Timestamp.fromDate(new Date('2026-12-02T11:30:00Z')),
  },
  {
    id: 'led-arjun-2',
    salesmanId: 'slm-arjun',
    entryType: 'payment',
    referenceNo: 'RCP-2026-412',
    customerName: 'Skyline Residency · Block B',
    tileSummary: 'Part settlement via NEFT',
    totalBoxes: 0,
    totalSqFt: 0,
    amountInr: 65000.0,
    paymentMode: 'NEFT',
    notes: 'UTR #HDFC99281726 verified.',
    createdByUid: 'seed-admin',
    entryDate: Timestamp.fromDate(new Date('2026-12-05T16:15:00Z')),
    createdAt: Timestamp.fromDate(new Date('2026-12-05T16:15:00Z')),
  },
  {
    id: 'led-arjun-3',
    salesmanId: 'slm-arjun',
    entryType: 'sale',
    referenceNo: 'INV-2026-869',
    customerName: 'Greenwood Villas · Villa 14',
    tileSummary: 'Travertine Cream Matte · 600×600 mm',
    totalBoxes: 65,
    totalSqFt: 1007.5,
    amountInr: 68510.0,
    paymentMode: 'UPI on Delivery',
    notes: 'Ground floor foyer and kitchen',
    createdByUid: 'seed-admin',
    entryDate: Timestamp.fromDate(new Date('2026-12-08T14:00:00Z')),
    createdAt: Timestamp.fromDate(new Date('2026-12-08T14:00:00Z')),
  },
  {
    id: 'led-vik-1',
    salesmanId: 'slm-vikram',
    entryType: 'sale',
    referenceNo: 'INV-2026-820',
    customerName: 'Whitefield Trade Center',
    tileSummary: 'Nero Marquina Royale + Statuario',
    totalBoxes: 180,
    totalSqFt: 2790.0,
    amountInr: 342400.0,
    paymentMode: 'Credit 30d',
    notes: 'Monthly showroom project order.',
    createdByUid: 'seed-admin',
    entryDate: Timestamp.fromDate(new Date('2026-12-01T10:00:00Z')),
    createdAt: Timestamp.fromDate(new Date('2026-12-01T10:00:00Z')),
  },
  {
    id: 'led-vik-2',
    salesmanId: 'slm-vikram',
    entryType: 'return',
    referenceNo: 'CRN-2026-019',
    customerName: 'Whitefield Trade Center',
    tileSummary: 'Damaged pallet return · Nero Marquina',
    totalBoxes: 6,
    totalSqFt: 93.0,
    amountInr: 11997.0,
    paymentMode: 'Credit Note',
    notes: 'Transit corner chip verified by warehouse.',
    createdByUid: 'seed-admin',
    entryDate: Timestamp.fromDate(new Date('2026-12-04T13:20:00Z')),
    createdAt: Timestamp.fromDate(new Date('2026-12-04T13:20:00Z')),
  },
  {
    id: 'led-vik-3',
    salesmanId: 'slm-vikram',
    entryType: 'payment',
    referenceNo: 'RCP-2026-435',
    customerName: 'Whitefield Trade Center',
    tileSummary: 'RTGS Clearing Batch #18',
    totalBoxes: 0,
    totalSqFt: 0,
    amountInr: 225000.0,
    paymentMode: 'RTGS',
    notes: 'Cleared in HDFC account.',
    createdByUid: 'seed-admin',
    entryDate: Timestamp.fromDate(new Date('2026-12-07T17:45:00Z')),
    createdAt: Timestamp.fromDate(new Date('2026-12-07T17:45:00Z')),
  },
  {
    id: 'led-roh-1',
    salesmanId: 'slm-rohit',
    entryType: 'sale',
    referenceNo: 'INV-2026-852',
    customerName: 'Prestige North Point',
    tileSummary: 'Alabaster Satin Subway · 300×600 mm',
    totalBoxes: 90,
    totalSqFt: 1045.8,
    amountInr: 71114.4,
    paymentMode: 'Credit 15d',
    notes: 'Washroom dado wall lot.',
    createdByUid: 'seed-admin',
    entryDate: Timestamp.fromDate(new Date('2026-12-03T12:10:00Z')),
    createdAt: Timestamp.fromDate(new Date('2026-12-03T12:10:00Z')),
  },
  {
    id: 'led-roh-2',
    salesmanId: 'slm-rohit',
    entryType: 'payment',
    referenceNo: 'RCP-2026-441',
    customerName: 'Prestige North Point',
    tileSummary: 'UPI Settlement',
    totalBoxes: 0,
    totalSqFt: 0,
    amountInr: 50000.0,
    paymentMode: 'UPI',
    notes: 'Paid against INV-2026-852.',
    createdByUid: 'seed-admin',
    entryDate: Timestamp.fromDate(new Date('2026-12-08T11:00:00Z')),
    createdAt: Timestamp.fromDate(new Date('2026-12-08T11:00:00Z')),
  },
  {
    id: 'led-mee-1',
    salesmanId: 'slm-meera',
    entryType: 'sale',
    referenceNo: 'INV-2026-874',
    customerName: 'Neotown Commercial Plaza',
    tileSummary: 'Basaltina Slate Matte · 600×600 mm',
    totalBoxes: 115,
    totalSqFt: 1782.5,
    amountInr: 192510.0,
    paymentMode: 'Cheque 15d',
    notes: 'Corridor & lobby heavy-traffic porcelain.',
    createdByUid: 'seed-admin',
    entryDate: Timestamp.fromDate(new Date('2026-12-06T15:30:00Z')),
    createdAt: Timestamp.fromDate(new Date('2026-12-06T15:30:00Z')),
  },
];

async function run() {
  // Remove any legacy non-salesman documents if present
  const existingSnap = await db.collection('salesmen').get();
  const seedIds = new Set(seedSalesmen.map((s) => s.id));
  for (const doc of existingSnap.docs) {
    if (!seedIds.has(doc.id)) {
      const ledgerSnap = await doc.ref.collection('ledger').get();
      const delBatch = db.batch();
      for (const l of ledgerSnap.docs) {
        delBatch.delete(l.ref);
      }
      delBatch.delete(doc.ref);
      await delBatch.commit();
    }
  }

  const batch = db.batch();
  for (const person of seedSalesmen) {
    const { id, ...data } = person;
    batch.set(db.collection('salesmen').doc(id), data);
  }
  for (const entry of seedLedgers) {
    const { id, ...data } = entry;
    batch.set(
      db.collection('salesmen').doc(entry.salesmanId).collection('ledger').doc(id),
      data,
    );
  }
  await batch.commit();
  console.log(
    `Seeded ${seedSalesmen.length} salesmen and ${seedLedgers.length} ledger entries in Firestore.`,
  );
}

run().catch((err) => {
  console.error('Seed failed:', err);
  process.exit(1);
});
