jest.mock('../src/services/firebaseService', () => ({ admin: { firestore: jest.fn(), messaging: jest.fn() } }));
jest.mock('node-cron', () => ({ schedule: jest.fn() }));

const cron = require('node-cron');
const { memoryFirestore } = require('./helpers/memoryFirestore');
const { admin } = require('../src/services/firebaseService');
const { runPetCareLogic, startPetCronService } = require('../src/services/petCronService');

const HOUR = 60 * 60 * 1000;
let db;
let push;
let now;

beforeEach(() => {
  db = memoryFirestore();
  const hungry = ['u1', 'u2'].map((uid) => ({ ref: { parent: { parent: { id: uid } } } }));
  const query = { where: () => query, limit: () => query, get: async () => ({ empty: false, docs: hungry }) };
  db.collectionGroup = () => query;
  admin.firestore.mockReturnValue(db);
  push = jest.fn().mockResolvedValue({ successCount: 1 });
  admin.messaging.mockReturnValue({ sendEachForMulticast: push });
  db.rows.set('users/u1', { fcm_token: 'phone-1' });
  db.rows.set('users/u2', {});
  now = Date.parse('2026-12-28T07:00:00Z');
  jest.spyOn(Date, 'now').mockImplementation(() => now);
  jest.spyOn(console, 'log').mockImplementation(() => {});
  jest.spyOn(console, 'error').mockImplementation(() => {});
});
afterEach(() => jest.restoreAllMocks());

test('a hungry pet reminds its owner at most every 6 hours, however often the job runs', async () => {
  for (let hour = 0; hour <= 12; hour += 1) {
    await runPetCareLogic();
    now += HOUR;
  }
  expect(push).toHaveBeenCalledTimes(3); // at 0, 6 and 12 hours
  expect(push.mock.calls[0][0].tokens).toEqual(['phone-1']);
});

test('a reminder that could not be sent is tried again next time', async () => {
  push.mockRejectedValueOnce(new Error('messaging down'));
  await runPetCareLogic();
  now += HOUR;
  await runPetCareLogic();
  expect(push).toHaveBeenCalledTimes(2);
});

test('the job runs every 6 hours in the daytime and never at night, UK time', () => {
  startPetCronService();
  expect(cron.schedule).toHaveBeenCalledWith('0 7,13,19 * * *', expect.any(Function), { timezone: 'Europe/London' });
});
