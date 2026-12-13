import { App, getApp, initializeApp } from 'firebase-admin/app';
import { FieldValue, Timestamp, getFirestore } from 'firebase-admin/firestore';
import { getMessaging } from 'firebase-admin/messaging';
import * as logger from 'firebase-functions/logger';
import { onDocumentCreated } from 'firebase-functions/v2/firestore';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import {
  isDuplicateInitialTicketMessage,
  truncateForPush,
  validateCampaignPayload,
} from './validators';

// Líná inicializace výchozí [DEFAULT] aplikace (firebase-functions v2 si může
// předem vytvořit pojmenovanou interní app, takže getApps().length > 0 nestačí).
function ensureDefaultApp(): App {
  try {
    return getApp();
  } catch {
    return initializeApp();
  }
}

function getDb() {
  return getFirestore(ensureDefaultApp());
}

function getFcm() {
  return getMessaging(ensureDefaultApp());
}

interface AuthContextLike {
  uid: string;
  token: Record<string, unknown>;
}

/**
 * Ověří, že volající je přihlášený administrátor (Custom Claim `admin === true`
 * nebo záznam v `admins/{uid}` s `active !== false`).
 */
async function assertIsAdmin(auth: AuthContextLike | undefined): Promise<string> {
  if (!auth) {
    throw new HttpsError('unauthenticated', 'Je vyžadováno přihlášení.');
  }

  if (auth.token.admin === true) {
    return auth.uid;
  }

  const adminDoc = await getDb().collection('admins').doc(auth.uid).get();
  if (adminDoc.exists && adminDoc.data()?.active !== false) {
    return auth.uid;
  }

  throw new HttpsError(
    'permission-denied',
    'Pouze administrátor může provést tuto akci.',
  );
}

interface AdminPushSummary {
  adminsChecked: number;
  tokenCount: number;
  successCount: number;
  failureCount: number;
  errors: string[];
}

/**
 * Odešle push notifikaci všem aktivním administrátorům podle tokenů v `admins/{uid}`.
 * Neplatné / expirované FCM tokeny automaticky odstraní.
 */
async function notifyAllAdmins(params: {
  title: string;
  body: string;
  data: Record<string, string>;
}): Promise<AdminPushSummary> {
  const db = getDb();
  const messaging = getFcm();
  const adminsSnap = await db.collection('admins').get();
  const tokenToAdminDocIds = new Map<string, string[]>();

  let adminsChecked = 0;
  for (const doc of adminsSnap.docs) {
    const data = doc.data();
    if (data.active === false) continue;
    adminsChecked++;

    const tokens = new Set<string>();
    if (Array.isArray(data.fcmTokens)) {
      for (const raw of data.fcmTokens) {
        if (typeof raw === 'string' && raw.trim().length > 0) {
          tokens.add(raw.trim());
        }
      }
    }
    if (typeof data.fcmToken === 'string' && data.fcmToken.trim().length > 0) {
      tokens.add(data.fcmToken.trim());
    }

    for (const token of tokens) {
      const owners = tokenToAdminDocIds.get(token) ?? [];
      owners.push(doc.id);
      tokenToAdminDocIds.set(token, owners);
    }
  }

  const allTokens = Array.from(tokenToAdminDocIds.keys());
  if (allTokens.length === 0) {
    logger.warn('notifyAllAdmins: žádný aktivní FCM token v kolekci admins', {
      adminsChecked,
    });
    return {
      adminsChecked,
      tokenCount: 0,
      successCount: 0,
      failureCount: 0,
      errors: ['V kolekci admins není uložený žádný FCM token.'],
    };
  }

  let successCount = 0;
  let failureCount = 0;
  const errors: string[] = [];

  // FCM sendEachForMulticast podporuje max 500 tokenů na jedno volání.
  for (let i = 0; i < allTokens.length; i += 500) {
    const chunk = allTokens.slice(i, i + 500);
    let response;
    try {
      response = await messaging.sendEachForMulticast({
        tokens: chunk,
        notification: {
          title: params.title,
          body: params.body,
        },
        data: params.data,
        android: {
          priority: 'high',
          notification: {
            channelId: 'admin_tickets',
            sound: 'default',
          },
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
            },
          },
        },
      });
    } catch (err) {
      const errMsg = err instanceof Error ? err.message : String(err);
      logger.error('sendEachForMulticast selhalo', { errMsg });
      failureCount += chunk.length;
      errors.push(errMsg);
      continue;
    }

    successCount += response.successCount;
    failureCount += response.failureCount;

    // Úklid neplatných tokenů + logování chyb
    const cleanupPromises: Promise<unknown>[] = [];
    response.responses.forEach((res, idx) => {
      if (res.success) return;
      const code = res.error?.code ?? 'unknown';
      const msg = res.error?.message ?? 'Neznámá chyba FCM';
      errors.push(`${code}: ${msg}`);
      if (
        code === 'messaging/registration-token-not-registered' ||
        code === 'messaging/invalid-registration-token'
      ) {
        const badToken = chunk[idx];
        const ownerIds = tokenToAdminDocIds.get(badToken) ?? [];
        for (const uid of ownerIds) {
          cleanupPromises.push(
            db.collection('admins').doc(uid).update({
              fcmTokens: FieldValue.arrayRemove(badToken),
            }),
          );
        }
      }
    });
    if (cleanupPromises.length > 0) {
      await Promise.allSettled(cleanupPromises);
    }
  }

  logger.info('notifyAllAdmins dokončeno', {
    adminsChecked,
    tokenCount: allTokens.length,
    successCount,
    failureCount,
    errors,
  });

  return {
    adminsChecked,
    tokenCount: allTokens.length,
    successCount,
    failureCount,
    errors,
  };
}

