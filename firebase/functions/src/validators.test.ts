import assert from 'node:assert/strict';
import test from 'node:test';
import {
  isDuplicateInitialTicketMessage,
  truncateForPush,
  validateCampaignPayload,
} from './validators';

test('validateCampaignPayload accepts valid payload', () => {
  const result = validateCampaignPayload({
    title: '  Nový limit DPP  ',
    body: '  Limit pro odvody se zvýšil.  ',
    topic: 'calculator_updates',
    actionType: 'open_calculator',
  });
  assert.equal(result.title, 'Nový limit DPP');
  assert.equal(result.body, 'Limit pro odvody se zvýšil.');
  assert.equal(result.topic, 'calculator_updates');
  assert.equal(result.actionType, 'open_calculator');
});

test('validateCampaignPayload rejects unknown topic', () => {
  assert.throws(
    () =>
      validateCampaignPayload({
        title: 'Test',
        body: 'Body',
        topic: 'invalid_topic',
        actionType: 'none',
      }),
    /Nepovolené FCM téma/,
  );
});

test('truncateForPush truncates long text', () => {
  const short = truncateForPush('Krátká zpráva', 20);
  assert.equal(short, 'Krátká zpráva');

  const long = truncateForPush('A'.repeat(150), 10);
  assert.equal(long.length, 10);
  assert.ok(long.endsWith('…'));
});

test('isDuplicateInitialTicketMessage detects immediate matching first message', () => {
  const now = 1_700_000_000_000;
  assert.equal(
    isDuplicateInitialTicketMessage({
      ticketCreatedAtMs: now,
      messageTimestampMs: now + 1200,
      ticketDescription: 'Chyba v kalkulačce',
      messageText: 'Chyba v kalkulačce',
    }),
    true,
  );

  // Další zpráva od uživatele po 30 sekundách není duplicitní
  assert.equal(
    isDuplicateInitialTicketMessage({
      ticketCreatedAtMs: now,
      messageTimestampMs: now + 30_000,
      ticketDescription: 'Chyba v kalkulačce',
      messageText: 'Chyba v kalkulačce',
    }),
    false,
  );
});
