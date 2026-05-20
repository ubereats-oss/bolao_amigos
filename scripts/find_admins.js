const admin = require('firebase-admin');
const serviceAccount = require('../seed/serviceAccountKeyBolao.json');

admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });

admin.firestore()
  .collection('users')
  .where('is_admin', '==', true)
  .get()
  .then(snap => {
    if (snap.empty) {
      console.log('Nenhum admin encontrado.');
    } else {
      console.log(`${snap.size} admin(s) encontrado(s):\n`);
      snap.forEach(d => {
        const data = d.data();
        console.log(`uid:   ${d.id}`);
        console.log(`nome:  ${data.name ?? '(sem nome)'}`);
        console.log(`email: ${data.email ?? '(sem email)'}`);
        console.log('---');
      });
    }
    process.exit(0);
  })
  .catch(err => {
    console.error('Erro:', err.message);
    process.exit(1);
  });
