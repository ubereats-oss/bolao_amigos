const admin = require('firebase-admin');
const serviceAccount = require('../seed/serviceAccountKeyBolao.json');

admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });

const db = admin.firestore();

async function main() {
  const groups = await db.collection('bolao_groups').get();
  console.log(`${groups.size} grupo(s) encontrado(s). Atualizando...\n`);

  let updated = 0;
  for (const doc of groups.docs) {
    const membersSnap = await doc.ref.collection('members').count().get();
    const count = membersSnap.data().count ?? 0;
    await doc.ref.update({ member_count: count });
    console.log(`✓ ${doc.data().name}: ${count} membro(s)`);
    updated++;
  }

  console.log(`\nConcluído. ${updated} grupo(s) atualizado(s).`);
  process.exit(0);
}

main().catch(err => {
  console.error('Erro:', err.message);
  process.exit(1);
});
