const admin = require('firebase-admin');
const serviceAccount = require('../seed/serviceAccountKeyBolao.json');

admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });

const db = admin.firestore();

async function latestTimestamp(memberRef) {
  const collections = ['predictions', 'extra_predictions', 'knockout_predictions'];
  let latest = null;

  for (const col of collections) {
    const snap = await memberRef.collection(col)
      .orderBy('saved_at', 'desc')
      .limit(1)
      .get();

    if (!snap.empty) {
      const ts = snap.docs[0].data().saved_at;
      if (ts && (!latest || ts.toMillis() > latest.toMillis())) {
        latest = ts;
      }
    }
  }

  return latest;
}

async function main() {
  const groups = await db.collection('bolao_groups').get();
  console.log(`${groups.size} grupo(s) encontrado(s).\n`);

  for (const groupDoc of groups.docs) {
    const members = await groupDoc.ref.collection('members').get();
    let groupLatest = null;

    for (const memberDoc of members.docs) {
      const ts = await latestTimestamp(memberDoc.ref);
      if (ts && (!groupLatest || ts.toMillis() > groupLatest.toMillis())) {
        groupLatest = ts;
      }
    }

    if (groupLatest) {
      await groupDoc.ref.update({ last_accessed_at: groupLatest });
      console.log(`✓ ${groupDoc.data().name}: ${groupLatest.toDate().toLocaleString('pt-BR')}`);
    } else {
      console.log(`– ${groupDoc.data().name}: sem atividade registrada`);
    }
  }

  console.log('\nConcluído.');
  process.exit(0);
}

main().catch(err => {
  console.error('Erro:', err.message);
  process.exit(1);
});
