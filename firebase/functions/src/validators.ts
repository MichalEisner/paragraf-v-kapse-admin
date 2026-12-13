export const ALLOWED_TOPICS = [
  'all_users',
  'law_updates',
  'calculator_updates',
] as const;

export const ALLOWED_ACTIONS = [
  'none',
  'open_explanations',
  'open_calculator',
] as const;

export type AllowedTopic = (typeof ALLOWED_TOPICS)[number];
export type AllowedAction = (typeof ALLOWED_ACTIONS)[number];

export interface CampaignPayload {
  title: string;
  body: string;
  topic: AllowedTopic;
  actionType: AllowedAction;
}

export function validateCampaignPayload(raw: unknown): CampaignPayload {
  if (!raw || typeof raw !== 'object') {
    throw new Error('Neplatná vstupní data kampaně.');
  }
  const obj = raw as Record<string, unknown>;
  const title = typeof obj.title === 'string' ? obj.title.trim() : '';
  const body = typeof obj.body === 'string' ? obj.body.trim() : '';
  const topic = typeof obj.topic === 'string' ? obj.topic.trim() : '';
  const actionType =
    typeof obj.actionType === 'string' ? obj.actionType.trim() : 'none';

  if (!title || title.length > 80) {
    throw new Error('Nadpis musí mít 1 až 80 znaků.');
  }
  if (!body || body.length > 240) {
    throw new Error('Text notifikace musí mít 1 až 240 znaků.');
  }
  if (!ALLOWED_TOPICS.includes(topic as AllowedTopic)) {
    throw new Error(`Nepovolené FCM téma: ${topic}`);
  }
  if (!ALLOWED_ACTIONS.includes(actionType as AllowedAction)) {
    throw new Error(`Nepovolená akce notifikace: ${actionType}`);
  }

  return {
    title,
    body,
    topic: topic as AllowedTopic,
    actionType: actionType as AllowedAction,
  };
}

export function truncateForPush(text: string, maxLength = 120): string {
  const clean = text.trim();
  if (clean.length <= maxLength) return clean;
  return `${clean.slice(0, maxLength - 1)}…`;
}

/**
 * Vrátí true, pokud je zpráva duplicitní úvodní zprávou zapsanou klientem
 * bezprostředně při založení tiketu (aby admin nedostal dvě notifikace najednou).
 */
export function isDuplicateInitialTicketMessage(params: {
  ticketCreatedAtMs: number | null;
  messageTimestampMs: number;
  ticketDescription: string;
  messageText: string;
}): boolean {
  if (params.ticketCreatedAtMs === null) return false;
  const deltaMs = Math.abs(params.messageTimestampMs - params.ticketCreatedAtMs);
  if (deltaMs > 10_000) return false;
  return (
    params.ticketDescription.trim().length > 0 &&
    params.ticketDescription.trim() === params.messageText.trim()
  );
}
