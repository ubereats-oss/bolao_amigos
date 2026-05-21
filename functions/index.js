const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const nodemailer = require('nodemailer');

const gmailUser = defineSecret('GMAIL_USER');
const gmailPass = defineSecret('GMAIL_PASS');

exports.solicitarAcesso = onCall(
  {
    region: 'southamerica-east1',
    secrets: [gmailUser, gmailPass],
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', 'Usuário não autenticado.');
    }

    const { groupName, inviteCode, adminEmail, requesterEmail } = request.data;

    if (!groupName || !inviteCode) {
      throw new HttpsError('invalid-argument', 'Dados incompletos.');
    }

    const transporter = nodemailer.createTransport({
      service: 'gmail',
      auth: {
        user: gmailUser.value(),
        pass: gmailPass.value(),
      },
    });

    const adminInfo = adminEmail
      ? `Admin do bolão: ${adminEmail}`
      : `Código do bolão: ${inviteCode}`;

    const requesterInfo = requesterEmail
      ? `Solicitante: ${requesterEmail}`
      : '';

    await transporter.sendMail({
      from: `"Bolão com Amigos" <${gmailUser.value()}>`,
      to: 'sallesconsultant@gmail.com',
      subject: `Solicitação de acesso — ${groupName}`,
      text: [
        `Olá,`,
        ``,
        `Um usuário quer participar do bolão "${groupName}" (código: ${inviteCode}).`,
        ``,
        adminInfo,
        requesterInfo,
        ``,
        `Por favor, abra o grupo para que ele possa entrar.`,
      ].filter(Boolean).join('\n'),
    });

    return { success: true };
  }
);