/**
 * Diagnostická funkce: odešle testovací push notifikaci všem registrovaným adminům
 * a vrátí přesný počet úspěšných/chybných doručení.
 */
export const sendTestAdminNotification = onCall(
  { region: 'europe-west1' },
  async (request) => {
    await assertIsAdmin(request.auth);
    return notifyAllAdmins({
      title: 'Test oznámení – Paragraf v kapse Admin',
      body: 'Pokud vidíte tuto zprávu, push notifikace pro administrátory fungují správně.',
      data: {
        actionType: 'none',
      },
    });
  },
);

/**
 * Automatická push notifikace všem administrátorům při vytvoření nového hlášení.
 */
export const onTicketCreated = onDocumentCreated(
  {
    document: 'feedback_tickets/{ticketId}',
    region: 'europe-west1',
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const ticketId = event.params.ticketId;
    const data = snap.data() ?? {};
    const title =
      typeof data.title === 'string' && data.title.trim()
        ? data.title.trim()
        : 'Nové hlášení bez předmětu';
    const category =
      typeof data.category === 'string' && data.category.trim()
        ? data.category.trim()
        : 'Hlášení';

    await notifyAllAdmins({
      title: `Nové hlášení (${truncateForPush(category, 30)})`,
      body: truncateForPush(title, 120),
      data: {
        actionType: 'open_ticket',
        ticketId,
      },
    });
  },
);

/**
 * Automatická push notifikace všem administrátorům, když uživatel napíše zprávu do tiketu.
 * Ignoruje zprávy od administrátorů (`admin`) a systémové zprávy (`system`).
 */
export const onTicketMessageCreated = onDocumentCreated(
  {
    document: 'feedback_tickets/{ticketId}/messages/{messageId}',
    region: 'europe-west1',
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const msgData = snap.data() ?? {};
    const sender = typeof msgData.sender === 'string' ? msgData.sender : '';
    if (sender !== 'user') return;

    const text =
      typeof msgData.text === 'string' ? msgData.text.trim() : '';
    if (!text) return;

    const ticketId = event.params.ticketId;
    const ticketSnap = await getDb().collection('feedback_tickets').doc(ticketId).get();
    const ticketData = ticketSnap.data() ?? {};

    const ticketCreatedAtMs =
      ticketData.createdAt instanceof Timestamp
        ? ticketData.createdAt.toMillis()
        : null;
    const messageTimestampMs =
      msgData.timestamp instanceof Timestamp
        ? msgData.timestamp.toMillis()
        : Date.now();
    const ticketDescription =
      typeof ticketData.description === 'string' ? ticketData.description : '';

    // Pokud klient ihned při vytvoření tiketu vložil totožný text jako první zprávu,
    // neposíláme druhou duplicitní notifikaci (admin už dostal `onTicketCreated`).
    if (
      isDuplicateInitialTicketMessage({
        ticketCreatedAtMs,
        messageTimestampMs,
        ticketDescription,
        messageText: text,
      })
    ) {
      return;
    }

    const ticketTitle =
      typeof ticketData.title === 'string' && ticketData.title.trim()
        ? ticketData.title.trim()
        : 'Hlášení uživatele';

    await notifyAllAdmins({
      title: `Nová zpráva: ${truncateForPush(ticketTitle, 40)}`,
      body: truncateForPush(text, 120),
      data: {
        actionType: 'open_ticket',
        ticketId,
      },
    });
  },
);

