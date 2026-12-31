jest.mock('../src/services/firebaseService', () => ({ admin: { firestore: jest.fn() } }));

const express = require('express');
const request = require('supertest');
const { admin } = require('../src/services/firebaseService');
const { startWeeklyResetService } = require('../src/services/weeklyResetService');

const app = express();
app.use('/api/leaderboard', require('../src/routes/leaderboardRoutes'));

afterEach(() => { delete process.env.LEADERBOARD_ON; jest.restoreAllMocks(); });

test('switched off: no scores are shown and no prizes are ever scheduled', async () => {
  const timer = jest.spyOn(global, 'setInterval');
  const res = await request(app).get('/api/leaderboard');
  startWeeklyResetService();
  expect(res.body).toMatchObject({ success: false, leaderboard: [] });
  expect(res.body.error).toMatch(/taking a break/);
  expect(timer).not.toHaveBeenCalled();
  expect(admin.firestore).not.toHaveBeenCalled();
});

test('LEADERBOARD_ON=true brings it back', () => {
  process.env.LEADERBOARD_ON = 'true';
  const timer = jest.spyOn(global, 'setInterval').mockImplementation(() => 0);
  startWeeklyResetService();
  expect(timer).toHaveBeenCalledTimes(1);
});
