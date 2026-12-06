/**
 * Grants Admin Catalog Editor permission (`admins/{uid}`) to a registered user.
 *
 * Usage (requires Firebase Admin service account JSON key):
 *   $env:GOOGLE_APPLICATION_CREDENTIALS="C:\path\to\serviceAccountKey.json"
 *   node tool/grant_admin.cjs user@example.com
 */

const { initializeApp, applicationDefault } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');

const email = process.argv[2];
if (!email) {
  console.error('Usage: node tool/grant_admin.cjs <user-email>');
  process.exit(1);
}

initializeApp({
  credential: applicationDefault(),
  projectId: 'jktiles-app-2026',
});

async function run() {
  const user = await getAuth().getUserByEmail(email.trim());
  await getFirestore().collection('admins').doc(user.uid).set({
    uid: user.uid,
    email: user.email || email.trim(),
    grantedAt: FieldValue.serverTimestamp(),
  });
  console.log(`Granted Admin access to ${user.email} (uid: ${user.uid}).`);
}

run().catch((err) => {
  console.error('Failed to grant admin:', err);
  process.exit(1);
});