/**
 * Bezpečné odeslání hromadné push notifikace na zvolený FCM topic
 * s auditním záznamem do kolekce `notification_campaigns`.
 */
export const sendCampaignNotification = onCall(
  { region: 'europe-west1' },
  async (request) => {
    const adminUid = await assertIsAdmin(request.auth);

    let payload;
    try {
      payload = validateCampaignPayload(request.data);
    } catch (err) {
      throw new HttpsError(
        'invalid-argument',
        err instanceof Error ? err.message : 'Neplatné parametry.',
      );
    }

    const db = getDb();
    const messaging = getFcm();
    const campaignRef = db.collection('notification_campaigns').doc();
    const campaignId = campaignRef.id;

    await campaignRef.set({
      id: campaignId,
      title: payload.title,
      body: payload.body,
      topic: payload.topic,
      actionType: payload.actionType,
      sentAt: FieldValue.serverTimestamp(),
      sentByUid: adminUid,
      status: 'sending',
      errorMessage: null,
    });

    try {
      await messaging.send({
        topic: payload.topic,
        notification: {
          title: payload.title,
          body: payload.body,
        },
        data: {
          campaignId,
          actionType: payload.actionType,
          topic: payload.topic,
        },
        android: {
          priority: 'high',
          notification: {
            channelId: 'paragraf_updates',
          },
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
            },
          },
        },
      });

      await campaignRef.update({
        status: 'sent',
        errorMessage: null,
      });

      return {
        campaignId,
        status: 'sent',
        errorMessage: null,
      };
    } catch (err) {
      const errorMessage =
        err instanceof Error ? err.message : 'Odeslání přes FCM selhalo.';
      await campaignRef.update({
        status: 'failed',
        errorMessage,
      });

      return {
        campaignId,
        status: 'failed',
        errorMessage,
      };
    }
  },
);

/**
 * Cílená push notifikace konkrétnímu uživateli při nové odpovědi na tiket,
 * pokud má tiket uložený platný `fcmToken`.
 */
export const notifyTicketReply = onCall(
  { region: 'europe-west1' },
  async (request) => {
    await assertIsAdmin(request.auth);

    const data = (request.data ?? {}) as Record<string, unknown>;
    const ticketId =
      typeof data.ticketId === 'string' ? data.ticketId.trim() : '';
    const replyText =
      typeof data.replyText === 'string' ? data.replyText.trim() : '';

    if (!ticketId || !replyText) {
      throw new HttpsError(
        'invalid-argument',
        'Parametry ticketId a replyText jsou povinné.',
      );
    }

    const db = getDb();
    const messaging = getFcm();
    const ticketRef = db.collection('feedback_tickets').doc(ticketId);
    const ticketSnap = await ticketRef.get();
    if (!ticketSnap.exists) {
      throw new HttpsError('not-found', 'Tiket nebyl nalezen.');
    }

    const ticketData = ticketSnap.data() ?? {};
    const fcmToken =
      typeof ticketData.fcmToken === 'string' ? ticketData.fcmToken.trim() : '';

    if (!fcmToken) {
      return { sent: false, reason: 'missing_token' };
    }

    const ticketTitle =
      typeof ticketData.title === 'string' && ticketData.title.trim()
        ? ticketData.title.trim()
        : 'Vaše hlášení';

    try {
      await messaging.send({
        token: fcmToken,
        notification: {
          title: `Odpověď k hlášení: ${truncateForPush(ticketTitle, 40)}`,
          body: truncateForPush(replyText, 120),
        },
        data: {
          actionType: 'open_ticket',
          ticketId,
        },
        android: {
          priority: 'high',
        },
        apns: {
          payload: {
            aps: {
              sound: 'default',
            },
          },
        },
      });
      return { sent: true };
    } catch (err) {
      const code =
        typeof err === 'object' && err !== null && 'code' in err
          ? String((err as { code?: unknown }).code)
          : '';
      if (
        code === 'messaging/registration-token-not-registered' ||
        code === 'messaging/invalid-registration-token'
      ) {
        await ticketRef.update({ fcmToken: null });
        return { sent: false, reason: 'invalid_token_cleared' };
      }
      throw new HttpsError(
        'internal',
        err instanceof Error ? err.message : 'Chyba při odeslání notifikace.',
      );
    }
  },
);
