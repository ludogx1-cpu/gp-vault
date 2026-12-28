jest.mock('../src/services/priceService', () => ({
  getDogePrice: jest.fn().mockResolvedValue({ price: 0.1, source: 'test' }),
}));
jest.mock('../src/services/offerwallCronService', () => ({
  releasePendingOffers: jest.fn(), startOfferwallCronService: jest.fn(),
}));
jest.mock('../src/services/adDepositService', () => ({ processAdDeposit: jest.fn() }));
const request = require('supertest');
const { app } = require('../server');
const { processAdDeposit } = require('../src/services/adDepositService');
const { releasePendingOffers } = require('../src/services/offerwallCronService');

describe('Backend route smoke tests', () => {
  it('reports an unavailable release job without an unhandled rejection', async () => {
    const previousSecret = process.env.CRON_SECRET;
    process.env.CRON_SECRET = 'test-only';
    releasePendingOffers.mockRejectedValueOnce(new Error('Database unavailable'));
    try {
      const response = await request(app).get('/cron/trigger-offerwall-release').set('x-cron-secret', 'test-only');
      expect(response.status).toBe(503);
      expect(response.body.success).toBe(false);
    } finally {
      if (previousSecret === undefined) delete process.env.CRON_SECRET;
      else process.env.CRON_SECRET = previousSecret;
    }
  });
  it('should respond to root health endpoint', async () => {
    const response = await request(app).get('/');
    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
  });

  it('should respond to ping endpoint', async () => {
    const response = await request(app).get('/ping');
    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(response.body.message).toBe('pong');
  });

  it('should return price data from the price endpoint', async () => {
    const response = await request(app).get('/price');
    expect(response.status).toBe(200);
    expect(response.body).toHaveProperty('success');
    expect(response.body).toHaveProperty('usdPrice');
    expect(response.body).toHaveProperty('source');
  });

  it('should reject anonymous admin update requests with 401', async () => {
    const response = await request(app)
      .post('/admin/add-update')
      .send({ title: 'Test', message: 'Test message' });

    expect(response.status).toBe(401);
    expect(response.body.success).toBe(false);
  });

  it('sets helmet security headers on responses', async () => {
    const response = await request(app).get('/ping');
    expect(response.headers['x-content-type-options']).toBe('nosniff');
    expect(response.headers['x-frame-options']).toBeDefined();
  });

  it('rejects cron requests with wrong secret', async () => {
    const previousSecret = process.env.CRON_SECRET;
    process.env.CRON_SECRET = 'correct-secret';
    try {
      const response = await request(app)
        .get('/cron/trigger-offerwall-release')
        .set('x-cron-secret', 'wrong-secret');
      expect(response.status).toBe(401);
    } finally {
      if (previousSecret === undefined) delete process.env.CRON_SECRET;
      else process.env.CRON_SECRET = previousSecret;
    }
  });

  it('credits a FaucetPay payment sent as a form post to /ipn', async () => {
    processAdDeposit.mockResolvedValueOnce({ status: 'credited' });
    const response = await request(app).post('/ipn').type('form').send({ token: 'abc123abc123', amount1: '5' });
    expect(response.status).toBe(200);
    expect(processAdDeposit).toHaveBeenCalledWith(expect.objectContaining({ token: 'abc123abc123' }));
  });

  it('returns an error for a fake /ipn call', async () => {
    processAdDeposit.mockRejectedValueOnce(Object.assign(new Error('Payment not verified'), { statusCode: 400 }));
    const response = await request(app).post('/ipn').type('form').send({ token: 'fakefakefake' });
    expect(response.status).toBe(400);
    expect(response.body.success).toBe(false);
  });

  it('asks FaucetPay to retry when crediting fails', async () => {
    processAdDeposit.mockRejectedValueOnce(new Error('database down'));
    const response = await request(app).post('/ipn').type('form').send({ token: 'abc123abc123' });
    expect(response.status).toBe(500);
    expect(JSON.stringify(response.body)).not.toContain('database down');
  });
});
